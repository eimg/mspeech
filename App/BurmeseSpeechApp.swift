import SwiftUI
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        if identifier == VoiceDownloads.identifier { VoiceDownloads.shared.reconnect(completionHandler) }
        else if let assets = ModelAssets.all.first(where: { $0.pack.sessionID == identifier }) { assets.handleBackgroundEvents(completionHandler) }
        else { completionHandler() }
    }
}

@main
struct BurmeseSpeechApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var session = RecordingSession.shared
    var body: some Scene { WindowGroup { DictationView(session: session) } }
}

private extension View {
    @ViewBuilder func recorderScrollEdge() -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }
}

private struct DictationView: View {
    @ObservedObject private var raj = ModelAssets.raj
    @ObservedObject private var nara = ModelAssets.nara
    @ObservedObject var session: RecordingSession
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.timeZone) private var timeZone
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var speech = NoteSpeech()
    @State private var readingText = false
    @State private var continuousOnly = false
    @State private var readerDraft = ReaderDraft()
    @State private var managingVoices = false
    @State private var transcriptToEdit: SavedTranscript?
    @State private var showingMenu = false
    private enum MenuConfirmation { case clear, discard }
    @State private var pendingConfirmation: MenuConfirmation?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selectedNoteID: UUID?
    @State private var audioExport: ReadingExport?
    @State private var recordingToDelete: SavedTranscript?
    @State private var expandedTranslations: [UUID: TranslationTarget] = [:]
    @AppStorage(TranslationTarget.pinnedKey) private var pinnedTarget = ""
    @AppStorage(TranslationTarget.lastUsedKey) private var preferredTarget = TranslationTarget.english

    private var defaultTarget: TranslationTarget {
        if #available(iOS 18, *) { return pinnedTarget.isEmpty ? preferredTarget : TranslationTarget(rawValue: pinnedTarget) }
        return .english
    }
    @State private var confirmingClear = false
    @State private var confirmingDiscard = false
    @State private var clearFailed = false
    @State private var calendarStart: HistoryDatePicker.Start?
    @State private var pendingTranscript: UUID?
    @State private var visibleHistory = HistoryViewport()
    @ScaledMetric(relativeTo: .title3) private var transcriptLineSpacing: CGFloat = 12
    @State private var recentlySaved: UUID?
    @State private var transcriptToDelete: SavedTranscript?
    @State private var copied: UUID?
    private let blue = Color(uiColor: .systemBlue)
    private var listBackground: Color {
        let hasHistory = session.unsaved != nil || !session.entries.isEmpty
        return Color(uiColor: hasHistory && !showingDictation ? .systemGroupedBackground : .systemBackground)
    }

    var body: some View {
        let history = continuousOnly ? session.entries.filter(\.continuous) : session.entries
        let previous = session.unsaved == nil ? history.dropFirst() : history[...]
        let days = showingDictation ? [] : TranscriptDay.grouped(previous, calendar: historyCalendar)
        var savedDates = Set(days.map(\.date))
        if !showingDictation, let latest = history.first {
            savedDates.insert(historyCalendar.startOfDay(for: latest.created))
        }
        let hasCalendar = savedDates.count >= HistoryDatePicker.minimumSavedDays
        return NavigationStack {
            GeometryReader { area in
                let split = UIDevice.current.userInterfaceIdiom == .pad && area.size.width >= 760
                    && !typeSize.isAccessibilitySize && !days.isEmpty && session.unsaved == nil
                recorder(days: days, savedDates: savedDates, split: split)
            }
                .recorderScrollEdge()
                .toolbar(continuousRecording ? .hidden : .visible, for: .navigationBar)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if #available(iOS 26.0, *) {
                        header.sharedBackgroundVisibility(.hidden)
                    } else {
                        header
                    }
                    if !showingDictation {
                        ToolbarItemGroup(placement: .navigationBarTrailing) {
                            if hasCalendar {
                                Button {
                                    speech.close()
                                    guard let newest = savedDates.max() else { return }
                                    let day = visibleHistory.topDay().flatMap { savedDates.contains($0) ? $0 : nil } ?? newest
                                    calendarStart = .init(day: day)
                                } label: {
                                    Label("ရက်စွဲအလိုက် ရှာရန်", systemImage: "calendar")
                                }
                                .accessibilityIdentifier("historyCalendar")
                                .disabled(session.phase != .ready)
                            }
                            menuButton
                        }
                    }
                }
                .navigationDestination(isPresented: $readingText) {
                    TextReader(draft: $readerDraft, voice: speech.voice, managingVoices: $managingVoices)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
                        .navigationTitle("အသံထွက်ဖတ်ရန်")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItemGroup(placement: .navigationBarTrailing) {
                                readerPasteButton
                                menuButton
                            }
                        }
                }
        }
        .environmentObject(speech)
        .background(NoteSpeechHost(speech: speech).frame(width: 1, height: 1).allowsHitTesting(false))
        .onAppear {
            ModelAssets.english.refreshSharedModel()
            if scenePhase == .active { SavedAudioLibrary.shared.activate(in: speech.host) }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                ModelAssets.english.refreshSharedModel()
                VoiceDownloads.shared.refreshInstalled()
                session.refreshPermission()
                SavedAudioLibrary.shared.activate(in: speech.host)
            } else {
                SavedAudioLibrary.shared.deactivate()
            }
            if phase == .background {
                speech.close()
                session.backgrounded()
            }
        }
        .onReceive(session.$entries) { notes in
            guard speech.original != nil else { return }
            switch speech.source {
            case let .note(id), let .editor(id):
                if !notes.contains(where: { $0.id == id && $0.recording != nil }) { speech.close() }
            default: break
            }
        }
        .onChange(of: session.lastSavedID) { id in
            guard let latest = session.entries.first, latest.id == id else { return }
            selectedNoteID = latest.id
            if !latest.continuous { continuousOnly = false }
            guard session.notice == nil else { return }
            if latest.continuous {
                recentlySaved = latest.id
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            UIAccessibility.post(notification: .announcement,
                                 argument: latest.isLongNote ? "မှတ်စု သိမ်းပြီးပါပြီ။" : latest.displayedText)
        }
        .task(id: recentlySaved) {
            guard recentlySaved != nil else { return }
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            recentlySaved = nil
        }
        .onChange(of: session.entries.contains(where: \.continuous)) { hasContinuousNotes in
            if !hasContinuousNotes { continuousOnly = false }
        }
        .onChange(of: readingText) { _ in speech.close() }
        .onChange(of: continuousOnly) { _ in speech.close(); selectedNoteID = nil }
        .onDisappear { speech.close() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            speech.close()
        }
        .onReceive(NotificationCenter.default.publisher(for: .willRecordSpeech)) { _ in
            speech.close()
            readingText = false
        }
        .sheet(item: $session.openNote) { entry in
            LongNoteReader(session: session, id: entry.id,
                           preferredTarget: $preferredTarget, defaultTarget: defaultTarget)
                .environmentObject(speech)
        }
        .sheet(item: $transcriptToEdit) { entry in
            TranscriptEditor(text: entry.displayedText, entry: entry, session: session) { text in
                try session.saveEdit(text, for: entry)
                copied = nil
                expandedTranslations[entry.id] = nil
            }
            .environmentObject(speech)
        }
        .sheet(isPresented: $showingMenu, onDismiss: finishMenu) {
            if #available(iOS 18, *), UIDevice.current.userInterfaceIdiom == .pad {
                speechMenu.presentationSizing(.page)
            } else {
                speechMenu
            }
        }
        .sheet(item: $audioExport) { ReadingExportView(export: $0, rate: speech.voice.rate) }
        .alert(item: $recordingToDelete) { entry in
            Alert(title: Text("Delete original recording?"),
                  message: Text("This permanently deletes the audio. The transcript and translations will stay."),
                  primaryButton: .destructive(Text("Delete Recording")) {
                      speech.stopNote(entry.id)
                      session.deleteRecordings([entry])
                  }, secondaryButton: .cancel())
        }
        .sheet(isPresented: $managingVoices) {
            NavigationStack {
                ReadingVoicesView()
                    .toolbar {
                        SheetCloseItem(identifier: "closeReaderVoices") { managingVoices = false }
                    }
            }
        }
        .alert("History could not be cleared. Try again.", isPresented: $clearFailed) {
            Button("OK", role: .cancel) {}
        }
        .alert("Discard unfinished recording?", isPresented: $confirmingDiscard) {
            Button("Discard", role: .destructive) { session.discardUnfinishedRecording() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes the damaged recording’s temporary audio and text. Saved notes will stay in history.")
        }
        .alert("Clear all history?", isPresented: $confirmingClear) {
            Button("Clear History", role: .destructive) {
                do {
                    try session.clearHistory()
                    expandedTranslations.removeAll()
                }
                catch { clearFailed = true }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes all voice notes, their translations and original recordings. Saved Audio will stay.")
        }
    }

    private var header: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            let dark = colorScheme == .dark
            HStack(spacing: 9) {
                Image("SpeechMark")
                    .renderingMode(.template)
                    .resizable()
                    .foregroundStyle(dark ? Color(red: 2/255, green: 140/255, blue: 254/255) : .white)
                    .background(dark ? Color(red: 26/255, green: 26/255, blue: 27/255)
                                     : Color(red: 0, green: 118/255, blue: 254/255))
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .accessibilityHidden(true)
                Text(verbatim: "MSpeech")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)
            }
            .fixedSize()
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("speechHeader")
        }
    }

    private var readerPasteButton: some View {
        PasteButton(payloadType: String.self) { values in
            guard readingText else { return }
            speech.close()
            guard values.count == 1, let value = values.first,
                  !value.utf8.contains(0), !value.allSatisfy(\.isWhitespace) else {
                readerDraft.notice = "No readable text to paste."
                return
            }
            guard !TranslationDraft.oversized(value) else {
                readerDraft.notice = ReadAloud.limitMessage
                return
            }
            readerDraft = ReaderDraft(text: value)
        }
        .buttonStyle(.borderless)
        .buttonBorderShape(.capsule)
        .labelStyle(.iconOnly)
        .accessibilityIdentifier("readerPaste")
    }

    private var menuButton: some View {
        Button {
            speech.close()
            showingMenu = true
        } label: {
            Label("Menu", systemImage: "ellipsis")
        }
        .accessibilityIdentifier("appMenu")
        .disabled(session.phase != .ready)
    }

    private func closeMenu() { showingMenu = false }

    // Present destructive confirmations from the recorder only after the sheet has closed.
    private func finishMenu() {
        switch pendingConfirmation {
        case .clear: confirmingClear = true
        case .discard: confirmingDiscard = true
        case nil: break
        }
        pendingConfirmation = nil
    }

    private var speechMenu: some View {
        NavigationStack {
            List {
                Section("Library") {
                    NavigationLink {
                        SavedAudioView(closeMenu: closeMenu).environmentObject(speech)
                    } label: {
                        Label("Saved Audio", systemImage: "waveform.circle")
                    }.accessibilityIdentifier("openSavedAudio")
                    if !readingText && session.entries.contains(where: \.continuous) {
                        Button {
                            continuousOnly.toggle()
                            closeMenu()
                        } label: {
                            HStack {
                                Label("Continuous Notes Only", systemImage: "infinity")
                                Spacer()
                                if continuousOnly { Image(systemName: "checkmark").accessibilityHidden(true) }
                            }
                        }
                        .foregroundStyle(.primary)
                        .accessibilityAddTraits(continuousOnly ? .isSelected : [])
                        .accessibilityIdentifier("filterContinuous")
                    }
                }
                Section(readingText ? "Read Aloud" : "Speech & Translation") {
                    NavigationLink {
                        ReadingVoicesView().toolbar {
                            SheetCloseItem(identifier: "closeReaderVoices", placement: .navigationBarTrailing,
                                           action: closeMenu)
                        }
                    } label: {
                        Label("Manage Voices", systemImage: "speaker.wave.2")
                    }.accessibilityIdentifier("manageReadingVoices")
                    if !readingText {
                        NavigationLink {
                            ModelsView(session: session, closeMenu: closeMenu)
                        } label: {
                            Label("View Models", systemImage: "square.stack.3d.up")
                        }.accessibilityIdentifier("models")
                        if #available(iOS 18, *) {
                            NavigationLink {
                                DefaultTranslationLanguage(closeMenu: closeMenu)
                            } label: {
                                Label("Default Translation Language", systemImage: TranslationToggle.symbol)
                            }
                        }
                    }
                }
                if !readingText {
                    Section("Data & Storage") {
                        NavigationLink {
                            RecordingPreferences(session: session, closeMenu: closeMenu)
                        } label: {
                            Label("Original Recordings", systemImage: "waveform")
                        }.accessibilityIdentifier("originalRecordings")
                        if session.invalidCheckpoint {
                            Button(role: .destructive) {
                                pendingConfirmation = .discard
                                closeMenu()
                            } label: {
                                Label("Discard Unfinished Recording…", systemImage: "trash")
                                    .foregroundStyle(.red)
                            }
                        }
                        Button(role: .destructive) {
                            pendingConfirmation = .clear
                            closeMenu()
                        } label: {
                            Label("Clear History…", systemImage: "trash")
                                .foregroundStyle(session.entries.isEmpty ? Color.secondary : .red)
                        }
                        .disabled(session.entries.isEmpty)
                        .accessibilityIdentifier("clearHistory")
                    }
                }
                Section {
                    NavigationLink {
                        AppInformation(closeMenu: closeMenu)
                    } label: {
                        Label("App Information", systemImage: "info.circle")
                    }.accessibilityIdentifier("appInformation")
                }
            }
            .navigationTitle("Menu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetCloseItem(identifier: "closeSpeechMenu", action: closeMenu) }
        }
        .presentationDetents([.large])
    }

    private func recorder(days: [TranscriptDay], savedDates: Set<Date>, split: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if showingDictation {
                    VStack(spacing: 0) {
                        liveContent
                        recordingControls
                    }
                } else if session.entries.isEmpty && session.unsaved == nil {
                    emptyRecorder
                } else {
                    VStack(spacing: 0) {
                        if continuousOnly {
                            Button { continuousOnly = false } label: {
                                Label("ဆက်တိုက် မှတ်စုများ", systemImage: "xmark.circle.fill")
                                    .font(.subheadline).frame(minHeight: 44)
                            }.accessibilityIdentifier("showAllNotes")
                        }
                        noteBrowser(days: days, savedDates: savedDates, split: split)
                            .accessibilityHidden(session.openNote != nil)
                            .safeAreaInset(edge: .bottom, spacing: 0) { historyControls }
                    }
                }
            }
            .overlay(alignment: .top) {
                ZStack {
                    if let notice = session.notice {
                        RecorderToast(notice: notice) { session.dismissNotice(notice.id) }
                            .id(notice.id)
                            .transition(reduceMotion ? .opacity : .offset(y: -12).combined(with: .opacity))
                    }
                }
                .animation(.easeOut(duration: 0.22), value: session.notice?.id)
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
        }.frame(maxWidth: split ? .infinity : 640, maxHeight: .infinity)
        .frame(maxWidth: .infinity).tint(blue)
        .background(listBackground.ignoresSafeArea())
        .alert(item: $transcriptToDelete) { entry in
            Alert(title: Text("Delete transcript?"),
                  message: Text(entry.recording != nil
                      ? "This deletes the transcript, all versions and the original recording."
                      : "This deletes the transcript and all its saved versions."),
                  primaryButton: .destructive(Text("Delete")) {
                      speech.stopNote(entry.id)
                      session.delete(entry)
                      expandedTranslations[entry.id] = nil
                  },
                  secondaryButton: .cancel())
        }
    }

    private var emptyRecorder: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 300
            let mic: CGFloat = compact ? 64 : 88
            let secondary: CGFloat = compact ? 44 : 52
            let gap: CGFloat = compact ? 14 : 26
            ScrollView {
                VStack(spacing: gap) {
                    readAloudButton(secondary)
                    microphone(mic)
                    infinityButton(secondary)
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
    }

    private var historyControls: some View {
        let compact = verticalSizeClass == .compact
        let secondary: CGFloat = compact ? 44 : 48
        return HStack(spacing: 20) {
            readAloudButton(secondary)
            microphone(compact ? 52 : 64)
            infinityButton(secondary)
        }
        .padding(.vertical, compact ? 4 : 10)
        .frame(maxWidth: .infinity)
    }

    private var continuousRecording: Bool {
        session.continuous && session.phase == .recording
    }

    @ViewBuilder private var liveContent: some View {
        if continuousRecording {
            HStack(spacing: 10) {
                if session.paused {
                    Image(systemName: "pause.fill").foregroundStyle(.secondary)
                } else {
                    RecordingDot()
                }
                Text(session.paused ? "ခေတ္တရပ်ထားသည်" : "ဆက်တိုက် မှတ်သားနေသည်")
                    .font(.subheadline.weight(.medium))
                Spacer(minLength: 4)
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(verbatim: SavedTranscript.elapsed(session.elapsed))
                        .monospacedDigit().font(.subheadline.weight(.semibold))
                        .fixedSize().accessibilityIdentifier("elapsedTime")
                }
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 24)
            .padding(.vertical, verticalSizeClass == .compact ? 4 : 12)
        }
        LiveTranscript(paragraphs: session.confirmed, draft: session.draft, leading: transcriptLineSpacing)
    }

    private func microphone(_ diameter: CGFloat) -> some View {
        let listening = session.phase == .recording
        let busy = session.phase == .requesting || session.phase == .transcribing
        return Button {
            if listening { session.stop() } else { Task { await session.record() } }
        } label: {
            captureCircle(diameter) { glyph(busy: busy, listening: listening) }
        }
        .buttonStyle(.plain)
        .disabled(busy || session.unsaved != nil)
        .accessibilityIdentifier("record")
        .accessibilityLabel(listening ? "အသံသွင်းခြင်း ရပ်ရန်" : label)
    }

    private func readAloudButton(_ diameter: CGFloat) -> some View {
        Button { readingText = true } label: {
            secondaryCircle("speaker.wave.2", diameter: diameter)
        }
        .buttonStyle(.plain)
        .disabled(session.phase != .ready)
        .accessibilityIdentifier("openReadAloud")
        .accessibilityLabel("အသံထွက်ဖတ်ရန်")
    }

    private func infinityButton(_ diameter: CGFloat) -> some View {
        Button {
            Task { await session.record(continuous: true) }
        } label: {
            secondaryCircle("infinity", diameter: diameter)
        }
        .buttonStyle(.plain)
        .disabled(session.phase != .ready || session.unsaved != nil)
        .accessibilityIdentifier("continuousRecord")
        .accessibilityLabel("ဆက်တိုက် မှတ်ရန်")
        .accessibilityHint("ခေတ္တနားလည်း ဆက်နားထောင်ပါမည်။")
    }

    private func secondaryCircle(_ symbol: String, diameter: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.system(size: (diameter * 0.4).rounded(), weight: .medium))
            .foregroundStyle(.primary)
            .frame(width: diameter, height: diameter)
            .background {
                if #available(iOS 26, *) {
                    Color.clear.glassEffect(.regular.interactive(), in: Circle())
                } else {
                    Circle().fill(.regularMaterial)
                        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                }
            }
            .contentShape(Circle())
    }

    private func captureCircle<Glyph: View>(_ diameter: CGFloat, @ViewBuilder glyph: () -> Glyph) -> some View {
        let ring = min(13, diameter / 8)
        return glyph()
            .font(.system(size: (diameter * 0.4).rounded(), weight: .medium))
            .foregroundStyle(.white)
            .frame(width: diameter, height: diameter)
            .background(blue, in: Circle())
            .padding(ring)
            .background(blue.opacity(0.10), in: Circle())
            .padding(ring)
            .background(blue.opacity(0.06), in: Circle())
            .contentShape(Circle())
    }

    private var recordingControls: some View {
        let compact = verticalSizeClass == .compact
        let diameter: CGFloat = compact ? 52 : 62
        return VStack(spacing: 18) {
            if continuousRecording {
                HStack(spacing: 24) {
                    Button { session.togglePause() } label: {
                        Image(systemName: session.paused ? "play.fill" : "pause.fill")
                            .frame(width: diameter, height: diameter)
                            .background(blue.opacity(0.1), in: Circle())
                    }
                    .accessibilityIdentifier("pauseRecording")
                    .accessibilityLabel(session.paused ? "ဆက်မှတ်ရန်" : "ခေတ္တရပ်ရန်")
                    RecordingFeedback(readLevel: session.takeMeterLevel, reduceMotion: reduceMotion || session.paused)
                        .foregroundStyle(session.paused ? Color.secondary : blue)
                    Button { session.stop() } label: {
                        Image(systemName: "stop.fill").foregroundStyle(.white)
                            .frame(width: diameter, height: diameter)
                            .background(Color.red, in: Circle())
                    }.accessibilityLabel("ရပ်ပြီး သိမ်းရန်").accessibilityIdentifier("record")
                }
                .font(.system(size: diameter * 0.37, weight: .medium))
                if !compact {
                    // Reserve the caption so the first checkpoint never moves the controls.
                    Text("ပြီးသမျှကို ဤ Device တွင် သိမ်းထားသည်")
                        .font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .opacity(session.confirmed.isEmpty ? 0 : 1)
                        .accessibilityHidden(session.confirmed.isEmpty)
                        .accessibilityIdentifier("checkpointStatus")
                }
            } else if session.continuous && session.phase == .transcribing {
                ProgressView("မှတ်စု သိမ်းနေသည်…")
                    .accessibilityIdentifier("savingNote")
            } else {
                microphone(64)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, continuousRecording ? 10 : (horizontalSizeClass == .compact && !compact ? 24 : 12))
    }

    private var showingDictation: Bool {
        session.phase == .recording || session.phase == .transcribing
    }

    @ViewBuilder private func noteBrowser(days: [TranscriptDay], savedDates: Set<Date>, split: Bool) -> some View {
        let latest = session.unsaved ?? session.entries.first(where: { !continuousOnly || $0.continuous })
        if split, let latest {
            // Resolve the selection from live records so edits, version changes and deletion
            // never leave the actions operating on an old copy of the transcript.
            let selected = session.entries.first { $0.id == selectedNoteID && (!continuousOnly || $0.continuous) } ?? latest
            GeometryReader { area in
                HStack(alignment: .top, spacing: 0) {
                    history(days: days, savedDates: savedDates, latest: latest, selected: selected.id)
                        .frame(width: area.size.width * 0.38)
                    Divider()
                    ScrollViewReader { scroll in
                        ScrollView {
                            row(selected, saved: true, latest: latest.id == selected.id, detail: true)
                                .padding(16)
                        }
                        .onChange(of: expandedTranslations[selected.id] != nil) { visible in
                            if visible { scroll.scrollTo("translationStart", anchor: .top) }
                        }
                    }
                    .id(selected.id)
                }
            }
        } else {
            history(days: days, savedDates: savedDates, latest: latest, selected: nil)
        }
    }

    @ViewBuilder private func historyItem(_ entry: SavedTranscript, latest: Bool, selected: UUID?) -> some View {
        if let selected {
            let active = entry.id == selected
            Button {
                guard !active else { return }
                speech.close()
                selectedNoteID = entry.id
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(entry.created, format: historyFormat(date: latest ? .abbreviated : .omitted, time: .shortened))
                        Spacer()
                        if entry.continuous { Image(systemName: "infinity") }
                        if let duration = entry.duration { Text(SavedTranscript.elapsed(duration)).monospacedDigit() }
                    }
                    .font(.footnote).foregroundStyle(active ? blue : .secondary)
                    Text(verbatim: NoteText.excerpt(entry.displayedText, length: 240))
                        .lineLimit(3).lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14)
                .background(active ? blue.opacity(0.13) : Color(uiColor: .secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 16))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("noteSummary")
            .accessibilityAddTraits(active ? .isSelected : [])
            .listRowInsets(EdgeInsets(top: latest ? 16 : 5, leading: 16, bottom: 5, trailing: 16))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        } else {
            row(entry, saved: !latest || session.unsaved == nil, latest: latest)
        }
    }

    private func history(days: [TranscriptDay], savedDates: Set<Date>, latest: SavedTranscript?, selected: UUID?) -> some View {
        return ScrollViewReader { proxy in
            List {
                if let latest {
                    historyItem(latest, latest: true, selected: selected)
                        .background(dayTracker(historyCalendar.startOfDay(for: latest.created), enabled: savedDates.count >= HistoryDatePicker.minimumSavedDays))
                        .id(latest.id)
                }
                ForEach(days) { day in
                    Section {
                        ForEach(day.entries) { entry in
                            historyItem(entry, latest: false, selected: selected)
                                .background(dayTracker(day.date, enabled: savedDates.count >= HistoryDatePicker.minimumSavedDays))
                                .id(entry.id)
                        }
                    } header: {
                        Text(day.date, format: historyFormat(date: .long, time: .omitted))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(listBackground)
                            .listSectionSeparator(.hidden)
                            .listRowInsets(EdgeInsets())
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("historyDay-\(Int(day.date.timeIntervalSince1970))")
                    }
                }
            }.listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(HistoryPositionMarker(viewport: visibleHistory, day: nil))
            .sheet(item: $calendarStart, onDismiss: {
                if let target = pendingTranscript {
                    pendingTranscript = nil
                    selectedNoteID = target
                    proxy.scrollTo(target, anchor: .top)
                }
            }) { start in
                HistoryDatePicker(dates: savedDates, calendar: historyCalendar, initial: start.day) { date in
                    let target: UUID?
                    if session.unsaved == nil, let latest, historyCalendar.isDate(latest.created, inSameDayAs: date) {
                        target = latest.id
                    } else {
                        target = days.first { $0.date == date }?.entries.first?.id
                    }
                    pendingTranscript = target
                    calendarStart = nil
                }
                .presentationDragIndicator(.visible)
            }
        }
    }

    @ViewBuilder private func dayTracker(_ date: Date, enabled: Bool) -> some View {
        if enabled { HistoryPositionMarker(viewport: visibleHistory, day: date) }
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

    private func row(_ entry: SavedTranscript, saved: Bool, latest: Bool = false, detail: Bool = false) -> some View {
        let displayedText = entry.displayedText
        let available = !saved && (raj.state == .ready || nara.state == .ready) ? session.availableModels(for: entry) : []
        let refining = session.refiningModel(entry.id)
        let selection = $expandedTranslations[entry.id]
        let justSaved = latest && saved && recentlySaved == entry.id
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 2) {
                let timestamp = Text(entry.created, format: historyFormat(date: latest || detail ? .abbreviated : .omitted, time: .shortened))
                    .font(.footnote)
                Group {
                    if justSaved {
                        Label("မှတ်စု သိမ်းပြီးပါပြီ။", systemImage: "checkmark.circle.fill")
                            .font(.footnote.weight(.medium)).foregroundStyle(.green)
                            .accessibilityIdentifier("noteSaved")
                    } else {
                        timestamp
                    }
                }
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if saved && (!entry.isLongNote || entry.recording != nil) {
                    NoteListenButton(entry: entry, session: session)
                }
                TranscriptActionButton(symbol: copied == entry.id ? "checkmark" : "doc.on.doc",
                                       label: copied == entry.id ? "ကူးယူပြီးပါပြီ" : "စာကို ကူးယူရန်",
                                       highlighted: copied == entry.id) {
                    UIPasteboard.general.string = displayedText
                    copied = entry.id
                }
                .frame(width: 44, height: 44)
                .task(id: copied) {
                    guard copied == entry.id else { return }
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    if !Task.isCancelled, copied == entry.id { copied = nil }
                }
                if saved || !entry.alternatives.isEmpty || !available.isEmpty {
                    Menu {
                        if !saved {
                            TranscriptModelOptions(session: session, entry: entry, available: available)
                        }
                        Section {
                            if saved {
                                Button {
                                    speech.close()
                                    transcriptToEdit = entry
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .disabled(refining != nil)
                            }
                            ShareLink(item: displayedText) {
                                Label("Share Text", systemImage: "square.and.arrow.up")
                            }
                        }
                        if saved {
                            Section {
                                Button {
                                    audioExport = ReadingExport(text: displayedText)
                                } label: { Label("Save as Audio", systemImage: "arrow.down.to.line") }
                                .accessibilityIdentifier("saveNoteAudio")
                                if entry.recording != nil {
                                    ShareLink(item: session.recordingURL(entry.id)) {
                                        Label("Share Original Recording", systemImage: "waveform")
                                    }
                                }
                            }
                            Section {
                                if entry.recording != nil {
                                    Button(role: .destructive) { recordingToDelete = entry } label: {
                                        Label("Delete Recording…", systemImage: "waveform.slash")
                                    }
                                }
                                Button(role: .destructive) { transcriptToDelete = entry } label: {
                                    Label("Delete Note…", systemImage: "trash")
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .menuOrder(.fixed)
                    .buttonStyle(.borderless).foregroundStyle(.secondary)
                    .accessibilityLabel("နောက်ထပ် လုပ်ဆောင်ချက်များ")
                    .accessibilityIdentifier("transcriptActions")
                }
            }
            RefinementProgress(session: session, id: entry.id)
            TranscriptBody(session: session, entry: entry, saved: saved, latest: latest, detail: detail,
                           selection: selection, preferredTarget: $preferredTarget, defaultTarget: defaultTarget)
            if !saved {
                Divider().padding(.top, 8)
                Text("စာကို မသိမ်းနိုင်သေးပါ။ ကူးယူထားပါ သို့မဟုတ် ပြန်သိမ်းပါ။")
                    .font(.callout).foregroundStyle(.secondary)
                    .lineSpacing(transcriptLineSpacing / 2)
                    .fixedSize(horizontal: false, vertical: true)
                Button("ပြန်သိမ်းရန်") { session.saveResult() }
                    .buttonStyle(.borderless)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("retrySaveTranscript")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, saved && selection.wrappedValue == nil ? 6 : 16)
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            if justSaved {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.green.opacity(0.45), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: justSaved)
        .onChange(of: entry.selectedModel) { _ in
            if copied == entry.id { copied = nil }
        }
        .listRowInsets(EdgeInsets(top: latest ? 16 : 6, leading: 16, bottom: 6, trailing: 16))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var label: String {
        switch session.phase {
        case .ready: return "တို့ပြီး ပြောပါ"
        case .requesting: return "မိုက်ခရိုဖုန်း ဖွင့်နေသည်…"
        case .recording: return "နားထောင်နေသည်…"
        case .transcribing: return "စာပြောင်းနေသည်…"
        }
    }

    @ViewBuilder private func glyph(busy: Bool, listening: Bool) -> some View {
        if busy { ProgressView().tint(.white) }
        else if listening { RecordingFeedback(readLevel: session.takeMeterLevel, reduceMotion: reduceMotion) }
        else { Image(systemName: "mic.fill") }
    }
}

private struct RecorderToast: View {
    let notice: RecordingSession.Notice
    let dismiss: () -> Void
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ScaledMetric(relativeTo: .callout) private var lineSpacing: CGFloat = 6

    private var icon: String {
        switch notice.kind {
        case .microphone: return "mic.slash.fill"
        case .permission: return "lock.fill"
        case .history: return "exclamationmark.triangle.fill"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .foregroundStyle(.blue)
                .frame(width: 26, height: 44)
                .accessibilityHidden(true)
            ViewThatFits(in: .vertical) {
                message.fixedSize(horizontal: false, vertical: true)
                ScrollView { message }
            }
            if notice.kind == .permission {
                Button(action: dismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("ပိတ်ရန်")
                .accessibilityIdentifier("dismissRecorderNotice")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, notice.kind == .permission ? 6 : 20)
        .padding(.vertical, 6)
        .background {
            let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
            if reduceTransparency {
                shape.fill(Color(uiColor: .secondarySystemGroupedBackground))
                    .shadow(color: .black.opacity(0.14), radius: 9, y: 3)
            } else if #available(iOS 26, *) {
                Color.clear.glassEffect(.regular, in: shape)
            } else {
                shape.fill(.regularMaterial)
                    .shadow(color: .black.opacity(0.12), radius: 9, y: 3)
            }
        }
        .frame(maxWidth: 480)
        .task {
            UIAccessibility.post(notification: .announcement, argument: notice.text)
            guard notice.kind != .permission else { return }
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            dismiss()
        }
    }

    private var message: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(notice.text)
                .font(.callout)
                .lineSpacing(lineSpacing)
                .padding(.vertical, 6)
                .frame(minHeight: 44, alignment: .leading)
                .accessibilityIdentifier("recorderNotice")
            if notice.kind == .permission {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Text("ဆက်တင် ဖွင့်ရန်").font(.callout.weight(.semibold)).frame(minHeight: 44)
                }
                .accessibilityIdentifier("recorderSettings")
            }
        }
    }
}

struct TranslationToggle: View {
    static var symbol: String {
        if #available(iOS 18, *) { return "translate" }
        return "character.bubble"
    }

    let entry: SavedTranscript
    @Binding var selection: TranslationTarget?
    let defaultTarget: TranslationTarget
    var inReader = false
    @State private var prompt = false

    var body: some View {
        let visible = selection != nil
        let target = selection ?? defaultTarget
        let returnToOriginal = visible && entry.isLongNote
        return Button {
            if visible {
                selection = nil
                return
            }
            ModelAssets.english.refreshSharedModel()
            if ModelAssets.english.state == .absent,
                      TranslationRequest(entry, target: target).needsEnglishModel(in: entry) {
                prompt = true
            } else {
                selection = target
            }
        } label: {
            HStack(spacing: 6) {
                if returnToOriginal {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 11, weight: .semibold))
                }
                Image(systemName: Self.symbol).font(.system(size: 17))
            }
            .frame(width: 44, height: 44)
            .foregroundStyle(visible ? Color.accentColor : Color.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(returnToOriginal ? "Return to original transcript" :
                            (visible ? "Hide \(target.name) translation" : "Show \(target.name) translation"))
        .accessibilityIdentifier(inReader ? "toggleFullTranslation" : "toggleTranslation")
        .sheet(isPresented: $prompt) {
            TranslationDownloadSheet(target: target) {
                ModelAssets.english.download()
                selection = target
            }
        }
    }
}

private struct PreviewOverflow: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue() || value
    }
}

struct NoteText: View {
    let text: String
    let preview: Bool
    var limit = 5

    nonisolated static func excerpt(_ text: String, length: Int) -> String {
        var result = ""
        var remaining = length
        text.enumerateLines { line, stop in
            guard !line.allSatisfy(\.isWhitespace) else { return }
            if !result.isEmpty {
                result.append("\n")
                remaining -= 1
            }
            let part = line.prefix(remaining)
            result += part
            remaining -= part.count
            stop = remaining == 0
        }
        return result
    }

    var body: some View {
        // Keep one extra character to detect truncation after skipping blank lines.
        let excerpt = preview ? Self.excerpt(text, length: 1025) : text
        let clipped = preview && excerpt.count > 1024
        let shown = clipped ? String(excerpt.prefix(1024)) + "…" : excerpt
        Text(verbatim: shown)
            .lineLimit(preview ? limit : nil)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if preview {
                    // Measure just one more line at the same width, font and line spacing.
                    GeometryReader { previewSize in
                        Text(verbatim: shown)
                            .lineLimit(limit + 1)
                            .fixedSize(horizontal: false, vertical: true)
                            .background {
                                GeometryReader { probe in
                                    Color.clear.preference(key: PreviewOverflow.self,
                                                           value: clipped || probe.size.height > previewSize.size.height + 0.5)
                                }
                            }
                            .hidden()
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
    }
}

private struct TranscriptBody: View {
    @EnvironmentObject private var speech: NoteSpeech
    @ObservedObject var session: RecordingSession
    let entry: SavedTranscript
    let saved: Bool
    let latest: Bool
    let detail: Bool
    @Binding var selection: TranslationTarget?
    @Binding var preferredTarget: TranslationTarget
    let defaultTarget: TranslationTarget
    @ScaledMetric(relativeTo: .title3) private var leading: CGFloat = 12
    @ScaledMetric(relativeTo: .body) private var longPreviewSpacing: CGFloat = 8
    @State private var truncated = false
    @State private var reading = false
    @State private var copied = false
    @State private var transient = TranslationState()
    @State private var pendingPreference: TranslationTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            content(preview: true)
            if entry.isLongNote {
                if saved && session.openNote == nil { NotePlayback(source: .note(entry.id)) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        if saved { TranscriptModelMenu(session: session, entry: entry) }
                        Spacer(minLength: 0)
                        duration
                        details
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        if saved { TranscriptModelMenu(session: session, entry: entry) }
                        HStack { duration; Spacer(); details }
                    }
                }
                .font(.footnote)
            } else if truncated {
                Button { reading = true } label: {
                    Label("Expand", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("expandTranscript")
            }
        }
        .onChange(of: selection) { target in
            speech.stopTranslation(entry.id)
            if target == nil { pendingPreference = nil }
        }
        .onChange(of: entry.selectedModel) { _ in
            speech.stopNote(entry.id)
            copied = false
            pendingPreference = nil
        }
        .onPreferenceChange(PreviewOverflow.self) { truncated = $0 }
        .accessibilityHidden(reading)
        .sheet(isPresented: $reading, onDismiss: { copied = false }) {
            NavigationStack {
                ScrollViewReader { scroll in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            content(preview: false)
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                    .onChange(of: selection != nil) { visible in
                        if visible { scroll.scrollTo("translationStart", anchor: .top) }
                    }
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    if saved { quickActions(preview: false).padding(.horizontal, 20).background(.bar) }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Done") { reading = false }.accessibilityIdentifier("closeTranscript")
                    }
                    ToolbarItemGroup(placement: .navigationBarTrailing) {
                        if saved {
                            NoteListenButton(entry: entry, session: session, inReader: true)
                        }
                        TranscriptActionButton(symbol: copied ? "checkmark" : "doc.on.doc",
                                               label: copied ? "Copied" : "Copy transcript", highlighted: copied) {
                            UIPasteboard.general.string = entry.displayedText
                            copied = true
                        }
                        .frame(width: 44, height: 44)
                        .accessibilityIdentifier("copyFullTranscript")
                        .task(id: copied) {
                            guard copied else { return }
                            try? await Task.sleep(nanoseconds: 1_600_000_000)
                            if !Task.isCancelled { copied = false }
                        }
                    }
                }
            }
            .presentationDragIndicator(.visible)
        }
    }

    private func quickActions(preview: Bool) -> some View {
        HStack {
            TranscriptModelMenu(session: session, entry: entry, inReader: !preview)
            Spacer(minLength: 8)
            TranslationToggle(entry: entry, selection: $selection, defaultTarget: defaultTarget, inReader: !preview)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var duration: some View {
        if let duration = entry.duration {
            Label(SavedTranscript.elapsed(duration), systemImage: entry.continuous ? "infinity" : "clock")
                .foregroundStyle(Color(uiColor: .secondaryLabel))
                .monospacedDigit().accessibilityIdentifier("noteDuration")
        }
    }

    private var details: some View {
        Button {
            if saved { speech.close(); session.openNote = entry }
            else { reading = true }
        } label: {
            HStack(spacing: 6) {
                Text("Details").fontWeight(.medium)
                Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("expandTranscript")
    }

    // Cached-to-cached switches also complete immediately, even though both have a result.
    private func completedSelection(for request: TranslationRequest) -> TranslationTarget? {
        let key = request.cacheKey
        return entry.translations[key] != nil || transient.unsaved[key] != nil ? request.target : nil
    }

    @ViewBuilder private func content(preview: Bool) -> some View {
        let compact = preview && entry.isLongNote
        NoteText(text: entry.displayedText, preview: preview && (!detail || compact), limit: compact ? 7 : 5)
            .accessibilityIdentifier(preview ? "transcript" : "fullTranscript")
            .font(preview && latest && !compact ? .title2.weight(.medium) : .body)
            .lineSpacing(compact ? longPreviewSpacing : leading)
            .padding(.vertical, (compact ? longPreviewSpacing : leading) / 2)
        if saved && !compact {
            NotePlayback(source: .note(entry.id))
            if preview { quickActions(preview: true) }
            else { RefinementProgress(session: session, id: entry.id) }
        }
        if saved, !compact, let selection {
            let request = TranslationRequest(entry, target: selection)
            Divider().padding(.top, 8).id("translationStart")
            TranslationResult(session: session, request: request, translations: entry.translations,
                              preview: preview && !detail, active: session.openNote == nil && (!preview || !reading),
                              transient: $transient, closeInline: { self.selection = nil }) { language in
                pendingPreference = language
                self.selection = language
            }
            .id(request.cacheKey)
            .task(id: completedSelection(for: request)) {
                guard pendingPreference == selection, completedSelection(for: request) != nil else { return }
                preferredTarget = selection
                pendingPreference = nil
            }
        }
    }
}

/// Plain system buttons keep the whole 44-point cell tappable.
struct TranscriptActionButton: UIViewRepresentable {
    let symbol: String
    let label: String
    let highlighted: Bool
    let action: () -> Void

    final class Coordinator {
        var perform: () -> Void = {}
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.setPreferredSymbolConfiguration(.init(pointSize: 16, weight: .medium), forImageIn: .normal)
        let handler: UIActionHandler = { [weak coordinator = context.coordinator] _ in coordinator?.perform() }
        button.addAction(UIAction(handler: handler), for: .primaryActionTriggered)
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.perform = action
        button.isEnabled = context.environment.isEnabled
        button.tintColor = highlighted ? .systemBlue : .secondaryLabel
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.accessibilityLabel = label
    }
}

private struct RecordingDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dimmed = false

    var body: some View {
        Circle().fill(.orange).frame(width: 10, height: 10)
            .opacity(dimmed && !reduceMotion ? 0.35 : 1)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.85).repeatForever(), value: dimmed)
            .onAppear { dimmed = true }
            .accessibilityHidden(true)
    }
}

/// A short history of microphone levels; updating this view does not redraw transcript history.
struct RecordingFeedback: View {
    let readLevel: () -> CGFloat
    let reduceMotion: Bool
    private static let restingHeights: [CGFloat] = [4, 9, 6, 14, 7, 10, 4]
    @State private var levels = Array(repeating: CGFloat.zero, count: Self.restingHeights.count)

    var body: some View {
        Group {
            if reduceMotion {
                Image(systemName: "waveform")
            } else {
                HStack(spacing: 2) {
                    ForEach(levels.indices, id: \.self) { index in
                        let base = Self.restingHeights[index]
                        Capsule().frame(width: 2.5, height: base + levels[index] * (22 - base))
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

/// Keep the user's place when reviewing earlier speech. The bottom marker
/// sits outside the lazy paragraphs, so it can be reached from any position.
private struct LiveTranscript: View {
    let paragraphs: [String]
    let draft: String
    let leading: CGFloat
    @State private var reviewing = false
    @State private var contentHeight: CGFloat = 0
    @State private var previousTop: CGFloat = 0

    var body: some View {
        GeometryReader { viewport in
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        LazyVStack(alignment: .leading, spacing: 16) {
                            ForEach(paragraphs.indices, id: \.self) { index in
                                Text(verbatim: paragraphs[index])
                                    .accessibilityIdentifier("liveParagraph-\(index)")
                            }
                        }
                        Text(verbatim: draft)
                            .padding(.top, paragraphs.isEmpty ? 0 : 16)
                            .accessibilityIdentifier("liveTranscript")
                        Color.clear.frame(height: 12).id("draftEnd").accessibilityHidden(true)
                    }
                    .font(.title3).lineSpacing(leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24).padding(.top, 24)
                    .onGeometryChange(for: CGRect.self) { view in
                        view.frame(in: .named("liveScroll"))
                    } action: { frame in
                        // Growing text moves the bottom edge. Scrolling back
                        // moves the top edge, even with a trackpad or VoiceOver.
                        if frame.maxY <= viewport.size.height + 8 {
                            reviewing = false
                        } else if frame.minY > previousTop + 1 && frame.height == contentHeight {
                            reviewing = true
                        }
                        previousTop = frame.minY
                        contentHeight = frame.height
                    }
                }
                .coordinateSpace(name: "liveScroll")
                .accessibilityIdentifier("liveScroll")
                .onChange(of: contentHeight) { _ in
                    if !reviewing { proxy.scrollTo("draftEnd", anchor: .bottom) }
                }
                .onChange(of: viewport.size) { _ in
                    if !reviewing { proxy.scrollTo("draftEnd", anchor: .bottom) }
                }
                .overlay(alignment: .bottomTrailing) {
                    if reviewing {
                        Button {
                            reviewing = false
                            proxy.scrollTo("draftEnd", anchor: .bottom)
                        } label: {
                            Image(systemName: "arrow.down").font(.headline)
                                .frame(width: 46, height: 46)
                                .background(.regularMaterial, in: Circle())
                                .shadow(color: .black.opacity(0.14), radius: 6, y: 2)
                        }
                        .accessibilityLabel("နောက်ဆုံးစာသို့ သွားရန်")
                        .accessibilityIdentifier("returnToLive")
                        .padding(12)
                    }
                }
            }
        }
    }
}
