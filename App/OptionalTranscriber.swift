import Foundation

enum RefinementInput {
    case phrase(Utterance)
    case recording(OriginalRecording, URL)

    func transcribe(using recognize: (Utterance) throws -> String) throws -> String {
        switch self {
        case .phrase(let audio): return try recognize(audio)
        case .recording(let recording, let url): return try recording.transcribe(url: url, using: recognize)
        }
    }
}

/// Serializes slow passes independently of live recognition. Model ownership is
/// limited to one pass so its decoder and audio encoder are released when idle.
actor OptionalTranscriber {
    static let shared = OptionalTranscriber()

    func validate(_ files: ModelFiles) throws {
        try Task.checkCancellation()
        try files.validate()
    }

    static func transcribe(_ input: RefinementInput, _ files: ModelFiles) async throws -> String {
        try await shared.text(in: input, files: files)
    }

    // Keep one recognizer alive for this whole note without suspending the
    // actor and allowing another large model to load between sections.
    func text(in input: RefinementInput, files: ModelFiles) throws -> String {
        try Task.checkCancellation()
        if files.model == .nara {
            let recognizer = try NaraRecognizer(directory: files.directory.path)
            return try input.transcribe { audio in
                let text = try recognizer.transcribe(audio.modelInput(), cancelled: { Task.isCancelled })
                guard !text.isEmpty else { throw SpeechProblem("Nara SAR ဖြင့် အသံကို စာပြောင်း၍ မရပါ။") }
                return text
            }
        }
        let model = try files.openRaj()
        return try input.transcribe { audio in
            let raw = try model.transcribe(audio.modelInput(), cancelled: { Task.isCancelled })
            try Task.checkCancellation()
            let body = raw.range(of: "<asr_text>").map { String(raw[$0.upperBound...]) } ?? raw
            let result = body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !result.isEmpty else { throw SpeechProblem("\(files.model.name) ဖြင့် အသံကို စာပြောင်း၍ မရပါ။") }
            return result
        }
    }
}
