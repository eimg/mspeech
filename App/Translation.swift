import CryptoKit
import SwiftUI
import UIKit

enum TranslationTarget: String {
    case english = "en"

    var name: String {
        switch self { case .english: return "English" }
    }

    var pack: ModelPack {
        switch self { case .english: return .english }
    }
}

struct TranslationRequest: Equatable {
    let id: UUID
    let source: String
    let target: TranslationTarget
    let cacheKey: String

    init(_ note: SavedTranscript, target: TranslationTarget = .english) {
        id = note.id
        source = note.displayedText
        self.target = target
        let digest = Data(SHA256.hash(data: Data(source.utf8))).base64EncodedString()
        cacheKey = "\(target.rawValue)/\(target.pack.revision)/\(digest)"
    }

    func matches(_ note: SavedTranscript) -> Bool {
        id == note.id && source.utf8.elementsEqual(note.displayedText.utf8)
    }
}

// Serialize large models with optional speech refinement, independently of live ASR.
extension OptionalTranscriber {
    func translate(_ request: TranslationRequest, files: ModelFiles) throws -> String {
        try Task.checkCancellation()
        guard files.model == request.target.pack.model else { throw URLError(.fileDoesNotExist) }
        let model = try EnglishTranslator(directory: files.directory.path)
        let output = try model.translate(request.source, cancelled: { Task.isCancelled })
        try Task.checkCancellation()
        return output
    }
}

struct TranslationSheet: View {
    @ObservedObject var session: RecordingSession
    let noteID: UUID
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .body) private var spacing = 10.0

    private var note: SavedTranscript? { session.entries.first { $0.id == noteID } }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let note {
                    let request = TranslationRequest(note)
                    VStack(alignment: .leading, spacing: 20) {
                        Label("Burmese", systemImage: "waveform")
                            .font(.headline).foregroundStyle(.secondary)
                        Text(verbatim: request.source)
                            .lineSpacing(spacing).textSelection(.enabled)
                            .accessibilityIdentifier("translationSource")
                        Text(verbatim: note.selectedAlternative?.model.name ?? "Freococo")
                            .font(.caption).foregroundStyle(.secondary)
                        Divider()
                        Label(request.target.name, systemImage: "character.bubble")
                            .font(.headline).foregroundStyle(.tint)
                        TranslationResult(session: session, request: request,
                                          cached: note.translations[request.cacheKey])
                            .id(request.cacheKey)
                    }
                    .frame(maxWidth: 600, alignment: .leading)
                    .padding(24)
                }
            }
            .navigationTitle("Translation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("closeTranslation")
                }
            }
        }
        .onChange(of: note == nil) { if $0 { dismiss() } }
    }
}

private struct TranslationResult: View {
    @ObservedObject var session: RecordingSession
    let request: TranslationRequest
    let cached: String?
    @ObservedObject private var assets = ModelAssets.english
    @State private var failure: String?
    @State private var retry = 0
    @State private var copied = false
    @State private var unsaved: String?

    var body: some View {
        if let result = cached ?? unsaved {
            Text(verbatim: result).font(.title3).textSelection(.enabled)
                .accessibilityIdentifier("translationResult")
            Text("Check names, numbers and dates against the Burmese text before sharing.")
                .font(.footnote).foregroundStyle(.secondary)
            if cached == nil {
                Text("This translation couldn’t be saved. You can still copy or share it.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack { resultActions(result) }
                VStack(alignment: .leading) { resultActions(result) }
            }
            .buttonStyle(.bordered)
        } else if let files = assets.installedFiles {
            translationProgress(files)
        } else {
            TranslationDownload(assets: assets)
        }
    }

    @ViewBuilder private func resultActions(_ result: String) -> some View {
        Button {
            UIPasteboard.general.string = result
            copied = true
            UIAccessibility.post(notification: .announcement, argument: "Translation copied")
        } label: {
            Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
        }
        .accessibilityIdentifier("copyTranslation")
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if !Task.isCancelled { copied = false }
        }
        ShareLink(item: result).accessibilityIdentifier("shareTranslation")
    }

    private func translationProgress(_ files: ModelFiles) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let failure {
                Text(failure).foregroundStyle(.secondary)
                Button("Try Again") { retry += 1 }
            } else {
                ProgressView("Translating on this device…")
            }
        }
        .task(id: retry) {
            failure = nil
            do {
                let result = try await OptionalTranscriber.shared.translate(request, files: files)
                try Task.checkCancellation()
                guard assets.state == .ready else { return }
                do { try session.saveTranslation(result, for: request) }
                catch { if !Task.isCancelled { unsaved = result } }
            } catch {
                if !Task.isCancelled { failure = error.localizedDescription }
            }
        }
    }
}

struct TranslationModels: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Burmese to English") { TranslationDownload(assets: .english) }
            }
            .navigationTitle("Translation Models")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

private struct TranslationDownload: View {
    @ObservedObject var assets: ModelAssets
    @State private var removing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("MyanmarTranslator 210M Pro").font(.headline)
            Text("Translate saved notes offline. Your text stays on this device.")
                .font(.subheadline).foregroundStyle(.secondary)
            Text(assets.pack.downloadBytes, format: .byteCount(style: .decimal, allowedUnits: [.mb]))
                .font(.subheadline).foregroundStyle(.secondary)
            switch assets.state {
            case .absent:
                Button("Download English Model") { assets.download() }
                    .accessibilityIdentifier("downloadEnglish")
            case .downloading, .checking:
                if assets.state == .checking {
                    ProgressView("Checking model…")
                } else {
                    ProgressView(value: assets.progress) { Text("Downloading…") }
                        currentValueLabel: { Text(assets.progress, format: .percent) }
                }
                Button("Cancel Download", role: .cancel) { assets.remove() }
            case .failed(let reason):
                Text(reason).font(.footnote).foregroundStyle(.secondary)
                Button("Retry Download") { assets.download() }
                Button("Remove Download", role: .destructive) { removing = true }
            case .ready:
                Label("Available offline", systemImage: "checkmark.circle").foregroundStyle(.secondary)
                Button("Remove Model", role: .destructive) { removing = true }
            }
        }
        .buttonStyle(.bordered)
        .padding(.vertical, 6)
        .alert("Remove English model?", isPresented: $removing) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) { assets.remove() }
        } message: {
            Text("Saved translations stay with your notes. You can download the model again.")
        }
    }
}
