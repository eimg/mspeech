import AVFoundation
import XCTest
@testable import BurmeseSpeech

final class SpeechTests: XCTestCase {
    @MainActor func testPhraseEndsOnPauseAndSavesOnlyTextAcrossLaunches() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        let session = RecordingSession(store: store)
        let bundle = Bundle(for: Self.self)
        let audio = try AVAudioFile(forReading: XCTUnwrap(bundle.url(forResource: "example", withExtension: "mp3")))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: UInt32(audio.length)))
        try audio.read(into: buffer)
        // A 48 kHz route exercises the same downsampling path used by the phone microphone.
        let recorded = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength))
        var hardwareSamples = recorded.flatMap { [$0, $0, $0] }
        hardwareSamples.append(contentsOf: repeatElement(0, count: 48_000 * 2))
        let capture = SpeechCapture(rate: 48_000)
        var endpoints = 0
        hardwareSamples.withUnsafeBufferPointer { samples in
            for offset in stride(from: 0, to: samples.count, by: 1024) {
                if capture.append(samples.baseAddress! + offset, count: min(1024, samples.count - offset)) { endpoints += 1 }
            }
        }
        XCTAssertEqual(endpoints, 1)
        await session.recognize(try XCTUnwrap(capture.finish()))
        let first = try XCTUnwrap(session.entries.first, session.message ?? "")
        XCTAssertTrue(first.text.utf8.starts(with: "စစ်ကောင်စီ".utf8), first.text)
        XCTAssertNil(session.unsaved)
        let restored = RecordingSession(store: store)
        XCTAssertEqual(restored.entries, [first])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["transcripts.json"])
        restored.delete(first)
        XCTAssertEqual(try store.load(), [])
    }

    @MainActor func testHistoryGroupsByLocalDayAndDeletesOnlyTheSelectedEntry() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Yangon"))
        let midnight = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 4)))
        func entry(_ seconds: TimeInterval) -> SavedTranscript {
            SavedTranscript(id: UUID(), created: midnight.addingTimeInterval(seconds), text: "တူညီသောစာ")
        }
        let before = entry(-1), first = entry(0), later = entry(60)
        let store = TranscriptStore(directory: directory)
        try store.save([first, before, later])
        let session = RecordingSession(store: store)
        XCTAssertEqual(TranscriptDay.grouped(session.entries, calendar: calendar).map(\.entries), [[later, first], [before]])
        session.delete(first)
        XCTAssertEqual(Set(try store.load().map(\.id)), Set([before.id, later.id]))
        session.delete(before)
        XCTAssertEqual(TranscriptDay.grouped(try store.load(), calendar: calendar).map(\.entries), [[later]])
    }

    func testSilenceProducesNoRecording() {
        let capture = SpeechCapture(rate: 16_000)
        let silence = Array(repeating: Float.zero, count: 16_000)
        for second in 1...7 {
            let endsHere = silence.withUnsafeBufferPointer { capture.append($0.baseAddress!, count: $0.count) }
            XCTAssertEqual(endsHere, second == 6)
        }
        XCTAssertNil(capture.finish())
    }
}
