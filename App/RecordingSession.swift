import AVFoundation
import SwiftUI

@MainActor
final class RecordingSession: ObservableObject {
    static let shared = RecordingSession()

    enum Phase { case ready, requesting, recording, transcribing }
    @Published private(set) var phase = Phase.ready
    @Published private(set) var entries: [SavedTranscript] = []
    @Published private(set) var unsaved: SavedTranscript?
    @Published private(set) var message: String?
    @Published private(set) var needsSettings = false
    @Published private(set) var draft = ""
    private var visibleSyllableCount = 0
    private var revealTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    @Published private(set) var englishState = EnglishSpeech.Readiness.checking
    private var englishStatusRequest = UUID()
    private var mixTask: Task<Void, Never>?
    private let transcriber = Transcriber.shared
    private let store: TranscriptStore
    private var engine: AVAudioEngine?
    private var capture: SpeechCapture?
    private var deadline: Task<Void, Never>?
    private var interruption: NSObjectProtocol?
    private var configurationChange: NSObjectProtocol?
    private var requestID: UUID?

    init(store: TranscriptStore = TranscriptStore()) {
        self.store = store
        do { entries = try store.load() }
        catch { message = "သိမ်းထားသော စာများကို ဖွင့်၍ မရပါ။" }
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
        deadline?.cancel()
        previewTask?.cancel()
        revealTask?.cancel()
        mixTask?.cancel()
    }

    func record() async {
        guard phase == .ready, unsaved == nil else { return }
        message = nil
        needsSettings = false
        let id = UUID()
        requestID = id
        phase = .requesting
        let audio = AVAudioSession.sharedInstance()
        let allowed = await withCheckedContinuation { continuation in
            audio.requestRecordPermission { continuation.resume(returning: $0) }
        }
        guard requestID == id else { return }
        requestID = nil
        guard allowed else {
            phase = .ready
            needsSettings = true
            message = "အသံသွင်းရန် မိုက်ခရိုဖုန်း အသုံးပြုခွင့် ပေးပါ။"
            return
        }
        do {
            try audio.setCategory(.record, mode: .measurement)
            try audio.setActive(true)
            let engine = AVAudioEngine()
            let input = engine.inputNode
            let hardware = input.outputFormat(forBus: 0)
            guard hardware.sampleRate > 0, hardware.channelCount > 0,
                  let format = AVAudioFormat(standardFormatWithSampleRate: hardware.sampleRate, channels: hardware.channelCount)
            else { throw SpeechProblem("မိုက်ခရိုဖုန်းကို ဖွင့်၍ မရပါ။") }
            let capture = SpeechCapture(rate: format.sampleRate)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                guard let channel = buffer.floatChannelData?[0] else { return }
                if capture.append(channel, count: Int(buffer.frameLength)) {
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
            message = "မိုက်ခရိုဖုန်းကို ဖွင့်၍ မရပါ။ ပြန်စမ်းကြည့်ပါ။"
        }
    }

    func listen(to capture: SpeechCapture) {
        mixTask?.cancel()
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
            message = "စကားသံ မကြားရပါ။ ပြန်ပြောကြည့်ပါ။"
            return
        }
        phase = .transcribing
        Task { await recognize(utterance) }
    }

    private func recognize(_ utterance: Utterance) async {
        defer { draft = ""; phase = .ready }
        do {
            let syllables = try await transcriber.timedSyllables(in: utterance)
            let id = UUID()
            unsaved = SavedTranscript(id: id, created: Date(), text: syllables.map(\.text).joined())
            saveResult()
            if englishState == .ready && UIApplication.shared.applicationState != .background {
                mixTask = Task { [weak self] in
                    guard let words = try? await EnglishSpeech.words(in: utterance), !Task.isCancelled,
                          let mix = EnglishMix.suggestion(syllables: syllables, words: words,
                                                         duration: Double(utterance.mono.count) / utterance.sampleRate)
                    else { return }
                    self?.attachMix(mix, to: id)
                }
            }
        } catch {
            message = (error as? SpeechProblem)?.message ?? "အသံကို စာအဖြစ် ပြောင်း၍ မရပါ။ ပြန်ပြောကြည့်ပါ။"
        }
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
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func backgrounded() {
        mixTask?.cancel()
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
            message = nil
        } catch { message = "စာကို မသိမ်းနိုင်သေးပါ။ ကူးယူထားပါ သို့မဟုတ် ပြန်သိမ်းပါ။" }
    }

    func refreshEnglish(setUp: Bool = false) async {
        guard englishState != .preparing else { return }
        let request = UUID()
        englishStatusRequest = request
        if setUp { englishState = .preparing }
        let state = await EnglishSpeech.readiness(setUp: setUp)
        if englishStatusRequest == request { englishState = state }
    }

    private func attachMix(_ mix: String, to id: UUID) {
        if unsaved?.id == id { unsaved?.mixedText = mix; return }
        do {
            var updated = try store.load()
            guard let index = updated.firstIndex(where: { $0.id == id }) else { return }
            updated[index].mixedText = mix
            try store.save(updated)
            entries = updated
        } catch { message = "စာသားပုံစံကို မသိမ်းနိုင်ပါ။ ပြန်စမ်းကြည့်ပါ။" }
    }

    func toggleEnglishMix(for entry: SavedTranscript) {
        func toggle(_ current: SavedTranscript) -> SavedTranscript {
            var updated = current
            updated.usesEnglishMix = updated.mixedText != nil && current.usesEnglishMix != true
            return updated
        }
        if let pending = unsaved, pending.id == entry.id {
            unsaved = toggle(pending)
            return
        }
        do {
            var updated = try store.load()
            guard let index = updated.firstIndex(where: { $0.id == entry.id }) else { return }
            updated[index] = toggle(updated[index])
            try store.save(updated)
            entries = updated
        } catch { message = "စာသားပုံစံကို မသိမ်းနိုင်ပါ။ ပြန်စမ်းကြည့်ပါ။" }
    }

    func clearHistory() throws {
        try store.save([])
        entries = []
    }

    func delete(_ entry: SavedTranscript) {
        do {
            let updated = try store.load().filter { $0.id != entry.id }
            try store.save(updated)
            entries = updated
        } catch { message = "စာကို ဖျက်၍ မရပါ။ ပြန်စမ်းကြည့်ပါ။" }
    }
}
