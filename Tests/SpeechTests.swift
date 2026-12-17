import WebKit
import AVFoundation
import XCTest
import Translation
import SwiftUI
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
    @MainActor func testEditPreservesSharedResultsAndRejectsStaleWrites() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        var note = SavedTranscript(id: UUID(), created: Date(), text: "Same",
                                   alternatives: [.init(model: .raj, text: "Same")], selectedModel: .raj)
        let original = TranslationRequest(note, target: .thai)
        note.translations = [original.englishKey: "Hello", original.cacheKey: "สวัสดี"]
        try store.save([note])
        let session = RecordingSession(store: store)
        XCTAssertThrowsError(try session.saveEdit("  ", for: note))
        try session.saveEdit("Corrected", for: note)
        XCTAssertThrowsError(try session.saveEdit("Stale", for: note))
        let edited = try XCTUnwrap(store.load().first)
        XCTAssertEqual(edited.text, "Same")
        XCTAssertEqual(edited.displayedText, "Corrected")
        XCTAssertEqual(edited.translations, note.translations)
        let new = TranslationRequest(edited, target: .japanese)
        try session.saveTranslation("日本語", for: new, intermediateEnglish: "New English")
        session.selectModel(nil, for: note.id)
        try session.saveEdit("Different", for: XCTUnwrap(session.entries.first))
        try session.saveTranslation("Late", for: original)
        let final = try XCTUnwrap(store.load().first)
        XCTAssertEqual(final.displayedText, "Different")
        XCTAssertEqual(final.created, note.created)
        XCTAssertEqual(final.translations, [new.englishKey: "New English", new.cacheKey: "日本語"])
    }

    func testBundledVoiceAndOptionalCatalog() throws {
        XCTAssertEqual(VoicePack.catalog.map(\.id), Array(ReadingVoice.allCases.dropFirst()))
        for voice in ReadingVoice.allCases {
            XCTAssertNotNil(Bundle.main.url(forResource: voice.id, withExtension: "m4a", subdirectory: "voices"))
        }
        let files = ["voice.json", "encoder.bin", "encoder.onnx", "decoder.bin", "decoder.onnx"]
        for file in files + ["rules.json", "english.js", "ort-wasm-simd-threaded.wasm"] {
            XCTAssertNotNil(Bundle.main.url(forResource: file, withExtension: nil, subdirectory: "nara/pack"))
        }
        for pack in VoicePack.catalog { XCTAssertEqual(Set(pack.files.map(\.name)), Set(files)) }
    }

    func testReaderCountsWrittenUnitsAndRejectsOversizedBytes() {
        XCTAssertEqual(TranslationDraft.writtenCount("ကျောင်း"), 1)
        XCTAssertEqual(TranslationDraft.writtenCount(String(repeating: "က", count: 2000)), 2000)
        XCTAssertNil(TranslationDraft.writtenCount(String(repeating: "ကျောင်း", count: 2000)))
        XCTAssertNil(TranslationDraft.writtenCount(String(repeating: "a", count: 2001)))
    }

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
        for asset in ModelPack.legacyEnglish.assets {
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
                let translator = TranslationSession(installedSource: english, target: language)
                let sample = "We will meet tomorrow at 9 am."
                let response = try await translator.translate(sample)
                XCTAssertFalse(response.targetText.isEmpty)
                XCTAssertNotEqual(response.targetText, sample)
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
        XCTAssertTrue(TranslationModel.complete(directory))
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("model.q10").path))
        let reopened = ModelAssets(pack: .english, directory: directory, defaults: defaults, sessionIdentifier: id)
        XCTAssertEqual(reopened.state, .ready)
        guard let baseline = ProcessInfo.processInfo.environment["MSPEECH_TEST_BF16"] else { return }
        let inputs = [
            "မင်္ဂလာပါ။ နေကောင်းလား။",
            "မနက်ဖြန် မနက်ကိုးနာရီမှာ တွေ့ကြမယ်။",
            "ဒီနေ့ ရုံးမသွားဘူး။",
            "ဒီစာအုပ်က ကျပ်နှစ်သောင်းခွဲပါ။",
            "ရန်ကုန်ကနေ မန္တလေးကို သွားချင်ပါတယ်။",
            "ကိုအောင်ကို ဖုန်းဆက်ပေးပါလား။",
            "Zoom meeting ကို Friday မှာ လုပ်မယ်။",
            "ဒီဇင်ဘာလ ဆယ်ရက်နေ့မှာ ပြန်လာမယ်။",
            "ထမင်းစားပြီးပြီလား",
            "မနက်ဖြန်မနက်ကိုးနာရီမှာတွေ့ကြမယ်",
            try await Transcriber.shared.syllables(in: exampleSpeech()).joined()
        ]
        func translations(_ path: String) throws -> [String] {
            let model = try EnglishTranslator(directory: path)
            return try inputs.map { try model.translate($0, cancelled: { false }) }
        }
        let original = try translations(baseline)
        let expanded = try translations(directory.path)
        for i in inputs.indices {
            print("Translation comparison", i, original[i], "→", expanded[i])
            XCTAssertFalse(expanded[i].isEmpty)
        }
    }

    func testFreococoCandidateOnExample() async throws {
        guard let path = ProcessInfo.processInfo.environment["MSPEECH_TEST_ASR_CANDIDATE"] else {
            throw XCTSkip("Requires a local candidate graph")
        }
        let sample = try exampleSpeech()
        let original = try await Transcriber.shared.syllables(in: sample).joined()
        let model = try Recognizer(model: path)
        let url = try XCTUnwrap(Bundle.main.url(forResource: "vocab", withExtension: "json"))
        let tokens = try JSONDecoder().decode([String: Int].self, from: Data(contentsOf: url))
        let vocabulary = Dictionary(uniqueKeysWithValues: tokens.map { ($1, $0) })
        var result = ""
        var previous = -1
        for frame in try model.frameIDs(forSamples: sample.modelInput()) {
            let id = frame.intValue
            if id != 0 && id != previous { result += try XCTUnwrap(vocabulary[id]) }
            previous = id
        }
        print("Freococo comparison", original, "→", result)
        XCTAssertTrue(result.hasPrefix("စစ်ကောင်စီ"))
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
        for asset in ModelPack.legacyEnglish.assets {
            try FileManager.default.copyItem(at: root.appendingPathComponent(asset.name),
                to: directory.appendingPathComponent(asset.name + ".pending"))
        }
        let assets = ModelAssets(pack: .legacyEnglish, directory: directory, defaults: defaults, sessionIdentifier: key)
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
        let example = try XCTUnwrap(examples.first)
        let paragraph = Array(repeating: example.source, count: 3).joined(separator: "\n\n")
        let translated = try await OptionalTranscriber.shared.translateToEnglish(paragraph, files: files)
        XCTAssertEqual(translated, Array(repeating: example.english, count: 3).joined(separator: "\n\n"))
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
        let text = try await OptionalTranscriber.shared.text(in: .phrase(Utterance(mono: mono, sampleRate: audio.processingFormat.sampleRate)), files: files)
        if pack.model == .nara {
            // Upstream INT8 runner, two threads, using the same Apple-decoded Float32 PCM.
            XCTAssertEqual(text, "စိတ်ကောင်စီအတွက် လေယာဉ်ဆီ ရောင်းချဖြန့်ဖြူးပေးနေတဲ့")
            let longer = Utterance(mono: Array(repeating: mono, count: 4).flatMap { $0 },
                                   sampleRate: audio.processingFormat.sampleRate)
            let chunked = try await OptionalTranscriber.transcribe(.phrase(longer), files)
            XCTAssertEqual(chunked, "စစ်ကောင်စီအတွက် လေယာဉ် ရောင်းချဖြန့်ဖြူးပေးနေတယ် စစ်ကောင်စီအတွက် လော်ဆီ ရောင်းချဖြန့်ဖြူးပေးနေတယ် စစ်ကောင်စအတွက် လေယာဉ်စောင်းချဖြန့်ဖြူးပေးနေတယ် စိတ်ကောင်စီအတွက် လေယာဉ်ဆီ ရောင်းချဖြန့်ဖြူးပေးနေတဲ့")
        } else { XCTAssertTrue(text.hasPrefix("စစ်ကောင်စီ"), text) }
        assets.remove()
        XCTAssertNil(assets.installedFiles)
        XCTAssertEqual(assets.state, .absent)
    }
    #endif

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
        let capture = SpeechCapture(rate: 48_000, retention: .off)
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

