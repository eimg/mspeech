import SwiftUI
import UIKit

struct AppInformation: View {
    @ObservedObject var session: RecordingSession
    @State private var confirmingClear = false
    @State private var clearFailed = false
    @Environment(\.dismiss) private var dismiss
    private let email = "eimg@fairwayweb.com"
    private let issues = URL(string: "https://github.com/eimg/mspeech/issues")!
    @State private var copiedEmail = false
    @ScaledMetric(relativeTo: .body) private var instructionLineSpacing: CGFloat = 10

    var body: some View {
        NavigationStack {
            List {
                Section("Speech models") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Freococo").font(.headline)
                        Text(verbatim: "freococo/myanmar_asr").font(.subheadline).foregroundStyle(.secondary)
                        Text("Included · Live dictation").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    OptionalModelRow(session: session, assets: .raj)
                    OptionalModelRow(session: session, assets: .nara)
                }
                Section {
                    Text("MBoard တွင် အသံဖြင့် စာရေးရန် MBoard ဗားရှင်း 0.2.0 နှင့်အထက် လိုအပ်ပြီး Full Access ပေးထားရန်လည်း လိုအပ်ပါသည်။ ပင်မစာမျက်နှာရှိ “MBoard တွင် အသံဖြင့် စာရိုက်ရန်” ကို နှိပ်လိုက်လျှင် MBoard တွင် အသံဖြင့် စာရေးနိုင်ပါသည်။")
                        .font(.body)
                        .lineSpacing(instructionLineSpacing)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, instructionLineSpacing / 2)
                    GetMBoardLink()
                } header: {
                    Text("Using MBoard")
                }
                if #available(iOS 18, *), UIDevice.current.userInterfaceIdiom == .phone {
                    Section {
                        NavigationLink {
                            BackTapGuide()
                        } label: {
                            Label(BackTapGuide.title, systemImage: "iphone.gen3")
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.vertical, instructionLineSpacing / 2)
                        }
                        .accessibilityIdentifier("backTapGuide")
                    }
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

private struct BackTapGuide: View {
    static let title = "အသံဖြင့် အမြန်စာရေးရန်"
    @ScaledMetric(relativeTo: .body) private var lineSpacing: CGFloat = 10

    var body: some View {
        List {
            step("အကြိုပြင်ဆင်ခြင်း",
                 "MSpeech ပင်မစာမျက်နှာရှိ “တို့ပြီး ပြောပါ” ကို နှိပ်၍ အသံဖြင့် စာရေးကြည့်ပါ။ မိုက်ခရိုဖုန်း အသုံးပြုခွင့် တောင်းလျှင် ခွင့်ပြုပေးပါ။ MBoard မရှိသေးပါက ရှေ့စာမျက်နှာရှိ “MBoard ရယူရန်” ကို နှိပ်ပါ။ Back Tap အတွက် MBoard ဗားရှင်း 0.2.2 နှင့်အထက် လိုအပ်ပါသည်။ MBoard အတွက် Allow Full Access နှင့် MSpeech အတွက် Live Activities ကို ဖွင့်ထားပါ။")
            step("Shortcut ပြင်ဆင်ခြင်း",
                 "Shortcuts အက်ပ်ကို ဖွင့်ပြီး + ကို နှိပ်ပါ။ MSpeech ကို ရှာပြီး Dictate with MBoard ကို ရွေးပါ။ Shortcut ကို Dictate with MBoard ဟု အမည်ပေး၍ သိမ်းပါ။")
            step("အသံဖြင့် အမြန်ရေးရန်",
                 "Settings → Accessibility → Touch → Back Tap သို့ သွားပါ။ Double Tap ကို နှိပ်ပြီး Shortcuts ထဲမှ Dictate with MBoard ကို ရွေးပါ။")
            step("စကားပြော၍ စာထည့်ရန်",
                 "စာရေးမည့်နေရာတွင် MBoard ကီးဘုတ်ကို ဖွင့်ထားပြီး iPhone ၏ ကျောဘက်ကို နှစ်ချက်တို့ပါ။ ဖုန်းတုန်သည့်အခါ သို့မဟုတ် MBoard ကီးဘုတ်တွင် “နားထောင်နေသည်…” ဟု ပေါ်လာသည့်အခါ စပြောပါ။")
            step("ဆက်ပြောရန်နှင့် မိုက်ပိတ်ရန်",
                 "ခဏရပ်လိုက်လျှင် ပြောထားသည့်စာကို ထည့်ပေးပါမည်။ စာဝင်လာပြီးနောက် ဆက်ပြောနိုင်ပါသည်။ မိုက်ပိတ်ရန် iPhone ၏ ကျောဘက်ကို နှစ်ချက် ထပ်တို့ပါ။")
        }
        .navigationTitle(Self.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ heading: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: lineSpacing) {
            Text(heading).font(.headline).accessibilityAddTraits(.isHeader)
            Text(detail).font(.body).foregroundStyle(.secondary)
        }
        .lineSpacing(lineSpacing)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, lineSpacing)
    }
}

private struct OptionalModelRow: View {
    @ObservedObject var session: RecordingSession
    @ObservedObject var assets: ModelAssets
    @State private var confirmingRemoval = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { modelHeading }
                    VStack(alignment: .leading, spacing: 4) { modelHeading }
                }
                Text(verbatim: assets.pack.model.repositoryID)
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    Text(assets.pack.downloadBytes, format: .byteCount(style: .decimal, allowedUnits: [.mb]))
                        .font(.subheadline).foregroundStyle(.secondary)
                    if assets.state == .absent {
                        Spacer(minLength: 4)
                        Button("Download") { assets.download() }
                            .accessibilityIdentifier("download-" + assets.pack.key)
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                    }
                }
            }
            .padding(.vertical, 4)

            switch assets.state {
            case .absent:
                EmptyView()
            case .downloading:
                ProgressView(value: assets.progress) { Text("Downloading…") }
                    currentValueLabel: { Text(assets.progress, format: .percent.precision(.fractionLength(0))) }
                Button("Cancel Download", role: .cancel) { assets.remove() }
                    .accessibilityIdentifier("cancel-" + assets.pack.key)
            case .checking:
                ProgressView("Checking model…")
            case .failed(let reason):
                Text(reason).font(.footnote).foregroundStyle(.secondary)
                Button("Retry Download") { assets.download() }
                Button("Remove Download", role: .destructive) { confirmingRemoval = true }
            case .ready:
                Toggle("Enable model", isOn: Binding(get: { assets.enabled }, set: { enabled in
                    assets.setEnabled(enabled)
                    if !enabled { session.disabled(assets.pack.model) }
                }))
                Button("Remove model", role: .destructive) { confirmingRemoval = true }
            }
        }.buttonStyle(.borderless)
        .alert("Remove \(assets.pack.model.name)?", isPresented: $confirmingRemoval) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) {
                let wasEnabled = assets.enabled
                assets.remove()
                if wasEnabled { session.disabled(assets.pack.model) }
            }
        } message: {
            Text("You can download this model again.")
        }
    }

    @ViewBuilder private var modelHeading: some View {
        Text(verbatim: assets.pack.model.name).font(.headline)
        if assets.pack.model == .raj {
            Text("Recommended")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tint)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(.tint.opacity(0.12), in: Capsule())
        }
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
