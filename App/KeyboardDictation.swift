import AVFoundation
import ActivityKit
import SwiftUI
import notify

/// The engine stays active only during an explicitly opened keyboard session. Between
/// phrases the tap immediately drops its buffer without retaining or recognizing audio.
private final class PhraseInput: @unchecked Sendable {
    private let lock = NSLock()
    private var capture: SpeechCapture?

    func route(to capture: SpeechCapture?) {
        lock.lock()
        self.capture = capture
        lock.unlock()
    }

    func append(_ buffer: AVAudioPCMBuffer) -> SpeechCapture? {
        lock.lock()
        let target = capture
        lock.unlock()
        guard let target, target.append(buffer) else { return nil }
        return target
    }
}

@MainActor
final class KeyboardDictation: ObservableObject {
    static let shared = KeyboardDictation()
    private var activityUpdates: Task<Void, Never>?
    private var endActivity: (() -> Void)?
    private var showListening: ((Bool) async -> Void)?
    @Published private(set) var active = false
    @Published private(set) var starting = false
    @Published private(set) var message: String?

    private let bridge: DictationBridge?
    private let transcriber: Transcriber
    private let input = PhraseInput()
    private var previousRecordingHaptics: Bool?
    private var engine: AVAudioEngine?
    private var rate: Double = 0
    private var capture: SpeechCapture?
    private var state: DictationBridge.State?
    private var deadline = Date.distantPast
    private var clearErrorAt = Date.distantFuture
    private var timer: Timer?
    private var token: Int32?
    private var observers: [NSObjectProtocol] = []
    private var recognition: Task<Void, Never>?
    private var preview: Task<Void, Never>?
    private var meter: Timer?
    private var retainedResult: (id: UUID, cleanup: Task<Void, Never>)?
    private var activation: UUID?
    private var switchingToRecorder = false
    private var checkingShortcut = false

    init(bridge: DictationBridge? = .shared, transcriber: Transcriber = .shared) {
        self.bridge = bridge
        self.transcriber = transcriber
        if let retained = bridge?.state(), retained.microphoneReleased == true {
            scheduleCleanup(for: retained)
        } else {
            bridge?.clear()
        }
    }

    @available(iOS 18, *)
    @discardableResult
    func startFromShortcut(invoked: Date = Date()) async throws -> Bool {
        guard RecordingSession.shared.phase == .ready else { throw SpeechProblem("MSpeech တွင် အသံသွင်းနေသည်။") }
        if state?.phase == .finishing { return true }
        if state?.phase == .listening { finishPhrase(); return true }
        guard !checkingShortcut, !starting else { throw SpeechProblem("Dictation is starting.") }
        checkingShortcut = true
        defer { checkingShortcut = false }
        guard let bridge, try await bridge.keyboardWasReady(at: invoked) else { return false }
        guard !starting, RecordingSession.shared.phase == .ready,
              state?.phase != .listening, state?.phase != .finishing else {
            throw SpeechProblem("Finish the current recording first.")
        }
        guard AVAudioSession.sharedInstance().recordPermission == .granted else {
            throw SpeechProblem("Open MSpeech and allow microphone access first.")
        }
        if endActivity == nil {
            let content = ActivityContent(state: VoiceAttributes.ContentState(listening: false, startingMicrophone: true),
                                          staleDate: Date().addingTimeInterval(125))
            let activity = try Activity.request(attributes: VoiceAttributes(), content: content)
            activityUpdates = Task { [weak self] in
                for await status in activity.activityStateUpdates {
                    guard !Task.isCancelled else { return }
                    if status == .dismissed || status == .ended { self?.end(); return }
                }
            }
            endActivity = { Task { await activity.end(nil, dismissalPolicy: .immediate) } }
            showListening = { listening in
                let content = ActivityContent(state: VoiceAttributes.ContentState(listening: listening),
                                              staleDate: Date().addingTimeInterval(125))
                let alert = listening ? AlertConfiguration(title: "Speak now", body: "MBoard is listening.", sound: .default) : nil
                await activity.update(content, alertConfiguration: alert)
            }
        }
        if !active { await start() }
        guard active else {
            end()
            throw SpeechProblem(message ?? "Open MSpeech to start a microphone session.")
        }
        listen(SpeechCapture(rate: rate), id: UUID(), externalStart: invoked)
        // The audio tap now routes into this phrase. Deliver the cue before the intent returns.
        await showListening?(true)
        return true
    }

