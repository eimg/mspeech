import SwiftUI
import UIKit

struct SheetCloseItem: ToolbarContent {
    let identifier: String
    var label: LocalizedStringKey = "Close"
    var placement: ToolbarItemPlacement = .cancellationAction
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: placement) {
            if #available(iOS 26, *) {
                Button(role: .close, action: action)
                    .accessibilityLabel(Text(label))
                    .accessibilityIdentifier(identifier)
            } else {
                Button(action: action) { Label(label, systemImage: "xmark") }
                    .accessibilityIdentifier(identifier)
            }
        }
    }
}

/// Reuse the same page when opened directly or pushed inside the speech menu.
struct SpeechMenuPage<Content: View>: View {
    let identifier: String
    let closeMenu: (() -> Void)?
    @ViewBuilder let content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let closeMenu {
            content().toolbar {
                SheetCloseItem(identifier: identifier, placement: .navigationBarTrailing, action: closeMenu)
            }
        } else {
            NavigationStack {
                content().toolbar { SheetCloseItem(identifier: identifier) { dismiss() } }
            }
        }
    }
}

struct AppInformation: View {
    var closeMenu: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let email = "eimg@fairwayweb.com"
    private let issues = URL(string: "https://github.com/eimg/mspeech/issues")!
    @State private var copiedEmail = false

    var body: some View {
        SpeechMenuPage(identifier: "closeInformation", closeMenu: closeMenu) {
            List {
                Section {
                    HStack(spacing: 8) {
                        Link(destination: URL(string: "mailto:" + email)!) {
                            Group {
                                if dynamicTypeSize.isAccessibilitySize {
                                    // Avoid introducing a hyphen into the displayed address.
                                    Text(verbatim: email.replacingOccurrences(of: "@", with: "@\n"))
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.5)
                                } else {
                                    Label(email, systemImage: "envelope")
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.65)
                                }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .accessibilityLabel(email)
                        .accessibilityIdentifier("supportEmail")
                        Button {
                            UIPasteboard.general.string = email
                            copiedEmail = true
                            UIAccessibility.post(notification: .announcement, argument: "Email Address Copied")
                        } label: {
                            Image(systemName: copiedEmail ? "checkmark" : "doc.on.doc")
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel(copiedEmail ? "Email Address Copied" : "Copy Email Address")
                        .accessibilityIdentifier("copySupportEmail")
                        .task(id: copiedEmail) {
                            guard copiedEmail else { return }
                            try? await Task.sleep(nanoseconds: 1_600_000_000)
                            if !Task.isCancelled { copiedEmail = false }
                        }
                    }
                    .buttonStyle(.borderless)
                    Link(destination: issues) {
                        Label("GitHub Issues", systemImage: "arrow.up.right.square")
                    }.accessibilityIdentifier("supportIssues")
                } header: {
                    Text("Support")
                } footer: {
                    Text("Anyone can read a GitHub issue.").lineSpacing(6)
                }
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
                    LabeledContent("Version", value: version)
                        .accessibilityIdentifier("appVersion")
                }
            }.accessibilityIdentifier("informationList")
                .navigationTitle("MSpeech").navigationBarTitleDisplayMode(.inline)
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "–") (\(info?["CFBundleVersion"] as? String ?? "–"))"
    }
}

struct ModelsView: View {
    @ObservedObject var session: RecordingSession
    var closeMenu: (() -> Void)? = nil

    var body: some View {
        SpeechMenuPage(identifier: "closeModels", closeMenu: closeMenu) {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("Freococo").font(.headline)
                            Spacer()
                            Text("Included").font(.subheadline).foregroundStyle(.secondary)
                        }
                        ModelSource(repository: "freococo/myanmar_asr")
                        Text("Live dictation").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 5)
                    ModelDownloadRow(speechSession: session, assets: .raj)
                    ModelDownloadRow(speechSession: session, assets: .nara)
                } header: {
                    Text("Speech Recognition")
                } footer: {
                    Text("Try a downloaded model on any note with a saved recording. With a model installed, MSpeech also keeps your latest short, single-section dictation in memory.")
                }
                Section {
                    ModelDownloadRow(speechSession: nil, assets: .english)
                } header: {
                    Text("Translation")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("New downloads use 266 MB from GitHub and expand to 424 MB. MSpeech and MBoard share this English model. Downloading or removing it affects both apps.")
                        if #available(iOS 18, *) {
                            Text("For other languages, Apple Translation uses the English result. iOS manages language downloads.")
                        }
                    }
                }
            }
            .accessibilityIdentifier("modelsList")
            .navigationTitle("Models")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct ModelSource: View {
    let repository: String

    var body: some View {
        Link(destination: URL(string: "https://huggingface.co/\(repository)")!) {
            Text(verbatim: repository)
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the model on Hugging Face")
    }
}

private struct ModelDownloadRow: View {
    let speechSession: RecordingSession?
    @ObservedObject var assets: ModelAssets
    @State private var confirmingRemoval = false
    @State private var removalState: ModelAssets.State?

    private var title: String {
        speechSession == nil ? "Burmese → English" : assets.pack.model.name
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    Text(verbatim: title).font(.headline).fixedSize()
                    Spacer(minLength: 0)
                    action.fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: title).font(.headline)
                    action
                }
            }
            ModelSource(repository: assets.pack.model.repositoryID)
            HStack(spacing: 8) {
                Text(verbatim: assets.pack.sizeLabel).font(.subheadline).foregroundStyle(.secondary)
                if assets.pack.model == .raj {
                    Text("Recommended")
                        .font(.caption.weight(.medium)).foregroundStyle(.tint)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.tint.opacity(0.1), in: Capsule())
                }
            }
            if let failure = assets.removalFailure {
                Text(verbatim: failure).font(.footnote).foregroundStyle(.secondary)
            }
            switch assets.state {
            case .downloading, .paused, .checking, .failed:
                ModelDownloadStatus(assets: assets).padding(.top, 6)
            case .ready, .absent: EmptyView()
            }
        }
        .padding(.vertical, 5)
        .buttonStyle(.borderless)
        .alert("Remove \(title)?", isPresented: $confirmingRemoval, presenting: removalState) { expected in
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) {
                assets.remove(ifStill: expected)
                if assets.state == .absent { speechSession?.modelRemoved(assets.pack.model) }
            }
        } message: { expected in
            if speechSession == nil && expected == .ready {
                Text("This also removes the offline model for MBoard. Saved translations stay with your notes.")
            } else {
                Text("You can download this model again.")
            }
        }
    }

    @ViewBuilder private var action: some View {
        switch assets.state {
        case .absent:
            Button("Download") { assets.download() }
                .buttonStyle(.bordered).buttonBorderShape(.capsule)
                .controlSize(.large)
                .accessibilityIdentifier("download-" + assets.pack.key)
        case .ready, .failed:
            options
        case .downloading, .paused, .checking:
            EmptyView()
        }
    }

    private var options: some View {
        Menu {
            Button(role: .destructive) {
                removalState = assets.state
                confirmingRemoval = true
            } label: {
                Label(assets.state == .ready ? "Remove Model" : "Remove Download", systemImage: "trash")
            }
            .accessibilityIdentifier("remove-" + assets.pack.key)
        } label: {
            Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel("Options for \(title)")
        .accessibilityIdentifier("options-" + assets.pack.key)
    }
}

