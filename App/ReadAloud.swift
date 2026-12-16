import AVFoundation
import Darwin
import os
import SwiftUI
import WebKit

/// Keep scripts bundled. Only allow verified voice data from the shared folder. Stream weights to WebContent
/// without building a model-sized Data object in the app.
@MainActor private final class VoiceAssets: NSObject, WKURLSchemeHandler {
    private let folder: URL?
    init(folder: URL?) { self.folder = folder }
    private var loads = [ObjectIdentifier: Task<Void, Never>]()

    private let resources = Bundle.main

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        let key = ObjectIdentifier(task)
        loads[key] = Task {
            defer { loads[key] = nil }
            // WebKit may cancel before the first main-actor turn. Sending even
            // the response headers to a stopped scheme task raises an exception.
            guard !Task.isCancelled else { return }
            guard let url = task.request.url, url.host == "local",
                  let root = resources.url(forResource: "nara", withExtension: nil),
                  ["/index.html", "/frontend.js", "/render.js", "/pack/ort.wasm.min.js",
                   "/pack/ort-wasm-simd-threaded.mjs", "/pack/ort-wasm-simd-threaded.wasm",
                   "/pack/english.js", "/pack/rules.json", "/pack/voice.json", "/pack/encoder.onnx", "/pack/encoder.bin",
                   "/pack/decoder.onnx", "/pack/decoder.bin"].contains(url.path) else {
                task.didFailWithError(URLError(.fileDoesNotExist))
                return
            }
            let mime = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8",
                        "wasm": "application/wasm", "json": "application/json"][url.pathExtension] ?? "application/octet-stream"
            do {
                let resource: URL
                if let folder, ["/pack/voice.json", "/pack/encoder.onnx", "/pack/encoder.bin",
                                "/pack/decoder.onnx", "/pack/decoder.bin"].contains(url.path) {
                    resource = folder.appendingPathComponent(url.lastPathComponent)
                } else {
                    resource = root.appendingPathComponent(String(url.path.dropFirst()))
                }
                let file = try FileHandle(forReadingFrom: resource)
                defer { try? file.close() }
                task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                    headerFields: ["Content-Type": mime, "Access-Control-Allow-Origin": "*", "Cache-Control": "no-store"])!)
                while !Task.isCancelled {
                    guard let chunk = try file.read(upToCount: 128 * 1024) else {
                        task.didFinish()
                        return
                    }
                    task.didReceive(chunk)
                    // Give WebKit time to drain the IPC queue. Yield alone can
                    // enqueue many megabytes before the renderer takes a turn.
                    try await Task.sleep(nanoseconds: 1_000_000)
                }
            } catch {
                if !Task.isCancelled { task.didFailWithError(error) }
            }
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        loads.removeValue(forKey: ObjectIdentifier(task))?.cancel()
    }
}

@MainActor private final class SpeechRenderer: NSObject, WKNavigationDelegate {
    enum Failure: Error { case generation }
    private let page: WKWebView
    private var ready = false
    private var failed = false

