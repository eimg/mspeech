import SwiftUI
import UIKit

enum MBoardCompanion {
    private static let dictationURL = URL(string: "com.eimg.mboard.dictation-v1://")!
    @MainActor static var supportsDictation: Bool { UIApplication.shared.canOpenURL(dictationURL) }
}

struct GetMBoardLink: View {
    var body: some View {
        Link(destination: URL(string: "https://apps.apple.com/app/id6839504034")!) {
            Label("MBoard ရယူရန်", systemImage: "arrow.down.app")
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("getMBoard")
    }
}

@main
struct BurmeseSpeechApp: App {
    @StateObject private var session = RecordingSession.shared
    var body: some Scene { WindowGroup { DictationView(session: session) } }
}

private struct DictationView: View {
    @StateObject private var keyboard = KeyboardDictation.shared
    @ObservedObject var session: RecordingSession
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.timeZone) private var timeZone
    @State private var showingInformation = false
    @State private var mboardAvailable = false
    @ScaledMetric(relativeTo: .title3) private var transcriptLineSpacing: CGFloat = 12
    @ScaledMetric(relativeTo: .subheadline) private var bannerTitleLeading: CGFloat = 8
    @ScaledMetric(relativeTo: .footnote) private var bannerInstructionLeading: CGFloat = 7
    @State private var copied: UUID?
    @ScaledMetric private var markSize = 42.0
    private let blue = Color(uiColor: .systemBlue)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image("SpeechMark").resizable().aspectRatio(contentMode: .fit)
                    .frame(width: markSize, height: markSize)
                    .background(Color(red: 0, green: 0.478, blue: 1))
                    .clipShape(RoundedRectangle(cornerRadius: markSize * 0.24))
                    .accessibilityHidden(true)
                Text(verbatim: "MSpeech").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { showingInformation = true } label: {
                    Label("About MSpeech", systemImage: "info").labelStyle(.iconOnly)
                }.nativeActionButton().accessibilityIdentifier("appInformation")
                    .disabled(session.phase != .ready)
            }.padding(.horizontal, 24).padding(.vertical, 16)
            if keyboard.active {
                keyboardSessionBanner.padding(.horizontal, 20).padding(.bottom, 8)
            }
            if session.entries.isEmpty && session.unsaved == nil && !showingDictation {
                GeometryReader { geometry in
                    ScrollView {
                    VStack(spacing: 16) {
                        Spacer(minLength: 24)
                        dictationControl(compact: false)
                            .padding(.top, 34)
                        feedback
                        Spacer(minLength: 24)
                    }.frame(maxWidth: .infinity)
                    .frame(minHeight: geometry.size.height)
                    }
                }
            } else {
                if showingDictation {
                    ScrollViewReader { scroll in
                        ScrollView {
                            Text(session.draft).font(.title3).lineSpacing(transcriptLineSpacing)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 24).padding(.vertical, 12)
                                .accessibilityIdentifier("liveTranscript")
                            Color.clear.frame(height: 1).id("draftEnd").accessibilityHidden(true)
                        }
                        .onChange(of: session.draft) { _ in scroll.scrollTo("draftEnd", anchor: .bottom) }
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    history
                }
                VStack(spacing: 12) {
                    feedback
                    dictationControl(compact: true)
                }.padding(.horizontal, 24).padding(.vertical, 12)
            }
        }.frame(maxWidth: 640, maxHeight: .infinity)
        .frame(maxWidth: .infinity).tint(blue)
        .sheet(isPresented: $showingInformation) { AppInformation(session: session) }
        .onAppear { refreshMBoardAvailability() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { refreshMBoardAvailability() }
            if phase == .background {
                session.backgrounded()
                if keyboard.starting { keyboard.end() }
            }
        }
        .onChange(of: session.message) { if let text = $0 { UIAccessibility.post(notification: .announcement, argument: text) } }
        .onChange(of: session.entries.first?.id) { _ in
            if let text = session.entries.first?.text { UIAccessibility.post(notification: .announcement, argument: text) }
        }
    }

    private func refreshMBoardAvailability() {
        mboardAvailable = MBoardCompanion.supportsDictation
        if !mboardAvailable && (keyboard.active || keyboard.starting) { keyboard.end() }
    }

    private var keyboardSessionBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "mic.fill")
                .font(.body.weight(.semibold)).foregroundStyle(blue)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("MBoard အတွက် မိုက်ခရိုဖုန်း ဖွင့်ထားသည်")
                    .font(.subheadline.weight(.semibold))
                    .lineSpacing(bannerTitleLeading)
                    .padding(.vertical, bannerTitleLeading / 2)
                Text("စာရိုက်နေရာသို့ ပြန်သွားပြီး MBoard မိုက်ခရိုဖုန်းကို နှိပ်ပါ။")
                    .font(.footnote).foregroundStyle(.secondary)
                    .lineSpacing(bannerInstructionLeading)
                    .padding(.vertical, bannerInstructionLeading / 2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { keyboard.end() } label: {
                Image(systemName: "xmark").font(.subheadline.weight(.semibold))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).foregroundStyle(.secondary)
            .accessibilityLabel("MBoard မိုက်ခရိုဖုန်း ပိတ်ရန်")
            .accessibilityIdentifier("endKeyboardSession")
        }
        .padding(.leading, 14).padding(.trailing, 4).padding(.vertical, 10)
        .background(blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(blue.opacity(0.25)) }
    }

    @ViewBuilder private func dictationControl(compact: Bool) -> some View {
        recordButton(compact: compact)
        if session.phase == .ready && !keyboard.active {
            VStack(spacing: 6) {
                if mboardAvailable {
                    Button { Task { await keyboard.start() } } label: {
                        Label("MBoard တွင် အသံဖြင့် စာရိုက်ရန်", systemImage: "keyboard")
                            .fixedSize(horizontal: false, vertical: true).frame(minHeight: 44)
                    }
                    .disabled(keyboard.starting)
                    .accessibilityIdentifier("keyboardSession")
                    if keyboard.starting { ProgressView("မိုက်ခရိုဖုန်း ဖွင့်နေသည်…") }
                    if let message = keyboard.message {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    GetMBoardLink()
                }
            }
            .buttonStyle(.borderless).font(.subheadline).multilineTextAlignment(.center)
            .padding(.horizontal, 8)
        }
    }

    private var showingDictation: Bool {
        session.phase == .recording || session.phase == .transcribing
    }

    private var history: some View {
        let latest = session.unsaved ?? session.entries.first
        let previous = session.unsaved == nil ? Array(session.entries.dropFirst()) : session.entries
        let days = TranscriptDay.grouped(previous, calendar: historyCalendar)
        return List {
            if let latest {
                row(latest, saved: session.unsaved == nil, latest: true)
                    .listRowSeparator(.hidden)
            }
            ForEach(days) { day in
                Section {
                    ForEach(day.entries) { entry in
                        row(entry, saved: true)
                    }
                } header: {
                    Text(day.date, format: historyFormat(date: .long, time: .omitted))
                        .padding(.top, day.id == days.first?.id ? 12 : 0)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        }.listStyle(.plain)
    }

    private var historyCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    private func historyFormat(date: Date.FormatStyle.DateStyle, time: Date.FormatStyle.TimeStyle) -> Date.FormatStyle {
        Date.FormatStyle(date: date, time: time, locale: Locale(identifier: "my_MM"),
                         calendar: historyCalendar, timeZone: timeZone)
    }

    private func row(_ entry: SavedTranscript, saved: Bool, latest: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 2) {
                Text(entry.created, format: historyFormat(date: latest ? .abbreviated : .omitted, time: .shortened))
                    .font(.footnote).foregroundStyle(.secondary)
                Spacer()
                TranscriptActionButton(symbol: copied == entry.id ? "checkmark" : "doc.on.doc",
                                       label: copied == entry.id ? "ကူးယူပြီးပါပြီ" : "စာကို ကူးယူရန်") {
                    UIPasteboard.general.string = entry.text
                    copied = entry.id
                }
                .frame(width: 44, height: 44)
                .task(id: copied) {
                    guard copied == entry.id else { return }
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    if !Task.isCancelled, copied == entry.id { copied = nil }
                }
                if saved {
                    TranscriptActionButton(symbol: "ellipsis", label: "နောက်ထပ် လုပ်ဆောင်ချက်များ", showsMenu: true) {
                        session.delete(entry)
                    }
                    .frame(width: 44, height: 44)
                }
            }
            Text(verbatim: entry.text).font(latest ? .title2.weight(.medium) : .body).lineSpacing(transcriptLineSpacing)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("transcript")
        }.padding(.bottom, 12)
    }

    @ViewBuilder private var feedback: some View {
        if let message = session.message {
            Text(message).font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).padding(.horizontal)
            if session.needsSettings {
                Button("ဆက်တင် ဖွင့်ရန်") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            if session.unsaved != nil { Button("ပြန်သိမ်းရန်") { session.saveResult() } }
        }
    }

    private var label: String {
        switch session.phase {
        case .ready: return "တို့ပြီး ပြောပါ"
        case .requesting: return "မိုက်ခရိုဖုန်း ဖွင့်နေသည်…"
        case .recording: return "နားထောင်နေသည်…"
        case .transcribing: return "စာပြောင်းနေသည်…"
        }
    }

    private func recordButton(compact: Bool) -> some View {
        let listening = session.phase == .recording
        let busy = session.phase == .requesting || session.phase == .transcribing
        return Button {
            if listening { session.stop() } else { Task { await session.record() } }
        } label: {
            if compact {
                HStack(spacing: 12) {
                    glyph(busy: busy, listening: listening).font(.title3)
                    Text(label).font(.headline)
                }.frame(maxWidth: .infinity).padding(.vertical, 15)
                    .foregroundStyle(.white).background(blue, in: Capsule())
            } else {
                VStack(spacing: 24) {
                    ZStack {
                        Circle().fill(blue.opacity(0.06)).frame(width: 164, height: 164)
                        Circle().fill(blue.opacity(0.10)).frame(width: 138, height: 138)
                        Circle().fill(blue).frame(width: 112, height: 112)
                        glyph(busy: busy, listening: listening).font(.system(size: 44, weight: .medium)).foregroundStyle(.white)
                    }
                    Text(label).font(.title2.bold()).foregroundStyle(.primary)
                }
            }
        }.buttonStyle(.plain).disabled(busy || session.unsaved != nil)
        .accessibilityIdentifier("record")
        .accessibilityLabel(listening ? "အသံသွင်းခြင်း ရပ်ရန်" : label)
    }

    @ViewBuilder private func glyph(busy: Bool, listening: Bool) -> some View {
        if busy { ProgressView().tint(.white) }
        else if listening { RecordingFeedback(readLevel: session.takeMeterLevel, reduceMotion: reduceMotion) }
        else { Image(systemName: "mic.fill") }
    }
}