extension SpeechTests {
    func testUninterruptedSpeechRollsAcrossBoundariesWithoutLosingSamples() async throws {
        let capture = SpeechCapture(rate: 16_000)
        let samples = (0..<(16_000 * 47 + 123)).map { Float($0 % 101) / 110 }
        XCTAssertFalse(capture.append(samples, count: samples.count))
        let silence = [Float](repeating: 0, count: 16_000 * 2)
        XCTAssertTrue(capture.append(silence, count: silence.count))
        capture.closeStream()
        var recovered = [Float]()
        var end: TimeInterval = 0
        for await section in capture.sections {
            let range = OriginalRecording.Section(section, paragraph: false)
            XCTAssertEqual(range.start, end, accuracy: 1 / capture.rate)
            end = range.end
            let u = section.audio
            XCTAssertLessThanOrEqual(u.mono.count, 16_000 * 16)
            recovered += u.mono.dropFirst(u.skipStart).dropLast(u.skipEnd)
        }
        XCTAssertEqual(end, capture.elapsed, accuracy: 1 / capture.rate)
        XCTAssertTrue(recovered == samples + silence)
        XCTAssertGreaterThan(capture.completed, 2)
    }

    func testHourOfSilenceDoesNotEndContinuousCapture() {
        let capture = SpeechCapture(rate: 16_000, continuous: true)
        let quiet = [Float](repeating: 0, count: 16_000)
        for _ in 0..<3600 { XCTAssertFalse(capture.append(quiet, count: quiet.count)) }
        XCTAssertEqual(capture.elapsed, 3600)
        XCTAssertEqual(capture.completed, 0)
        XCTAssertNil(capture.nextPreview())
        XCTAssertEqual(SavedTranscript.elapsed(3663), "1:01:03")
        capture.closeStream()
    }

