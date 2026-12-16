import SwiftUI

struct TranscriptEditor: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var draft: String
    @State private var confirmingDiscard = false
    @State private var saveFailed = false
    @State private var conflict = false
    @ScaledMetric(relativeTo: .body) private var leading: CGFloat = 8
    @EnvironmentObject private var speech: NoteSpeech
    @ObservedObject var session: RecordingSession
    private let id: UUID
    private let start: TimeInterval
    private let original: String
    private let save: (String) throws -> Void

    init(text: String, entry: SavedTranscript, session: RecordingSession, start: TimeInterval = 0, save: @escaping (String) throws -> Void) {
        self.session = session
        id = entry.id
        self.start = start
        original = text
        _draft = State(initialValue: text)
        self.save = save
    }

    private var changed: Bool { !draft.utf8.elementsEqual(original.utf8) }

    private func playbackBar(_ entry: SavedTranscript) -> some View {
        let playing = speech.source == .editor(id) && speech.original != nil
        return VStack(spacing: 6) {
            if !playing {
                Button {
                    speech.replay(entry, url: session.recordingURL(id), at: start, editing: true)
                } label: {
                    Label("Play Original", systemImage: "waveform")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tint)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 44)
                        .background {
                            if #available(iOS 26, *) {
                                Color.clear.glassEffect(.regular.interactive(), in: Capsule())
                            } else {
                                Capsule().fill(Color.accentColor.opacity(0.1))
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            NotePlayback(source: .editor(id))
        }
        .padding(.horizontal, playing ? 16 : 0)
        .padding(.vertical, playing ? 6 : 0)
        .background {
            if playing {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.regularMaterial)
            }
        }
        .frame(maxWidth: 480)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    var body: some View {
        NavigationStack {
            TextEditor(text: $draft)
                .font(.body).lineSpacing(leading)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused)
                .accessibilityLabel("Transcript").accessibilityIdentifier("editTranscript")
                .padding(.horizontal, 15).padding(.vertical, 8)
                .safeAreaInset(edge: .bottom) {
                    if let entry = session.entries.first(where: { $0.id == id }), entry.recording != nil {
                        playbackBar(entry)
                    }
                }
                .onDisappear { speech.stopNote(id) }
                .navigationTitle("Edit Note")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            if changed { confirmingDiscard = true }
                            else { dismiss() }
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            do {
                                try save(draft)
                                dismiss()
                            } catch {
                                conflict = error is RecordingSession.TranscriptChanged
                                saveFailed = true
                            }
                        }
                        .disabled(!changed || draft.allSatisfy(\.isWhitespace) || draft.utf8.contains(0))
                    }
                }
                .onAppear { focused = true }
                .alert("Discard unsaved changes?", isPresented: $confirmingDiscard) {
                    Button("Discard", role: .destructive) { dismiss() }
                    Button("Keep Editing", role: .cancel) { focused = true }
                }
                .alert("Couldn’t save changes", isPresented: $saveFailed) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(conflict ? "This note changed. Copy your edits before reopening it." : "Your edits are still here. Try saving again.")
                }
        }
        .interactiveDismissDisabled(changed)
    }
}
