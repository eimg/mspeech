import Foundation

struct SavedTranscript: Identifiable, Codable, Equatable {
    let id: UUID
    let created: Date
    let text: String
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