    func testLongReadingAndTranslationSectionsKeepBurmeseStacks() throws {
        let line = String(repeating: "ကြည့်", count: 3500)
        for limit in [100, 1500] {
            let parts = try TranslationDraft.sections(line + "\n\n" + line, limit: limit)
            XCTAssertGreaterThan(parts.count, 2)
            XCTAssertEqual(parts.joined(), line + line)
            for part in parts {
                XCTAssertFalse(TranslationDraft.oversized(part))
                XCTAssertTrue(part.hasPrefix("ကြည့်") && part.hasSuffix("ကြည့်"))
            }
        }
    }

    private func exampleSpeech() throws -> Utterance {
        let audio = try AVAudioFile(forReading: XCTUnwrap(Bundle(for: Self.self).url(forResource: "example", withExtension: "mp3")))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: UInt32(audio.length)))
        try audio.read(into: buffer)
        let mono = Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
        return Utterance(mono: mono, sampleRate: audio.processingFormat.sampleRate)
    }

    @MainActor private func waitForNote(_ session: RecordingSession) async throws -> SavedTranscript {
        let deadline = ContinuousClock.now.advanced(by: .seconds(30))
        while session.phase != .ready && ContinuousClock.now < deadline {
            try await Task.sleep(nanoseconds: 30_000_000)
        }
        XCTAssertEqual(session.phase, .ready)
        return try XCTUnwrap(session.entries.first)
    }

    @MainActor func testContinuousPauseBackgroundAndReturnToHistory() async throws {
        let store = TranscriptStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: store.file.deletingLastPathComponent()) }
        let sample = try exampleSpeech()
        let capture = SpeechCapture(rate: sample.sampleRate, continuous: true)
        let session = RecordingSession(store: store, modelFiles: { [] })
        session.listen(to: capture)
        var liveParagraphs: [String] = []
        let observation = session.$confirmed.sink { if !$0.isEmpty { liveParagraphs = $0 } }
        defer { observation.cancel() }
        XCTAssertFalse(capture.append(sample.mono, count: sample.mono.count))
        session.backgrounded()
        XCTAssertEqual(session.phase, .recording)
        session.togglePause()
        XCTAssertTrue(session.paused)
        let start = capture.elapsed
        XCTAssertFalse(capture.append(sample.mono, count: sample.mono.count))
        XCTAssertEqual(capture.elapsed, start)
        session.togglePause()
        let quiet = [Float](repeating: 0, count: Int(sample.sampleRate * 4))
        for _ in 0..<4 {
            XCTAssertFalse(capture.append(quiet, count: quiet.count))
            XCTAssertFalse(capture.append(sample.mono, count: sample.mono.count))
        }
        session.stop()
        let note = try await waitForNote(session)
        XCTAssertTrue(note.continuous)
        XCTAssertGreaterThan(note.duration ?? 0, 20)
        XCTAssertEqual(note.text.components(separatedBy: "စစ်ကောင်စီ").count, 6, note.text)
        XCTAssertEqual(note.text.components(separatedBy: "\n\n").count, 5)
        XCTAssertEqual(liveParagraphs.joined(separator: "\n\n"), note.text)
        XCTAssertTrue(session.confirmed.isEmpty)
        XCTAssertNil(session.openNote)
        XCTAssertEqual(session.lastSavedID, note.id)
        XCTAssertEqual(try store.load(), [note])
        XCTAssertNil(try RecordingJournal(store: store).restore())
        try session.saveEdit("အမှန်ပြင်ပြီး", for: note)
        XCTAssertEqual(try store.load().first?.duration, note.duration)
        XCTAssertEqual(try store.load().first?.continuous, true)
    }

    @MainActor func testJournalReplaySkipsCommittedAudioAndRemovesTemporaryFiles() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let journal = RecordingJournal(store: store)
        let sample = try exampleSpeech()
        let note = SavedTranscript(id: UUID(), created: Date(), text: "ပထမပိုင်း", continuous: true)
        let initial = RecordingJournal.Progress(note: note, through: 1)
        try journal.start(initial)
        let part = SpeechCapture.Section(audio: sample, elapsed: 44, paragraph: true, continuous: true)
        _ = try journal.enqueue(part, number: 1)
        _ = try journal.enqueue(part, number: 2)
        let session = RecordingSession(store: store)
        let result = try await waitForNote(session)
        XCTAssertTrue(result.text.hasPrefix("ပထမပိုင်း\n\nစစ်ကောင်စီ"))
        XCTAssertEqual(result.text.components(separatedBy: "စစ်ကောင်စီ").count, 2)
        XCTAssertFalse(FileManager.default.fileExists(atPath: journal.directory.path))
        try journal.start(initial)
        XCTAssertEqual(RecordingSession(store: store).entries, [result])
        XCTAssertNil(try journal.restore())
    }

    @MainActor func testDamagedCheckpointRequiresExplicitDiscardAndPreservesHistory() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let journal = RecordingJournal(store: store)
        let saved = SavedTranscript(id: UUID(), created: Date(), text: "Saved")
        try store.save([saved])
        for missing in [false, true] {
            try journal.start(.init(note: SavedTranscript(id: UUID(), created: Date(), text: "")))
            let part = SpeechCapture.Section(audio: try exampleSpeech(), elapsed: 4, paragraph: false, continuous: true)
            let item = try journal.enqueue(part, number: 1)
            let checkpoint = journal.directory.appendingPathComponent("progress.json")
            if missing { try FileManager.default.removeItem(at: checkpoint) }
            else { try Data("broken".utf8).write(to: checkpoint) }
            let session = RecordingSession(store: store)
            XCTAssertTrue(session.invalidCheckpoint)
            await session.record(continuous: true)
            XCTAssertEqual(session.phase, .ready)
            XCTAssertTrue(FileManager.default.fileExists(atPath: try XCTUnwrap(item.file).path))
            session.discardUnfinishedRecording()
            XCTAssertFalse(session.invalidCheckpoint)
            XCTAssertNil(try journal.restore())
            XCTAssertEqual(try store.load(), [saved])
        }
    }

    @MainActor func testCorruptAudioMetadataKeepsCheckpointAndLaterSpeech() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let journal = RecordingJournal(store: store)
        let saved = SavedTranscript(id: UUID(), created: Date(), text: "First", continuous: true)
        try journal.start(.init(note: saved))
        let sample = try exampleSpeech()
        var bad = sample
        bad.skipStart = Int.max
        bad.skipEnd = 1
        _ = try journal.enqueue(.init(audio: bad, elapsed: 5, paragraph: false, continuous: true), number: 1)
        _ = try journal.enqueue(.init(audio: sample, elapsed: 10, paragraph: true, continuous: true), number: 2)
        let session = RecordingSession(store: store)
        let result = try await waitForNote(session)
        XCTAssertTrue(result.text.hasPrefix("First […] \n\nစစ်ကောင်စီ"))
        XCTAssertEqual(result.duration, 10)
        XCTAssertNil(try journal.restore())
        XCTAssertEqual(SavedTranscript.elapsed(.greatestFiniteMagnitude), "–")
    }
}

