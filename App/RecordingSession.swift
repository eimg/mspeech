import AVFoundation
import SwiftUI

extension Notification.Name {
    static let willRecordSpeech = Notification.Name("MSpeech.willRecord")
}

@MainActor
final class RecordingSession: ObservableObject {
    static let shared: RecordingSession = {
        #if DEBUG && targetEnvironment(simulator)
        if let fixture = ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_TRANSCRIPTS"] {
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent("MSpeechCalendarUITest")
            let store = TranscriptStore(directory: directory)
            do {
                let entries = try JSONDecoder().decode([SavedTranscript].self, from: Data(fixture.utf8))
                try store.save(entries)
            } catch { preconditionFailure("Invalid UI test fixture: \(error)") }
            let session = RecordingSession(store: store)
            if let draft = ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_TRANSCRIBING"] {
                session.draft = draft
                session.phase = .transcribing
            }
            return session
        }
        #endif
        return RecordingSession()
    }()

    enum Phase { case ready, requesting, recording, transcribing }
    @Published private(set) var phase = Phase.ready
    @Published private(set) var entries: [SavedTranscript] = []
    @Published private(set) var unsaved: SavedTranscript?
    struct Notice: Identifiable {
        enum Kind { case microphone, permission, history }
        let id = UUID()
        let text: String
        let kind: Kind
    }
    @Published private(set) var notice: Notice?
    @Published private(set) var draft = ""
    private var refinementTasks: [UUID: (model: SpeechModel, task: Task<Void, Never>)] = [:] {
        willSet { objectWillChange.send() }
    }
    private var visibleSyllableCount = 0
    private var revealTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var latestAudio: (id: UUID, utterance: Utterance)?
    private let modelFiles: @MainActor () -> [ModelFiles]
    private let secondPass: @MainActor (Utterance, ModelFiles) async throws -> String
    private let transcriber = Transcriber.shared
    private let store: TranscriptStore
    private var ownsAudioSession = false
    private var engine: AVAudioEngine?
    private var capture: SpeechCapture?
    private var deadline: Task<Void, Never>?
    private var interruption: NSObjectProtocol?
    private var configurationChange: NSObjectProtocol?
    private var requestID: UUID?

    init(store: TranscriptStore = TranscriptStore(),
         modelFiles: @escaping @MainActor () -> [ModelFiles] = { ModelAssets.speech.compactMap(\.installedFiles) },
         secondPass: @escaping @MainActor (Utterance, ModelFiles) async throws -> String = OptionalTranscriber.transcribe) {
        self.modelFiles = modelFiles
        self.secondPass = secondPass
        self.store = store
        do { entries = try store.loadForLaunch() }
        catch { notice = Notice(text: "သိမ်းထားသော စာများကို ဖွင့်၍ မရပါ။", kind: .history) }
        // Remove a temporary recording left by an interrupted pre-release build.
        try? FileManager.default.removeItem(at: FileManager.default.temporaryDirectory.appendingPathComponent("microphone.caf"))
        interruption = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(), queue: .main) { [weak self] note in
            guard (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in self?.stop() }
        }
    }

    deinit {
        if let interruption { NotificationCenter.default.removeObserver(interruption) }
        if let configurationChange { NotificationCenter.default.removeObserver(configurationChange) }
        for refinement in refinementTasks.values { refinement.task.cancel() }
        deadline?.cancel()
        previewTask?.cancel()
        revealTask?.cancel()
    }

    func dismissNotice(_ id: UUID) {
        guard notice?.id == id else { return }
        notice = nil
    }

    func refreshPermission() {
        guard notice?.kind == .permission else { return }
        if AVAudioSession.sharedInstance().recordPermission == .granted { notice = nil }
    }

    private func requestSettings() {
        notice = Notice(text: "မိုက်ခရိုဖုန်း အသုံးပြုခွင့် ပေးပါ။", kind: .permission)
    }

    func record() async {
        guard phase == .ready, unsaved == nil else { return }
        NotificationCenter.default.post(name: .willRecordSpeech, object: nil)
        notice = nil
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_TRANSCRIPTS"] != nil {
            switch ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_RECORDER_ERROR"] {
            case "permission":
                requestSettings()
                return
            case "unsaved":
                unsaved = SavedTranscript(id: UUID(), created: Date(), text: "မင်္ဂလာပါ။")
                return
            default: break
            }
        }
        #endif
        let id = UUID()
        requestID = id
        phase = .requesting
        #if DEBUG && targetEnvironment(simulator)
        if let text = ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_LIVE_DRAFT"] {
            requestID = nil
            listen(to: SpeechCapture(rate: 16_000))
            showPreview([text], progressively: false)
            return
        }
        #endif
        let audio = AVAudioSession.sharedInstance()
        let allowed = await withCheckedContinuation { continuation in
            audio.requestRecordPermission { continuation.resume(returning: $0) }
        }
        guard requestID == id else { return }
        requestID = nil
        guard allowed else {
            phase = .ready
            requestSettings()
            return
        }
        do {
            try audio.setCategory(.record, mode: .measurement)
            try audio.setActive(true)
            ownsAudioSession = true
            let engine = AVAudioEngine()
            let input = engine.inputNode
            let hardware = input.outputFormat(forBus: 0)
            guard hardware.sampleRate > 0, hardware.channelCount > 0,
                  let format = AVAudioFormat(standardFormatWithSampleRate: hardware.sampleRate, channels: hardware.channelCount)
            else { throw SpeechProblem("မိုက်ခရိုဖုန်းကို ဖွင့်၍ မရပါ။") }
            let capture = SpeechCapture(rate: format.sampleRate)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                if capture.append(buffer) {
                    Task { @MainActor in
                        if self?.capture === capture { self?.stop() }
                    }
                }
            }
            self.engine = engine
            engine.prepare()
            try engine.start()
            listen(to: capture)
            configurationChange = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange,
                object: engine, queue: .main) { [weak self] _ in
                Task { @MainActor in if self?.capture === capture { self?.stop() } }
            }
        } catch {
            releaseMicrophone()
            phase = .ready
            notice = Notice(text: "မိုက်ခရိုဖုန်းကို ဖွင့်၍ မရပါ။ ပြန်စမ်းကြည့်ပါ။", kind: .microphone)
        }
    }

    func listen(to capture: SpeechCapture) {
        latestAudio = nil
        self.capture = capture
        visibleSyllableCount = 0
        draft = ""
        phase = .recording
        deadline = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            if !Task.isCancelled, self?.capture === capture { self?.stop() }
        }
        previewTask = Task { [weak self, transcriber] in
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 700_000_000) }
                catch { return }
                guard let snapshot = capture.nextPreview() else { continue }
                guard let syllables = try? await transcriber.syllables(in: snapshot) else { continue }
                guard !Task.isCancelled, self?.capture === capture else { return }
                self?.showPreview(syllables, progressively: !UIAccessibility.isReduceMotionEnabled && !UIAccessibility.isVoiceOverRunning)
            }
        }
    }

    func showPreview(_ syllables: [String], progressively: Bool) {
        revealTask?.cancel()
        // Apply corrections to the visible text in place, then reveal the new tail.
        visibleSyllableCount = progressively ? min(visibleSyllableCount + 1, syllables.count) : syllables.count
        let prefix = syllables.prefix(visibleSyllableCount).joined()
        if draft != prefix { draft = prefix }
        let remaining = syllables.count - visibleSyllableCount
        guard remaining > 0 else { return }

        // A long preview catches up within half a second.
        let interval = min(150_000_000, 500_000_000 / UInt64(remaining))
        let tail = syllables.dropFirst(visibleSyllableCount)
        revealTask = Task { [weak self] in
            for syllable in tail {
                do { try await Task.sleep(nanoseconds: interval) }
                catch { return }
                guard !Task.isCancelled, let self else { return }
                self.visibleSyllableCount += 1
                self.draft += syllable
            }
        }
    }

    func takeMeterLevel() -> CGFloat { capture?.takeMeterLevel() ?? 0 }

    func stop() {
        guard phase == .recording, let capture else { return }
        releaseMicrophone()
        guard let utterance = capture.finish() else {
            draft = ""
            phase = .ready
            notice = Notice(text: "စကားသံ မကြားရပါ။ ပြန်ပြောကြည့်ပါ။", kind: .microphone)
            return
        }
        phase = .transcribing
        Task { await recognize(utterance) }
    }

    private func recognize(_ utterance: Utterance) async {
        defer { draft = ""; phase = .ready }
        do {
            let text = try await transcriber.syllables(in: utterance).joined()
            let entry = SavedTranscript(id: UUID(), created: Date(), text: text)
            unsaved = entry
            saveResult()
            if !modelFiles().isEmpty { latestAudio = (entry.id, utterance) }
        } catch {
            notice = Notice(text: (error as? SpeechProblem)?.message ?? "အသံကို စာအဖြစ် ပြောင်း၍ မရပါ။ ပြန်ပြောကြည့်ပါ။", kind: .microphone)
        }
    }

    func refiningModel(_ id: UUID) -> SpeechModel? { refinementTasks[id]?.model }

    func isRefining(_ id: UUID) -> Bool { refinementTasks[id] != nil }

    func availableModels(for entry: SavedTranscript) -> [SpeechModel] {
        guard latestAudio?.id == entry.id, !isRefining(entry.id) else { return [] }
        return modelFiles().map(\.model).filter { model in
            !entry.alternatives.contains { $0.model == model }
        }
    }

    func modelRemoved(_ model: SpeechModel) {
        if modelFiles().isEmpty { latestAudio = nil }
        for refinement in refinementTasks.values where refinement.model == model { refinement.task.cancel() }
    }

    @discardableResult
    private func updateEntry(_ id: UUID, _ update: (inout SavedTranscript) -> Void) throws -> Bool {
        if var entry = unsaved, entry.id == id {
            update(&entry)
            unsaved = entry
            return true
        }
        var saved = try store.load()
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return false }
        update(&saved[index])
        try store.save(saved)
        entries = saved
        return true
    }

    func saveTranslation(_ result: String, for request: TranslationRequest, intermediateEnglish: String? = nil) throws {
        try Task.checkCancellation()
        guard let entry = entries.first(where: { $0.id == request.id }),
              request.matches(entry) else { return }
        try updateEntry(request.id) { current in
            guard request.matches(current) else { return }
            if let intermediateEnglish { current.translations[request.englishKey] = intermediateEnglish }
            current.translations[request.cacheKey] = result
        }
    }

    struct TranscriptChanged: Error {}

    func saveEdit(_ text: String, for original: SavedTranscript) throws {
        guard !text.allSatisfy(\.isWhitespace), !text.utf8.contains(0), !isRefining(original.id) else {
            throw TranscriptChanged()
        }
        var saved = try store.load()
        let previous = TranslationRequest(original)
        guard let index = saved.firstIndex(where: previous.matches),
              saved[index].selectedModel == original.selectedModel else {
            throw TranscriptChanged()
        }
        if let model = saved[index].selectedModel,
           let version = saved[index].alternatives.firstIndex(where: { $0.model == model }) {
            saved[index].alternatives[version] = ModelTranscript(model: model, text: text)
        } else {
            saved[index].text = text
        }
        // Older versions with identical text share a translation cache.
        if !saved[index].containsVersion(previous.source) {
            saved[index].translations = saved[index].translations.filter { previous.cachedLanguage(for: $0.key) == nil }
        }
        try store.save(saved)
        entries = saved
    }

    func selectModel(_ model: SpeechModel?, for id: UUID) {
        do {
            try updateEntry(id) { $0.selectedModel = model }
        } catch { notice = Notice(text: "ရွေးထားသော စာသားကို မသိမ်းနိုင်ပါ။ ပြန်စမ်းကြည့်ပါ။", kind: .history) }
    }

    func refine(_ id: UUID, with model: SpeechModel, onSuccess: @escaping () -> Void = {}) {
        guard let entry = unsaved?.id == id ? unsaved : entries.first(where: { $0.id == id }),
              availableModels(for: entry).contains(model), let utterance = latestAudio?.utterance,
              let files = modelFiles().first(where: { $0.model == model }) else { return }
        if notice?.kind == .history { notice = nil }
        let secondPass = self.secondPass
        refinementTasks[id] = (files.model, Task(priority: .utility) { [weak self] in
            defer { self?.refinementTasks.removeValue(forKey: id) }
            do {
                let refined = try await secondPass(utterance, files)
                try Task.checkCancellation()
                guard let self else { return }
                let updated = try self.updateEntry(id) { current in
                    current.alternatives.append(ModelTranscript(model: model, text: refined))
                    if current.selectedModel == entry.selectedModel { current.selectedModel = model }
                }
                guard updated else { return }
                onSuccess()
            } catch {
                guard !Task.isCancelled, self?.notice?.kind != .permission else { return }
                self?.notice = Notice(text: "\(files.model.name) ဖြင့် ပြန်စစ်၍ မရပါ။ မူလစာသားကို အသုံးပြုနိုင်ပါတယ်။", kind: .history)
            }
        })
    }

    private func releaseMicrophone() {
        previewTask?.cancel()
        previewTask = nil
        revealTask?.cancel()
        revealTask = nil
        deadline?.cancel()
        deadline = nil
        if let configurationChange { NotificationCenter.default.removeObserver(configurationChange) }
        configurationChange = nil
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        capture = nil
        if ownsAudioSession {
            ownsAudioSession = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    func backgrounded() {
        if phase == .requesting { requestID = nil; phase = .ready }
        stop()
    }

    func saveResult() {
        guard let unsaved else { return }
        do {
            var updated = try store.load()
            updated.insert(unsaved, at: 0)
            try store.save(updated)
            entries = updated
            self.unsaved = nil
            notice = nil
        } catch { notice = Notice(text: "စာကို မသိမ်းနိုင်သေးပါ။", kind: .history) }
    }

    func clearHistory() throws {
        try store.save([])
        for entry in entries { refinementTasks[entry.id]?.task.cancel() }
        if latestAudio?.id != unsaved?.id { latestAudio = nil }
        entries = []
    }

    func delete(_ entry: SavedTranscript) {
        do {
            let updated = try store.load().filter { $0.id != entry.id }
            try store.save(updated)
            if latestAudio?.id == entry.id { latestAudio = nil }
            refinementTasks[entry.id]?.task.cancel()
            entries = updated
        } catch { notice = Notice(text: "စာကို ဖျက်၍ မရပါ။ ပြန်စမ်းကြည့်ပါ။", kind: .history) }
    }
}
