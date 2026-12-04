import AVFoundation
import SwiftUI

@MainActor
final class RecordingSession: NSObject, ObservableObject, AVAudioRecorderDelegate {
    enum Phase: Equatable { case ready, requesting, recording(Date), transcribing }
    @Published private(set) var phase = Phase.ready
    @Published private(set) var result: Transcript?
    @Published private(set) var error: String?
    @Published private(set) var needsSettings = false
    @Published private(set) var timing: String?
    private let transcriber = Transcriber()
    private var recorder: AVAudioRecorder?
    // Only this app owns the file. Overwrite it each time and clean up after an interrupted launch.
    private let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("microphone.caf")

    override init() {
        super.init()
        try? FileManager.default.removeItem(at: scratch)
        NotificationCenter.default.addObserver(self, selector: #selector(interrupted(_:)),
            name: AVAudioSession.interruptionNotification, object: AVAudioSession.sharedInstance())
    }

    func record() async {
        guard phase == .ready else { return }
        error = nil
        needsSettings = false
        phase = .requesting
        let session = AVAudioSession.sharedInstance()
        let allowed = await withCheckedContinuation { continuation in
            session.requestRecordPermission { continuation.resume(returning: $0) }
        }
        guard phase == .requesting else { return }
        guard allowed else {
            phase = .ready
            needsSettings = true
            error = "Allow microphone access in Settings to record your voice."
            return
        }
        do {
            try session.setCategory(.record, mode: .default)
            try session.setActive(true)
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16_000,
                AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false
            ]
            let capture = try AVAudioRecorder(url: scratch, settings: settings)
            capture.delegate = self
            recorder = capture
            guard capture.record(forDuration: 20) else { throw SpeechProblem("Could not start the microphone.") }
            phase = .recording(Date())
        } catch {
            discardRecording()
            self.error = error.localizedDescription
        }
    }

    func stop() {
        guard case .recording = phase, let recorder else { return }
        recorder.stop()
        finish(recorder, success: true)
    }

    func backgrounded() {
        if phase == .requesting { phase = .ready }
        if case .recording = phase { stop() }
    }

    @objc private func interrupted(_ note: Notification) {
        guard (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue,
              case .recording = phase else { return }
        stop()
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in self.finish(recorder, success: flag) }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor in self.finish(recorder, success: false) }
    }

    private func finish(_ capture: AVAudioRecorder, success: Bool) {
        guard recorder === capture else { return }
        recorder = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        if success {
            recognize(scratch, cleanUp: true)
        } else {
            discardRecording()
            error = "Recording was interrupted. Try the phrase again."
        }
    }

    private func discardRecording() {
        recorder?.stop()
        recorder = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        try? FileManager.default.removeItem(at: scratch)
        phase = .ready
    }

    func sample() {
        guard phase == .ready, let url = Bundle.main.url(forResource: "example", withExtension: "mp3") else { return }
        recognize(url, cleanUp: false)
    }

    private func recognize(_ url: URL, cleanUp: Bool) {
        phase = .transcribing
        error = nil
        needsSettings = false
        Task {
            defer {
                if cleanUp { try? FileManager.default.removeItem(at: url) }
                phase = .ready
            }
            let start = ContinuousClock.now
            do {
                result = try await transcriber.transcribe(url)
                let elapsed = start.duration(to: .now).components
                let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
                timing = String(format: "%@ · %.2f s to transcribe", cleanUp ? "Microphone" : "Sample", seconds)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