extension SpeechTests {
    @MainActor func testSustainedQuickDictationBeyondOneMinuteStopsOnSilence() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let session = RecordingSession(store: store, modelFiles: { [] })
        let sample = try exampleSpeech()
        let capture = SpeechCapture(rate: sample.sampleRate, retention: .forever)
        session.listen(to: capture)
        while capture.elapsed < 62 {
            XCTAssertFalse(capture.append(sample.mono, count: sample.mono.count))
            if capture.backedUp { return XCTFail("Audio writer stalled") }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        let silence = [Float](repeating: 0, count: Int(sample.sampleRate * 2))
        XCTAssertTrue(capture.append(silence, count: silence.count))
        session.stop()
        let saved = try await waitForNote(session)
        XCTAssertFalse(saved.continuous)
        XCTAssertTrue(saved.isLongNote)
        XCTAssertNil(session.openNote)
        XCTAssertGreaterThan(saved.duration ?? 0, 60)
        let recording = try XCTUnwrap(try store.load().first?.recording)
        XCTAssertGreaterThan(recording.sections.count, 3)
        var frames = 0
        _ = try recording.transcribe(url: store.recordingURL(saved.id)) { window in
            frames += window.mono.count
            return "section"
        }
        XCTAssertEqual(Double(frames) / sample.sampleRate, capture.elapsed, accuracy: 1 / sample.sampleRate)
        XCTAssertGreaterThan(saved.text.components(separatedBy: "စစ်ကောင်စီ").count, 5)
        XCTAssertEqual(try store.load(), [saved])
        XCTAssertNil(try RecordingJournal(store: store).restore())
    }

    @MainActor func testInterruptionSavesCompletedContinuousSpeech() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let session = RecordingSession(store: TranscriptStore(directory: directory))
        let sample = try exampleSpeech()
        let capture = SpeechCapture(rate: sample.sampleRate, continuous: true)
        session.listen(to: capture)
        XCTAssertFalse(capture.append(sample.mono, count: sample.mono.count))
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        let result = try await waitForNote(session)
        XCTAssertTrue(result.text.hasPrefix("စစ်ကောင်စီ"))
        XCTAssertTrue(result.continuous)
        XCTAssertEqual(session.notice?.kind, .history)
    }
}

