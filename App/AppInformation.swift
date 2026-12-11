import SwiftUI
import UIKit

struct SheetCloseItem: ToolbarContent {
    let identifier: String
    var label: LocalizedStringKey = "Close"
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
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

struct AppInformation: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let email = "eimg@fairwayweb.com"
    private let issues = URL(string: "https://github.com/eimg/mspeech/issues")!
    @State private var copiedEmail = false
    @ScaledMetric(relativeTo: .body) private var instructionLineSpacing: CGFloat = 10

    var body: some View {
        NavigationStack {
            List {
                Section {
                    guideLink("ကီးဘုတ်မှ တိုက်ရိုက် ဘာသာပြန်နည်း", systemImage: "character.bubble", topic: .toolbar)
                        .accessibilityIdentifier("toolbarTranslationGuide")
                    if #available(iOS 18, *), UIDevice.current.userInterfaceIdiom == .phone {
                        guideLink("Back Tap အသုံးပြု၍ အသံဖြင့်စာရေးနည်း", systemImage: "mic", topic: .dictate)
                            .accessibilityIdentifier("backTapGuide")
                        guideLink("Back Tap နှင့် ဘာသာပြန်စနစ်အသုံးပြုနည်း", systemImage: "translate", topic: .translate)
                            .accessibilityIdentifier("backTapTranslationGuide")
                    } else {
                        guideLink(MBoardGuide.Topic.keyboard.rawValue, systemImage: "keyboard", topic: .keyboard)
                            .accessibilityIdentifier("mboardGuide")
                    }
                }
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
                .toolbar { SheetCloseItem(identifier: "closeInformation") { dismiss() } }
        }
    }

    private func guideLink(_ title: String, systemImage: String, topic: MBoardGuide.Topic) -> some View {
        NavigationLink {
            MBoardGuide(topic: topic)
        } label: {
            Label(title, systemImage: systemImage)
                .lineSpacing(instructionLineSpacing / 2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, instructionLineSpacing / 2)
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "–") (\(info?["CFBundleVersion"] as? String ?? "–"))"
    }
}

struct ModelsView: View {
    @ObservedObject var session: RecordingSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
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
                    Text("With a speech model downloaded, MSpeech keeps your latest recording in memory so you can try another model.")
                }
                Section {
                    ModelDownloadRow(speechSession: nil, assets: .english)
                } header: {
                    Text("Translation")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("MSpeech and MBoard share this English model. Downloading or removing it affects both apps.")
                        if #available(iOS 18, *) {
                            Text("For other languages, Apple Translation uses the English result. iOS manages language downloads.")
                        }
                    }
                }
            }
            .accessibilityIdentifier("modelsList")
            .navigationTitle("Models")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetCloseItem(identifier: "closeModels") { dismiss() } }
        }
    }
}

private struct MBoardGuide: View {
    enum Topic: String {
        case toolbar = "Translate"
        case keyboard = "MBoard တွင် အသုံးပြုရန်"
        case dictate = "Dictate with MBoard"
        case translate = "Translate with MBoard"
    }

    let topic: Topic
    @ScaledMetric(relativeTo: .body) private var lineSpacing: CGFloat = 10

