import AVFoundation
import Foundation

struct SpeechProblem: LocalizedError {
    var message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct Transcript {
    let syllables: [String]
    var text: String { syllables.joined() }
    var raw: String { syllables.joined(separator: " ") }
}

actor Transcriber {
    private var model: Recognizer?
    private var vocabulary: [Int: String] = [:]

    func transcribe(_ url: URL) throws -> Transcript {
        let audio = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        let format = audio.processingFormat
        guard format.sampleRate == 16_000, format.channelCount == 1,
              audio.length >= 8_000, audio.length <= 16_000 * 21,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(audio.length)) else {
            throw SpeechProblem("Record a phrase between half a second and 20 seconds.")
        }
        try audio.read(into: buffer)
        guard let channel = buffer.floatChannelData, buffer.frameLength >= 8_000 else {
            throw SpeechProblem("Too little audio. Try recording a longer phrase.")
        }
        if model == nil {
            guard let graph = Bundle.main.url(forResource: "freococo", withExtension: "onnx"),
                  let tokens = Bundle.main.url(forResource: "vocab", withExtension: "json") else {
                throw SpeechProblem("The bundled speech model is missing.")
            }
            let mapping = try JSONDecoder().decode([String: Int].self, from: Data(contentsOf: tokens))
            vocabulary = Dictionary(uniqueKeysWithValues: mapping.map { ($1, $0) })
            model = try Recognizer(model: graph.path)
        }
        let samples = Data(bytes: channel[0], count: Int(buffer.frameLength) * MemoryLayout<Float>.size)
        guard let model else { throw SpeechProblem("Could not load the speech model.") }
        let frames = try model.frameIDs(forSamples: samples)
        var previous = -1
        var syllables: [String] = []
        for frame in frames {
            let id = frame.intValue
            defer { previous = id }
            if id != previous && id != 0 {
                guard let token = vocabulary[id] else { throw SpeechProblem("The model and vocabulary do not match.") }
                syllables.append(id == 1 ? "�" : token)
            }
        }
        guard !syllables.isEmpty else { throw SpeechProblem("No speech was recognized. Try again a little closer to the microphone.") }
        return Transcript(syllables: syllables)
    }
}
