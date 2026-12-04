import SwiftUI
import UIKit

@main
struct BurmeseSpeechApp: App {
    @StateObject private var session = RecordingSession()
    var body: some Scene { WindowGroup { DictationView(session: session) } }
}

private struct DictationView: View {
    @ObservedObject var session: RecordingSession
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var raw = false
    @State private var copied = false
    private let ink = Color(red: 0.04, green: 0.38, blue: 0.34)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("အသံမှ စာသို့").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text("Offline Burmese dictation").foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text("Record a short phrase").font(.title3.bold())
                    Text("Speak for up to 20 seconds. Tap Stop to see your transcript.")
                        .foregroundStyle(.secondary)
                    Button {
                        if case .recording = session.phase { session.stop() }
                        else { Task { await session.record() } }
                    } label: {
                        Group {
                            switch session.phase {
                            case .ready: Label("Record", systemImage: "mic.fill")
                            case .recording(let start):
                                HStack { Image(systemName: "stop.fill"); Text("Stop"); Text(start, style: .timer).monospacedDigit().fixedSize() }
                            case .requesting: Text("Opening microphone…")
                            case .transcribing: HStack { ProgressView().tint(.white); Text("Transcribing…") }
                            }
                        }.frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .accessibilityIdentifier("record")
                    .buttonStyle(.borderedProminent).tint(recording ? .red : ink)
                    .disabled(session.phase == .transcribing || session.phase == .requesting)
                    Button { session.sample() } label: { Label("Try sample recording", systemImage: "waveform") }
                        .accessibilityIdentifier("sample").disabled(session.phase != .ready)
                    if let error = session.error {
                        Text(error).font(.callout).foregroundStyle(.red)
                        if session.needsSettings {
                            Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                        }
                    }
                }.card()
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Transcript").font(.title3.bold())
                        Spacer()
                        if let result = session.result {
                            Button {
                                UIPasteboard.general.string = raw ? result.raw : result.text
                                copied = true
                            } label: { Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") }
                        }
                    }
                    if let result = session.result {
                        Toggle("Show raw syllables", isOn: $raw)
                            .accessibilityIdentifier("rawSpacing")
                        Text(raw ? result.raw : result.text).font(.title3).lineSpacing(7)
                            .textSelection(.enabled).id(raw).accessibilityIdentifier("transcript")
                        if let timing = session.timing { Text(timing).font(.footnote).foregroundStyle(.secondary) }
                    } else {
                        Text("Your Burmese text will appear here.").foregroundStyle(.secondary)
                    }
                }.card()
            }.padding(20).frame(maxWidth: 600)
        }.frame(maxWidth: .infinity)
        .background(Color(uiColor: .systemGroupedBackground)).tint(ink)
        .onChange(of: scenePhase) { if $0 == .background { session.backgrounded() } }
        .onChange(of: session.phase) { _ in copied = false }
        .onChange(of: raw) { _ in copied = false }
    }

    private var recording: Bool { if case .recording = session.phase { return true }; return false }
}

private extension View {
    func card() -> some View {
        frame(maxWidth: .infinity, alignment: .leading).padding(20)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}
