import Accelerate
import Foundation

/// One capture per tap. The audio callback appends while recognition reads snapshots.
final class SpeechCapture: @unchecked Sendable {
    private let lock = NSLock()
    let rate: Double
    private var samples: [Float] = []
    private var voicedFrames = 0
    private var lastPreviewVoice = 0
    private var lastVoice = 0
    private var ended = false
    private var meterPeak: Float = 0

    init(rate: Double) {
        self.rate = rate
        samples.reserveCapacity(Int(rate * 20))
    }

    /// Returns true exactly once when silence or the length limit ends the phrase.
    func append(_ input: UnsafePointer<Float>, count: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !ended, count > 0 else { return false }
        let length = min(count, Int(rate * 20) - samples.count)
        guard length > 0 else { return false }
        samples.append(contentsOf: UnsafeBufferPointer(start: input, count: length))
        var rms: Float = 0
        vDSP_rmsqv(input, 1, &rms, vDSP_Length(length))
        meterPeak = max(meterPeak, rms)
        if rms > 0.006 {
            voicedFrames += length
            lastVoice = samples.count
        }
        let quiet = samples.count - lastVoice
        let hasVoice = Double(voicedFrames) >= rate * 0.12
        let finishedPhrase = hasVoice && Double(quiet) >= rate * 1.7
        let stillWaiting = !hasVoice && Double(samples.count) >= rate * 6
        ended = finishedPhrase || stillWaiting || samples.count >= Int(rate * 20)
        return ended
    }

    /// Read at display cadence. Preserve short peaks between reads, then let silence settle.
    func takeMeterLevel() -> CGFloat {
        lock.lock()
        let peak = meterPeak
        meterPeak = 0
        lock.unlock()
        guard peak > 0 else { return 0 }
        let decibels = 20 * log10(peak)
        return CGFloat(min(1, max(0, (decibels + 56) / 44)))
    }

    func nextPreview() -> Utterance? {
        lock.lock()
        defer { lock.unlock() }
        guard !ended, lastVoice > lastPreviewVoice, Double(voicedFrames) >= rate * 0.12,
              Double(samples.count) >= rate * 0.65 else { return nil }
        lastPreviewVoice = lastVoice
        // Own this copy so the next real-time append can reuse the capture's reserved storage.
        let snapshot = samples.withUnsafeBufferPointer { Array($0) }
        return Utterance(mono: snapshot, sampleRate: rate)
    }

    func finish() -> Utterance? {
        lock.lock()
        defer { lock.unlock() }
        ended = true
        guard voicedFrames > 0 else { samples.removeAll(); return nil }
        return Utterance(mono: samples, sampleRate: rate)
    }
}