    var body: some View {
        List {
            Section {
                GetMBoardLink()
            }
            if topic == .dictate || topic == .keyboard {
                Section {
                    step("အသံဖြင့်စာအမြန်ရေးရန်", Text("MBoard ကီးဘုတ်၏ မိုက်ခရိုဖုန်းကို နှိပ်၍ ပြောပါ။"))
                }
            }
            if topic == .toolbar {
                Section {
                    step("English မော်ဒယ်ကို ပြင်ဆင်ပါ",
                         Text("Menu → View Models သို့မဟုတ် MBoard → Translation တွင် English မော်ဒယ် (424 MB) ကို တစ်ကြိမ်သာ ဒေါင်းလုဒ်လုပ်ပါ။ MSpeech တွင် ရှိပြီးသားဆိုလျှင် နောက်ဆုံးဗားရှင်း MSpeech ကို တစ်ကြိမ်ဖွင့်ပါ။"))
                    step("ကီးဘုတ်မှ ဘာသာပြန်ရန်",
                         Text("မြန်မာစာကို မရွေးဘဲ စာအဆုံးတွင် တစ်ချက်တို့ပြီး MBoard ကီးဘုတ်ပေါ်ရှိ မိုက်ခရိုဖုန်းဘေးမှ Translate ကို နှိပ်ပါ။ MSpeech ဖွင့်ထားရန်၊ Allow Full Access ဖွင့်ရန်နှင့် Back Tap သတ်မှတ်ရန် မလိုပါ။"))
                    if #available(iOS 18, *) {
                        step("ဘာသာစကား ရွေးပါ",
                             Text("ကီးဘုတ်ပေါ်ရှိ ဘာသာစကားအမည်ကို နှိပ်ပြီး လိုအပ်လျှင် Download ကို နှိပ်ပါ။ ကီးဘုတ်က နောက်ဆုံး ဘာသာပြန်အောင်မြင်ခဲ့သော ဘာသာစကားကို သီးခြား မှတ်ထားပေးသည်။"))
                    }
                    step("ဘာသာပြန်ချက်ကို စစ်ဆေးပါ",
                         Text(reviewInstructions))
                }
            } else if topic == .dictate {
                Section("Back Tap") {
                    step("MBoard နှင့် ပူးတွဲအသုံးပြုရန်",
                         Text("MSpeech တွင် တစ်ကြိမ် အသံဖြင့် စာရေးကြည့်ပါ။ မိုက်ခရိုဖုန်းနှင့် Live Activities ကို ခွင့်ပြုပါ။ MBoard 0.2.2 နှင့်အထက်တွင် Allow Full Access ကို ဖွင့်ပါ။"))
                    shortcutSteps(gesture: "Double Tap")
                    step("အသုံးပြုနိုင်ပါပြီ",
                         Text("MBoard ကီးဘုတ် ဖွင့်ထားချိန်တွင် iPhone ၏ ကျောဘက်ကို နှစ်ချက်တို့ပါ။ “နားထောင်နေသည်…” ပေါ်လာလျှင် စပြောပါ။ ပိတ်ရန် နှစ်ချက် ထပ်တို့ပါ။"))
                }
            } else if #available(iOS 18, *) {
                Section(topic == .translate ? "Back Tap" : "Translate with MBoard") {
                    step("ဘာသာပြန်ရန် ပြင်ဆင်ပါ",
                         Text("Menu → View Models တွင် English မော်ဒယ် မရှိသေးလျှင် ဒေါင်းလုဒ်လုပ်ပါ။ ဤ Shortcut အတွက် MBoard 0.4.0 နှင့်အထက်တွင် Allow Full Access ကို ဖွင့်ပါ။ မိုက်ခရိုဖုန်း မလိုပါ။"))
                    step("ဘာသာစကား ရွေးပါ",
                         Text("Menu → Default Translation Language တွင် ဘာသာစကား ရွေးပါ။ English မှလွဲ၍ အခြားဘာသာစကားများအတွက် iOS 26 နှင့် သက်ဆိုင်ရာ Apple ဘာသာစကားများ လိုအပ်သည်။"))
                    if topic == .translate {
                        shortcutSteps(gesture: "Triple Tap")
                    }
                    step("စာကို ဘာသာပြန်ရန်",
                         Text("အသံဖြင့် စာရေးနေပါက အရင်ပိတ်ပါ။ MBoard ကီးဘုတ် ဖွင့်ထားချိန်တွင် စာမရွေးဘဲ မြန်မာစာအဆုံးတွင် တစ်ချက်တို့ပါ။ App နှစ်ခုလုံးကို အပ်ဒိတ်လုပ်ထားလျှင် စာလုံးရေ ၂၀၀၀ အထိ ဘာသာပြန်နိုင်သည်။"))
                    step("ဘာသာပြန်ချက်ကို စစ်ဆေးပါ",
                         Text("\(translationTrigger) \(reviewInstructions)"))
                }
            }
        }
        .navigationTitle(topic.rawValue)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var reviewInstructions: String {
        "မူရင်းစာအောက်တွင် တစ်ကြောင်းခြား၍ ဘာသာပြန်ချက်ကို ထည့်ရန် “အောက်မှာထည့်ပါ” ကို နှိပ်ပါ။ မူရင်းစာတစ်ခုလုံးကို တစ်ကြိမ်တည်း ဖတ်နိုင်မှသာ “အစားထိုးပါ” ကို နှိပ်နိုင်သည်။ အစားထိုးပြီးနောက် Undo ပေါ်လာလျှင် ချက်ချင်းနှိပ်၍ မူရင်းစာကို ပြန်ယူနိုင်သည်။ မူရင်းစာကို မပြောင်းဘဲ ဘာသာပြန်ချက်ကို ကူးယူရန် ညာဘက်အပေါ်ထောင့်ရှိ စာရွက်နှစ်ရွက်ပုံကို နှိပ်ပါ။ ပိတ်ရန် ဘယ်ဘက်အပေါ်ထောင့်ရှိ × ကို နှိပ်ပါ။"
    }

    private var translationTrigger: String {
        topic == .translate ? "iPhone ၏ ကျောဘက်ကို သုံးချက်တို့ပါ။" : "Translate with MBoard ကို သုံးပါ။"
    }

    @ViewBuilder private func shortcutSteps(gesture: String) -> some View {
        let plus = Text("+").font(.title2.bold()).foregroundColor(.blue)
        step("Shortcut ထည့်ပါ",
             Text("Shortcuts App → \(plus) → MSpeech → \(topic.rawValue) ကို ရွေး၍ သိမ်းပါ။"))
        step("Back Tap Setting ထည့်ပါ",
             Text("Settings → Accessibility → Touch → Back Tap → \(gesture) တွင် \(topic.rawValue) ကို ရွေးပါ။"))
    }

    private func step(_ heading: String, _ detail: Text) -> some View {
        VStack(alignment: .leading, spacing: lineSpacing) {
            Text(heading).font(.headline).accessibilityAddTraits(.isHeader)
            detail.font(.body).foregroundStyle(.secondary)
        }
        .lineSpacing(lineSpacing)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, lineSpacing)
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

private struct CreditsView: View {
    var body: some View {
        List {
            Section("Burmese Speech Recognition") {
                Link("freococo · Myanmar ASR", destination: URL(string: "https://huggingface.co/freococo/myanmar_asr")!)
                Link("thura2 · ONNX Model and Vocabulary", destination: URL(string: "https://huggingface.co/thura2/freococo-myanmar-asr-onnx")!)
                license("Apache License 2.0", "Model-LICENSE")
            }
            Section("Burmese to English Translation") {
                Link("freococo · MyanmarTranslator 210M Pro", destination: URL(string: "https://huggingface.co/freococo/MyanmarTranslator-210M-Pro")!)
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