extension SpeechTests {
    func testRecordingRetentionDefaultsToKeepingAudioAndHonorsOptOut() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let initial = RecordingRetention.selected(in: defaults)
        XCTAssertEqual(initial, .forever)
        XCTAssertNil(initial.expiration(from: Date()))
        for choice in RecordingRetention.allCases {
            defaults.set(choice.rawValue, forKey: RecordingRetention.key)
            let selected = RecordingRetention.selected(in: defaults)
            XCTAssertEqual(selected, choice)
            for continuous in [true, false] {
                let capture = SpeechCapture(rate: 16_000, continuous: continuous, retention: selected)
                XCTAssertEqual(capture.original == nil, choice == .off)
                capture.closeStream()
            }
        }
    }

    @MainActor func testOriginalRecordingReplaysPausesAndRefinesAfterRelaunch() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let sample = try exampleSpeech()
        let capture = SpeechCapture(rate: sample.sampleRate, continuous: true, retention: .week)
        let session = RecordingSession(store: store, modelFiles: { [] })
        session.listen(to: capture)
        XCTAssertFalse(capture.append(sample.mono, count: sample.mono.count))
        session.togglePause()
        XCTAssertFalse(capture.append(sample.mono, count: sample.mono.count))
        session.togglePause()
        let quiet = [Float](repeating: 0, count: Int(sample.sampleRate * 4))
        XCTAssertFalse(capture.append(quiet, count: quiet.count))
        XCTAssertFalse(capture.append(sample.mono, count: sample.mono.count))
        session.stop()
        let result = try await waitForNote(session)
        let recording = try XCTUnwrap(result.recording, session.notice?.text ?? "")
        let duration = Double(sample.mono.count) / sample.sampleRate
        XCTAssertEqual(recording.paragraphs.count, 2)
        XCTAssertEqual(recording.paragraphs.last ?? -1, duration + 4, accuracy: 0.4)
        XCTAssertEqual(try XCTUnwrap(recording.expires).timeIntervalSinceNow, 7 * 86400, accuracy: 10)
        let url = store.recordingURL(result.id)
        let player = try AVAudioPlayer(contentsOf: url)
        XCTAssertEqual(player.duration, duration * 2 + 4, accuracy: 0.15)
        XCTAssertTrue(try store.recordings.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        var passes = 0
        let restored = RecordingSession(store: store, modelFiles: { [ModelFiles(model: .nara, directory: directory)] },
            secondPass: { input, _ in
                try input.transcribe { audio in
                    XCTAssertGreaterThan(audio.mono.map(abs).max() ?? 0, 0.01)
                    XCTAssertEqual(Double(audio.mono.count) / audio.sampleRate, duration, accuracy: 0.4)
                    passes += 1
                    return "pass \(passes)"
                }
            })
        let entry = try XCTUnwrap(restored.entries.first)
        XCTAssertEqual(restored.availableModels(for: entry), [.nara])
        restored.refine(entry.id, with: .nara)
        let deadline = ContinuousClock.now.advanced(by: .seconds(10))
        while restored.isRefining(entry.id) && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(20)) }
        let refined = try XCTUnwrap(restored.entries.first)
        XCTAssertEqual(refined.displayedText, "pass 1\n\npass 2")
        try restored.saveEdit("edited", for: refined)
        XCTAssertEqual(try store.load().first?.recording, recording)
        restored.deleteRecordings([refined])
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertNil(try store.load().first?.recording)
        XCTAssertEqual(try store.load().first?.displayedText, "edited")
    }

    @MainActor func testQuickOriginalAtHardwareRateAndCleanup() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let session = RecordingSession(store: store, modelFiles: { [] })
        let samples = try exampleSpeech().mono.flatMap { [$0, $0, $0] }
        let capture = SpeechCapture(rate: 48_000, retention: .forever)
        session.listen(to: capture)
        for start in stride(from: 0, to: samples.count, by: 1024) {
            let chunk = Array(samples[start..<min(samples.count, start + 1024)])
            _ = capture.append(chunk, count: chunk.count)
        }
        session.stop()
        let entry = try await waitForNote(session)
        let recording = try XCTUnwrap(entry.recording, session.notice?.text ?? "")
        XCTAssertNil(recording.expires)
        let url = store.recordingURL(entry.id)
        XCTAssertEqual(try AVAudioPlayer(contentsOf: url).duration, capture.elapsed, accuracy: 0.1)
        let missing = SavedTranscript(id: UUID(), created: Date(), text: "missing", recording: recording)
        let expired = SavedTranscript(id: UUID(), created: Date(), text: "expired",
                                      recording: .init(expires: .distantPast, sections: []))
        let other = SavedTranscript(id: UUID(), created: Date(), text: "other", recording: recording)
        let orphan = UUID()
        for id in [expired.id, other.id, orphan] { try FileManager.default.copyItem(at: url, to: store.recordingURL(id)) }
        try store.save([entry, expired, missing, other])
        let restored = RecordingSession(store: store)
        XCTAssertEqual(restored.entries.count, 4)
        XCTAssertNil(restored.entries[1].recording)
        XCTAssertNil(restored.entries[2].recording)
        for id in [expired.id, orphan] { XCTAssertFalse(FileManager.default.fileExists(atPath: store.recordingURL(id).path)) }
        restored.delete(entry)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.recordingURL(other.id).path))
        try restored.clearHistory()
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: store.recordings.path).isEmpty)
    }
}

