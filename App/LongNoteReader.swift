import SwiftUI

struct LongNoteReader: View {
    @EnvironmentObject private var speech: NoteSpeech
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ObservedObject var session: RecordingSession
    let id: UUID
    @State private var selection: TranslationTarget?
    @Binding var preferredTarget: TranslationTarget
    let defaultTarget: TranslationTarget

    @State private var query = ""
    @State private var searching = false
    @FocusState private var searchFocused: Bool
    @State private var copied = false
    @State private var audioExport: ReadingExport?
    @State private var editing: Editing?
    @State private var transient = TranslationState()
    @State private var pending: TranslationTarget?
    @State private var lastTarget: TranslationTarget?
    @ScaledMetric(relativeTo: .body) private var leading: CGFloat = 9

    private struct Editing: Identifiable {
        let id = UUID()
        let original: SavedTranscript
        let range: Range<String.Index>
        let start: TimeInterval
    }

    var body: some View {
        NavigationStack {
            if let entry = session.entries.first(where: { $0.id == id }) {
                document(entry)
                    .onChange(of: entry.selectedModel) { _ in
                        speech.stopNote(id)
                        selection = nil
                        copied = false
                        endSearch()
                    }
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button("Done") { dismiss() }.accessibilityIdentifier("closeTranscript")
                        }
                        ToolbarItemGroup(placement: .navigationBarTrailing) {
                            if selection == nil {
                                Button {
                                    let text = entry.displayedText
                                    edit(entry, range: text.startIndex..<text.endIndex)
                                } label: { Label("Edit", systemImage: "pencil") }
                                .disabled(session.isRefining(id))
                                .accessibilityIdentifier("editLongNote")
                            }
                            Menu {
                                if let text = displayed(entry), selection == nil || selection == .english {
                                    Button { audioExport = ReadingExport(text: text) } label: {
                                        Label("Save Audio", systemImage: "arrow.down.to.line")
                                    }.accessibilityIdentifier("saveNoteAudio")
                                }
                                if entry.recording != nil {
                                    ShareLink(item: session.recordingURL(id)) {
                                        Label("Share Original Recording", systemImage: "waveform")
                                    }
                                }
                            } label: { Label("Audio", systemImage: "waveform.circle") }
                            .disabled(entry.recording == nil && (displayed(entry) == nil || (selection != nil && selection != .english)))
                            .accessibilityIdentifier("noteAudioMenu")
                            ShareLink(item: displayed(entry) ?? entry.displayedText)
                                .disabled(displayed(entry) == nil)
                        }
                    }
            }
        }
        .onChange(of: selection) { target in
            if let target { lastTarget = target } else { pending = nil }
            endSearch()
            copied = false
            speech.stopNote(id)
        }
        .onDisappear { speech.stopNote(id) }
        .sheet(item: $audioExport) { ReadingExportView(export: $0, rate: speech.voice.rate) }
        .sheet(item: $editing) { edit in
            let original = edit.original.displayedText
            TranscriptEditor(text: String(original[edit.range]), entry: edit.original, session: session, start: edit.start) { replacement in
                var updated = original
                updated.replaceSubrange(edit.range, with: replacement)
                try session.saveEdit(updated, for: edit.original)
                lastTarget = nil
                copied = false
            }
            .environmentObject(speech)
        }
    }

    private func edit(_ entry: SavedTranscript, range: Range<String.Index>, start: TimeInterval = 0) {
        speech.stopNote(id)
        editing = Editing(original: entry, range: range, start: start)
    }

    private func displayed(_ entry: SavedTranscript) -> String? {
        guard let selection else { return entry.displayedText }
        let key = TranslationRequest(entry, target: selection).cacheKey
        return entry.translations[key] ?? transient.unsaved[key]
    }

    private func document(_ entry: SavedTranscript) -> some View {
        let controlPadding: CGFloat = verticalSizeClass == .compact ? 4 : 12
        let text = displayed(entry)
        let request = TranslationRequest(entry, target: selection ?? .english)
        let source: NoteSpeech.Source = selection == nil ? .note(id) : .translation(id, request.cacheKey)
        return VStack(spacing: 4) {
            if let notice = session.notice {
                HStack {
                    Text(notice.text).font(.footnote).lineSpacing(4)
                    Spacer(minLength: 0)
                    Button { session.dismissNotice(notice.id) } label: {
                        Label("Dismiss", systemImage: "xmark.circle.fill")
                            .labelStyle(.iconOnly).frame(width: 44, height: 44)
                    }
                }
                .foregroundStyle(.secondary).padding(.horizontal)
            }
            if selection == nil {
                HStack {
                    TranscriptModelMenu(session: session, entry: entry, inReader: true)
                    Spacer()
                    Text(verbatim: SavedTranscript.elapsed(entry.duration ?? 0))
                        .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20).frame(maxWidth: 680)
            }
            RefinementProgress(session: session, id: id).padding(.horizontal, 20)
            if selection != nil {
                TranslationResult(session: session, request: request, translations: entry.translations,
                                  preview: false, active: true, transient: $transient,
                                  duration: entry.duration) { target in
                    pending = target
                    selection = target
                }
                .id(request.cacheKey)
                .padding(.horizontal, 20).frame(maxWidth: 680)
                .task(id: text != nil) {
                    guard text != nil, pending == request.target else { return }
                    preferredTarget = request.target
                    pending = nil
                }
            }
            if let text {
                paragraphs(text, entry: entry)
                    .id(request.cacheKey + (selection == nil ? "-original" : ""))
                    .scrollDismissesKeyboard(.interactively)
                NotePlayback(source: source).padding(.horizontal)
            } else { Spacer() }
            Divider()
            if searching, text != nil {
                searchBar.padding(.vertical, controlPadding)
            } else {
                HStack {
                    TranslationToggle(entry: entry, selection: $selection,
                                      defaultTarget: lastTarget ?? defaultTarget, inReader: true)
                    Spacer()
                    if let text {
                        if selection == nil || selection == .english || SystemReading.voice(request.target.rawValue) != nil {
                            if selection == nil { NoteListenButton(entry: entry, session: session, inReader: true) }
                            else { NoteSpeaker(source: source, text: text, target: request.target.rawValue) }
                            Spacer()
                        }
                        Button { searching = true } label: {
                            Label("စာရှာရန်", systemImage: "magnifyingglass")
                                .labelStyle(.iconOnly).frame(width: 44, height: 44)
                        }
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("searchNote")
                        Spacer()
                        TranscriptActionButton(symbol: copied ? "checkmark" : "doc.on.doc",
                                               label: copied ? "Copied" : "Copy displayed text", highlighted: copied) {
                            UIPasteboard.general.string = text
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
                .padding(.horizontal, 20).frame(maxWidth: 470)
                .padding(.vertical, controlPadding)
            }
        }
    }

    private func endSearch() {
        searchFocused = false
        searching = false
        query = ""
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("စာရှာရန်", text: $query)
                    .focused($searchFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .accessibilityIdentifier("noteSearchText")
                    .onAppear { searchFocused = true }
                if !query.isEmpty {
                    Button { query = ""; searchFocused = true } label: {
                        Label("Clear search", systemImage: "xmark.circle.fill")
                            .labelStyle(.iconOnly).frame(width: 44, height: 44)
                    }.foregroundStyle(.secondary)
                }
            }
            .padding(.leading, 14)
            .frame(minHeight: 44)
            .background(Color(uiColor: .secondarySystemFill), in: Capsule())
            Button(action: endSearch) {
                Label("Close search", systemImage: "xmark")
                    .labelStyle(.iconOnly).frame(width: 44, height: 44)
            }.accessibilityIdentifier("closeNoteSearch")
        }
        .padding(.horizontal, 16).frame(maxWidth: 680)
    }

    private func paragraphs(_ text: String, entry: SavedTranscript) -> some View {
        let lines = text.split(whereSeparator: \.isNewline).filter { !$0.allSatisfy(\.isWhitespace) }
        let matching = lines.indices.filter { query.isEmpty || lines[$0].localizedCaseInsensitiveContains(query) }
        let offsets = selection == nil ? entry.recording?.paragraphs ?? [] : []
        let timed = !offsets.isEmpty && offsets.count == lines.count
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if matching.isEmpty { Text("ရှာမတွေ့ပါ။").foregroundStyle(.secondary) }
                ForEach(matching, id: \.self) { index in
                    let line = lines[index]
                    let active = timed && speech.source == .note(id) && speech.paragraph == index
                    Text(verbatim: String(line))
                        .lineSpacing(leading)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.accentColor.opacity(0.14)).padding(-5)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            guard timed else { return }
                            searchFocused = false
                            speech.replay(entry, url: session.recordingURL(id), at: offsets[index])
                        }
                        .accessibilityAddTraits(timed ? .isButton : [])
                        .accessibilityAddTraits(active ? .isSelected : [])
                        .accessibilityHint(timed ? "Play from this paragraph" : "")
                        .accessibilityLabel(Text(verbatim: String(line)))
                        .accessibilityIdentifier("longParagraph-\(index)")
                        .contextMenu {
                            Button { UIPasteboard.general.string = String(line) } label: {
                                Label("Copy paragraph", systemImage: "doc.on.doc")
                            }
                            if selection == nil && !session.isRefining(id) {
                                Button { edit(entry, range: line.startIndex..<line.endIndex, start: timed ? offsets[index] : 0) } label: {
                                    Label("Edit paragraph", systemImage: "pencil")
                                }
                            }
                        }
                }
            }
            .padding(20).frame(maxWidth: 680)
        }
    }
}

