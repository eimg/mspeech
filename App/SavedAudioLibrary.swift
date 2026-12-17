import AVFoundation
import Combine
import UIKit

/// Reuse a verified duration only while the M4A is unchanged. This also lets
/// the list show duration without opening a new AV asset on every scroll.
struct SavedAudioFile: Equatable {
    let url: URL
    let duration: TimeInterval
    private let size: Int
    private let modified: Date

    init?(url: URL, previous: Self? = nil) {
        guard let info = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
              info.isRegularFile == true, let size = info.fileSize, size > 0,
              let modified = info.contentModificationDate else { return nil }
        if let previous, previous.url == url, previous.size == size, previous.modified == modified {
            self = previous
            return
        }
        guard let file = try? AVAudioFile(forReading: url), file.length > 0,
              file.processingFormat.sampleRate > 0 else { return nil }
        self.url = url
        self.size = size
        self.modified = modified
        duration = Double(file.length) / file.processingFormat.sampleRate
    }
}

/// Keep metadata and audio header reads off the main actor. Cancelling a
/// refresh stops the scan before the next item, including during rapid saves.
private actor SavedAudioIndex {
    private var known: [UUID: SavedAudio] = [:]

    func read(_ store: SavedAudioStore, previous: [UUID: SavedAudioFile]) throws
        -> ([SavedAudio], [UUID: SavedAudioFile]) {
        let items = try store.load(reusing: known)
        known = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        var files = [UUID: SavedAudioFile]()
        for item in items {
            try Task.checkCancellation()
            let url = try store.folder(item.id).appendingPathComponent(SavedAudioStore.audioName)
            files[item.id] = SavedAudioFile(url: url, previous: previous[item.id])
        }
        return (items, files)
    }
}

/// Foreground only. Closing the app, starting dictation or opening the keyboard
/// can interrupt a render. Only the final, playable M4A marks a request complete.
@MainActor
final class SavedAudioLibrary: ObservableObject {
    static let shared = SavedAudioLibrary()
    private let store: SavedAudioStore
    private let index = SavedAudioIndex()
    @Published private(set) var items: [SavedAudio] = []
    @Published private(set) var files: [UUID: SavedAudioFile] = [:]
    enum Failure: Equatable {
        case missingVoice(ReadingVoice)
        case generation
    }
    @Published private(set) var failures: [UUID: Failure] = [:]
    @Published private(set) var rendering: UUID?
    @Published var notice: String?
    private weak var host: UIView?
    private var work: Task<Void, Never>?
    private var scan: Task<Void, Never>?
    private var observers = Set<AnyCancellable>()
    private var priority: UUID?
    private var typing = false
    private var listening = false

