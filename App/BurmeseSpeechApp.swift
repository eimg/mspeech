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
    @Environment(\.timeZone) private var timeZone
    @State private var copied: UUID?
    @ScaledMetric private var markSize = 42.0
    private let blue = Color(uiColor: .systemBlue)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image("SpeechMark").resizable().aspectRatio(contentMode: .fit)
                    .frame(width: markSize, height: markSize)
                    .overlay(alignment: .bottom) {
                        Image(systemName: "waveform").font(.system(size: markSize * 0.22, weight: .bold))
                            .foregroundStyle(.white).padding(.bottom, markSize * 0.07)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: markSize * 0.24))
                    .accessibilityHidden(true)
                Text(verbatim: "MSpeech").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            }.padding(.horizontal, 24).padding(.vertical, 16)
            if session.entries.isEmpty && session.unsaved == nil {
                GeometryReader { geometry in
                    ScrollView {
                    VStack(spacing: 16) {
                        Spacer(minLength: 24)
                        recordButton(compact: false)
                        feedback
                        Spacer(minLength: 24)
                    }.frame(maxWidth: .infinity)
                    .frame(minHeight: geometry.size.height)
                    }
                }
            } else {
                List {
                    if let pending = session.unsaved { row(pending, saved: false) }
                    ForEach(TranscriptDay.grouped(session.entries, calendar: historyCalendar)) { day in
                        Section {
                            ForEach(day.entries) { entry in
                                row(entry, saved: true).swipeActions {
                                    Button(role: .destructive) { session.delete(entry) } label: {
                                        Label("ဖျက်ရန်", systemImage: "trash")
                                    }
                                }
                            }
                        } header: {
                            Text(day.date, format: historyFormat(date: .long, time: .omitted))
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                }.listStyle(.plain)
                VStack(spacing: 12) {
                    feedback
                    recordButton(compact: true)
                }.padding(.horizontal, 24).padding(.vertical, 12)
            }
        }.frame(maxWidth: 640, maxHeight: .infinity)
        .frame(maxWidth: .infinity).tint(blue)
        .onChange(of: scenePhase) { if $0 == .background { session.backgrounded() } }
        .onChange(of: session.message) { if let text = $0 { UIAccessibility.post(notification: .announcement, argument: text) } }
        .onChange(of: session.entries.first?.id) { _ in
            if let text = session.entries.first?.text { UIAccessibility.post(notification: .announcement, argument: text) }
        }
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

    private func row(_ entry: SavedTranscript, saved: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(entry.created, format: historyFormat(date: .omitted, time: .shortened)).font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Button {
                    UIPasteboard.general.string = entry.text
                    copied = entry.id
                } label: {
                    Image(systemName: copied == entry.id ? "checkmark" : "doc.on.doc")
                        .frame(width: 44, height: 44)
                }.buttonStyle(.borderless).accessibilityLabel(copied == entry.id ? "ကူးယူပြီးပါပြီ" : "စာကို ကူးယူရန်")
                .task(id: copied) {
                    guard copied == entry.id else { return }
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    if !Task.isCancelled, copied == entry.id { copied = nil }
                }
                if saved {
                    Button(role: .destructive) { session.delete(entry) } label: {
                        Image(systemName: "trash").frame(width: 44, height: 44)
                    }.buttonStyle(.borderless).tint(.red).accessibilityLabel("စာကို ဖျက်ရန်")
                }
            }
            Text(entry.text).font(.title3).lineSpacing(6).textSelection(.enabled)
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
        else { Image(systemName: listening ? "stop.fill" : "mic.fill") }
    }
}