/// Switching an existing version never needs the model or the audio again.
struct TranscriptModelOptions: View {
    @EnvironmentObject private var speech: NoteSpeech
    @ObservedObject var session: RecordingSession
    let entry: SavedTranscript
    let available: [SpeechModel]
    var showOriginal = false

    var body: some View {
        if showOriginal || !entry.alternatives.isEmpty {
            Picker("စာသား ရွေးရန်", selection: Binding(get: { entry.selectedAlternative?.model }, set: { choice in
                speech.stopNote(entry.id)
                session.selectModel(choice, for: entry.id)
            })) {
                Text("Freococo").tag(nil as SpeechModel?)
                ForEach(entry.alternatives, id: \.model.repositoryID) { result in
                    Text(verbatim: result.model.name).tag(Optional(result.model))
                }
            }.pickerStyle(.inline)
        }
        if !available.isEmpty {
            Section("Transcribe Again") {
                ForEach(available, id: \.repositoryID) { model in
                    Button { session.refine(entry.id, with: model) } label: {
                        Label(model.name, systemImage: "waveform")
                    }
                }
            }
        }
    }
}

struct TranscriptModelMenu: View {
    @EnvironmentObject private var speech: NoteSpeech
    @ObservedObject private var nara = ModelAssets.nara
    @ObservedObject private var raj = ModelAssets.raj
    @ObservedObject var session: RecordingSession
    let entry: SavedTranscript
    var inReader = false
    @State private var managing = false