    init(store: SavedAudioStore = SavedAudioStore()) {
        self.store = store
        let center = NotificationCenter.default
        center.publisher(for: UIResponder.keyboardWillShowNotification).sink { [weak self] _ in
            self?.typing = true
            self?.work?.cancel()
        }.store(in: &observers)
        center.publisher(for: UIResponder.keyboardDidHideNotification).sink { [weak self] _ in
            self?.typing = false
            self?.schedule()
        }.store(in: &observers)
        RecordingSession.shared.$phase
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.schedule() }.store(in: &observers)
        center.publisher(for: VoiceDownloads.installed).sink { [weak self] _ in
            self?.refresh()
        }.store(in: &observers)
    }

    func activate(in view: UIView?) {
        host = view
        refresh()
    }

    func deactivate() {
        host = nil
        priority = nil
        typing = false
        work?.cancel()
        scan?.cancel()
    }

    func setListening(_ value: Bool) {
        listening = value
        schedule()
    }

    func refresh() {
        scan?.cancel()
        scan = Task(priority: .utility) {
            do {
                let (items, scanned) = try await index.read(store, previous: files)
                try Task.checkCancellation()
                self.items = items
                files = scanned
                // A pack can be restored in MBoard while MSpeech is away.
                failures = failures.filter { id, problem in
                    guard scanned[id] == nil else { return false }
                    if case .missingVoice(let voice) = problem { return voice.folder == nil }
                    return true
                }
                scan = nil
                schedule()
            } catch {
                if !Task.isCancelled {
                    scan = nil
                    notice = "Couldn’t load saved audio."
                }
            }
        }
    }

    func prepare(_ id: UUID) {
        failures[id] = nil
        priority = id
        if rendering != id { work?.cancel() }
        schedule()
    }

    func cancelPriority(_ id: UUID) {
        if priority == id { priority = nil }
    }

    func delete(_ entries: [SavedAudio]) {
        scan?.cancel()
        var removed = Set<UUID>()
        for item in entries {
            cancelPriority(item.id)
            if rendering == item.id { work?.cancel() }
            do {
                try store.delete(item.id)
                removed.insert(item.id)
            } catch { notice = "Couldn’t delete saved audio." }
        }
        items.removeAll { removed.contains($0.id) }
        failures = failures.filter { !removed.contains($0.key) }
        files = files.filter { !removed.contains($0.key) }
        NotificationCenter.default.post(name: Self.deleted, object: removed)
        refresh()
    }

    static let deleted = Notification.Name("MSpeech.savedAudioDeleted")

    private func pending(_ item: SavedAudio) -> Bool { files[item.id] == nil && failures[item.id] == nil }
    var hasPendingWork: Bool { items.contains(where: pending) }

    private func schedule() {
        guard host != nil, !typing, !listening, NoteSpeech.canPlay else {
            work?.cancel()
            return
        }
        guard work == nil, scan == nil else { return }
        let preferred = priority.flatMap { id in items.first { $0.id == id && pending($0) } }
        guard let item = preferred ?? items.first(where: pending) else { return }
        let immediate = item.id == priority
        work = Task {
            defer {
                rendering = nil
                work = nil
                schedule()
            }
            do {
                if !immediate { try await Task.sleep(for: .seconds(1)) }
                try Task.checkCancellation()
                guard let host, scan == nil, self.pending(item), items.contains(where: { $0.id == item.id }) else { return }
                rendering = item.id
                let voice = item.voice.folder
                guard item.voice == .htetMyat || voice != nil else {
                    failures[item.id] = .missingVoice(item.voice)
                    return
                }
                let folder = try store.folder(item.id)
                let file = try await SavedAudioRender.generate(item, folder: folder, voice: voice, host: host)
                files[item.id] = file
                cancelPriority(item.id)
                // A scan started before publication may have missed this file.
                if scan != nil { refresh() }
            } catch {
                if !Task.isCancelled {
                    failures[item.id] = item.voice != .htetMyat && item.voice.folder == nil
                        ? .missingVoice(item.voice) : .generation
                }
            }
        }
    }
}

