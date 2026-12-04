import Foundation

struct SavedTranscript: Identifiable, Codable, Equatable {
    let id: UUID
    let created: Date
    let text: String
    var mixedText: String? = nil
    var usesEnglishMix: Bool? = nil

    var displayedText: String { usesEnglishMix == true ? mixedText ?? text : text }
    var suggestedMix: String? { mixedText ?? EnglishMix.suggestion(for: text) }
}

struct TranscriptDay: Identifiable {
    let date: Date
    let entries: [SavedTranscript]
    var id: Date { date }

    static func grouped(_ entries: [SavedTranscript], calendar: Calendar) -> [TranscriptDay] {
        let days = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.created) }
        return days.keys.sorted(by: >).map { date in
            TranscriptDay(date: date, entries: days[date, default: []].sorted { $0.created > $1.created })
        }
    }
}

struct TranscriptStore {
    let file: URL

    init(directory: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]) {
        file = directory.appendingPathComponent("transcripts.json")
    }

    func load() throws -> [SavedTranscript] {
        do { return try JSONDecoder().decode([SavedTranscript].self, from: Data(contentsOf: file)) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return [] }
    }

    func save(_ entries: [SavedTranscript]) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(entries).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