    init(in host: UIView, folder: URL?) {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.setURLSchemeHandler(VoiceAssets(folder: folder), forURLScheme: "mboard-voice")
        page = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: configuration)
        super.init()
        page.navigationDelegate = self
        page.isUserInteractionEnabled = false
        page.accessibilityElementsHidden = true
        page.alpha = 0.01
        host.insertSubview(page, at: 0)
        page.load(URLRequest(url: URL(string: "mboard-voice://local/index.html")!))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        ready = true
        webView.evaluateJavaScript("void warmSpeech().catch(() => {})", completionHandler: nil)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { failed = true }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed = true }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed = true }

    struct Window {
        let pcm: Data
        let phraseEnd: Bool
        let sentenceEnd: Bool
        let renderSeconds: Double
    }

    func next(_ text: String?) async throws -> Window? {
        // A cold WebContent process can take more than five seconds just to
        // start navigating. Continue as soon as it loads, or fail on a deadline.
        let deadline = ContinuousClock.now.advanced(by: .seconds(15))
        while !ready && !failed && ContinuousClock.now < deadline {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        try Task.checkCancellation()
        guard ready, !failed else { throw Failure.generation }
        var arguments: [String: Any] = [:]
        if let text { arguments["text"] = text }
        let result = try await page.callAsyncJavaScript("return await nextSpeech(typeof text === 'string' ? text : null)",
                                                        arguments: arguments, in: nil, contentWorld: .page)
        if result is NSNull { return nil }
        guard let packet = result as? [String: Any], let encoded = packet["pcm"] as? String,
              let phraseEnd = packet["phraseEnd"] as? Bool,
              let sentenceEnd = packet["sentenceEnd"] as? Bool,
              let milliseconds = packet["milliseconds"] as? Double,
              let data = Data(base64Encoded: encoded), !data.isEmpty,
              data.count <= 110_000, data.count.isMultiple(of: 2) else { throw Failure.generation }
        return Window(pcm: data, phraseEnd: phraseEnd, sentenceEnd: sentenceEnd, renderSeconds: milliseconds / 1000)
    }

    func discardText() {
        if ready && !failed { page.evaluateJavaScript("stopSpeech()", completionHandler: nil) }
    }

    func close() {
        page.stopLoading()
        page.loadHTMLString("", baseURL: nil)
        page.removeFromSuperview()
    }
}

/// Only hand completed sentences to the player. A partial next sentence counts
/// toward the head start but stays here until its final window arrives.
private struct SpeechReserve {
    private var pcm = Data()
    var isEmpty: Bool { pcm.isEmpty }
    var conversionBytes: Int { SpeechMemory.conversion(pcmBytes: pcm.count) }
    private var readyBytes = 0
    private var renderedSeconds = 0.0
    private var audioSeconds = 0.0

    mutating func append(_ window: SpeechRenderer.Window, rate: Float, playing: Bool) -> Bool {
        pcm.append(window.pcm)
        let duration = Double(window.pcm.count) / 48_000
        audioSeconds += duration
        renderedSeconds += window.renderSeconds
        // Prefer a phrase boundary on long runs without sentence punctuation.
        // Keep a hard limit even if one model phrase is exceptionally long.
        let pending = pcm.count - readyBytes
        if window.sentenceEnd || (window.phraseEnd && pending >= 12 * 48_000) || pending >= 20 * 48_000 {
            readyBytes = pcm.count
        }
        guard readyBytes > 0 else { return false }
        if playing { return true }

        // Aim to cover two more decoder calls at the observed inference speed.
        let cost = renderedSeconds / audioSeconds * Double(rate)
        let target = min(8.5, max(3.2, 4.4 * cost + 0.8))
        return Double(pcm.count) / 48_000 >= target
    }

    mutating func take(finished: Bool) -> Data {
        let count = finished ? pcm.count : readyBytes
        readyBytes = 0
        let audio = pcm.prefix(count)
        pcm = Data(pcm.dropFirst(count))
        return audio
    }
}

/// Output only. Schedule contiguous 24 kHz mono buffers on one playback timeline.
/// Keep at most two converted buffers on the player while rendering the next.
@MainActor private final class SpeechOutput {
    private let engine = AVAudioEngine()
    private let source = AVAudioPlayerNode()
    private let pitch = AVAudioUnitTimePitch()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1)!
    private(set) var queued = 0
    var rate: Float {
        get { pitch.rate }
        set { pitch.rate = newValue }
    }

    init(rate: Float) throws {
        engine.attach(source)
        engine.attach(pitch)
        engine.connect(source, to: pitch, format: format)
        engine.connect(pitch, to: engine.mainMixerNode, format: format)
        pitch.rate = rate
        try engine.start()
    }

    func enqueue(_ data: Data, paused: Bool) throws {
        let frames = AVAudioFrameCount(data.count / 2)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0], engine.isRunning else {
            throw SpeechRenderer.Failure.generation
        }
        buffer.frameLength = frames
        data.withUnsafeBytes { bytes in
            for i in 0..<Int(frames) {
                samples[i] = Float(bytes.loadUnaligned(fromByteOffset: i*2, as: Int16.self)) / 32768
            }
        }
        queued += 1
        source.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in self?.queued -= 1 }
        }
        if !paused && !source.isPlaying { source.play() }
    }

    func setPaused(_ value: Bool) {
        if value { source.pause() }
        else if queued > 0 && engine.isRunning { source.play() }
    }

    func stop() {
        source.stop()
        engine.stop()
    }
}

