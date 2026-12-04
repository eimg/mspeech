import AVFoundation
import XCTest
import SwiftUI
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
        session.listen(to: capture)
        func feed(_ range: Range<Int>) {
            hardwareSamples.withUnsafeBufferPointer { samples in
                for offset in stride(from: range.lowerBound, to: range.upperBound, by: 1024) {
                    if capture.append(samples.baseAddress! + offset, count: min(1024, range.upperBound - offset)) { endpoints += 1 }
                }
            }
        }
        let midpoint = 72_000
        feed(0..<midpoint)
        let previewDeadline = ContinuousClock.now.advanced(by: .seconds(12))
        while !session.draft.hasPrefix("စစ်ကောင်စီ") && ContinuousClock.now < previewDeadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(session.phase, .recording)
        let partial = session.draft
        XCTAssertTrue(partial.hasPrefix("စစ်ကောင်စီ"), partial)
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertNil(capture.nextPreview(), "Skip repeat inference until more voice arrives.")
        feed(midpoint..<hardwareSamples.count)
        XCTAssertEqual(endpoints, 1)
        session.stop()
        XCTAssertEqual(session.draft, partial)
        session.stop()
        let finalDeadline = ContinuousClock.now.advanced(by: .seconds(12))
        while session.phase != .ready && ContinuousClock.now < finalDeadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(session.draft.isEmpty)
        XCTAssertEqual(session.entries.count, 1)
        let first = try XCTUnwrap(session.entries.first, session.message ?? "")
        XCTAssertTrue(first.text.utf8.starts(with: "စစ်ကောင်စီ".utf8), first.text)
        XCTAssertGreaterThan(first.text.count, partial.count)
        XCTAssertNil(session.unsaved)
        let restored = RecordingSession(store: store)
        XCTAssertEqual(restored.entries, [first])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["transcripts.json"])
        restored.delete(first)
        XCTAssertEqual(try store.load(), [])
    }

    @MainActor func testDraftRevealsWholeSyllablesAndReplacesPendingCorrections() async throws {
        let session = RecordingSession(store: TranscriptStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)))
        var updates: [String] = []
        let subscription = session.$draft.dropFirst().sink { updates.append($0) }
        defer { subscription.cancel() }
        session.showPreview(["မြန်", "မာ", "စာ"], progressively: true)
        XCTAssertEqual(session.draft, "မြန်")
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while updates.count < 3 && ContinuousClock.now < deadline { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertEqual(updates, ["မြန်", "မြန်မာ", "မြန်မာစာ"])

        session.showPreview(["မြန်", "မာ", "စကား", "ပြော", "မယ်"], progressively: true)
        XCTAssertEqual(session.draft, "မြန်မာစကားပြော")
        session.showPreview(["မြန်", "မာ"], progressively: true)
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(session.draft, "မြန်မာ")
        session.showPreview(["မြန်", "မာ", "စာ", "ရေး", "မယ်"], progressively: false)
        XCTAssertEqual(session.draft, "မြန်မာစာရေးမယ်")
    }

    func testEnglishMixUsesDistinctiveFullFormsAndPreservesSurroundingText() {
        XCTAssertEqual(EnglishMix.suggestion(for: "ဒီနေ့ဇင်မီးတိန်မှာတွေ့မယ်။"), "ဒီနေ့ Zoom meeting မှာတွေ့မယ်။")
        XCTAssertEqual(EnglishMix.suggestion(for: "ဇူးမ်မီတင်။"), "Zoom meeting။")
        XCTAssertEqual(EnglishMix.suggestion(for: "ဖေ့စ်ဘွတ်ခ်မှာဗီဒီယိုတင်မယ်။"), "Facebook မှာ video တင်မယ်။")
        XCTAssertEqual(EnglishMix.suggestion(for: "  အီးမေးလ် ပို့ပါ။"), "  email ပို့ပါ။")
        XCTAssertEqual(EnglishMix.suggestion(for: "ဂူဂယ်ဝိုင်ဖိုင်"), "Google Wi-Fi")
        XCTAssertNil(EnglishMix.suggestion(for: "စစ် ပါ ဇင် ဖေစပါ"))
        XCTAssertNil(EnglishMix.suggestion(for: "ဇင်မီးတိန်း"))
        XCTAssertNil(EnglishMix.suggestion(for: "ယူကျုပ်"))
        XCTAssertNil(EnglishMix.suggestion(for: "မင်္ဂလာပါ။ နေကောင်းလား။"))
    }

    @MainActor func testLegacyTranscriptCanChooseEitherVersionAcrossLaunches() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = TranscriptStore(directory: directory)
        let id = UUID()
        let old = [["id": id.uuidString, "created": 12, "text": "ကွန်ပျူတာဝယ်မယ်"]] as [[String: Any]]
        try JSONSerialization.data(withJSONObject: old).write(to: store.file)
        let session = RecordingSession(store: store)
        let original = try XCTUnwrap(session.entries.first)
        XCTAssertEqual(original.displayedText, "ကွန်ပျူတာဝယ်မယ်")
        session.toggleEnglishMix(for: original)
        let restored = RecordingSession(store: store)
        let mixed = try XCTUnwrap(restored.entries.first)
        XCTAssertEqual(restored.entries.count, 1)
        XCTAssertEqual(mixed.id, original.id)
        XCTAssertEqual(mixed.created, original.created)
        XCTAssertEqual(mixed.text, original.text)
        XCTAssertEqual(mixed.displayedText, "computer ဝယ်မယ်")
        restored.toggleEnglishMix(for: mixed)
        XCTAssertEqual(try store.load().first?.displayedText, original.text)
    }

    @MainActor func testClearHistoryRemovesEverySavedResultAcrossLaunches() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptStore(directory: directory)
        try store.save(["မြန်မာစာ", "မင်္ဂလာပါ"].map { SavedTranscript(id: UUID(), created: Date(), text: $0) })
        let session = RecordingSession(store: store)
        try session.clearHistory()
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertTrue(RecordingSession(store: store).entries.isEmpty)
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

    func testMeterKeepsTheLoudestBufferBetweenUpdatesAndResetsOnRead() {
        let capture = SpeechCapture(rate: 16_000)
        func append(amplitude: Float) {
            let samples = Array(repeating: amplitude, count: 256)
            samples.withUnsafeBufferPointer { _ = capture.append($0.baseAddress!, count: $0.count) }
        }
        XCTAssertEqual(capture.takeMeterLevel(), 0)
        append(amplitude: 0.01)
        let quiet = capture.takeMeterLevel()
        append(amplitude: 0.08)
        append(amplitude: 0.001)
        XCTAssertGreaterThan(capture.takeMeterLevel(), quiet)
        XCTAssertGreaterThan(quiet, 0)
        XCTAssertEqual(capture.takeMeterLevel(), 0)
        append(amplitude: 1)
        XCTAssertEqual(capture.takeMeterLevel(), 1)
    }

    @MainActor func testRecordingFeedbackHonorsReduceMotion() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        var reads = 0
        let readLevel: () -> CGFloat = {
            reads += 1
            return 0.6
        }
        let host = UIHostingController(rootView: RecordingFeedback(readLevel: readLevel, reduceMotion: true))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(reads, 0)
        host.rootView = RecordingFeedback(readLevel: readLevel, reduceMotion: false)
        let timeout = ContinuousClock.now.advanced(by: .seconds(5))
        while reads < 2 && ContinuousClock.now < timeout { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertGreaterThanOrEqual(reads, 2)
        host.rootView = RecordingFeedback(readLevel: readLevel, reduceMotion: true)
        try await Task.sleep(nanoseconds: 200_000_000)
        let stopped = reads
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(reads, stopped)
    }

    func testBriefHesitationKeepsListeningAndSpeechRestartsSilenceTimer() {
        for rate in [16_000, 48_000] {
            let capture = SpeechCapture(rate: Double(rate))
            func append(milliseconds: Int, amplitude: Float) -> Bool {
                let samples = Array(repeating: amplitude, count: rate * milliseconds / 1000)
                return samples.withUnsafeBufferPointer { capture.append($0.baseAddress!, count: $0.count) }
            }
            XCTAssertFalse(append(milliseconds: 200, amplitude: 0.08))
            XCTAssertFalse(append(milliseconds: 1500, amplitude: 0))
            XCTAssertFalse(append(milliseconds: 200, amplitude: 0.08))
            XCTAssertFalse(append(milliseconds: 1690, amplitude: 0))
            XCTAssertTrue(append(milliseconds: 10, amplitude: 0))
            XCTAssertFalse(append(milliseconds: 100, amplitude: 0))
        }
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
