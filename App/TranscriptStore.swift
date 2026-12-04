import Foundation

struct SavedTranscript: Identifiable, Codable, Equatable {
    let id: UUID
    let created: Date
    let text: String
}

// Older builds stored an optional alternate. Keep the text the user selected when
// decoding those entries. New writes use the ordinary id, date and text schema.
extension SavedTranscript {
    private enum LegacyKeys: String, CodingKey { case mixedText, usesEnglishMix }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        let original = try fields.decode(String.self, forKey: .text)
        let selected = try legacy.decodeIfPresent(Bool.self, forKey: .usesEnglishMix) == true
        let alternate = selected ? try legacy.decodeIfPresent(String.self, forKey: .mixedText) : nil
        self.init(id: try fields.decode(UUID.self, forKey: .id),
                  created: try fields.decode(Date.self, forKey: .created),
                  text: alternate ?? original)
    }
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
