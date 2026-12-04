import AVFoundation
import Speech

struct TimedSyllable {
    let text: String
    let time: TimeInterval
}

struct EnglishWord {
    let text: String
    let start: TimeInterval
    let end: TimeInterval
    let confidence: Double
}

enum EnglishMix {
    // An English-only recognizer can confidently invent English while hearing Burmese.
    // Offer common mixed-dictation terms only when Apple actually heard them in the audio.
    private static let terms: [String: String] = [
        "zoom": "Zoom", "meeting": "meeting", "facebook": "Facebook", "messenger": "Messenger",
        "google": "Google", "gmail": "Gmail", "youtube": "YouTube", "telegram": "Telegram",
        "instagram": "Instagram", "tiktok": "TikTok", "viber": "Viber", "iphone": "iPhone",
        "android": "Android", "wifi": "Wi-Fi", "bluetooth": "Bluetooth", "email": "email",
        "laptop": "laptop", "computer": "computer", "internet": "internet", "online": "online",
        "offline": "offline", "video": "video", "website": "website", "software": "software",
        "download": "download", "upload": "upload", "update": "update", "password": "password",
        "keyboard": "keyboard", "microphone": "microphone", "file": "file", "pdf": "PDF",
        "project": "project", "deadline": "deadline", "office": "office", "github": "GitHub",
        "excel": "Excel", "powerpoint": "PowerPoint", "screenshot": "screenshot"
    ]
    private static let phrases = ["zoom meeting": "Zoom meeting", "team meeting": "team meeting",
                                  "project update": "project update", "google drive": "Google Drive",
                                  "google meet": "Google Meet", "pdf file": "PDF file",
                                  "you tube": "YouTube", "wi fi": "Wi-Fi", "e mail": "email"]

    static func suggestion(syllables: [TimedSyllable], words: [EnglishWord], duration: TimeInterval) -> String? {
        guard !syllables.isEmpty else { return nil }
        var spans: [EnglishWord] = []
        var i = 0
        func key(_ value: String) -> String {
            value.lowercased().trimmingCharacters(in: .punctuationCharacters.union(.whitespacesAndNewlines))
                .replacingOccurrences(of: "-", with: "")
        }
        func valid(_ word: EnglishWord) -> Bool {
            word.start.isFinite && word.end.isFinite && word.start >= 0 && word.end <= duration + 0.05
                && (0.07...2.0).contains(word.end - word.start)
        }
        while i < words.count {
            let word = words[i]
            i += 1
            guard valid(word), word.start >= (spans.last?.end ?? 0) else { continue }
            let spelling = key(word.text)
            if i < words.count {
                let next = words[i]
                if valid(next), (-0.02...0.35).contains(next.start - word.end),
                   min(word.confidence, next.confidence) >= 0.50,
                   (word.confidence + next.confidence) / 2 >= 0.64,
                   let phrase = phrases[spelling + " " + key(next.text)] {
                    spans.append(EnglishWord(text: phrase, start: word.start, end: next.end,
                                             confidence: min(word.confidence, next.confidence)))
                    i += 1
                    continue
                }
            }
            // A short English island often scores below monolingual English. Accept a
            // moderate single word only if it stands out from the surrounding guesses.
            let neighbors = [i - 2, i].filter { words.indices.contains($0) }.map { words[$0] }.filter {
                $0.end >= word.start - 0.75 && $0.start <= word.end + 0.75
            }
            let nearbyConfidence = neighbors.map(\.confidence).max() ?? 0
            let isolated = word.confidence >= 0.44 && word.end - word.start >= 0.25 &&
                word.confidence - nearbyConfidence >= 0.24
            if word.confidence >= 0.85 || isolated, let term = terms[spelling] {
                spans.append(EnglishWord(text: term, start: word.start, end: word.end, confidence: word.confidence))
            }
        }
        guard !spans.isEmpty else { return nil }
        var pieces: [String] = []
        var index = 0
        var retained = 0
        func keepBurmese(until time: TimeInterval) {
            let first = index
            while index < syllables.count && syllables[index].time < time { index += 1 }
            if first < index {
                pieces.append(syllables[first..<index].map(\.text).joined())
                retained += index - first
            }
        }
        for span in spans {
            keepBurmese(until: span.start)
            while index < syllables.count && syllables[index].time < span.end { index += 1 }
            pieces.append(span.text)
        }
        keepBurmese(until: .infinity)
        return retained > 0 ? pieces.joined(separator: " ") : nil
    }
}