extension SpeechTests {
    @MainActor func testUnavailableRecordingDirectoryStillSavesAndRestoresText() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        try store.save([])
        try Data().write(to: store.recordings)
        let session = RecordingSession(store: store, modelFiles: { [] })
        let sample = try exampleSpeech()
        let capture = SpeechCapture(rate: sample.sampleRate, retention: .month)
        session.listen(to: capture)
        _ = capture.append(sample.mono, count: sample.mono.count)
        session.stop()
        let note = try await waitForNote(session)
        XCTAssertNil(note.recording)
        XCTAssertFalse(note.text.isEmpty)
        XCTAssertEqual(session.notice?.kind, .history)
        XCTAssertEqual(RecordingSession(store: store).entries, [note])
    }

    @MainActor func testOriginalPlaybackPausesSeeksAndStopsOnHeadphoneRemoval() async throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "htet-myat", withExtension: "m4a", subdirectory: "voices"))
        let note = SavedTranscript(id: UUID(), created: Date(), text: "test", recording: .init(expires: nil, sections: []))
        let speech = NoteSpeech()
        defer { speech.close() }
        speech.replay(note, url: url)
        let playback = try XCTUnwrap(speech.original, speech.playbackError ?? "")
        playback.togglePause()
        XCTAssertTrue(playback.paused)
        playback.seek(2)
        XCTAssertEqual(playback.position, 2, accuracy: 0.1)
        speech.replay(note, url: url, at: 1)
        XCTAssertFalse(playback.paused)
        XCTAssertEqual(playback.position, 1, accuracy: 0.1)
        NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification, object: AVAudioSession.sharedInstance(),
            userInfo: [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue])
        await Task.yield()
        XCTAssertNil(speech.source)
        XCTAssertNil(speech.original)
        speech.replay(note, url: url.appendingPathExtension("missing"))
        XCTAssertNil(speech.original)
        XCTAssertNotNil(speech.playbackError)
    }
}

extension SpeechTests {
    @MainActor func testDamagedSectionTimingDoesNotHideHistoryOrDiscardAudio() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        try FileManager.default.createDirectory(at: store.recordings, withIntermediateDirectories: true)
        let sample = try XCTUnwrap(Bundle.main.url(forResource: "htet-myat", withExtension: "m4a", subdirectory: "voices"))
        let id = UUID()
        let other = UUID()
        let expiry = Date().addingTimeInterval(86_400)
        try FileManager.default.copyItem(at: sample, to: store.recordingURL(id))
        for invalid in [#"{"start":0,"paragraph":true}"#, #"{"start":2,"end":1,"paragraph":true}"#] {
            let json = """
            [{"id":"\(id)","created":2,"text":"First","recording":{"expires":\(expiry.timeIntervalSinceReferenceDate),
              "sections":[{"start":0,"end":1,"paragraph":true},\(invalid)]}},
             {"id":"\(other)","created":1,"text":"Second"}]
            """
            try Data(json.utf8).write(to: store.file)
            let session = RecordingSession(store: store)
            XCTAssertEqual(session.entries.map(\.text), ["First", "Second"])
            let entry = try XCTUnwrap(session.entries.first)
            let recording = try XCTUnwrap(entry.recording)
            XCTAssertEqual(recording.expires, expiry)
            XCTAssertTrue(recording.sections.isEmpty)
            XCTAssertFalse(session.hasAudioForRefinement(entry))
            XCTAssertTrue(FileManager.default.fileExists(atPath: store.recordingURL(id).path))
            try session.saveEdit("Updated", for: entry)
            XCTAssertEqual(try store.load().first?.recording, recording)
        }
    }

    func testRefinementRejectsTruncatedAudioInsteadOfSavingPartialText() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "htet-myat", withExtension: "m4a", subdirectory: "voices"))
        let file = try AVAudioFile(forReading: url)
        let duration = Double(file.length) / file.processingFormat.sampleRate
        let metadata = """
        {"sections":[{"start":0,"end":\(duration + 1),"paragraph":true}]}
        """
        let recording = try JSONDecoder().decode(OriginalRecording.self, from: Data(metadata.utf8))
        XCTAssertEqual(recording.sections.count, 1)
        XCTAssertThrowsError(try recording.transcribe(url: url) { _ in
            XCTFail("The recognition window extends beyond the available audio")
            return "partial"
        })
    }
}