enum SavedAudioRender {
    /// Use a separate, silent renderer. At most one model window is copied into
    /// the scratch file at a time. No audio session or playback engine is opened.
    @MainActor static func generate(_ item: SavedAudio, folder: URL, voice: URL?, host: UIView) async throws -> SavedAudioFile {
        let source = folder.appendingPathComponent("source.wav")
        let output = folder.appendingPathComponent("preparing.m4a")
        let final = folder.appendingPathComponent(SavedAudioStore.audioName)
        func clean() {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: output)
        }
        clean()
        defer { clean() }
        try await synthesize(item.text, voice: voice, host: host, to: source)
        try Task.checkCancellation()
        try await encode(source, speed: item.speed, to: output)
        try Task.checkCancellation()
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: output.path)
        if FileManager.default.fileExists(atPath: final.path) {
            // A damaged output must not permanently block regeneration.
            _ = try FileManager.default.replaceItemAt(final, withItemAt: output, options: .usingNewMetadataOnly)
        } else {
            try FileManager.default.moveItem(at: output, to: final)
        }
        guard let file = SavedAudioFile(url: final) else { throw SpeechRenderer.Failure.generation }
        return file
    }

    @MainActor private static func synthesize(_ text: String, voice: URL?, host: UIView, to url: URL) async throws {
        let renderer = SpeechRenderer(in: host, folder: voice)
        defer { renderer.close() }
        // Cancelling the Swift task alone doesn't interrupt a WebKit inference.
        // Release that page promptly when interactive speech needs the device.
        try await withTaskCancellationHandler {
            do {
                try await writeSpeech(text, using: renderer, to: url)
            } catch {
                try Task.checkCancellation()
                throw error
            }
        } onCancel: {
            Task { @MainActor [weak renderer] in renderer?.close() }
        }
    }

    @MainActor private static func writeSpeech(_ text: String, using renderer: SpeechRenderer, to url: URL) async throws {
        try Task.checkCancellation()
        guard let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 24000,
                                         channels: 1, interleaved: true) else { throw SpeechRenderer.Failure.generation }
        let writer = try PCMWriter(format: format, url: url)
        let parts = TranslationDraft.oversized(text) ? try TranslationDraft.sections(text, limit: 1500) : [text]
        guard !parts.isEmpty else { throw SpeechRenderer.Failure.generation }
        for part in parts {
            try Task.checkCancellation()
            var input: String? = part
            while let window = try await renderer.next(input) {
                try Task.checkCancellation()
                input = nil
                try await writer.append(window.pcm)
            }
            guard input == nil else { throw SpeechRenderer.Failure.generation }
        }
        await writer.finish()
    }

    private actor PCMWriter {
        private var file: AVAudioFile?

        init(format: AVAudioFormat, url: URL) throws {
            file = try AVAudioFile(forWriting: url, settings: format.settings, commonFormat: .pcmFormatInt16, interleaved: true)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        }

        func append(_ pcm: Data) throws {
            let frames = AVAudioFrameCount(pcm.count / 2)
            guard let file, let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames),
                  let samples = buffer.int16ChannelData else { throw SpeechRenderer.Failure.generation }
            buffer.frameLength = frames
            pcm.copyBytes(to: UnsafeMutableRawBufferPointer(start: samples[0], count: pcm.count))
            try file.write(from: buffer)
        }

        func finish() { file = nil } // Finalize the WAV header before export reads it.
    }

    /// Render offline in bounded chunks so cancellation doesn't wait for a whole
    /// long note to export. The engine never connects to a hardware output.
    private static func encode(_ source: URL, speed: Float, to url: URL) async throws {
        try writeM4A(source, speed: speed, to: url)
        try Task.checkCancellation()
        guard try AVAudioPlayer(contentsOf: url).duration > 0 else { throw SpeechRenderer.Failure.generation }
    }

    private static func writeM4A(_ source: URL, speed: Float, to url: URL) throws {
        let input = try AVAudioFile(forReading: source)
        let format = input.processingFormat
        let output = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64_000
        ])
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        let block: AVAudioFrameCount = 4096
        guard input.length > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: block) else {
            throw SpeechRenderer.Failure.generation
        }
        if speed == 1 {
            while input.framePosition < input.length {
                try Task.checkCancellation()
                try input.read(into: buffer, frameCount: block)
                guard buffer.frameLength > 0 else { throw SpeechRenderer.Failure.generation }
                try output.write(from: buffer)
            }
            return
        }

        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let pitch = AVAudioUnitTimePitch()
        pitch.rate = speed
        engine.attach(player)
        engine.attach(pitch)
        engine.connect(player, to: pitch, format: format)
        engine.connect(pitch, to: engine.mainMixerNode, format: format)
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: block)
        try engine.start()
        defer { player.stop(); engine.stop() }
        player.scheduleFile(input, at: nil)
        player.play()
        // Include the time pitch unit's latency so the final syllable isn't cut off.
        var remaining = AVAudioFramePosition((Double(input.length) / Double(speed)
            + pitch.auAudioUnit.latency * format.sampleRate).rounded(.up))
        var retries = 0
        while remaining > 0 {
            try Task.checkCancellation()
            let count = AVAudioFrameCount(min(remaining, AVAudioFramePosition(block)))
            switch try engine.renderOffline(count, to: buffer) {
            case .success:
                guard buffer.frameLength > 0 else { throw SpeechRenderer.Failure.generation }
                try output.write(from: buffer)
                remaining -= AVAudioFramePosition(buffer.frameLength)
                retries = 0
            case .cannotDoInCurrentContext where retries < 8:
                retries += 1
            default:
                throw SpeechRenderer.Failure.generation
            }
        }
    }
}
