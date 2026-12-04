import SwiftUI
import UIKit

struct AppInformation: View {
    @Environment(\.dismiss) private var dismiss
    private let email = "eimg@fairwayweb.com"
    private let issues = URL(string: "https://github.com/eimg/MSpeech/issues")!
    @State private var copiedEmail = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        BundledDocument(name: "PRIVACY", ext: "md", title: "ကိုယ်ရေးအချက်အလက် မူဝါဒ")
                    } label: {
                        Label("ကိုယ်ရေးအချက်အလက် မူဝါဒ", systemImage: "hand.raised")
                    }.accessibilityIdentifier("privacyPolicy")
                    NavigationLink {
                        CreditsView()
                    } label: {
                        Label("ဖန်တီးသူများနှင့် လိုင်စင်များ", systemImage: "doc.text")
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
                        Label(copiedEmail ? "ကူးယူပြီးပါပြီ" : "အီးမေးလ်လိပ်စာ ကူးယူရန်",
                              systemImage: copiedEmail ? "checkmark" : "doc.on.doc")
                    }
                    Link(destination: issues) {
                        Label("GitHub Issues", systemImage: "arrow.up.right.square")
                    }.accessibilityIdentifier("supportIssues")
                } header: {
                    Text("အကူအညီ")
                } footer: {
                    Text("GitHub တွင် တင်သည့် အကြောင်းအရာကို အများမြင်နိုင်ပါသည်။ သီးသန့်ဆက်သွယ်ရန် အီးမေးလ်ပို့ပါ။").lineSpacing(6)
                }
                Section {
                    LabeledContent("ဗားရှင်း", value: version)
                }
            }.navigationTitle("MSpeech အကြောင်း").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("ပိတ်ရန်") { dismiss() }.accessibilityIdentifier("closeInformation")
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
            Section("အသံမှတ်သားစနစ်") {
                Link("freococo · Myanmar ASR", destination: URL(string: "https://huggingface.co/freococo/myanmar_asr")!)
                Link("thura2 · ONNX မော်ဒယ်နှင့် ဝေါဟာရစာရင်း", destination: URL(string: "https://huggingface.co/thura2/freococo-myanmar-asr-onnx")!)
                license("Apache License 2.0", "Model-LICENSE")
            }
            Section("စက်ပေါ်တွင် အသုံးပြုသော ဆော့ဖ်ဝဲ") {
                Link("Microsoft · ONNX Runtime 1.24.2", destination: URL(string: "https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2")!)
                license("Microsoft · MIT License", "Runtime-LICENSE")
                license("အခြားပါဝင်သည့် ဆော့ဖ်ဝဲ လိုင်စင်များ", "Runtime-Notices")
            }
            Section("အက်ပ် အမှတ်တံဆိပ်") {
                Link("MBoard contributors · MBoard", destination: URL(string: "https://github.com/eimg/mboard")!)
                license("MBoard · MIT License", "MBoard-LICENSE")
            }
        }.navigationTitle("ဖန်တီးသူများနှင့် လိုင်စင်များ").navigationBarTitleDisplayMode(.inline)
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
        let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "စာတမ်းကို ဖွင့်၍ မရပါ။"
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = ext == "md" ? fontSize * 0.55 : 3
        let body: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: fontSize), .foregroundColor: UIColor.label, .paragraphStyle: paragraph]
        if ext == "md" {
            let result = NSMutableAttributedString()
            for block in text.components(separatedBy: "\n\n") {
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