@MainActor final class ReadAloud: ObservableObject {
    private var selected = ReadingVoice.selected
    @Published private(set) var status = ""
    @Published private(set) var active = false
    @Published private(set) var paused = false
    @Published private(set) var sectionProgress: String?
    @Published var rate: Float = 1 {
        didSet { output?.rate = rate }
    }
    private weak var host: UIView?
    private var renderer: SpeechRenderer?
    private var output: SpeechOutput?
    private var setup: Task<Void, Never>?
    private var idle: Task<Void, Never>?
    private var task: Task<Void, Never>?
    private var ownsSession = false
    private var interruption: NSObjectProtocol?
    private var route: NSObjectProtocol?
    private var initialOutputs = Set<String>()

    init(host: UIView) { self.host = host }

    static let limitMessage = "စာလုံးရေ ၂၀၀၀ သို့မဟုတ် 32 KiB ထက် မကျော်ရပါ။"
    static let preparing = "ခဏစောင့်ပါ..."
    static let reading = "အသံထွက်ဖတ်နေသည်"
    var isPreparing: Bool { active && !paused && status == Self.preparing }
    private var available: Int? {
        #if targetEnvironment(simulator)
        return nil
        #else
        return Int(os_proc_available_memory())
        #endif
    }

    // Let scheduled buffers finish under pressure before deciding whether
    // another allocation is safe. Never abandon a partial sentence to play it.
    private func makeRoom(for bytes: Int) async throws -> Bool {
        while true {
            try Task.checkCancellation()
            switch SpeechMemory.decision(available: available, needed: bytes, queued: output?.queued ?? 0) {
            case .proceed: return true
            case .drain: try await Task.sleep(nanoseconds: 50_000_000)
            case .stop:
                malloc_zone_pressure_relief(nil, 0)
                if SpeechMemory.decision(available: available, needed: bytes, queued: 0) == .proceed { return true }
                close("Low memory. Try again.")
                return false
            }
        }
    }