final class SavedAudioTests: XCTestCase {
    func testIndependentSavesAndDeletion() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = SavedAudioStore(root: root)
        XCTAssertEqual(try store.load(), [])
        let first = SavedAudio(text: "  မင်္ဂလာပါ။\nHello!", voice: .shoon, speed: 1.2)
        try store.save(first)
        let second = SavedAudio(text: first.text, voice: .htetMyat, speed: 0.8)
        try store.save(second)
        XCTAssertThrowsError(try store.save(first))
        let items = try store.load()
        XCTAssertEqual(items.count, 2)
        XCTAssertTrue(items.contains(first))
        XCTAssertTrue(items.contains(second))
        XCTAssertEqual(items.map(\.created), [first.created, second.created].sorted(by: >))
        let audio = try store.folder(first.id).appendingPathComponent(SavedAudioStore.audioName)
        try Data([1, 2]).write(to: audio)
        try store.delete(first.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: audio.path))
        XCTAssertEqual(try store.load(), [second])
        let third = SavedAudio(text: "New", voice: .thazin, speed: 1)
        try store.save(third)
        let cached = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        XCTAssertEqual(try store.load(reusing: cached), try store.load())
    }

    func testLongNoteSnapshotKeepsEverySection() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = SavedAudioStore(root: root)
        let text = String(repeating: "မင်္ဂလာပါ။ Hello. ", count: 1000) + "Last line."
        let item = SavedAudio(text: text, voice: .htetMyat, speed: 1, fromNote: true)
        try store.save(item)
        XCTAssertEqual(try store.load().first?.text, text)
        XCTAssertTrue(try XCTUnwrap(TranslationDraft.sections(text, limit: 1500).last).hasSuffix("Last line."))
    }

    func testRejectInvalidAndIncompleteItems() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = SavedAudioStore(root: root)
        for text in ["  \n", "broken\0text", String(repeating: "x", count: 2001)] {
            XCTAssertThrowsError(try store.save(SavedAudio(text: text, voice: .shoon, speed: 1)))
        }
        XCTAssertThrowsError(try store.save(SavedAudio(text: "Hello", voice: .shoon, speed: 0)))
        try FileManager.default.createDirectory(at: store.folder(UUID()), withIntermediateDirectories: true)
        XCTAssertEqual(try store.load(), [])
    }
}

#if targetEnvironment(simulator)
final class SpeechPreviewTests: XCTestCase {
    @MainActor func testSavedAudioRebuildsDamagedOutputAndDropsMissingFile() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = SavedAudioStore(root: root)
        let item = SavedAudio(text: "Hello world.", voice: .htetMyat, speed: 1)
        try store.save(item)
        let host = UIView()
        let library = SavedAudioLibrary(store: store)
        defer {
            library.deactivate()
            try? FileManager.default.removeItem(at: root)
        }
        let url = try store.folder(item.id).appendingPathComponent(SavedAudioStore.audioName)
        try Data("incomplete".utf8).write(to: url)
        library.setListening(true)
        library.activate(in: host)
        for _ in 0..<500 where library.items.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(library.items, [item])
        XCTAssertNil(library.files[item.id])
        XCTAssertNil(library.rendering)
        library.prepare(item.id)
        library.setListening(false)
        for _ in 0..<800 where library.files[item.id] == nil && library.failures.isEmpty {
            try await Task.sleep(for: .milliseconds(50))
        }
        let file = try XCTUnwrap(library.files[item.id])
        XCTAssertEqual(file.url, url)
        XCTAssertGreaterThan(file.duration, 0)
        XCTAssertGreaterThan(try AVAudioPlayer(contentsOf: url).duration, 0)
        library.setListening(true)
        try FileManager.default.removeItem(at: url)
        library.refresh()
        for _ in 0..<500 where library.files[item.id] != nil { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertNil(library.files[item.id])
        XCTAssertEqual(library.items, [item])
        library.delete([item])
        XCTAssertTrue(try store.load().isEmpty)
    }

