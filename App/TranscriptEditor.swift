import SwiftUI

struct TranscriptEditor: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var draft: String
    @State private var confirmingDiscard = false
    @State private var saveFailed = false
    @State private var conflict = false
    @ScaledMetric(relativeTo: .body) private var leading: CGFloat = 8
    private let original: String
    private let save: (String) throws -> Void

    init(text: String, save: @escaping (String) throws -> Void) {
        original = text
        _draft = State(initialValue: text)
        self.save = save
    }

    private var changed: Bool { !draft.utf8.elementsEqual(original.utf8) }

    var body: some View {
        NavigationStack {
            TextEditor(text: $draft)
                .font(.body).lineSpacing(leading)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused)
                .accessibilityLabel("Transcript").accessibilityIdentifier("editTranscript")
                .padding(.horizontal, 15).padding(.vertical, 8)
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