    private func releaseWhenIdle() {
        idle?.cancel()
        guard !active, renderer != nil else { return }
        idle = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            guard !Task.isCancelled, let self, !active else { return }
            renderer?.close()
            renderer = nil
            setup = nil
        }
    }

    private func prewarm() {
        guard setup == nil else { return }
        setup = Task { [weak self] in
            guard !Task.isCancelled, let self, let host else { return }
            guard (try? await makeRoom(for: SpeechMemory.renderer)) == true else { return }
            renderer = SpeechRenderer(in: host, folder: selected.folder)
            releaseWhenIdle()
        }
    }

    func start(_ text: String, current: @escaping () -> Bool) {
        guard current(), !active else { return }
        let choice = ReadingVoice.selected
        if choice != selected { close(); selected = choice }
        let parts: [String]
        do {
            parts = TranslationDraft.oversized(text) ? try TranslationDraft.sections(text, limit: 1500) : [text]
        } catch { status = Self.limitMessage; return }
        guard !parts.isEmpty else { return }
        idle?.cancel()
        active = true
        status = Self.preparing
        observeAudioChanges()
        prewarm()
        task = Task { [weak self] in
            await self?.setup?.value
            guard let self, !Task.isCancelled else { return }
            guard current(), let renderer else { close(); return }
            do {
                var index = 0
                var input: String? = parts[0]
                var reserve = SpeechReserve()
                while true {
                    while paused {
                        try await Task.sleep(nanoseconds: 20_000_000)
                    }
                    guard try await makeRoom(for: SpeechMemory.window) else { return }
                    if parts.count > 1 && input != nil {
                        sectionProgress = "\(index + 1) / \(parts.count)"
                    }
                    let window = try await renderer.next(input)
                    try Task.checkCancellation()
                    guard current() else { close(); return }
                    if let window {
                        input = nil
                        let playing = (output?.queued ?? 0) > 0
                        if !playing && !paused { status = Self.preparing }
                        guard reserve.append(window, rate: rate, playing: playing) else { continue }
                    } else if index + 1 < parts.count {
                        index += 1
                        input = parts[index]
                        continue
                    } else if reserve.isEmpty {
                        if input != nil { stop("Enter Burmese or English text."); return }
                        break
                    }
                    while (output?.queued ?? 0) >= 2 {
                        try await Task.sleep(nanoseconds: 20_000_000)
                    }
                    let conversion = reserve.conversionBytes
                    guard try await makeRoom(for: conversion + (ownsSession ? 0 : SpeechMemory.engine)) else { return }
                    guard current() else { close(); return }
                    if !ownsSession {
                        try beginSession()
                        output = try SpeechOutput(rate: rate)
                        guard try await makeRoom(for: conversion) else { return }
                    }
                    try output?.enqueue(reserve.take(finished: window == nil), paused: paused)
                    if !paused { status = Self.reading }
                    if window == nil { break }
                }
                while (output?.queued ?? 0) > 0 {
                    try await Task.sleep(nanoseconds: 20_000_000)
                }
                try Task.checkCancellation()
                stop()
            } catch {
                guard !Task.isCancelled else { return }
                close("Couldn’t play speech. Try again.")
            }
        }
    }

    private func beginSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
        try session.setActive(true)
        ownsSession = true
        // An inactive session may have missed the route change notification.
        let outputs = Set(session.currentRoute.outputs.map(\.uid))
        guard initialOutputs.isEmpty || initialOutputs.isSubset(of: outputs) else {
            throw SpeechRenderer.Failure.generation
        }
    }

    // The user can disconnect headphones during the initial render, before
    // we activate the playback session. Never let that read start on speaker.
    private func observeAudioChanges() {
        let session = AVAudioSession.sharedInstance()
        initialOutputs = Set(session.currentRoute.outputs.map(\.uid))
        let center = NotificationCenter.default
        interruption = center.addObserver(forName: AVAudioSession.interruptionNotification,
                                          object: session, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        route = center.addObserver(forName: AVAudioSession.routeChangeNotification,
                                   object: session, queue: .main) { [weak self] note in
            if note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                MainActor.assumeIsolated { self?.stop() }
            }
        }
    }

    func togglePause() {
        guard active else { return }
        paused.toggle()
        output?.setPaused(paused)
        status = paused ? "Paused" : ((output?.queued ?? 0) == 0 ? Self.preparing : Self.reading)
    }

    func close(_ message: String = "") {
        idle?.cancel()
        idle = nil
        setup?.cancel()
        setup = nil
        renderer?.close()
        renderer = nil
        stop(message)
    }

    func stop(_ message: String = "") {
        sectionProgress = nil
        task?.cancel()
        task = nil
        renderer?.discardText()
        output?.stop()
        output = nil
        if let interruption { NotificationCenter.default.removeObserver(interruption) }
        if let route { NotificationCenter.default.removeObserver(route) }
        interruption = nil
        route = nil
        initialOutputs.removeAll()
        if ownsSession { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        ownsSession = false
        active = false
        paused = false
        status = message
        releaseWhenIdle()
    }
}

/// Keep progress separate from the text so VoiceOver reads the message once.
struct SpeechPreparationLabel: View {
    var color: Color = .accentColor

    var body: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small).tint(color).accessibilityHidden(true)
            Text(ReadAloud.preparing).fontWeight(.semibold)
        }
        .foregroundStyle(color)
        .padding(.vertical, 6)
    }
}
