import AVFoundation
import ActivityKit
import XCTest
import Translation
import SwiftUI
import notify
@testable import BurmeseSpeech

private extension SpeechCapture {
    /// Feed mono fixtures through the same PCM buffer entry point as the microphone taps.
    func append(_ samples: UnsafePointer<Float>, count: Int) -> Bool {
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = buffer.frameCapacity
        buffer.floatChannelData![0].update(from: samples, count: count)
        return append(buffer)
    }
}

final class SpeechTests: XCTestCase {
    @MainActor func testSharedEnglishMigrationAndReuse() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: base) }
        let shared = TranslationModel(root: base.appendingPathComponent("shared"))
        let local = base.appendingPathComponent("private")
        try fm.createDirectory(at: local, withIntermediateDirectories: true)
        let key = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        for asset in ModelPack.english.assets {
            let path = local.appendingPathComponent(asset.name)
            try Data().write(to: path)
            let file = try FileHandle(forWritingTo: path)
            try file.truncate(atOffset: UInt64(asset.bytes))
            try file.close()
        }
        try Data().write(to: local.appendingPathComponent("ready"))
        try fm.createDirectory(at: shared.root, withIntermediateDirectories: true)
        let lockURL = shared.root.appendingPathComponent(".lock")
        try Data().write(to: lockURL)
        let lock = try FileHandle(forWritingTo: lockURL)
        defer { try? lock.close() }
        XCTAssertEqual(flock(lock.fileDescriptor, LOCK_EX | LOCK_NB), 0)
        let first = ModelAssets(pack: .english, directory: local, defaults: defaults, sharedEnglish: shared)
        XCTAssertEqual(first.installedFiles?.directory, local)
        let partial = base.appendingPathComponent("incomplete")
        try fm.createDirectory(at: partial, withIntermediateDirectories: true)
        let failed = ModelAssets(pack: .english, directory: partial, defaults: defaults, sharedEnglish: shared)
        let confirmation = failed.state
        guard case .failed = confirmation else { return XCTFail("Expected a partial download") }
        XCTAssertEqual(flock(lock.fileDescriptor, LOCK_UN), 0)
        first.refreshSharedModel()
        XCTAssertEqual(first.installedFiles?.directory, shared.directory)
        XCTAssertFalse(fm.fileExists(atPath: local.path))
        failed.refreshSharedModel()
        failed.remove(ifStill: confirmation)
        XCTAssertEqual(failed.state, .ready)
        XCTAssertTrue(shared.installed)
        // A paused private transfer from a prior launch becomes redundant after publication.
        try fm.createDirectory(at: local, withIntermediateDirectories: true)
        try Data("partial".utf8).write(to: local.appendingPathComponent("tokenizer.model"))
        defaults.set(key, forKey: "English.downloadRequest.v1")
        defaults.set(7, forKey: "English.pausedBytes.v1")
        let next = ModelAssets(pack: .english, directory: local, defaults: defaults, sessionIdentifier: key, sharedEnglish: shared)
        XCTAssertFalse(fm.fileExists(atPath: local.path))
        XCTAssertNil(defaults.object(forKey: "English.pausedBytes.v1"))
        XCTAssertEqual(next.state, .ready)
        XCTAssertEqual(next.installedFiles?.directory, shared.directory)
        next.cancelDownload()
        XCTAssertTrue(shared.installed)
        XCTAssertEqual(flock(lock.fileDescriptor, LOCK_EX | LOCK_NB), 0)
        next.remove()
        XCTAssertNotNil(next.removalFailure)
        XCTAssertEqual(next.state, .ready)
        XCTAssertTrue(shared.installed)
        XCTAssertEqual(flock(lock.fileDescriptor, LOCK_UN), 0)
        next.remove()
        XCTAssertNil(next.removalFailure)
        XCTAssertNil(first.installedFiles)
        first.refreshSharedModel()
        XCTAssertEqual(first.state, .absent)
    }

    func testKeyboardDraftLimitsAndLegacyRequests() throws {
        let draft = String(repeating: "ကက်", count: TranslationBridge.draftLimit)
        XCTAssertGreaterThan(draft.count, TranslationBridge.draftLimit)
        XCTAssertEqual(TranslationBridge.reply(for: draft), .tooLong)
        XCTAssertEqual(TranslationBridge.reply(for: draft, longDraft: true), .selected(draft))
        XCTAssertEqual(TranslationBridge.reply(for: draft + "!", longDraft: true), .tooLong)
        let bytes = String(repeating: "👨‍👩‍👧‍👦", count: 1_400)
        XCTAssertLessThan(bytes.count, TranslationBridge.draftLimit)
        XCTAssertEqual(TranslationBridge.reply(for: bytes, longDraft: true), .tooLong)
        let lines = String(repeating: "a\n", count: 128)
        XCTAssertEqual(try TranslationDraft.parts(lines, fits: { _ in true }).count, 128)
        XCTAssertThrowsError(try TranslationDraft.parts(lines + "a", fits: { _ in true })) { error in
            XCTAssertEqual(error as? TranslationDraft.Failure, .tooLong)
            XCTAssertTrue(error.localizedDescription.contains("fewer lines"))
        }
        XCTAssertThrowsError(try TranslationDraft.parts("a\0b", fits: { _ in true })) { error in
            XCTAssertEqual(error as? TranslationDraft.Failure, .invalidInput)
        }
    }

    @MainActor func testKeyboardDraftPreservesLineBreaksAcrossBothPasses() async throws {
        let draft = " \t\r\n  one\r\n\r\n\ttwo\n\n"
        let parts = try TranslationDraft.parts(draft, fits: { _ in true })
        XCTAssertEqual(parts.map(\.text), ["one", "two"])
        let english = try parts.map { try $0.rendered(" \($0.text)\nword ") }.joined()
        XCTAssertEqual(english, " \t\r\n  one word\r\n\r\n\ttwo word\n\n")
        var inputs: [String] = []
        let translated = try await TranslationDraft.translateLines(english) { text in
            inputs.append(text)
            return text.uppercased()
        }
        XCTAssertEqual(inputs, ["one word", "two word"])
        XCTAssertEqual(translated, english.uppercased())
    }

    func testTranslationFailureMessages() {
        if #available(iOS 26, *) {
            XCTAssertEqual(TranslationFailure(TranslationError.alreadyCancelled), .cancelled)
        }
        XCTAssertEqual(TranslationFailure(CancellationError()), .cancelled)
        XCTAssertEqual(TranslationFailure(URLError(.cancelled)), .cancelled)
        let wrapped = NSError(domain: "Translation", code: 1,
                              userInfo: [NSUnderlyingErrorKey: CocoaError(.userCancelled)])
        XCTAssertEqual(TranslationFailure(wrapped).rawValue, "ဘာသာပြန်ခြင်း ဆက်မလုပ်ခဲ့ပါ")
        let systemError = NSError(domain: "Translation", code: 2,
                                  userInfo: [NSLocalizedDescriptionKey: "The operation was cancelled."])
        XCTAssertEqual(TranslationFailure(systemError), .cancelled)
        XCTAssertEqual(TranslationFailure(URLError(.unknown)).rawValue, "ဘာသာပြန်နိုင်ခြင်းမရှိပါ")
    }

    @available(iOS 18, *)
    func testLanguagePackRechecksOnlyPotentialDownloads() async throws {
        for initial: LanguageAvailability.Status in [.installed, .unsupported, .supported] {
            var calls = 0
            let result = try await TranslationLanguages.packStatus {
                calls += 1
                return calls == 1 ? initial : .installed
            }
            XCTAssertEqual(calls, initial == .supported ? 2 : 1)
            XCTAssertEqual(result, initial == .unsupported ? .unsupported : .installed)
        }
        let missing = try await TranslationLanguages.packStatus { .supported }
        XCTAssertEqual(missing, .supported)
        let cancelled = Task { try await TranslationLanguages.packStatus { .supported } }
        cancelled.cancel()
        do {
            _ = try await cancelled.value
            XCTFail("Cancellation must stop the availability check.")
        } catch is CancellationError {}
    }

    @MainActor func testBurmeseTranslationFailureLayout() throws {
        for size in [DynamicTypeSize.large, .accessibility2] {
            let rows = VStack(alignment: .leading, spacing: 8) {
                TranslationFailureRow(failure: .unavailable) {}
                Divider()
                TranslationFailureRow(failure: .cancelled) {}
            }
            .frame(width: 329, alignment: .leading)
            .padding(16)
            .background(Color(uiColor: .systemBackground))
            .environment(\.dynamicTypeSize, size)
            let renderer = ImageRenderer(content: rows)
            renderer.scale = 2
            let image = try XCTUnwrap(renderer.uiImage)
            XCTAssertEqual(image.size.width, 361, accuracy: 1)
            XCTAssertGreaterThanOrEqual(image.size.height, 136)
            let shot = XCTAttachment(image: image)
            shot.name = "Burmese translation errors \(size)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    @MainActor func testTranslationCacheTracksSelectionAndDeletion() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let older = SavedTranscript(id: UUID(), created: .distantPast, text: "မင်္ဂလာပါ",
                                    alternatives: [.init(model: .raj, text: "နေကောင်းလား")], selectedModel: .raj)
        let newer = SavedTranscript(id: UUID(), created: Date(), text: "မင်္ဂလာပါ")
        try store.save([newer, older])
        let session = RecordingSession(store: store)
        let alternate = TranslationRequest(older)
        XCTAssertEqual(alternate.source, "နေကောင်းလား")
        session.selectModel(nil, for: older.id)
        try session.saveTranslation("Stale result", for: alternate)
        XCTAssertTrue(try store.load()[1].translations.isEmpty)
        let original = TranslationRequest(session.entries[1])
        try session.saveTranslation("Hello", for: original)
        session.selectModel(.raj, for: older.id)
        try session.saveTranslation("How are you?", for: alternate)

        let restored = RecordingSession(store: store)
        let saved = restored.entries[1]
        XCTAssertNil(restored.entries[0].translations[original.cacheKey])
        XCTAssertEqual(saved.selectedModel, .raj)
        XCTAssertEqual(saved.text, older.text)
        XCTAssertEqual(saved.translations[TranslationRequest(saved).cacheKey], "How are you?")
        XCTAssertEqual(saved.translations[original.cacheKey], "Hello")
        restored.delete(saved)
        try restored.saveTranslation("Late", for: alternate)
        XCTAssertEqual(try store.load(), [newer])
        try restored.clearHistory()
        try restored.saveTranslation("Late", for: TranslationRequest(newer))
        XCTAssertTrue(try store.load().isEmpty)
    }

    func testTranslationLanguagesPreserveScriptsAndGroupSupportedTargets() {
        let supported = ["fr-FR", "zh-Hant", "zh-CN", "ja-JP", "ko-KR", "ko", "de-DE", "en"]
            .map { TranslationTarget(Locale.Language(identifier: $0)) }
        let languages = TranslationLanguages(supported: Set(supported))
        XCTAssertEqual(languages.primary, [.english, .japanese, .korean])
        XCTAssertEqual(languages.more.map(\.rawValue), ["fr", "de", "zh-Hans", "zh-Hant"])
        for target in [TranslationTarget.chinese, .init(rawValue: "zh-Hant")] {
            XCTAssertFalse(languages.choices(for: target).quick.contains(target))
            XCTAssertEqual(languages.choices(for: target).more.filter { $0 == target }.count, 1)
        }
        XCTAssertEqual(TranslationTarget.korean.menuTitle, "Korean · 한국어")
        XCTAssertEqual(TranslationTarget.chinese.rawValue, "zh-Hans")
        XCTAssertEqual(TranslationLanguages(supported: []).primary, [.english])
    }

    #if !targetEnvironment(simulator)
    @MainActor func testAppleLanguageAvailabilityAndInstalledTranslations() async throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Requires iOS 18") }
        let english = Locale.Language(identifier: "en")
        let availability = LanguageAvailability()
        for target in TranslationTarget.primary where target != .english {
            let language = Locale.Language(identifier: target.rawValue)
            let status = await availability.status(from: english, to: language)
            print("Apple Translation \(target.name): \(status)")
            XCTAssertNotEqual(status, .unsupported, target.name)
            // Only use installed system languages. Never request downloads from a test.
            if #available(iOS 26, *), status == .installed {
                let activeSession = try await TranslateWithMBoard.installedTranslator(for: target)
                let translator = try XCTUnwrap(activeSession)
                let sample = "We will meet tomorrow at 9 am."
                let response = try await translator.translate(sample)
                XCTAssertFalse(response.targetText.isEmpty)
                XCTAssertNotEqual(response.targetText, sample)
            } else if #available(iOS 26, *), status == .supported {
                do {
                    _ = try await TranslateWithMBoard.installedTranslator(for: target)
                    XCTFail("A missing language should offer download guidance.")
                } catch let error as TranslationBridge.SetupIssue {
                    XCTAssertEqual(error, .missingLanguage(target.name))
                    XCTAssertTrue(error.localizedDescription.contains(target.name))
                }
            }
        }
    }
    #endif

    @MainActor func testAppleTranslationsReuseEnglishAndStayWithTheirSource() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let note = SavedTranscript(id: UUID(), created: Date(), text: "မင်္ဂလာပါ",
                                   alternatives: [.init(model: .raj, text: "နေကောင်းလား")])
        try store.save([note])
        let session = RecordingSession(store: store)
        let english = TranslationRequest(note)
        let targets: [TranslationTarget] = [.japanese, .thai, .chinese, .korean, .init(rawValue: "fr")]
        let requests = targets.map { TranslationRequest(note, target: $0) }
        XCTAssertEqual(targets.map(\.rawValue), ["ja", "th", "zh-Hans", "ko", "fr"])
        XCTAssertTrue(requests.allSatisfy { $0.needsEnglishModel(in: note) && $0.englishKey == english.cacheKey })
        try session.saveTranslation("Hello", for: english)
        for request in requests {
            XCTAssertFalse(request.needsEnglishModel(in: session.entries[0]))
            try session.saveTranslation(request.target.name, for: request)
        }
        let saved = try XCTUnwrap(store.load().first)
        XCTAssertEqual(saved.translations.count, targets.count + 1)
        XCTAssertEqual(saved.translations[english.cacheKey], "Hello")
        session.selectModel(.raj, for: note.id)
        for request in requests {
            XCTAssertEqual(saved.translations[request.cacheKey], request.target.name)
            let changed = TranslationRequest(session.entries[0], target: request.target)
            XCTAssertTrue(changed.needsEnglishModel(in: session.entries[0]))
            try session.saveTranslation("Late result", for: request)
        }
        XCTAssertEqual(try store.load()[0].translations, saved.translations)
    }

    @MainActor func testPausedDownloadRestoresWithoutStartingAndRechecksPendingFile() async throws {
        let id = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: id))
        defer { defaults.removePersistentDomain(forName: id) }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(id)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let pending = directory.appendingPathComponent("tokenizer.model.pending")
        try Data("incomplete".utf8).write(to: pending)
        let marker = directory.appendingPathComponent("ready")
        try Data().write(to: marker)
        defaults.set(id, forKey: "English.downloadRequest.v1")
        defaults.set(1234567, forKey: "English.pausedBytes.v1")
        let assets = ModelAssets(pack: .english, directory: directory, defaults: defaults, sessionIdentifier: id)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(assets.state, .paused)
        XCTAssertEqual(assets.downloadedBytes, 1234567)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: pending.path))
        assets.resumeDownload()
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while ContinuousClock.now < deadline {
            if case .failed = assets.state { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        guard case .failed = assets.state else { return XCTFail("Expected verification failure") }
        XCTAssertFalse(FileManager.default.fileExists(atPath: pending.path))
        XCTAssertNil(defaults.object(forKey: "English.pausedBytes.v1"))
        XCTAssertNil(assets.installedFiles)
    }

    #if targetEnvironment(simulator)
    @MainActor func testPauseAndResumeEnglishBackgroundTransfer() async throws {
        guard let mirror = ProcessInfo.processInfo.environment["MSPEECH_TEST_ENGLISH_MIRROR"],
              let url = URL(string: mirror) else { throw XCTSkip("Requires a local English model mirror") }
        let id = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: id))
        defer { defaults.removePersistentDomain(forName: id) }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(id)
        let assets = ModelAssets(pack: .english, source: url, directory: directory, defaults: defaults, sessionIdentifier: id)
        defer { assets.remove() }
        assets.download()
        let deadline = ContinuousClock.now.advanced(by: .seconds(90))
        while assets.downloadedBytes < 5_000_000 && ContinuousClock.now < deadline {
            if case .failed(let reason) = assets.state { return XCTFail(reason) }
            try await Task.sleep(for: .milliseconds(10))
        }
        assets.pauseDownload()
        let bytes = assets.downloadedBytes
        XCTAssertGreaterThanOrEqual(bytes, 5_000_000)
        XCTAssertLessThan(bytes, assets.pack.downloadBytes)
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(assets.state, .paused)
        XCTAssertEqual(assets.downloadedBytes, bytes)
        XCTAssertNil(assets.installedFiles)
        assets.resumeDownload()
        while assets.state != .ready && ContinuousClock.now < deadline {
            if case .failed(let reason) = assets.state { return XCTFail(reason) }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(assets.state, .ready)
        XCTAssertEqual(assets.progress, 1)
        XCTAssertEqual(assets.installedFiles?.directory, directory)
    }
    #endif

    @MainActor func testEnglishDownloadRejectsCorruptFileAndCanBeRemoved() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("tokenizer.model.pending")
        try Data(repeating: 0, count: 2_210_735).write(to: file)
        let marker = directory.appendingPathComponent("ready")
        try Data().write(to: marker)
        let key = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        let assets = ModelAssets(pack: .english, directory: directory, defaults: defaults, sessionIdentifier: key)
        guard case .failed = assets.state else { return XCTFail("Expected an incomplete download") }
        assets.download()
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while assets.state == .checking && ContinuousClock.now < deadline {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        guard case .failed = assets.state else { return XCTFail("Checksum failure should allow retry") }
        XCTAssertNil(assets.installedFiles)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        assets.remove()
        XCTAssertEqual(assets.state, .absent)
        XCTAssertFalse(ModelAssets.speech.contains { $0.pack.model == .english })
    }

    @available(iOS 18, *)
    @MainActor func testMissingTranslationModelReportsSetupBeforeRequestingText() async throws {
        let bridge = TranslationBridge(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: bridge.directory) }
        let invoked = Date()
        do {
            _ = try await TranslateWithMBoard.prepareTranslation(files: nil, target: .japanese, bridge: bridge, invoked: invoked)
            XCTFail("Missing English model should stop translation.")
        } catch let issue as TranslationBridge.SetupIssue {
            XCTAssertEqual(issue, .missingModel)
            XCTAssertEqual(bridge.notice()?.issue, .missingModel)
            XCTAssertNil(bridge.pending())
        }
    }

    func testDefaultLanguageMigratesLastSuccessfulChoiceAndKeepsAnExplicitPin() throws {
        let domain = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        XCTAssertEqual(TranslationTarget.preferred(in: defaults), .english)
        defaults.set("ko", forKey: TranslationTarget.lastUsedKey)
        XCTAssertEqual(TranslationTarget.preferred(in: defaults), .korean)
        defaults.set("ja", forKey: TranslationTarget.pinnedKey)
        defaults.set("th", forKey: TranslationTarget.lastUsedKey)
        XCTAssertEqual(TranslationTarget.preferred(in: defaults), .japanese)
        defaults.set("", forKey: TranslationTarget.pinnedKey)
        XCTAssertEqual(TranslationTarget.preferred(in: defaults), .thai)
    }

    #if targetEnvironment(simulator)
    @available(iOS 18, *)
    @MainActor func testTranslateWithMBoardUsesInstalledModel() async throws {
        guard ProcessInfo.processInfo.environment["MSPEECH_TEST_ENGLISH_INSTALLED"] == "1" else {
            throw XCTSkip("Requires the installed English pack on the simulator.")
        }
        let previous = UserDefaults.standard.string(forKey: TranslationTarget.pinnedKey)
        UserDefaults.standard.set("en", forKey: TranslationTarget.pinnedKey)
        defer { UserDefaults.standard.set(previous, forKey: TranslationTarget.pinnedKey) }
        let bridge = try XCTUnwrap(TranslationBridge.shared)
        let invoked = Date()
        let shortcut = Task { try await TranslateWithMBoard().perform() }
        defer { shortcut.cancel() }
        var request: TranslationBridge.Request?
        for _ in 0..<35 {
            if let active = bridge.pending(), active.invoked >= invoked { request = active; break }
            try await Task.sleep(for: .milliseconds(100))
        }
        let active = try XCTUnwrap(request)
        XCTAssertEqual(active.includesWholeField, true)
        XCTAssertTrue(active.allowsLongDrafts)
        let source = "မင်္ဂလာပါ။ နေကောင်းလား။\nဒီနေ့ ရုံးမသွားဘူး။\n\nကိုအောင်ကို ဖုန်းဆက်ပေးပါလား။"
        XCTAssertTrue(bridge.respond(to: active, selection: source))
        var result: String?
        for _ in 0..<100 {
            if let english = bridge.translation(active) { result = english; break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertEqual(result, "Hello. How are you doing?\nI won't go to work today.\n\nPlease call Ko Aung.")
        try bridge.acknowledge(active)
        _ = try await shortcut.value
        XCTAssertFalse(bridge.exists(active))
        let files = try XCTUnwrap(ModelAssets.english.installedFiles)
        let translator = try EnglishTranslator(directory: files.directory.path)
        XCTAssertThrowsError(try translator.translate("မင်္ဂလာပါ\0စာ", cancelled: { false }))
        XCTAssertThrowsError(try translator.translate(source, cancelled: { true })) { error in
            XCTAssertEqual(TranslationFailure(error), .cancelled)
        }
    }

    @available(iOS 18, *)
    @MainActor func testLongTranslateWithMBoardUsesInstalledModel() async throws {
        guard ProcessInfo.processInfo.environment["MSPEECH_TEST_ENGLISH_INSTALLED"] == "1" else {
            throw XCTSkip("Requires the installed English pack on the simulator.")
        }
        let previous = UserDefaults.standard.string(forKey: TranslationTarget.pinnedKey)
        UserDefaults.standard.set("en", forKey: TranslationTarget.pinnedKey)
        defer { UserDefaults.standard.set(previous, forKey: TranslationTarget.pinnedKey) }
        let bridge = try XCTUnwrap(TranslationBridge.shared)
        let invoked = Date()
        let shortcut = Task { try await TranslateWithMBoard().perform() }
        defer { shortcut.cancel() }
        var request: TranslationBridge.Request?
        for _ in 0..<35 {
            if let active = bridge.pending(), active.invoked >= invoked { request = active; break }
            try await Task.sleep(for: .milliseconds(100))
        }
        let active = try XCTUnwrap(request)
        XCTAssertTrue(bridge.startReading(active))
        let examples = [
            ("မနက်ဖြန် မနက်ကိုးနာရီမှာ တွေ့ကြမယ်။", "We will meet tomorrow at 9 am."),
            ("ဒီနေ့ ရုံးမသွားဘူး။", "I won't go to work today."),
            ("ရန်ကုန်ကနေ မန္တလေးကို သွားချင်ပါတယ်။", "I want to go from Yangon to Mandalay."),
            ("ကိုအောင်ကို ဖုန်းဆက်ပေးပါလား။", "Please call Ko Aung."),
            ("Zoom meeting ကို Friday မှာ လုပ်မယ်။", "Zoom meeting will be held on Friday."),
            ("ဒီဇင်ဘာလ ဆယ်ရက်နေ့မှာ ပြန်လာမယ်။", "He will return on December 10th.")
        ]
        let indices = (0..<83).map { $0 % examples.count } + [0, 1, 0, 4, 1, 4]
        var source = "", expected = ""
        for (i, index) in indices.enumerated() {
            let separator = i == 0 ? "" : (i.isMultiple(of: 7) ? "\n" : " ")
            source += separator + examples[index].0
            expected += separator + examples[index].1
        }
        XCTAssertEqual(source.count, 2_000)
        // Go beyond 2,000 Swift characters with a complete Burmese sentence.
        source += " " + examples[0].0
        expected += " " + examples[0].1
        XCTAssertGreaterThan(source.utf8.count, 4096)
        try await Task.sleep(for: .milliseconds(4200))
        XCTAssertNil(bridge.pending())
        XCTAssertTrue(bridge.respond(to: active, selection: source))
        var result: String?
        for _ in 0..<900 {
            if let english = bridge.translation(active) { result = english; break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertEqual(result, expected)
        try bridge.acknowledge(active)
        _ = try await shortcut.value
        XCTAssertFalse(bridge.exists(active))
    }

    @MainActor func testAbandonedTranslationStopsBeforeOpeningModel() async throws {
        let files = ModelFiles(model: .english, directory: FileManager.default.temporaryDirectory)
        do {
            _ = try await OptionalTranscriber.shared.translateToEnglish("မင်္ဂလာပါ", files: files) { true }
            XCTFail("An abandoned request must never open the model.")
        } catch is CancellationError {}
    }

    @MainActor func testEnglishReferenceTranslations() async throws {
        guard let path = ProcessInfo.processInfo.environment["MSPEECH_TEST_TRANSLATION_DIRECTORY"] else {
            throw XCTSkip("Set MSPEECH_TEST_TRANSLATION_DIRECTORY to the verified Freococo fixture directory")
        }
        let root = URL(fileURLWithPath: path)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let key = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        for asset in ModelPack.english.assets {
            try FileManager.default.copyItem(at: root.appendingPathComponent(asset.name),
                to: directory.appendingPathComponent(asset.name + ".pending"))
        }
        let assets = ModelAssets(pack: .english, directory: directory, defaults: defaults, sessionIdentifier: key)
        assets.download()
        let deadline = ContinuousClock.now.advanced(by: .seconds(45))
        while assets.state == .checking && ContinuousClock.now < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(assets.state, .ready)
        let reopened = ModelAssets(pack: .english, directory: directory, defaults: defaults, sessionIdentifier: key)
        let files = try XCTUnwrap(reopened.installedFiles)
        struct Example: Decodable { let source, english: String }
        let examples = try String(contentsOf: root.appendingPathComponent("reference.jsonl"), encoding: .utf8)
            .split(separator: "\n").map { try JSONDecoder().decode(Example.self, from: Data($0.utf8)) }
        XCTAssertGreaterThanOrEqual(examples.count, 10)
        try await Task.detached {
            let start = ContinuousClock.now
            let translator = try EnglishTranslator(directory: files.directory.path)
            print("English model open", start.duration(to: .now))
            for example in examples {
                let began = ContinuousClock.now
                let english = try translator.translate(example.source, cancelled: { false })
                print("English translation", began.duration(to: .now), english)
                XCTAssertEqual(english, example.english, example.source)
            }
            var usage = rusage()
            if getrusage(RUSAGE_SELF, &usage) == 0 { print("Test host peak RSS (bytes)", usage.ru_maxrss) }
            XCTAssertThrowsError(try translator.translate("မင်္ဂလာပါ", cancelled: { true }))
            XCTAssertThrowsError(try translator.translate(String(repeating: "မင်္ဂလာပါ။ ", count: 520),
                                                          cancelled: { false }))
        }.value
        assets.remove()
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }
    #endif

    @MainActor func testPreviouslyDisabledSpeechModelIsAvailableUntilRemoved() throws {
        let key = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        defaults.set(false, forKey: "Raj.enabled.v1")
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(key)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let asset = ModelAsset(path: "fixture", bytes: 3,
            sha256: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        let pack = ModelPack(model: .raj, key: "Raj", revision: "test", assets: [asset])
        try Data("abc".utf8).write(to: directory.appendingPathComponent(asset.name))
        try Data().write(to: directory.appendingPathComponent("ready"))
        let assets = ModelAssets(pack: pack, directory: directory, defaults: defaults, sessionIdentifier: key)
        XCTAssertEqual(assets.installedFiles?.model, .raj)
        assets.remove()
        XCTAssertNil(assets.installedFiles)
    }

    func testModelWeightsAreOptionalAndIncompleteDownloadsAreRejected() throws {
        for asset in ModelPack.nara.assets + ModelPack.raj.assets + ModelPack.english.assets {
            XCTAssertNil(Bundle.main.url(forResource: asset.name, withExtension: nil))
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let asset = ModelAsset(path: "fixture", bytes: 3,
            sha256: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        for invalid in ["ab", "abd"] {
            try Data(invalid.utf8).write(to: file)
            XCTAssertThrowsError(try asset.verify(file))
        }
        try Data("abc".utf8).write(to: file)
        XCTAssertNoThrow(try asset.verify(file))
    }

    #if targetEnvironment(simulator)
    @MainActor func testKeyboardSessionAllowsHapticsAndRestoresRecordingPreference() async throws {
        let audio = AVAudioSession.sharedInstance()
        try XCTSkipUnless(AVAudioApplication.shared.recordPermission == .granted, "Grant simulator microphone access to MSpeech.")
        let original = audio.allowHapticsAndSystemSoundsDuringRecording
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let keyboard = KeyboardDictation(bridge: DictationBridge(directory: directory))
        defer {
            keyboard.end()
            try? audio.setAllowHapticsAndSystemSoundsDuringRecording(original)
            try? FileManager.default.removeItem(at: directory)
        }
        try audio.setAllowHapticsAndSystemSoundsDuringRecording(false)
        await keyboard.start()
        XCTAssertTrue(keyboard.active)
        XCTAssertTrue(audio.allowHapticsAndSystemSoundsDuringRecording)
        keyboard.end()
        XCTAssertFalse(audio.allowHapticsAndSystemSoundsDuringRecording)
    }

    @MainActor func testShortcutRequiresKeyboardAtInvocation() async throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Requires the recording shortcut") }
        let bridge = DictationBridge(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let keyboard = KeyboardDictation(bridge: bridge)
        defer { bridge.clear() }
        let invoked = Date()
        var readySince = invoked.addingTimeInterval(-1)
        var token: Int32 = 0
        XCTAssertEqual(notify_register_dispatch(DictationBridge.shortcutChecks, &token, .main) { _ in
            bridge.confirmShortcut(readySince: readySince)
        }, UInt32(NOTIFY_STATUS_OK))
        let confirmed = try await bridge.keyboardWasReady(at: invoked)
        XCTAssertTrue(confirmed)
        // The cursor appears after the press. Neither this reply nor the previous one can start audio.
        readySince = invoked.addingTimeInterval(1)
        let late = try await keyboard.startFromShortcut(invoked: invoked)
        XCTAssertFalse(late)
        notify_cancel(token)
        let hidden = try await keyboard.startFromShortcut()
        XCTAssertFalse(hidden)
        XCTAssertFalse(keyboard.active)
        XCTAssertNil(bridge.state())
    }

    @MainActor func testInstalledShortcutStartsAndReleasesTheMicrophone() async throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Requires the recording shortcut") }
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MSPEECH_TEST_SHORTCUT"] == "1",
                          "Requires MBoard, Live Activities and microphone permission on a test simulator")
        let keyboard = KeyboardDictation.shared
        let bridge = try XCTUnwrap(DictationBridge.shared)
        let inactivePress = Task { try await DictateWithMBoard().perform() }
        let hintDeadline = ContinuousClock.now.advanced(by: .seconds(4))
        while !Activity<VoiceAttributes>.activities.contains(where: { $0.content.state.switchToMBoard == true }),
              ContinuousClock.now < hintDeadline {
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        let hint = try XCTUnwrap(Activity<VoiceAttributes>.activities.first { $0.content.state.switchToMBoard == true })
        XCTAssertFalse(keyboard.active)
        _ = try await inactivePress.value
        XCTAssertTrue(hint.activityState == .dismissed || hint.activityState == .ended)
        // The test host occupies the screen, so stand in for the visible keyboard's reply.
        var token: Int32 = 0
        XCTAssertEqual(notify_register_dispatch(DictationBridge.shortcutChecks, &token, .main) { _ in
            bridge.confirmShortcut(readySince: .distantPast)
        }, UInt32(NOTIFY_STATUS_OK))
        defer { notify_cancel(token) }
        XCTAssertFalse(keyboard.active)
        defer { keyboard.end() }
        do { _ = try await DictateWithMBoard().perform() }
        catch { return XCTFail("Shortcut start failed: \(error.localizedDescription)") }
        let listening = try XCTUnwrap(bridge.state())
        XCTAssertEqual(listening.phase, .listening)
        XCTAssertNotNil(listening.externalStart)
        let activity = try XCTUnwrap(Activity<VoiceAttributes>.activities.first)
        XCTAssertTrue(activity.content.state.listening)
        XCTAssertNotEqual(activity.content.state.startingMicrophone, true)
        _ = try await DictateWithMBoard().perform()
        let deadline = ContinuousClock.now.advanced(by: .seconds(10))
        while (keyboard.active || activity.activityState == .active) && ContinuousClock.now < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertFalse(keyboard.active)
        XCTAssertTrue(activity.activityState == .dismissed || activity.activityState == .ended)
        _ = try await DictateWithMBoard().perform()
        XCTAssertEqual(bridge.state()?.phase, .listening)
        XCTAssertNotEqual(bridge.state()?.session, listening.session)
    }

    @MainActor func testShortcutReservationIsOptionalExpiresAndReleasesOnlyItsOwnRequest() async throws {
        let bridge = DictationBridge(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { bridge.clear() }
        var reservesMicrophone = false
        var observer: Int32 = 0
        XCTAssertEqual(notify_register_dispatch(DictationBridge.shortcutChecks, &observer, .main) { _ in
            bridge.confirmShortcut(readySince: .distantPast, reservingMicrophone: reservesMicrophone)
        }, UInt32(NOTIFY_STATUS_OK))
        defer { notify_cancel(observer) }

        // A legacy keyboard can still acknowledge a new MSpeech request.
        let legacy = try await bridge.keyboardWasReady(at: Date(), reservingMicrophone: true)
        XCTAssertTrue(legacy)
        XCTAssertNil(bridge.shortcutReservation())
        reservesMicrophone = true
        let ready = try await bridge.keyboardWasReady(at: Date(), reservingMicrophone: true)
        XCTAssertTrue(ready)
        let first = try XCTUnwrap(bridge.shortcutReservation())
        XCTAssertNil(bridge.shortcutReservation(now: first.expires))
        let next = try await bridge.keyboardWasReady(at: Date(), reservingMicrophone: true)
        XCTAssertTrue(next)
        let second = try XCTUnwrap(bridge.shortcutReservation())
        XCTAssertNotEqual(first.id, second.id)
        bridge.releaseShortcutReservation(first)
        XCTAssertEqual(bridge.shortcutReservation(), second)
        bridge.releaseShortcutReservation(second)
        XCTAssertNil(bridge.shortcutReservation())

        // An updated keyboard also protects startup for legacy MSpeech requests.
        let previousMSpeech = try await bridge.keyboardWasReady(at: Date())
        XCTAssertTrue(previousMSpeech)
        let legacyReservation = try XCTUnwrap(bridge.shortcutReservation())
        bridge.releaseShortcutReservation(legacyReservation)
        XCTAssertNil(bridge.shortcutReservation())
    }

    @MainActor func testCancelledShortcutReleasesReservationWithoutStartingAudio() async throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Requires the recording shortcut") }
        let bridge = DictationBridge(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let keyboard = KeyboardDictation(bridge: bridge)
        defer { keyboard.end(); bridge.clear() }
        var observer: Int32 = 0
        var request: Task<Bool, Error>?
        XCTAssertEqual(notify_register_dispatch(DictationBridge.shortcutChecks, &observer, .main) { _ in
            bridge.confirmShortcut(readySince: .distantPast, reservingMicrophone: true)
            request?.cancel()
        }, UInt32(NOTIFY_STATUS_OK))
        defer { notify_cancel(observer) }
        let task = Task { try await keyboard.startFromShortcut() }
        request = task
        do {
            _ = try await task.value
            XCTFail("A cancelled shortcut must not start audio.")
        } catch is CancellationError {
            XCTAssertFalse(keyboard.active)
            XCTAssertNil(bridge.shortcutReservation())
        }
    }

    @MainActor func testOptInRajDownloadAndRecognition() async throws {
        try await exerciseDownload(.raj)
    }

    @MainActor func testOptInNaraDownloadAndRecognition() async throws {
        try await exerciseDownload(.nara)
    }

    @MainActor private func exerciseDownload(_ pack: ModelPack) async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MSPEECH_TEST_MODEL_DOWNLOAD"] == "1",
                          "Explicit model download integration test")
        let mirror = ProcessInfo.processInfo.environment["MSPEECH_TEST_MODEL_MIRROR"].flatMap(URL.init(string:))
        let id = UUID().uuidString
        let suite = "com.eimg.burmesespeech.test." + id
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(id)
        let assets = ModelAssets(pack: pack, source: mirror?.appendingPathComponent(pack.key),
                               directory: directory,
                               defaults: defaults, sessionIdentifier: suite)
        XCTAssertEqual(assets.state, .absent)
        defer { assets.remove() }
        if pack.model == .nara, let config = pack.assets.first(where: { $0.name == "sar.json" }) {
            // Simulate a damaged file left on disk before the pack was marked ready.
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data(repeating: 0, count: Int(config.bytes)).write(to: directory.appendingPathComponent(config.name))
        }
        assets.download()
        let deadline = ContinuousClock.now.advanced(by: .seconds(1800))
        while assets.state != .ready && ContinuousClock.now < deadline {
            if case .failed(let reason) = assets.state { XCTFail(reason); return }
            try await Task.sleep(nanoseconds: 250_000_000)
        }
        XCTAssertEqual(assets.state, .ready)
        XCTAssertNotNil(assets.installedFiles)
        let reopened = ModelAssets(pack: pack, directory: directory, defaults: defaults, sessionIdentifier: suite)
        XCTAssertEqual(reopened.state, .ready)
        XCTAssertNotNil(reopened.installedFiles)
        let files = try XCTUnwrap(assets.installedFiles)
        let sample = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "example", withExtension: "mp3"))
        let audio = try AVAudioFile(forReading: sample)
        let pcm = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: UInt32(audio.length)))
        try audio.read(into: pcm)
        let mono = Array(UnsafeBufferPointer(start: pcm.floatChannelData![0], count: Int(pcm.frameLength)))
        let text = try await OptionalTranscriber.shared.text(in: Utterance(mono: mono, sampleRate: audio.processingFormat.sampleRate), files: files)
        if pack.model == .nara {
            // Upstream INT8 runner, two threads, using the same Apple-decoded Float32 PCM.
            XCTAssertEqual(text, "စိတ်ကောင်စီအတွက် လေယာဉ်ဆီ ရောင်းချဖြန့်ဖြူးပေးနေတဲ့")
            let longer = Utterance(mono: Array(repeating: mono, count: 4).flatMap { $0 },
                                   sampleRate: audio.processingFormat.sampleRate)
            let chunked = try await OptionalTranscriber.transcribe(longer, files)
            XCTAssertEqual(chunked, "စစ်ကောင်စီအတွက် လေယာဉ် ရောင်းချဖြန့်ဖြူးပေးနေတယ် စစ်ကောင်စီအတွက် လော်ဆီ ရောင်းချဖြန့်ဖြူးပေးနေတယ် စစ်ကောင်စအတွက် လေယာဉ်စောင်းချဖြန့်ဖြူးပေးနေတယ် စိတ်ကောင်စီအတွက် လေယာဉ်ဆီ ရောင်းချဖြန့်ဖြူးပေးနေတဲ့")
        } else { XCTAssertTrue(text.hasPrefix("စစ်ကောင်စီ"), text) }
        assets.remove()
        XCTAssertNil(assets.installedFiles)
        XCTAssertEqual(assets.state, .absent)
    }
    #endif

    @MainActor func testNewSessionRemovesAnExpiredUnclaimedResult() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let bridge = DictationBridge(directory: directory)
        let id = UUID()
        try bridge.prepare()
        try bridge.save("မြန်မာစာ", for: id)
        var retained = DictationBridge.State(session: UUID(), phrase: id, phase: .finished,
                                             preview: "", expires: Date().addingTimeInterval(60),
                                             microphoneReleased: true)
        try bridge.publish(retained)
        let keyboard = KeyboardDictation(bridge: bridge)
        // Model a resume after expiry, before the scheduled cleanup has run.
        retained.expires = .distantPast
        try bridge.publish(retained)
        keyboard.beginSession()
        defer { keyboard.end() }
        XCTAssertEqual(bridge.state()?.phase, .ready)
        XCTAssertFalse(bridge.hasResult(id))
    }

    @MainActor func testKeyboardReportsShortSpeechSeparatelyFromSilence() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let bridge = DictationBridge(directory: directory)
        let keyboard = KeyboardDictation(bridge: bridge)
        try bridge.prepare()
        keyboard.beginSession()
        defer { keyboard.end() }
        let capture = SpeechCapture(rate: 16_000)
        keyboard.listen(capture, id: UUID())
        let voice = [Float](repeating: 0.1, count: 3200)
        XCTAssertFalse(capture.append(voice, count: voice.count))
        keyboard.finishPhrase()
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while bridge.state()?.phase == .finishing && ContinuousClock.now < deadline {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(bridge.state()?.phase, .failed)
        XCTAssertEqual(bridge.state()?.preview, "စကားသံ တိုလွန်းပါတယ်။ နည်းနည်းကြာကြာ ပြောကြည့်ပါ။")
    }

    @MainActor func testKeyboardPhrasePublishesDraftAndOneFinalFromSampleAudio() async throws {
        let bridge = DictationBridge(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let keyboard = KeyboardDictation(bridge: bridge)
        try bridge.prepare()
        keyboard.beginSession()
        defer { keyboard.end() }
        let audio = try AVAudioFile(forReading: XCTUnwrap(Bundle(for: Self.self).url(forResource: "example", withExtension: "mp3")))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: UInt32(audio.length)))
        try audio.read(into: buffer)
        let samples = try XCTUnwrap(buffer.floatChannelData?[0])
        let capture = SpeechCapture(rate: audio.processingFormat.sampleRate)
        let id = UUID()
        keyboard.listen(capture, id: id)
        let first = Int(audio.processingFormat.sampleRate * 1.5)
        XCTAssertFalse(capture.append(samples, count: first))
        let meterDeadline = ContinuousClock.now.advanced(by: .seconds(3))
        while bridge.state()?.level == 0 && ContinuousClock.now < meterDeadline {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertGreaterThan(try XCTUnwrap(bridge.state()?.level), 0)
        let deadline = ContinuousClock.now.advanced(by: .seconds(15))
        while bridge.state()?.preview.isEmpty == true && ContinuousClock.now < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(try XCTUnwrap(bridge.state()?.preview).hasPrefix("စစ်ကောင်စီ"))
        XCTAssertFalse(bridge.hasResult(id))
        _ = capture.append(samples.advanced(by: first), count: Int(buffer.frameLength) - first)
        let session = try XCTUnwrap(bridge.state()?.session)
        try bridge.send(.init(session: session, id: id, previousPhrase: id, action: .stop, issued: Date()))
        keyboard.receive()
        await keyboard.releaseForRecording()
        XCTAssertFalse(keyboard.active)
        XCTAssertEqual(bridge.state()?.microphoneReleased, true)
        XCTAssertNil(bridge.state()?.level)
        keyboard.beginSession()
        XCTAssertEqual(bridge.state()?.phrase, id, "Re-enabling the keyboard retains the unclaimed phrase.")
        XCTAssertTrue(try XCTUnwrap(bridge.take(id)).hasPrefix("စစ်ကောင်စီ"))
        XCTAssertNil(bridge.take(id))
        XCTAssertEqual(bridge.state()?.phase, .finished)
    }

    @MainActor func testSilentShortcutWaitsForSpeechUntilToggledOff() async throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Requires the recording shortcut") }
        let bridge = DictationBridge(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let keyboard = KeyboardDictation(bridge: bridge)
        try bridge.prepare()
        keyboard.beginSession()
        defer { keyboard.end() }
        let capture = SpeechCapture(rate: 16_000, waitsForSpeech: true)
        keyboard.listen(capture, id: UUID(), externalStart: Date())
        let silence = [Float](repeating: 0, count: 16_000)
        for _ in 0..<25 { XCTAssertFalse(capture.append(silence, count: silence.count)) }
        XCTAssertEqual(bridge.state()?.phase, .listening)
        try await keyboard.startFromShortcut()
        XCTAssertFalse(keyboard.active)
        XCTAssertNil(bridge.state())
    }

    @MainActor func testShortcutStartPreservesAnUninsertedResult() async throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Requires the recording shortcut") }
        let bridge = DictationBridge(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let keyboard = KeyboardDictation(bridge: bridge)
        try bridge.prepare()
        defer { bridge.clear() }
        let phrase = UUID()
        try bridge.save("မြန်မာစာ", for: phrase)
        try bridge.publish(.init(session: UUID(), phrase: phrase, phase: .finished, preview: "",
                                 expires: Date().addingTimeInterval(60), microphoneReleased: true))
        var observer: Int32 = 0
        XCTAssertEqual(notify_register_dispatch(DictationBridge.shortcutChecks, &observer, .main) { _ in
            bridge.confirmShortcut(readySince: .distantPast)
        }, UInt32(NOTIFY_STATUS_OK))
        defer { notify_cancel(observer) }
        do {
            try await keyboard.startFromShortcut()
            XCTFail("Starting another session should wait for the pending phrase.")
        } catch let problem as SpeechProblem {
            XCTAssertTrue(problem.message.contains("စာထည့်ရန်"))
        }
        XCTAssertFalse(keyboard.active)
        XCTAssertEqual(bridge.state()?.phrase, phrase)
        XCTAssertEqual(bridge.take(phrase), "မြန်မာစာ")
    }

    @MainActor func testShortcutCompletionAndStandaloneTakeover() async throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Requires the recording shortcut") }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let bridge = DictationBridge(directory: directory)
        let keyboard = KeyboardDictation(bridge: bridge)
        let audio = try AVAudioFile(forReading: XCTUnwrap(Bundle(for: Self.self).url(forResource: "example", withExtension: "mp3")))
        let pcm = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: UInt32(audio.length)))
        try audio.read(into: pcm)
        enum Finish { case shortcut, pause, takeover }
        for finish in [Finish.shortcut, .pause, .takeover] {
            try bridge.prepare()
            keyboard.beginSession()
            let id = UUID()
            let start = Date()
            let phrase = SpeechCapture(rate: audio.processingFormat.sampleRate)
            keyboard.listen(phrase, id: id, externalStart: start)
            _ = phrase.append(try XCTUnwrap(pcm.floatChannelData?[0]), count: Int(pcm.frameLength))
            switch finish {
            case .takeover:
                await keyboard.releaseForRecording()
            case .pause:
                let silence = [Float](repeating: 0, count: Int(phrase.rate * 2))
                XCTAssertTrue(phrase.append(silence, count: silence.count))
                keyboard.finishPhrase()
                let insertionDeadline = ContinuousClock.now.advanced(by: .seconds(15))
                while bridge.state()?.phase != .finished && ContinuousClock.now < insertionDeadline {
                    try await Task.sleep(nanoseconds: 20_000_000)
                }
                XCTAssertTrue(keyboard.active)
                XCTAssertNil(bridge.state()?.microphoneReleased)
                var token: Int32 = 0
                XCTAssertEqual(notify_register_dispatch(DictationBridge.shortcutChecks, &token, .main) { _ in
                    bridge.confirmShortcut(readySince: .distantPast)
                }, UInt32(NOTIFY_STATUS_OK))
                defer { notify_cancel(token) }
                XCTAssertTrue(try XCTUnwrap(bridge.take(id)).hasPrefix("စစ်ကောင်စီ"))
                let resumeDeadline = ContinuousClock.now.advanced(by: .seconds(4))
                while keyboard.capture == nil && ContinuousClock.now < resumeDeadline {
                    try await Task.sleep(nanoseconds: 20_000_000)
                }
                let next = try XCTUnwrap(keyboard.capture)
                let nextID = try XCTUnwrap(bridge.state()?.phrase)
                XCTAssertNotEqual(id, nextID)
                XCTAssertTrue(next.waitsForSpeech)
                _ = next.append(try XCTUnwrap(pcm.floatChannelData?[0]), count: Int(pcm.frameLength))
                keyboard.finishPhrase()
                // Stop during recognition of the second phrase and retain its text exactly once.
                try await keyboard.startFromShortcut()
                let stopDeadline = ContinuousClock.now.advanced(by: .seconds(15))
                while keyboard.active && ContinuousClock.now < stopDeadline {
                    try await Task.sleep(nanoseconds: 20_000_000)
                }
                XCTAssertFalse(keyboard.active)
                XCTAssertEqual(bridge.state()?.shortcutCompleted, true)
                XCTAssertTrue(try XCTUnwrap(bridge.take(nextID)).hasPrefix("စစ်ကောင်စီ"))
                XCTAssertNil(bridge.take(nextID))
                continue
            case .shortcut:
                try await keyboard.startFromShortcut()
                XCTAssertFalse(keyboard.active, "The stop intent must finish saving the final words before returning.")
            }
            let deadline = ContinuousClock.now.advanced(by: .seconds(10))
            while keyboard.active && ContinuousClock.now < deadline {
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            XCTAssertFalse(keyboard.active)
            let result = try XCTUnwrap(bridge.state())
            XCTAssertEqual(result.phase, .finished)
            XCTAssertEqual(result.microphoneReleased, true)
            XCTAssertEqual(result.shortcutCompleted == true, finish != .takeover)
            XCTAssertEqual(result.externalStart, start)
            XCTAssertTrue(try XCTUnwrap(bridge.take(id)).hasPrefix("စစ်ကောင်စီ"))
            XCTAssertNil(bridge.state())
        }
    }

    @MainActor func testPhraseEndsOnPauseAndSavesOnlyTextAcrossLaunches() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let packs = [SpeechModel.nara, .raj].map { ModelFiles(model: $0, directory: directory) }
        var requests = 0
        let session = RecordingSession(store: store, modelFiles: { packs }, secondPass: { _, files in
            requests += 1
            if files.model == .raj && requests == 2 { throw SpeechProblem("Test refinement failure") }
            return files.model.name
        })
        let bundle = Bundle(for: Self.self)
        let audio = try AVAudioFile(forReading: XCTUnwrap(bundle.url(forResource: "example", withExtension: "mp3")))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: UInt32(audio.length)))
        try audio.read(into: buffer)
        // A 48 kHz route exercises the same downsampling path used by the phone microphone.
        let recorded = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength))
        var hardwareSamples = recorded.flatMap { [$0, $0, $0] }
        hardwareSamples.append(contentsOf: repeatElement(0, count: 48_000 * 2))
        let capture = SpeechCapture(rate: 48_000)
        var endpoints = 0
        session.listen(to: capture)
        func feed(_ range: Range<Int>) {
            hardwareSamples.withUnsafeBufferPointer { samples in
                for offset in stride(from: range.lowerBound, to: range.upperBound, by: 1024) {
                    if capture.append(samples.baseAddress! + offset, count: min(1024, range.upperBound - offset)) { endpoints += 1 }
                }
            }
        }
        let midpoint = 72_000
        feed(0..<midpoint)
        let previewDeadline = ContinuousClock.now.advanced(by: .seconds(12))
        while !session.draft.hasPrefix("စစ်ကောင်စီ") && ContinuousClock.now < previewDeadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(session.phase, .recording)
        let partial = session.draft
        XCTAssertTrue(partial.hasPrefix("စစ်ကောင်စီ"), partial)
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertNil(capture.nextPreview(), "Skip repeat inference until more voice arrives.")
        feed(midpoint..<hardwareSamples.count)
        XCTAssertEqual(endpoints, 1)
        session.stop()
        XCTAssertEqual(session.draft, partial)
        session.stop()
        let finalDeadline = ContinuousClock.now.advanced(by: .seconds(12))
        while session.phase != .ready && ContinuousClock.now < finalDeadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(session.draft.isEmpty)
        XCTAssertEqual(session.entries.count, 1)
        let first = try XCTUnwrap(session.entries.first, session.notice?.text ?? "")
        XCTAssertTrue(first.text.utf8.starts(with: "စစ်ကောင်စီ".utf8), first.text)
        XCTAssertGreaterThan(first.text.count, partial.count)
        XCTAssertNil(session.unsaved)
        XCTAssertTrue(first.alternatives.isEmpty)
        XCTAssertFalse(session.isRefining(first.id))
        XCTAssertEqual(requests, 0)
        XCTAssertEqual(session.availableModels(for: first), [.nara, .raj])
        session.refine(first.id, with: .nara)
        session.refine(first.id, with: .nara)
        let refinementDeadline = ContinuousClock.now.advanced(by: .seconds(120))
        while session.isRefining(first.id) && ContinuousClock.now < refinementDeadline {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        let intermediate = try XCTUnwrap(session.entries.first)
        XCTAssertEqual(intermediate.alternatives.map(\.model), [.nara])
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(session.availableModels(for: intermediate), [.raj])
        session.refine(first.id, with: .raj) { XCTFail("A failed pass must not select a transcript") }
        while session.isRefining(first.id) && ContinuousClock.now < refinementDeadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(session.entries.first, intermediate)
        XCTAssertEqual(session.notice?.kind, .history)
        XCTAssertTrue(session.notice?.text.contains(SpeechModel.raj.name) == true)
        XCTAssertEqual(session.availableModels(for: intermediate), [.raj])
        session.refine(first.id, with: .raj)
        while session.isRefining(first.id) && ContinuousClock.now < refinementDeadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        let combined = try XCTUnwrap(session.entries.first)
        XCTAssertNil(session.notice)
        XCTAssertEqual(combined.text, first.text)
        XCTAssertEqual(combined.alternatives.map(\.model), [.nara, .raj])
        XCTAssertEqual(combined.alternatives.map(\.text), ["Nara SAR", "Raj-0.6B"])
        XCTAssertEqual(requests, 3)
        XCTAssertTrue(session.availableModels(for: combined).isEmpty)
        XCTAssertEqual(combined.selectedAlternative?.text, "Raj-0.6B")
        session.selectModel(.nara, for: first.id)
        XCTAssertEqual(RecordingSession(store: store).entries.first?.selectedAlternative?.text, "Nara SAR")
        session.selectModel(nil, for: first.id)
        let restored = RecordingSession(store: store)
        let original = try XCTUnwrap(restored.entries.first)
        XCTAssertNil(original.selectedModel)
        XCTAssertEqual(original.text, first.text)
        XCTAssertEqual(original.alternatives, combined.alternatives)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["transcripts.json"])
        restored.delete(first)
        XCTAssertEqual(try store.load(), [])
    }

    @MainActor func testBackgroundAndInterruptionEndStandaloneDraft() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let session = RecordingSession(store: TranscriptStore(directory: directory))
        for interrupt in [false, true] {
            session.listen(to: SpeechCapture(rate: 16_000))
            session.showPreview(["မင်္ဂလာပါ"], progressively: false)
            if interrupt {
                NotificationCenter.default.post(name: AVAudioSession.interruptionNotification,
                    object: AVAudioSession.sharedInstance(),
                    userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
                let deadline = ContinuousClock.now.advanced(by: .seconds(2))
                while session.phase == .recording && ContinuousClock.now < deadline {
                    try await Task.sleep(nanoseconds: 10_000_000)
                }
            } else {
                session.backgrounded()
            }
            XCTAssertEqual(session.phase, .ready)
            XCTAssertTrue(session.draft.isEmpty)
            XCTAssertTrue(session.entries.isEmpty)
        }
    }

    @MainActor func testDraftRevealsWholeSyllablesAndReplacesPendingCorrections() async throws {
        let session = RecordingSession(store: TranscriptStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)))
        var updates: [String] = []
        let subscription = session.$draft.dropFirst().sink { updates.append($0) }
        defer { subscription.cancel() }
        session.showPreview(["မြန်", "မာ", "စာ"], progressively: true)
        XCTAssertEqual(session.draft, "မြန်")
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while updates.count < 3 && ContinuousClock.now < deadline { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertEqual(updates, ["မြန်", "မြန်မာ", "မြန်မာစာ"])

        session.showPreview(["မြန်", "မာ", "စကား", "ပြော", "မယ်"], progressively: true)
        XCTAssertEqual(session.draft, "မြန်မာစကားပြော")
        session.showPreview(["မြန်", "မာ"], progressively: true)
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(session.draft, "မြန်မာ")
        session.showPreview(["မြန်", "မာ", "စာ", "ရေး", "မယ်"], progressively: false)
        XCTAssertEqual(session.draft, "မြန်မာစာရေးမယ်")
    }

    func testExistingSecondPassRetainsRajAttribution() throws {
        let row: [String: Any] = ["id": UUID().uuidString, "created": 100, "text": "first", "refinedText": "second"]
        let data = try JSONSerialization.data(withJSONObject: row)
        let entry = try JSONDecoder().decode(SavedTranscript.self, from: data)
        XCTAssertEqual(entry.alternatives.first?.model, .raj)
        XCTAssertEqual(entry.alternatives.first?.text, "second")
        XCTAssertEqual(entry.selectedAlternative?.text, "second")
    }

    func testLegacyHistoryPreservesSelectedTextOnNextSave() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let ids = (0..<4).map { _ in UUID() }
        let rows: [[String: Any]] = [
            ["text": "က", "mixedText": "Zoom က", "usesEnglishMix": true],
            ["text": "ခ", "mixedText": "Zoom ခ", "usesEnglishMix": false],
            ["text": "ဂ", "usesEnglishMix": true],
            ["text": "ဃ"]
        ]
        let legacy = zip(ids, rows).map { id, fields in
            fields.merging(["id": id.uuidString, "created": 100]) { value, _ in value }
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: legacy).write(to: store.file)
        let entries = try store.load()
        XCTAssertEqual(entries.map(\.id), ids)
        XCTAssertEqual(entries.map(\.text), ["Zoom က", "ခ", "ဂ", "ဃ"])
        try store.save(entries)
        XCTAssertEqual(try store.load(), entries)
        let stored = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: store.file)) as? [[String: Any]])
        XCTAssertTrue(stored.allSatisfy { Set($0.keys) == ["id", "created", "text"] })
    }

    func testCaptureFollowsSpeechOnSecondInputInBothPCMLayouts() throws {
        let frames = 1024
        let signal: [Float] = (0..<frames).map { $0.isMultiple(of: 2) ? 0.012 : -0.012 }
        for interleaved in [false, true] {
            let format = try XCTUnwrap(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                                                     channels: 2, interleaved: interleaved))
            let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)))
            buffer.frameLength = buffer.frameCapacity
            let channels = try XCTUnwrap(buffer.floatChannelData)
            let capture = SpeechCapture(rate: format.sampleRate)
            for frame in 0..<frames {
                channels[0][frame * buffer.stride] = 0
                channels[1][frame * buffer.stride] = signal[frame]
            }
            XCTAssertFalse(capture.append(buffer))
            XCTAssertGreaterThan(capture.takeMeterLevel(), 0)
            // A louder sound on input one should not switch away from ongoing speech.
            for frame in 0..<frames { channels[0][frame * buffer.stride] = 0.1 }
            XCTAssertFalse(capture.append(buffer))
            XCTAssertEqual(try XCTUnwrap(capture.finish()).mono, signal + signal)
        }
    }

    func testBriefNoiseFollowedBySilenceDoesNotProduceATranscript() {
        let capture = SpeechCapture(rate: 16_000)
        let click = [Float](repeating: 0.2, count: 320)
        let quiet = [Float](repeating: 0, count: 96_000)
        XCTAssertFalse(capture.append(click, count: click.count))
        XCTAssertTrue(capture.append(quiet, count: quiet.count))
        XCTAssertNil(capture.finish())
    }

    @MainActor func testCalendarUsesLocalMidnightKeysAcrossClockChanges() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Asuncion"))
        let october = try XCTUnwrap(calendar.date(from: DateComponents(year: 2017, month: 10, day: 1)))
        XCTAssertEqual(calendar.component(.hour, from: october), 1)
        let next = try XCTUnwrap(HistoryDatePicker.localDay(2, in: october, calendar: calendar))
        XCTAssertEqual(calendar.component(.hour, from: next), 0)

        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Pacific/Apia"))
        let december = try XCTUnwrap(calendar.date(from: DateComponents(year: 2011, month: 12, day: 1)))
        XCTAssertNil(HistoryDatePicker.localDay(30, in: december, calendar: calendar))
        XCTAssertEqual(calendar.component(.day, from: try XCTUnwrap(HistoryDatePicker.localDay(31, in: december, calendar: calendar))), 31)
    }

    func testRetiredTrialCleanupPreservesRealHistoryAndSavedVersions() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let now = Date()
        let real = SavedTranscript(id: UUID(), created: now, text: "မြန်မာစာ",
                                   alternatives: [ModelTranscript(model: .raj, text: "ရွေးထားသောစာ")], selectedModel: .raj)
        func sample(_ index: Int) throws -> SavedTranscript {
            let id = try XCTUnwrap(UUID(uuidString: String(format: "CCB733A6-6988-4574-B982-%012X", index)))
            return SavedTranscript(id: id, created: now, text: real.text)
        }
        let outsideReservedRange = try sample(300)
        let samples = try (0..<300).map(sample)
        let marker = directory.appendingPathComponent("history-trial-v1.installed")
        for hasMarker in [false, true] {
            try store.save([real] + samples + [outsideReservedRange])
            if hasMarker { try Data().write(to: marker) }
            XCTAssertEqual(try store.loadForLaunch(), [real, outsideReservedRange])
            XCTAssertEqual(try store.load(), [real, outsideReservedRange])
            XCTAssertEqual(try store.loadForLaunch(), [real, outsideReservedRange])
            XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
        }
        let invalid = Data("incomplete".utf8)
        try invalid.write(to: store.file)
        try Data().write(to: marker)
        XCTAssertThrowsError(try store.loadForLaunch())
        XCTAssertEqual(try Data(contentsOf: store.file), invalid)
        XCTAssertTrue(FileManager.default.fileExists(atPath: marker.path))
    }

    @MainActor func testClearHistoryRemovesEverySavedResultAcrossLaunches() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        try store.save(["မြန်မာစာ", "မင်္ဂလာပါ"].map { SavedTranscript(id: UUID(), created: Date(), text: $0) })
        let session = RecordingSession(store: store)
        try session.clearHistory()
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertTrue(RecordingSession(store: store).entries.isEmpty)
    }

    @MainActor func testHistoryGroupsByLocalDayAndDeletesOnlyTheSelectedEntry() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Yangon"))
        let midnight = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 4)))
        func entry(_ seconds: TimeInterval) -> SavedTranscript {
            SavedTranscript(id: UUID(), created: midnight.addingTimeInterval(seconds), text: "တူညီသောစာ")
        }
        let before = entry(-1), first = entry(0), later = entry(60)
        let store = TranscriptStore(directory: directory)
        try store.save([first, before, later])
        let session = RecordingSession(store: store)
        XCTAssertEqual(TranscriptDay.grouped(session.entries, calendar: calendar).map(\.entries), [[later, first], [before]])
        session.delete(first)
        XCTAssertEqual(Set(try store.load().map(\.id)), Set([before.id, later.id]))
        session.delete(before)
        XCTAssertEqual(TranscriptDay.grouped(try store.load(), calendar: calendar).map(\.entries), [[later]])
    }

    func testMeterKeepsTheLoudestBufferBetweenUpdatesAndResetsOnRead() {
        let capture = SpeechCapture(rate: 16_000)
        func append(amplitude: Float) {
            let samples = Array(repeating: amplitude, count: 256)
            samples.withUnsafeBufferPointer { _ = capture.append($0.baseAddress!, count: $0.count) }
        }
        XCTAssertEqual(capture.takeMeterLevel(), 0)
        append(amplitude: 0.01)
        let quiet = capture.takeMeterLevel()
        append(amplitude: 0.08)
        append(amplitude: 0.001)
        XCTAssertGreaterThan(capture.takeMeterLevel(), quiet)
        XCTAssertGreaterThan(quiet, 0)
        XCTAssertEqual(capture.takeMeterLevel(), 0)
        append(amplitude: 1)
        XCTAssertEqual(capture.takeMeterLevel(), 1)
    }

    @MainActor func testRecordingFeedbackHonorsReduceMotion() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        var reads = 0
        let readLevel: () -> CGFloat = {
            reads += 1
            return 0.6
        }
        let host = UIHostingController(rootView: RecordingFeedback(readLevel: readLevel, reduceMotion: true))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(reads, 0)
        host.rootView = RecordingFeedback(readLevel: readLevel, reduceMotion: false)
        let timeout = ContinuousClock.now.advanced(by: .seconds(5))
        while reads < 2 && ContinuousClock.now < timeout { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertGreaterThanOrEqual(reads, 2)
        host.rootView = RecordingFeedback(readLevel: readLevel, reduceMotion: true)
        try await Task.sleep(nanoseconds: 200_000_000)
        let stopped = reads
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(reads, stopped)
    }

    func testBriefHesitationKeepsListeningAndSpeechRestartsSilenceTimer() {
        for rate in [16_000, 48_000] {
            let capture = SpeechCapture(rate: Double(rate))
            func append(milliseconds: Int, amplitude: Float) -> Bool {
                let samples = Array(repeating: amplitude, count: rate * milliseconds / 1000)
                return samples.withUnsafeBufferPointer { capture.append($0.baseAddress!, count: $0.count) }
            }
            XCTAssertFalse(append(milliseconds: 200, amplitude: 0.08))
            XCTAssertFalse(append(milliseconds: 1500, amplitude: 0))
            XCTAssertFalse(append(milliseconds: 200, amplitude: 0.08))
            XCTAssertFalse(append(milliseconds: 1690, amplitude: 0))
            XCTAssertTrue(append(milliseconds: 10, amplitude: 0))
            XCTAssertFalse(append(milliseconds: 100, amplitude: 0))
        }
    }

    func testSilenceProducesNoRecording() {
        let capture = SpeechCapture(rate: 16_000)
        let silence = Array(repeating: Float.zero, count: 16_000)
        for second in 1...7 {
            let endsHere = silence.withUnsafeBufferPointer { capture.append($0.baseAddress!, count: $0.count) }
            XCTAssertEqual(endsHere, second == 6)
        }
        XCTAssertNil(capture.finish())
    }
}