    @MainActor func testInterruptedSavedAudioKeepsOnlyTheRequest() async throws {
        let host = UIView()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = SavedAudioStore(root: root)
        let item = SavedAudio(text: "Hello world. Please save this reading.", voice: .htetMyat, speed: 1)
        try store.save(item)
        let folder = try store.folder(item.id)
        let task = Task { try await SavedAudioRender.generate(item, folder: folder, voice: nil, host: host) }
        for _ in 0..<100 where host.subviews.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertFalse(host.subviews.isEmpty)
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("An interrupted render should not publish audio.")
        } catch is CancellationError {}
        XCTAssertTrue(host.subviews.isEmpty)
        XCTAssertEqual(try store.load(), [item])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["reading.json"])
    }

    @MainActor func testSavedAudioIsPlayableAtTheChosenSpeed() async throws {
        let host = UIView()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = SavedAudioStore(root: root)
        var durations = [TimeInterval]()
        for speed: Float in [0.8, 1.2] {
            let item = SavedAudio(text: "မင်္ဂလာပါ။ Hello world.", voice: .htetMyat, speed: speed)
            try store.save(item)
            let folder = try store.folder(item.id)
            let file = try await SavedAudioRender.generate(item, folder: folder, voice: nil, host: host)
            let player = try AVAudioPlayer(contentsOf: file.url)
            XCTAssertGreaterThan(player.duration, 0.5)
            durations.append(player.duration)
            XCTAssertTrue(host.subviews.isEmpty)
            XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: folder.path)),
                           ["reading.json", "Reading.m4a"])
        }
        XCTAssertEqual(durations[0] / durations[1], 1.5, accuracy: 0.08)
    }

    @MainActor private func waitForPreview(_ voice: ReadAloud) async throws {
        for _ in 0..<700 where !voice.previewReady {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertTrue(voice.previewReady)
        XCTAssertFalse(voice.active)
        XCTAssertEqual(voice.status, "")
    }

    @MainActor private func waitForPlayback(_ voice: ReadAloud) async throws {
        for _ in 0..<700 where voice.isPreparing {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(voice.status, ReadAloud.reading)
    }

    @MainActor func testSilentPreviewWaitsForPlayAndDiscardsReplacedAudio() async throws {
        let host = UIView()
        let voice = ReadAloud(host: host)
        defer { voice.close() }
        let original = "Hello world. This is the second sentence."
        let replacement = "မင်္ဂလာပါရှင်။ နေကောင်းလား။"
        voice.preview(original, current: { true }, prepare: {})
        try await waitForPreview(voice)
        voice.preview(replacement, current: { true }, prepare: {})
        XCTAssertFalse(voice.previewReady)
        try await waitForPreview(voice)
        voice.rate = 1.2
        voice.start(replacement, current: { true }, prepare: {})
        XCTAssertTrue(voice.active)
        XCTAssertFalse(voice.previewReady)
        try await waitForPlayback(voice)
        voice.stop()
        voice.preview(original, current: { true }, prepare: {})
        try await waitForPreview(voice)
        voice.close()
        XCTAssertFalse(voice.previewReady)
        XCTAssertFalse(voice.active)
        XCTAssertTrue(host.subviews.isEmpty)
    }

    @MainActor func testPlayRebuildsTerminatedPreview() async throws {
        let host = UIView()
        let voice = ReadAloud(host: host)
        defer { voice.close() }
        let text = "Hello world. This is the second sentence."
        voice.preview(text, current: { true }, prepare: {})
        try await waitForPreview(voice)
        let page = try XCTUnwrap(host.subviews.first as? WKWebView)
        page.navigationDelegate?.webViewWebContentProcessDidTerminate?(page)
        voice.start(text, current: { true }, prepare: {})
        XCTAssertNil(page.superview)
        try await waitForPlayback(voice)
    }

    @MainActor func testIdleReleaseDuringSynthesisAndPlayBeforePreviewCompletes() async throws {
        let host = UIView()
        let voice = ReadAloud(host: host, idleTimeout: .milliseconds(250))
        defer { voice.close() }
        let text = "Hello world. Please read this message aloud."
        voice.preview(text, current: { true }, prepare: {})
        for _ in 0..<60 where host.subviews.isEmpty {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(host.subviews.isEmpty)
        for _ in 0..<60 where !host.subviews.isEmpty {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertTrue(host.subviews.isEmpty)
        XCTAssertFalse(voice.active)
        XCTAssertFalse(voice.previewReady)

        var preparations = 0
        voice.preview(text, current: { true }, prepare: { preparations += 1 })
        voice.start(text, current: { true }, prepare: { XCTFail("Play restarted preview setup") })
        try await waitForPlayback(voice)
        XCTAssertEqual(preparations, 1)
        XCTAssertEqual(host.subviews.count, 1)
    }

    @MainActor func testMemoryWarningDuringDraftScanPreventsAutomaticReload() async {
        let host = UIView()
        let voice = ReadAloud(host: host)
        defer { voice.close() }
        voice.prewarm { XCTFail("Cancelled setup ran") }
        voice.close("Low memory. Try again.")
        voice.preview("Hello", current: { true }, prepare: { XCTFail("Retried without Play") })
        await Task.yield()
        XCTAssertTrue(host.subviews.isEmpty)
        XCTAssertFalse(voice.active)
    }
}
#endif

final class TranslationPackTests: XCTestCase {
    private func scratch() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    func testLiteralAndAllTenIndexBits() throws {
        let dir = try scratch()
        let source = dir.appendingPathComponent("model.q10")
        let dest = dir.appendingPathComponent("model.safetensors")
        var data = Data("MBQ1".utf8)
        data.append(contentsOf: [255,255,255,254, 17,19, 0,0,0,8])
        for i in 0..<1024 { data.append(contentsOf: [UInt8(i % 256), UInt8(i / 256)]) }
        data.append(contentsOf: [0,1,2,3,4,5,6,255, 0xe4,0xe4])
        try data.write(to: source)
        try TranslationPack.expand(source, to: dest, bytes: 18)
        XCTAssertEqual(try Data(contentsOf: dest), Data([17,19,0,0,1,1,2,2,3,3,4,0,5,1,6,2,255,3]))
        for bad in [Data(data.dropLast()), data + Data([0]), Data("MBQ1".utf8) + Data([0,0,0,9])] {
            try bad.write(to: source)
            XCTAssertThrowsError(try TranslationPack.expand(source, to: dir.appendingPathComponent(UUID().uuidString), bytes: 18))
        }
    }
}
