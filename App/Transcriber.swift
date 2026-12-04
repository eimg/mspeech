import AVFoundation
import Foundation

struct SpeechProblem: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// The hardware rate is preserved during capture. Convert once, off the audio thread.
struct Utterance {
    let mono: [Float]
    let sampleRate: Double

    func modelInput() throws -> Data {
        let duration = Double(mono.count) / sampleRate
        guard sampleRate.isFinite, sampleRate > 0, duration >= 0.45, duration <= 21 else {
            throw SpeechProblem("စကားသံ တိုလွန်းပါတယ်။ နည်းနည်းကြာကြာ ပြောကြည့်ပါ။")
        }
        if sampleRate == 16_000 { return mono.withUnsafeBytes { Data($0) } }
        guard let target = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1) else {
            throw SpeechProblem("အသံကို ဖတ်၍ မရပါ။")
        }
        let output = try pcmBuffer(in: target)
        return Data(bytes: output.floatChannelData![0], count: Int(output.frameLength) * MemoryLayout<Float>.size)
    }

    func pcmBuffer(in target: AVAudioFormat) throws -> AVAudioPCMBuffer {
        let duration = Double(mono.count) / sampleRate
        guard duration.isFinite, duration > 0, duration <= 21,
              let source = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let converter = AVAudioConverter(from: source, to: target),
              let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(mono.count)),
              let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: AVAudioFrameCount(ceil(duration * target.sampleRate)) + 256)
        else { throw SpeechProblem("အသံကို ဖတ်၍ မရပါ။ ပြန်ပြောကြည့်ပါ။") }
        input.frameLength = input.frameCapacity
        mono.withUnsafeBufferPointer { input.floatChannelData![0].update(from: $0.baseAddress!, count: $0.count) }
        var supplied = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, state in
            if supplied { state.pointee = .endOfStream; return nil }
            supplied = true
            state.pointee = .haveData
            return input
        }
        guard status != .error, output.frameLength > 0 else {
            throw SpeechProblem("အသံကို ဖတ်၍ မရပါ။ ပြန်ပြောကြည့်ပါ။")
        }
        return output
    }
}

actor Transcriber {
    static let shared = Transcriber()
    private var model: Recognizer?
    private var vocabulary: [Int: String] = [:]

    func syllables(in utterance: Utterance) throws -> [String] {
        try timedSyllables(in: utterance).map(\.text)
    }

    func timedSyllables(in utterance: Utterance) throws -> [TimedSyllable] {
        try Task.checkCancellation()
        let samples = try utterance.modelInput()
        if model == nil {
            guard let graph = Bundle.main.url(forResource: "freococo", withExtension: "onnx"),
                  let tokens = Bundle.main.url(forResource: "vocab", withExtension: "json") else {
                throw SpeechProblem("အသံမှတ်သားစနစ်ကို ဖွင့်၍ မရပါ။")
            }
            let mapping = try JSONDecoder().decode([String: Int].self, from: Data(contentsOf: tokens))
            vocabulary = Dictionary(uniqueKeysWithValues: mapping.map { ($1, $0) })
            model = try Recognizer(model: graph.path)
        }
        guard let model else { throw SpeechProblem("အသံမှတ်သားစနစ်ကို ဖွင့်၍ မရပါ။") }
        try Task.checkCancellation()
        let frames = try model.frameIDs(forSamples: samples)
        var previous = -1
        var syllables: [TimedSyllable] = []
        let secondsPerFrame = Double(samples.count / MemoryLayout<Float>.size) / 16_000 / Double(max(frames.count, 1))
        for (index, frame) in frames.enumerated() {
            let id = frame.intValue
            defer { previous = id }
            if id != previous && id != 0 {
                guard let token = vocabulary[id] else { throw SpeechProblem("အသံကို စာအဖြစ် ပြောင်း၍ မရပါ။") }
                syllables.append(TimedSyllable(text: id == 1 ? "�" : token, time: (Double(index) + 0.5) * secondsPerFrame))
            }
        }
        guard !syllables.isEmpty else { throw SpeechProblem("စကားသံ မကြားရပါ။ ပြန်ပြောကြည့်ပါ။") }
        return syllables
    }
}
