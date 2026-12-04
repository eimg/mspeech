import SwiftUI
import UIKit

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
    @ScaledMetric(relativeTo: .title3) private var transcriptLineSpacing: CGFloat = 12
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
                keyboardSessionButton
                Button { showingInformation = true } label: {
                    Label("About MSpeech", systemImage: "info").labelStyle(.iconOnly)
                }.nativeActionButton().accessibilityIdentifier("appInformation")
                    .disabled(session.phase != .ready)
            }.padding(.horizontal, 24).padding(.vertical, 16)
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
                    if session.phase == .recording {
                        RecordingFeedback(readLevel: session.takeMeterLevel, reduceMotion: reduceMotion)
                    }
                    dictationControl(compact: true)
                }.padding(.horizontal, 24).padding(.vertical, 12)
            }
        }.frame(maxWidth: 640, maxHeight: .infinity)
        .frame(maxWidth: .infinity).tint(blue)
        .sheet(isPresented: $showingInformation) { AppInformation(session: session) }
        .onChange(of: scenePhase) { phase in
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

    private var keyboardSessionButton: some View {
        Button {
            if keyboard.active { keyboard.end() } else { Task { await keyboard.start() } }
        } label: {
            ViewThatFits(in: .horizontal) {
                Label("MBoard", systemImage: keyboard.active ? "stop.fill" : "keyboard")
                    .labelStyle(.titleAndIcon).fixedSize()
                Image(systemName: keyboard.active ? "stop.fill" : "keyboard")
            }
        }
        .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.regular)
        .font(.subheadline.weight(.medium))
        .frame(minHeight: 44)
        .disabled(keyboard.starting || session.phase != .ready)
        .accessibilityLabel(keyboard.active ? "MBoard မိုက်ခရိုဖုန်း ပိတ်ရန်" : "MBoard မိုက်ခရိုဖုန်း ဖွင့်ရန်")
        .accessibilityIdentifier("keyboardSession")
    }

    @ViewBuilder private func dictationControl(compact: Bool) -> some View {
        if keyboard.active || keyboard.starting {
            VStack(spacing: 8) {
                if keyboard.starting {
                    ProgressView().tint(blue)
                    Text("MBoard မိုက်ခရိုဖုန်း ဖွင့်နေသည်…").font(.headline)
                } else {
                    Label {
                        Text("MBoard မိုက်ခရိုဖုန်း ဖွင့်ထားသည်").font(.headline)
                    } icon: {
                        Image(systemName: "mic.fill").foregroundStyle(.red)
                    }
                    Text("စာရိုက်နေသည့်နေရာသို့ ပြန်သွားပြီး MBoard ရှိ မိုက်ခရိုဖုန်းကို နှိပ်ပါ။ နှစ်မိနစ် အသုံးမပြုပါက အလိုအလျောက် ပိတ်ပါမည်။")
                        .font(.subheadline).foregroundStyle(.secondary).lineSpacing(4)
                }
            }
            .multilineTextAlignment(.center).padding(.horizontal, 16)
            .accessibilityElement(children: .combine)
        } else {
            recordButton(compact: compact)
            if session.phase == .ready, let message = keyboard.message {
                Text(message).font(.footnote).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).padding(.horizontal)
            }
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
        }.buttonStyle(.plain).disabled(busy || session.unsaved != nil || keyboard.active || keyboard.starting)
        .accessibilityIdentifier("record")
        .accessibilityLabel(listening ? "အသံသွင်းခြင်း ရပ်ရန်" : label)
    }

    @ViewBuilder private func glyph(busy: Bool, listening: Bool) -> some View {
        if busy { ProgressView().tint(.white) }
        else { Image(systemName: listening ? "stop.fill" : "mic.fill") }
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
    @State private var levels = Array(repeating: CGFloat.zero, count: 22)
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 9) {
            Circle().fill(Color(uiColor: .systemRed))
                .frame(width: 8, height: 8)
                .opacity(reduceMotion || !pulse ? 1 : 0.48)
            if reduceMotion {
                Image(systemName: "waveform").font(.system(size: 17, weight: .semibold))
                    .frame(width: 76)
            } else {
                HStack(spacing: 1.5) {
                    ForEach(levels.indices, id: \.self) { index in
                        Capsule().frame(width: 2, height: 3 + levels[index] * 17)
                    }
                }.frame(height: 20)
                .task {
                    while !Task.isCancelled {
                        let next = readLevel()
                        withAnimation(.linear(duration: 0.07)) {
                            levels.removeFirst()
                            levels.append(next)
                        }
                        do { try await Task.sleep(nanoseconds: 70_000_000) }
                        catch { return }
                    }
                }
            }
        }
        .foregroundStyle(Color(uiColor: .systemBlue))
        .padding(.horizontal, 11).frame(height: 26)
        .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
        .onAppear { updatePulse() }
        .onChange(of: reduceMotion) { _ in updatePulse() }
        .accessibilityHidden(true).allowsHitTesting(false)
    }

    private func updatePulse() {
        if reduceMotion { pulse = false }
        else {
            withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}