    func start() async {
        guard !active, !starting, RecordingSession.shared.phase == .ready else { return }
        guard let bridge else { message = "MBoard နှင့် ချိတ်ဆက်၍ မရပါ။ အက်ပ်နှစ်ခုလုံးကို အပ်ဒိတ်လုပ်ပြီး ပြန်စမ်းပါ။"; return }
        let attempt = UUID()
        activation = attempt
        starting = true
        message = nil
        defer { if activation == attempt { starting = false; activation = nil } }
        let audio = AVAudioSession.sharedInstance()
        let allowed = await withCheckedContinuation { continuation in
            audio.requestRecordPermission { continuation.resume(returning: $0) }
        }
        guard activation == attempt else { return }
        guard allowed else { message = "Settings တွင် MSpeech အတွက် မိုက်ခရိုဖုန်း သုံးခွင့်ပေးပါ။"; return }
        do {
            try bridge.prepare()
            try audio.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers])
            try audio.setActive(true)
            previousRecordingHaptics = audio.allowHapticsAndSystemSoundsDuringRecording
            // The input stays active between phrases, including while the user types.
            try? audio.setAllowHapticsAndSystemSoundsDuringRecording(true)
            let engine = AVAudioEngine()
            let node = engine.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { throw SpeechProblem("Microphone unavailable.") }
            rate = format.sampleRate
            node.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self, input] buffer, _ in
                guard let finished = input.append(buffer) else { return }
                Task { @MainActor in if self?.capture === finished { self?.finishPhrase() } }
            }
            self.engine = engine
            engine.prepare()
            try engine.start()
            beginSession()
            guard active else { return }
            for (name, object) in [(AVAudioSession.interruptionNotification, audio as AnyObject?),
                                   (.AVAudioEngineConfigurationChange, engine),
                                   (UIApplication.protectedDataWillBecomeUnavailableNotification, nil)] {
                let session = state?.session
                observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                    Task { @MainActor in
                        if self?.state?.session == session { self?.end() }
                    }
                })
            }
        } catch { end(); message = "MBoard အတွက် မိုက်ခရိုဖုန်း ဖွင့်၍ မရပါ။ ပြန်စမ်းပါ။" }
    }

    // Also used by the sample-audio regression without acquiring the hardware microphone.
    func beginSession() {
        active = true
        deadline = Date().addingTimeInterval(120)
        let retained = bridge?.state()
        let pending = retained?.microphoneReleased == true ? retained?.phrase : nil
        if let retainedResult {
            retainedResult.cleanup.cancel()
            if retainedResult.id != pending { bridge?.discard(retainedResult.id) }
            self.retainedResult = nil
        }
        state = .init(session: UUID(), phrase: pending, phase: pending == nil ? .ready : .finished,
                      preview: "", expires: Date())
        var observer: Int32 = 0
        if notify_register_dispatch(DictationBridge.requests, &observer, .main, { [weak self] _ in
            self?.receive()
        }) == NOTIFY_STATUS_OK { token = observer }
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if Date() >= self.deadline { self.end(); return }
                if self.state?.phase == .failed, Date() >= self.clearErrorAt {
                    self.state?.phase = .ready
                    self.state?.preview = ""
                }
                self.receive()
                self.publish()
            }
        }
        publish()
    }

    func receive() {
        guard RecordingSession.shared.phase == .ready, let state, let command = bridge?.command(), command.session == state.session else { return }
        switch command.action {
        case .start:
            guard state.phrase == command.previousPhrase, state.phrase != command.id,
                  state.phase != .listening && state.phase != .finishing, rate > 0 else { return }
            listen(SpeechCapture(rate: rate), id: command.id)
        case .stop:
            if state.phrase == command.id { finishPhrase() }
        }
    }

    func listen(_ phrase: SpeechCapture, id: UUID, externalStart: Date? = nil) {
        state?.externalStart = externalStart
        if let previous = state?.phrase { bridge?.discard(previous) }
        state?.phrase = id
        state?.preview = ""
        state?.phase = .listening
        capture = phrase
        state?.level = 0
        meter?.invalidate()
        meter = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.capture === phrase else { return }
                let level = Int((phrase.takeMeterLevel() * 8).rounded())
                if self.state?.level != level {
                    self.state?.level = level
                    self.publish()
                }
            }
        }
        input.route(to: phrase)
        deadline = Date().addingTimeInterval(120)
        publish()
        preview = Task { [weak self, transcriber] in
            let limit = ContinuousClock.now.advanced(by: .seconds(20))
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 650_000_000) } catch { return }
                guard let self, self.capture === phrase else { return }
                if ContinuousClock.now >= limit { self.finishPhrase(); return }
                guard let snapshot = phrase.nextPreview(),
                      let words = try? await transcriber.syllables(in: snapshot),
                      !Task.isCancelled, self.capture === phrase else { continue }
                self.state?.preview = words.joined()
                self.publish()
            }
        }
    }

    func finishPhrase() {
        guard let capture, let id = state?.phrase, let session = state?.session else { return }
        input.route(to: nil)
        self.capture = nil
        meter?.invalidate()
        meter = nil
        state?.level = nil
        preview?.cancel()
        preview = nil
        if let showListening { Task { await showListening(false) } }
        guard let utterance = capture.finish() else { failPhrase(); return }
        state?.phase = .finishing
        publish()
        recognition = Task { [weak self, transcriber] in
            do {
                let text = try await transcriber.syllables(in: utterance).joined()
                guard let self, !Task.isCancelled, self.state?.session == session, self.state?.phrase == id else { return }
                do { try self.bridge?.save(text, for: id) }
                catch { self.failPhrase("MBoard အတွက် စာကို ခေတ္တသိမ်း၍ မရပါ။"); return }
                self.state?.preview = ""
                self.state?.phase = .finished
                if self.switchingToRecorder || self.state?.externalStart != nil {
                    if !self.switchingToRecorder { self.state?.shortcutCompleted = true }
                    self.end(keepingPhraseStatus: true)
                } else {
                    self.deadline = Date().addingTimeInterval(120)
                    self.publish()
                }
            } catch {
                guard !Task.isCancelled, self?.state?.session == session, self?.state?.phrase == id else { return }
                self?.failPhrase((error as? SpeechProblem)?.message ?? "အသံကို စာအဖြစ် ပြောင်း၍ မရပါ။ ပြန်ပြောကြည့်ပါ။")
            }
        }
    }

    private func failPhrase(_ message: String = "အသံ မကြားရပါ။ ပြန်ပြောပါ။") {
        clearErrorAt = Date().addingTimeInterval(3)
        deadline = Date().addingTimeInterval(120)
        state?.preview = message
        state?.phase = .failed
        if state?.externalStart != nil {
            self.message = message
            end(keepingPhraseStatus: true)
        } else {
            publish()
        }
    }

    private func publish() {
        guard var snapshot = state else { return }
        snapshot.expires = min(deadline, Date().addingTimeInterval(8))
        do { try bridge?.publish(snapshot) } catch {
            end()
            message = "Could not share dictation with MBoard."
        }
    }

    /// Reserve the standalone recorder before awaiting final recognition. The keyboard can
    /// still claim a result during the switch, using the same atomic rename as normal.
    func releaseForRecording() async {
        guard active || starting else { return }
        switchingToRecorder = true
        let session = state?.session
        if capture != nil { finishPhrase() }
        if state?.phase == .finishing { await recognition?.value }
        guard state?.session == session else { return }
        end(keepingPhraseStatus: true)
    }

    private func scheduleCleanup(for retained: DictationBridge.State) {
        guard let id = retained.phrase else { return }
        retainedResult?.cleanup.cancel()
        let cleanup = Task { [weak self] in
            let remaining = max(0, retained.expires.timeIntervalSinceNow)
            do { try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
            catch { return }
            guard let self, self.retainedResult?.id == id else { return }
            self.bridge?.discard(id)
            self.retainedResult = nil
        }
        retainedResult = (id, cleanup)
    }

    private func statusAfterRelease() -> DictationBridge.State? {
        guard var retained = state else { return nil }
        switch retained.phase {
        case .finished:
            guard let id = retained.phrase, bridge?.hasResult(id) == true else { return nil }
            retained.expires = Date().addingTimeInterval(120)
        case .failed where retained.externalStart != nil:
            retained.phrase = nil
            retained.expires = clearErrorAt
        default:
            return nil
        }
        retained.microphoneReleased = true
        return retained
    }

    func end(keepingPhraseStatus: Bool = false) {
        activityUpdates?.cancel()
        activityUpdates = nil
        endActivity?()
        endActivity = nil
        showListening = nil
        activation = nil
        switchingToRecorder = false
        starting = false
        active = false
        timer?.invalidate()
        timer = nil
        if let token { notify_cancel(token) }
        token = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        preview?.cancel()
        recognition?.cancel()
        input.route(to: nil)
        capture = nil
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        meter?.invalidate()
        meter = nil
        if keepingPhraseStatus, let retained = statusAfterRelease(), let bridge {
            do {
                try bridge.publish(retained)
                scheduleCleanup(for: retained)
            } catch { message = "MBoard အတွက် စာကို ခေတ္တသိမ်း၍ မရပါ။" }
        } else if bridge?.state()?.microphoneReleased != true {
            bridge?.clear()
        }
        state = nil
        if let previousRecordingHaptics {
            self.previousRecordingHaptics = nil
            let audio = AVAudioSession.sharedInstance()
            try? audio.setAllowHapticsAndSystemSoundsDuringRecording(previousRecordingHaptics)
            try? audio.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