enum EnglishSpeech {
    enum Readiness { case checking, ready, download, permission, denied, unavailable, preparing, retry }
    private static let locale = Locale(identifier: "en-US")

    @available(iOS 26, macOS 26, *)
    private static func modernModule() async -> SpeechTranscriber? {
        guard SpeechTranscriber.isAvailable,
              let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else { return nil }
        return SpeechTranscriber(locale: supported, transcriptionOptions: [], reportingOptions: [],
                                 attributeOptions: [.audioTimeRange, .transcriptionConfidence])
    }

    static func readiness(setUp: Bool = false) async -> Readiness {
        if #available(iOS 26, macOS 26, *), let module = await modernModule() {
            if await AssetInventory.status(forModules: [module]) == .installed { return .ready }
            if setUp {
                do {
                    if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
                        try await request.downloadAndInstall()
                    }
                    return await AssetInventory.status(forModules: [module]) == .installed ? .ready : .retry
                } catch { return .retry }
            }
            return .download
        }
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.supportsOnDeviceRecognition else {
            return .unavailable
        }
        var status = SFSpeechRecognizer.authorizationStatus()
        if setUp && status == .notDetermined {
            status = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
        }
        switch status {
        case .authorized: return recognizer.isAvailable ? .ready : .unavailable
        case .notDetermined: return .permission
        default: return .denied
        }
    }

    static func words(in utterance: Utterance) async throws -> [EnglishWord] {
        // Bound both the runtime and the lifetime of the temporary audio.
        try await withThrowingTaskGroup(of: [EnglishWord].self) { group in
            group.addTask {
                if #available(iOS 26, macOS 26, *), let module = await modernModule() {
                    guard await AssetInventory.status(forModules: [module]) == .installed else { return [] }
                    return try await analyze(utterance, with: module)
                }
                return try await legacyWords(in: utterance)
            }
            group.addTask {
                try await Task.sleep(nanoseconds: 12_000_000_000)
                throw CancellationError()
            }
            defer { group.cancelAll() }
            return try await group.next() ?? []
        }
    }

    @available(iOS 26, macOS 26, *)
    private static func analyze(_ utterance: Utterance, with module: SpeechTranscriber) async throws -> [EnglishWord] {
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) else { return [] }
        let buffer = try utterance.pcmBuffer(in: format)
        let analyzer = SpeechAnalyzer(modules: [module])
        let input = AsyncStream<AnalyzerInput> { stream in
            stream.yield(AnalyzerInput(buffer: buffer))
            stream.finish()
        }
        return try await withTaskCancellationHandler {
            let reader = Task { () throws -> [EnglishWord] in
                var words: [EnglishWord] = []
                for try await result in module.results {
                    for run in result.text.runs {
                        guard let time = run.audioTimeRange, let confidence = run.transcriptionConfidence else { continue }
                        let text = String(result.text[run.range].characters).trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !text.isEmpty else { continue }
                        words.append(EnglishWord(text: text, start: time.start.seconds,
                                                 end: time.end.seconds, confidence: confidence))
                    }
                }
                return words
            }
            do {
                try Task.checkCancellation()
                try await analyzer.start(inputSequence: input)
                try await analyzer.finalizeAndFinishThroughEndOfInput()
                return try await reader.value
            } catch {
                reader.cancel()
                await analyzer.cancelAndFinishNow()
                throw error
            }
        } onCancel: {
            Task { await analyzer.cancelAndFinishNow() }
        }
    }

    private static func legacyWords(in utterance: Utterance) async throws -> [EnglishWord] {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized,
              let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition,
              let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1) else { return [] }
        let buffer = try utterance.pcmBuffer(in: format)
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        let results = AsyncThrowingStream<[EnglishWord], Error> { stream in
            let task = recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    stream.yield(result.bestTranscription.segments.map {
                        EnglishWord(text: $0.substring, start: $0.timestamp, end: $0.timestamp + $0.duration,
                                    confidence: Double($0.confidence))
                    })
                    stream.finish()
                } else if let error { stream.finish(throwing: error) }
            }
            stream.onTermination = { _ in task.cancel() }
            request.append(buffer)
            request.endAudio()
        }
        for try await words in results { return words }
        return []
    }
}