    var body: some View {
        let name = entry.selectedAlternative?.model.name ?? "Freococo"
        let available = session.availableModels(for: entry)
        return Menu {
            TranscriptModelOptions(session: session, entry: entry, available: available, showOriginal: true)
            if !session.hasAudioForRefinement(entry) {
                if entry.recording == nil {
                    Text("A saved recording is needed for a new transcription.")
                } else {
                    Text("This recording can be played but has no usable transcription timing.")
                }
            }
            Button {
                speech.close()
                managing = true
            } label: {
                Label("Manage Models", systemImage: "square.stack.3d.up")
            }.accessibilityIdentifier("manageTranscriptModels")
        } label: {
            HStack(spacing: 4) {
                Text(verbatim: name)
                Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
            }
            .font(.footnote.weight(.medium)).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Speech recognition model")
        .accessibilityValue(name)
        .accessibilityIdentifier(inReader ? "readerModel" : "transcriptModel")
        .sheet(isPresented: $managing) { ModelsView(session: session) }
    }
}

struct RefinementProgress: View {
    @ObservedObject var session: RecordingSession
    let id: UUID
    @ScaledMetric(relativeTo: .footnote) private var spacing: CGFloat = 10

    var body: some View {
        if let model = session.refiningModel(id) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("\(model.name) ဖြင့် ပြန်စစ်နေသည်…")
                    .font(.footnote).foregroundStyle(.secondary)
                    .lineSpacing(spacing / 2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button("Cancel") { session.cancelRefinement(id) }
                    .buttonStyle(.borderless).font(.footnote).frame(minHeight: 44)
            }
        }
    }
}