private extension View {
    @ViewBuilder func nativeActionButton() -> some View {
        if #available(iOS 26, *) {
            self.buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
        } else {
            self.buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large)
        }
    }
}

/// Plain system buttons keep the whole 44-point cell tappable.
private struct TranscriptActionButton: UIViewRepresentable {
    let symbol: String
    let label: String
    var showsMenu = false
    let action: () -> Void

    final class Coordinator {
        var perform: () -> Void = {}
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.tintColor = showsMenu ? .secondaryLabel : .systemBlue
        button.setPreferredSymbolConfiguration(.init(pointSize: 16, weight: .medium), forImageIn: .normal)
        let handler: UIActionHandler = { [weak coordinator = context.coordinator] _ in coordinator?.perform() }
        if showsMenu {
            button.menu = UIMenu(children: [UIAction(title: "Delete", image: UIImage(systemName: "trash"),
                                                     attributes: .destructive, handler: handler)])
            button.showsMenuAsPrimaryAction = true
        } else {
            button.addAction(UIAction(handler: handler), for: .primaryActionTriggered)
        }
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.perform = action
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.accessibilityLabel = label
    }
}

/// A short history of microphone levels; updating this view does not redraw transcript history.
struct RecordingFeedback: View {
    let readLevel: () -> CGFloat
    let reduceMotion: Bool
    @State private var levels = Array(repeating: CGFloat.zero, count: 7)

    var body: some View {
        Group {
            if reduceMotion {
                Image(systemName: "waveform")
            } else {
                HStack(spacing: 2) {
                    ForEach(levels.indices, id: \.self) { index in
                        Capsule().frame(width: 2.5, height: 4 + levels[index] * 17)
                    }
                }
                .task {
                    while !Task.isCancelled {
                        let next = readLevel()
                        withAnimation(.linear(duration: 0.09)) {
                            levels.removeFirst()
                            levels.append(next)
                        }
                        do { try await Task.sleep(nanoseconds: 90_000_000) }
                        catch { return }
                    }
                }
            }
        }
        .frame(width: 30, height: 22)
        .accessibilityHidden(true).allowsHitTesting(false)
    }
}
