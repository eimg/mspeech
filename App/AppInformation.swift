import SwiftUI
import UIKit

struct AppInformation: View {
    @ObservedObject var session: RecordingSession
    @State private var confirmingClear = false
    @State private var clearFailed = false
    @Environment(\.dismiss) private var dismiss
    private let email = "eimg@fairwayweb.com"
    private let issues = URL(string: "https://github.com/eimg/MSpeech/issues")!
    @State private var copiedEmail = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        BundledDocument(name: "PRIVACY", ext: "md", title: "Privacy Policy")
                    } label: {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }.accessibilityIdentifier("privacyPolicy")
                    NavigationLink {
                        CreditsView()
                    } label: {
                        Label("Credits and Licenses", systemImage: "doc.text")
                    }.accessibilityIdentifier("credits")
                }
                Section {
                    Link(destination: URL(string: "mailto:" + email)!) {
                        Label(email, systemImage: "envelope")
                    }.accessibilityIdentifier("supportEmail")
                    Button {
                        UIPasteboard.general.string = email
                        copiedEmail = true
                    } label: {
                        Label(copiedEmail ? "Email Address Copied" : "Copy Email Address",
                              systemImage: copiedEmail ? "checkmark" : "doc.on.doc")
                    }
                    Link(destination: issues) {
                        Label("GitHub Issues", systemImage: "arrow.up.right.square")
                    }.accessibilityIdentifier("supportIssues")
                } header: {
                    Text("Support")
                } footer: {
                    Text("Anyone can read a GitHub issue. For private support, use email.").lineSpacing(6)
                }
                Section("English Mix") {
                    switch session.englishState {
                    case .ready:
                        Label("Ready on this device", systemImage: "checkmark.circle")
                    case .download, .retry, .permission:
                        Button(session.englishState == .permission ? "Allow On-Device Speech Recognition" : "Set Up On-Device English") {
                            Task { await session.refreshEnglish(setUp: true) }
                        }
                        if session.englishState == .retry { Text("Setup did not finish. Check your connection and try again.") }
                        else if session.englishState == .download { Text("Apple’s English speech model needs a one-time download.") }
                    case .preparing: ProgressView("Setting up English…")
                    case .checking: ProgressView("Checking availability…")
                    case .denied:
                        Link("Manage Speech Recognition in Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                    case .unavailable: Text("On-device English recognition is unavailable on this device.")
                    }
                }
                Section {
                    Button(role: .destructive) { confirmingClear = true } label: {
                        Label("Clear History…", systemImage: "trash")
                    }
                    .disabled(session.entries.isEmpty)
                    .accessibilityIdentifier("clearHistory")
                    .alert("Clear all history?", isPresented: $confirmingClear) {
                        Button("Cancel", role: .cancel) {}
                        Button("Clear History", role: .destructive) {
                            do {
                                try session.clearHistory()
                                clearFailed = false
                            } catch { clearFailed = true }
                        }
                    } message: {
                        Text("This permanently deletes every saved transcript on this device.")
                    }
                    if clearFailed {
                        Text("History could not be cleared. Try again.").foregroundStyle(.secondary)
                    }
                }
                Section {
                    LabeledContent("Version", value: version)
                }
            }.navigationTitle("About MSpeech").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("closeInformation")
                    }
                }
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "–") (\(info?["CFBundleVersion"] as? String ?? "–"))"
    }
}

private struct CreditsView: View {
    var body: some View {
        List {
            Section("Burmese Speech Recognition") {
                Link("freococo · Myanmar ASR", destination: URL(string: "https://huggingface.co/freococo/myanmar_asr")!)
                Link("thura2 · ONNX Model and Vocabulary", destination: URL(string: "https://huggingface.co/thura2/freococo-myanmar-asr-onnx")!)
                license("Apache License 2.0", "Model-LICENSE")
            }
            Section("On-Device Runtime") {
                Link("Microsoft · ONNX Runtime 1.24.2", destination: URL(string: "https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2")!)
                license("Microsoft · MIT License", "Runtime-LICENSE")
                license("Third-Party Runtime Notices", "Runtime-Notices")
            }
            Section("App Artwork") {
                Link("MBoard contributors · MBoard", destination: URL(string: "https://github.com/eimg/mboard")!)
                license("MBoard · MIT License", "MBoard-LICENSE")
            }
        }.navigationTitle("Credits and Licenses").navigationBarTitleDisplayMode(.inline)
    }

    private func license(_ title: String, _ name: String) -> some View {
        NavigationLink(title) { BundledDocument(name: name, ext: "txt", title: title) }
    }
}

/// UIKit lays out the runtime's long third-party notice lazily as the reader scrolls.
private struct BundledDocument: View {
    let name: String
    let ext: String
    let title: String
    @ScaledMetric(relativeTo: .body) private var fontSize: CGFloat = 17

    var body: some View {
        DocumentText(name: name, ext: ext, fontSize: fontSize)
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

private struct DocumentText: UIViewRepresentable {
    let name: String
    let ext: String
    let fontSize: CGFloat
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 20, right: 16)
        view.accessibilityIdentifier = "document-" + name
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let key = "\(name)-\(fontSize)"
        guard context.coordinator.key != key else { return }
        context.coordinator.key = key
        let url = Bundle.main.url(forResource: name, withExtension: ext)
        let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "This document could not be opened."
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = ext == "md" ? fontSize * 0.55 : 3
        let body: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: fontSize), .foregroundColor: UIColor.label, .paragraphStyle: paragraph]
        if ext == "md" {
            let result = NSMutableAttributedString()
            // The public policy is bilingual. Present its English edition in the information sheet.
            let start = text.range(of: "# MSpeech Privacy Policy", options: .anchored, range: nil) ?? text.range(of: "\n# MSpeech Privacy Policy")
            let policy = start.map { String(text[$0.lowerBound...]).trimmingCharacters(in: .whitespacesAndNewlines) } ?? text
            for block in policy.components(separatedBy: "\n\n") {
                let prefix = block.hasPrefix("## ") ? 3 : block.hasPrefix("# ") ? 2 : 0
                var attributes = body
                if prefix > 0 { attributes[.font] = UIFont.boldSystemFont(ofSize: fontSize + 1) }
                result.append(NSAttributedString(string: String(block.dropFirst(prefix)) + "\n\n", attributes: attributes))
            }
            view.attributedText = result
        } else {
            view.attributedText = NSAttributedString(string: text, attributes: body)
        }
    }

    final class Coordinator { var key: String? }
    func makeCoordinator() -> Coordinator { Coordinator() }
}