struct ModelDownloadStatus: View {
    @ObservedObject var assets: ModelAssets

    var body: some View {
        switch assets.state {
        case .absent:
            Button("Download · \(assets.pack.sizeLabel)") { assets.download() }
                .buttonStyle(.borderless).accessibilityIdentifier("download-" + assets.pack.key)
        case .downloading, .paused:
            let megabytes = Double(assets.downloadedBytes) / 1_000_000
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: assets.progress) {
                    Text(assets.state == .paused ? "Paused" : "Downloading…")
                }
                Text("\(megabytes, format: .number.precision(.fractionLength(0...1))) of \(assets.pack.sizeLabel) · \(Int(assets.progress * 100))%")
                    .monospacedDigit().foregroundStyle(.secondary)
                    .accessibilityIdentifier("progress-" + assets.pack.key)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 20) { transferButtons }.fixedSize()
                    VStack(alignment: .leading) { transferButtons }
                }
            }
            .font(.subheadline).buttonStyle(.borderless)
        case .checking:
            ProgressView("Checking model…").controlSize(.small)
        case .failed(let reason):
            Text(reason).font(.footnote).foregroundStyle(.secondary)
            Button("Retry Download") { assets.download() }.buttonStyle(.borderless)
        case .ready:
            EmptyView()
        }
    }

    @ViewBuilder private var transferButtons: some View {
        let paused = assets.state == .paused
        Button {
            if paused { assets.resumeDownload() } else { assets.pauseDownload() }
        } label: {
            Text(paused ? "Resume Download" : "Pause").frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityIdentifier((paused ? "resume-" : "pause-") + assets.pack.key)
        Button(role: .destructive) {
            assets.cancelDownload()
        } label: {
            Text("Cancel Download").frame(minHeight: 44)
        }
        .accessibilityIdentifier("cancel-" + assets.pack.key)
    }
}

struct CreditsView: View {
    var body: some View {
        List {
            Section("Burmese Speech Recognition") {
                Link("freococo · Myanmar ASR", destination: URL(string: "https://huggingface.co/freococo/myanmar_asr")!)
                Link("thura2 · ONNX Model and Vocabulary", destination: URL(string: "https://huggingface.co/thura2/freococo-myanmar-asr-onnx")!)
                license("Apache License 2.0", "Model-LICENSE")
            }
            Section("Burmese to English Translation") {
                Link("freococo · MyanmarTranslator 210M Pro", destination: URL(string: "https://huggingface.co/freococo/MyanmarTranslator-210M-Pro")!)
                Link("MBoard · 10-bit translation download", destination: URL(string: "https://github.com/eimg/mboard/releases/tag/translation-v1")!)
                license("Translation model · Apache 2.0", "Model-LICENSE")
                license("SentencePiece · Licenses", "SentencePiece-LICENSE")
            }
            Section("Burmese–English Refinement") {
                Link("Aung Zay Thant · Raj 0.6B", destination: URL(string: "https://huggingface.co/aungzaythant/Raj-0.6B")!)
                license("Raj · Model Notice", "Raj-NOTICE")
                license("llama.cpp and ggml · Licenses", "RajRuntime-LICENSE")
            }
            Section("On-Device Runtime") {
                Link("Microsoft · ONNX Runtime 1.24.2", destination: URL(string: "https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2")!)
                license("Microsoft · MIT License", "Runtime-LICENSE")
                license("Third-Party Runtime Notices", "Runtime-Notices")
            }
            Section("Read Aloud") {
                Link("Nara Mini v1 · Nara contributors", destination: ReadingVoicesView.source)
                license("Nara Mini and CMUdict · Notices and licenses", "NaraMini")
                license("MBoard · MIT License", "MBoard-LICENSE")
            }
            Section("Nara SAR") {
                Link("Nara · Nara SAR", destination: URL(string: "https://huggingface.co/YeeNyunn/nara-sar")!)
                license("Nara and Meta · Notices and licenses", "Nara-NOTICE")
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
        if ext == "md" { view.dataDetectorTypes = .link }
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
