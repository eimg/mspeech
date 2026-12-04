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
        guard let target, let samples = buffer.floatChannelData?[0],
              target.append(samples, count: Int(buffer.frameLength)) else { return nil }
        return target
    }
}

@MainActor
final class KeyboardDictation: ObservableObject {
    static let shared = KeyboardDictation()
    private var activityUpdates: Task<Void, Never>?
    private var endActivity: (() -> Void)?
    private var showListening: ((Bool) -> Void)?
    @Published private(set) var active = false
    @Published private(set) var starting = false
    @Published private(set) var message: String?

    private let bridge: DictationBridge?
    private let transcriber: Transcriber
    private let input = PhraseInput()
    private var ownsAudioSession = false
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
    private var activation: UUID?

    init(bridge: DictationBridge? = .shared, transcriber: Transcriber = .shared) {
        self.bridge = bridge
        self.transcriber = transcriber
        bridge?.clear()
    }

    @available(iOS 18, *)
    func startFromShortcut() async throws {
        let invoked = Date()
        if state?.phase == .finishing { throw SpeechProblem("Finishing the previous phrase.") }
        if endActivity == nil {
            let content = ActivityContent(state: VoiceAttributes.ContentState(listening: true), staleDate: Date().addingTimeInterval(125))
            let activity = try Activity.request(attributes: VoiceAttributes(), content: content)
            activityUpdates = Task { [weak self] in
                for await status in activity.activityStateUpdates {
                    guard !Task.isCancelled else { return }
                    if status == .dismissed || status == .ended { self?.end(); return }
                }
            }
            endActivity = { Task { await activity.end(nil, dismissalPolicy: .immediate) } }
            showListening = { listening in
                Task { await activity.update(ActivityContent(state: .init(listening: listening), staleDate: Date().addingTimeInterval(125))) }
            }
        }
        if !active { await start() }
        guard active else {
            end()
            throw SpeechProblem(message ?? "Open MSpeech to start a microphone session.")
        }
        if state?.phase == .listening { finishPhrase(); return }
        listen(SpeechCapture(rate: rate), id: UUID(), externalStart: invoked)
    }

    func start() async {
        guard !active, !starting, RecordingSession.shared.phase == .ready else { return }
        guard let bridge else { message = "MSpeech could not access the MBoard App Group."; return }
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
        guard allowed else { message = "Allow microphone access for MSpeech in Settings."; return }
        do {
            try bridge.prepare()
            try audio.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers])
            try audio.setActive(true)
            ownsAudioSession = true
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
                observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                    Task { @MainActor in self?.end() }
                })
            }
        } catch { end(); message = "Could not start keyboard dictation. Check the microphone and try again." }
    }

    // Also used by the sample-audio regression without acquiring the hardware microphone.
    func beginSession() {
        active = true
        deadline = Date().addingTimeInterval(120)
        state = .init(session: UUID(), phrase: nil, phase: .ready, preview: "", expires: Date())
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
        guard let state, let command = bridge?.command(), command.session == state.session else { return }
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
        showListening?(true)
        if let previous = state?.phrase { bridge?.discard(previous) }
        state?.phrase = id
        state?.preview = ""
        state?.phase = .listening
        capture = phrase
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
        preview?.cancel()
        preview = nil
        showListening?(false)
        guard let utterance = capture.finish() else { failPhrase(); return }
        state?.phase = .finishing
        publish()
        recognition = Task { [weak self, transcriber] in
            do {
                let text = try await transcriber.syllables(in: utterance).joined()
                guard let self, !Task.isCancelled, self.state?.session == session, self.state?.phrase == id else { return }
                try self.bridge?.save(text, for: id)
                self.state?.preview = ""
                self.deadline = Date().addingTimeInterval(120)
                self.state?.phase = .finished
                self.publish()
            } catch {
                if !Task.isCancelled, self?.state?.session == session { self?.failPhrase() }
            }
        }
    }

    private func failPhrase() {
        clearErrorAt = Date().addingTimeInterval(3)
        deadline = Date().addingTimeInterval(120)
        state?.preview = "အသံ မကြားရပါ။ ပြန်ပြောပါ။"
        state?.phase = .failed
        publish()
    }

    private func publish() {
        guard var snapshot = state else { return }
        snapshot.expires = min(deadline, Date().addingTimeInterval(8))
        do { try bridge?.publish(snapshot) } catch {
            end()
            message = "Could not share dictation with MBoard."
        }
    }

    func end() {
        activityUpdates?.cancel()
        activityUpdates = nil
        endActivity?()
        endActivity = nil
        showListening = nil
        activation = nil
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
        state = nil
        bridge?.clear()
        if ownsAudioSession {
            ownsAudioSession = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
