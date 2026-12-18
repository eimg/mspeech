import CryptoKit
import SwiftUI
import Translation

struct TranslationTarget: RawRepresentable, Hashable, Sendable {
    let rawValue: String

    static let english = Self(rawValue: "en")
    static let lastUsedKey = "translationLanguage"
    static let pinnedKey = "defaultTranslationLanguage"

    static func preferred(in defaults: UserDefaults = .standard) -> Self {
        let pinned = defaults.string(forKey: pinnedKey) ?? ""
        return Self(rawValue: pinned.isEmpty ? defaults.string(forKey: lastUsedKey) ?? english.rawValue : pinned)
    }

    static let japanese = Self(rawValue: "ja")
    static let thai = Self(rawValue: "th")
    static let chinese = Self(rawValue: "zh-Hans")
    static let korean = Self(rawValue: "ko")
    static let primary: [Self] = [.english, .japanese, .thai, .korean]

    init(rawValue: String) { self.rawValue = rawValue }

    init(_ language: Locale.Language) {
        // Preserve the original Chinese cache key and distinguish the two scripts.
        if language.languageCode == "zh" {
            rawValue = language.script == "Hant" ? "zh-Hant" : "zh-Hans"
        } else {
            rawValue = language.minimalIdentifier
        }
    }

    var staysInMoreLanguages: Bool { rawValue == "zh-Hans" || rawValue == "zh-Hant" }

    var name: String {
        switch rawValue {
        case "zh-Hans": return "Simplified Chinese"
        case "zh-Hant": return "Traditional Chinese"
        default: return Locale(identifier: "en").localizedString(forIdentifier: rawValue) ?? rawValue
        }
    }

    var menuTitle: String {
        switch rawValue {
        case "zh-Hans": return "\(name) · 简体中文"
        case "zh-Hant": return "\(name) · 繁體中文"
        default:
            guard let native = Locale(identifier: rawValue).localizedString(forIdentifier: rawValue),
                  native != name else { return name }
            return "\(name) · \(native)"
        }
    }
}

struct TranslationLanguages {
    let primary: [TranslationTarget]
    let more: [TranslationTarget]
    let installed: Set<TranslationTarget>

    init(supported: Set<TranslationTarget>, installed: Set<TranslationTarget> = []) {
        self.installed = installed
        primary = TranslationTarget.primary.filter { $0 == .english || supported.contains($0) }
        more = supported.subtracting(TranslationTarget.primary).sorted { $0.name < $1.name }
    }

    func choices(for selected: TranslationTarget) -> (quick: [TranslationTarget], more: [TranslationTarget]) {
        if selected.staysInMoreLanguages {
            // A saved Chinese result stays selectable while the device catalog loads.
            let submenu = more.contains(selected) ? more : (more + [selected]).sorted { $0.name < $1.name }
            return (primary, submenu)
        }
        let quick = primary.contains(selected) ? primary : [selected] + primary
        return (quick, more.filter { $0 != selected })
    }

    // All open cards and the reader share one lookup. Check support without requesting downloads.
    @available(iOS 18, *)
    static let catalog = Task { await load() }

    // On a cold launch the system may briefly report an installed pair as only supported.
    // Recheck just the requested pair before prompting.
    @available(iOS 18, *)
    static func packStatus(_ check: () async -> LanguageAvailability.Status) async throws -> LanguageAvailability.Status {
        let status = await check()
        try Task.checkCancellation()
        guard status == .supported else { return status }
        try await Task.sleep(for: .milliseconds(300))
        let confirmed = await check()
        try Task.checkCancellation()
        return confirmed
    }

    @available(iOS 18, *)
    static func load(recheckMissingPacks: Bool = false) async -> Self {
        #if DEBUG && targetEnvironment(simulator)
        if let fixture = ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_LANGUAGES"] {
            let installed = ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_INSTALLED_LANGUAGES"] ?? ""
            return Self(supported: Set(fixture.split(separator: ",").map { TranslationTarget(rawValue: String($0)) }),
                        installed: Set(installed.split(separator: ",").map { TranslationTarget(rawValue: String($0)) }))
        }
        #endif
        let availability = LanguageAvailability()
        let english = Locale.Language(identifier: "en")
        var supported = Set<TranslationTarget>()
        var installed = Set<TranslationTarget>()
        var pending: [Locale.Language] = []
        for language in await availability.supportedLanguages where language.languageCode != "en" {
            if Task.isCancelled { break }
            let status = await availability.status(from: english, to: language)
            if status == .installed || status == .supported {
                supported.insert(TranslationTarget(language))
                if status == .installed { installed.insert(TranslationTarget(language)) }
                else if recheckMissingPacks { pending.append(language) }
            }
        }
        // Only Settings displays installation status. Wait once for the whole list.
        if !pending.isEmpty {
            try? await Task.sleep(for: .milliseconds(300))
            let refreshed = LanguageAvailability()
            for language in pending {
                if Task.isCancelled { break }
                if await refreshed.status(from: english, to: language) == .installed {
                    installed.insert(TranslationTarget(language))
                }
            }
        }
        return Self(supported: supported, installed: installed)
    }
}

@available(iOS 18, *)
struct DefaultTranslationLanguage: View {
    @AppStorage(TranslationTarget.pinnedKey) private var pinned = ""
    @Environment(\.dismiss) private var dismiss
    var closeMenu: (() -> Void)? = nil
    @State private var languages: TranslationLanguages?
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var english = ModelAssets.english
    @AppStorage(TranslationTarget.lastUsedKey) private var lastUsed = TranslationTarget.english

    var body: some View {
        SpeechMenuPage(identifier: "closeDefaultLanguage", closeMenu: closeMenu) {
            List {
                Section {
                    option("Last Used", value: "", detail: lastUsed.name + " · " + status(lastUsed))
                } footer: {
                    Text("Applies to new note translations. Install English in View Models and translate a note to download other languages.")
                }
                Section {
                    if let languages {
                        ForEach(languages.primary + languages.more, id: \.self) { target in
                            option(target.menuTitle, value: target.rawValue, detail: status(target))
                        }
                    } else {
                        ProgressView("Checking languages…")
                    }
                }
            }
            .navigationTitle("Default Translation Language")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                let current = await TranslationLanguages.load(recheckMissingPacks: true)
                if !Task.isCancelled { languages = current }
            }
        }
    }

    private func status(_ target: TranslationTarget) -> String {
        if target == .english {
            switch english.state {
            case .ready: return "Ready offline"
            case .checking: return "Checking model…"
            case .downloading: return "Downloading model…"
            case .paused: return "Model download paused"
            case .absent, .failed: return "English model required"
            }
        }
        guard let languages else { return "Checking…" }
        guard languages.primary.contains(target) || languages.more.contains(target) else { return "Unavailable" }
        let installed = languages.installed.contains(target)
        if !installed { return "Apple language download required" }
        return english.installedFiles == nil ? "Apple languages installed · English model required" : "Ready offline"
    }

    private func option(_ title: String, value: String, detail: String) -> some View {
        Button {
            pinned = value
            if let closeMenu { closeMenu() } else { dismiss() }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: title).foregroundStyle(.primary)
                    Text(verbatim: detail).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                if value == pinned { Image(systemName: "checkmark") }
            }
        }
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: detail))
        .accessibilityAddTraits(value == pinned ? .isSelected : [])
    }
}

struct TranslationRequest: Equatable {
    let id: UUID
    let source: String
    let target: TranslationTarget
    let cacheKey: String
    let englishKey: String
    private let suffix: String

    init(_ note: SavedTranscript, target: TranslationTarget = .english) {
        id = note.id
        source = note.displayedText
        self.target = target
        let digest = Data(SHA256.hash(data: Data(source.utf8))).base64EncodedString()
        // Preserve English cache keys from the original single-language release.
        suffix = "\(ModelPack.english.revision)/\(digest)"
        englishKey = "en/\(suffix)"
        cacheKey = target == .english ? englishKey : "\(target.rawValue)/apple-v1/\(suffix)"
    }

    func cachedLanguage(for key: String) -> TranslationTarget? {
        if key == englishKey { return .english }
        let parts = key.split(separator: "/", maxSplits: 1)
        guard parts.count == 2, parts[1] == "apple-v1/" + suffix else { return nil }
        return TranslationTarget(rawValue: String(parts[0]))
    }

    func needsEnglishModel(in note: SavedTranscript) -> Bool {
        note.translations[cacheKey] == nil && note.translations[englishKey] == nil
    }

    func matches(_ note: SavedTranscript) -> Bool {
        id == note.id && source.utf8.elementsEqual(note.displayedText.utf8)
    }
}

// Serialize large models with optional speech refinement, independently of live ASR.
extension OptionalTranscriber {
    // Do not suspend while the model is mapped. Actor reentrancy would let a
    // second translation or speech pass load another model between sections.
    func translateToEnglish(_ source: String, files: ModelFiles,
                            progress: @Sendable (Int, Int) -> Void = { _, _ in }) throws -> String {
        try Task.checkCancellation()
        guard files.model == .english else { throw URLError(.fileDoesNotExist) }
        let model = try EnglishTranslator(directory: files.directory.path)
        let parts = try TranslationDraft.sections(source, limit: 100)
        var results: [String] = []
        for part in parts {
            try Task.checkCancellation()
            if parts.count > 1 { progress(results.count + 1, parts.count) }
            let output = try model.translate(part, cancelled: { Task.isCancelled })
            try Task.checkCancellation()
            guard !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw SpeechProblem("No English translation was returned.")
            }
            results.append(output)
        }
        guard !results.isEmpty else { throw SpeechProblem("No English translation was returned.") }
        return results.joined(separator: "\n\n")
    }
}

struct TranslationDownloadSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let target: TranslationTarget
    let download: () -> Void

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var content: some View {
        VStack(spacing: 16) {
            Image(systemName: TranslationToggle.symbol)
                .font(.largeTitle).foregroundStyle(.tint).accessibilityHidden(true)
            Text("Translate to \(target.name)").font(.title2.bold())
            if target == .english {
                Text("Translate notes offline. Your text stays on this device.")
                    .foregroundStyle(.secondary)
            } else {
                Text("Download the English model first. Apple Translation uses the English result and may ask to download languages.")
                    .foregroundStyle(.secondary)
            }
            Button {
                download()
                dismiss()
            } label: {
                Text("Download · \(ModelPack.english.sizeLabel)").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
            .accessibilityIdentifier("download-English")
            Button("Not Now", role: .cancel) { dismiss() }
                .frame(minHeight: 44)
        }
        .multilineTextAlignment(.center)
        .padding(24)
    }
}

enum TranslationFailure: String {
    case unavailable = "ဘာသာပြန်နိုင်ခြင်းမရှိပါ"
    case cancelled = "ဘာသာပြန်ခြင်း ဆက်မလုပ်ခဲ့ပါ"

    init(_ error: Error) {
        if #available(iOS 26, *), case TranslationError.alreadyCancelled = error {
            self = .cancelled
            return
        }
        let nsError = error as NSError
        if error is CancellationError ||
            (nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError) ||
            (nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled) ||
            nsError.localizedDescription == "The operation was cancelled." {
            self = .cancelled
        } else if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error {
            self.init(underlying)
        } else {
            self = .unavailable
        }
    }
}

struct TranslationFailureRow: View {
    let failure: TranslationFailure
    let retry: () -> Void
    @ScaledMetric(relativeTo: .subheadline) private var leading: CGFloat = 10

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { content }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 2) { content }
        }
        .font(.subheadline)
        .lineSpacing(leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var content: some View {
        Text(verbatim: failure.rawValue)
            .foregroundStyle(.secondary)
            .padding(.vertical, leading / 2)
        Button(action: retry) {
            Text("ပြန်လုပ်ကြည့်မည်")
                .padding(.vertical, leading / 2)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("retryTranslation")
    }
}

// Keep failures and unsaved output across transitions between the card and reader.
struct TranslationState {
    var failures: [String: TranslationFailure] = [:]
    var unsaved: [String: String] = [:]
    #if DEBUG && targetEnvironment(simulator)
    var simulatePackCancellation = ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_CANCEL_PACK"] == "1"
    #endif
}

struct TranslationResult: View {
    @EnvironmentObject private var speech: NoteSpeech
    @State private var audioExport: ReadingExport?
    @ObservedObject var session: RecordingSession
    let request: TranslationRequest
    let translations: [String: String]
    let preview: Bool
    let active: Bool
    @Binding var transient: TranslationState
    var closeInline: (() -> Void)? = nil
    var duration: TimeInterval? = nil
    let select: (TranslationTarget) -> Void
    @ObservedObject private var assets = ModelAssets.english
    @State private var copied = false
    @State private var languages = TranslationLanguages(supported: Set(TranslationTarget.primary))
    @State private var section: String?

    private var result: String? { translations[request.cacheKey] ?? transient.unsaved[request.cacheKey] }

    var body: some View {
        HStack {
            if #available(iOS 18, *) {
                languageMenu.task { languages = await TranslationLanguages.catalog.value }
            } else {
                Text("English").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let duration {
                Text(verbatim: SavedTranscript.elapsed(duration))
                    .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
            }
            if let result, closeInline != nil {
                if request.target == .english || SystemReading.voice(request.target.rawValue) != nil {
                    NoteSpeaker(source: .translation(request.id, request.cacheKey), text: result, target: request.target.rawValue)
                }
                TranscriptActionButton(symbol: copied ? "checkmark" : "doc.on.doc",
                                       label: copied ? "Copied" : "Copy \(request.target.name) translation", highlighted: copied) {
                    UIPasteboard.general.string = result
                    copied = true
                }
                .frame(width: 44, height: 44)
                .accessibilityIdentifier(preview ? "copyTranslation" : "copyFullTranslation")
                .task(id: copied) {
                    guard copied else { return }
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    if !Task.isCancelled { copied = false }
                }
            }
            if let closeInline {
                Button(action: closeInline) {
                    Label("Close translation", systemImage: "xmark")
                        .labelStyle(.iconOnly).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.borderless).foregroundStyle(.secondary)
                .accessibilityIdentifier(preview ? "closeTranslation" : "closeFullTranslation")
            }
        }
        if let result {
            if closeInline != nil {
                NoteText(text: result, preview: preview).font(.body)
                    .accessibilityIdentifier(preview ? "translationResult" : "fullTranslation")
                NotePlayback(source: .translation(request.id, request.cacheKey))
                if request.target == .english {
                    Button {
                        audioExport = ReadingExport(text: result)
                    } label: {
                        Label("Save English Audio", systemImage: "arrow.down.to.line")
                            .font(.subheadline).frame(minHeight: 44)
                    }.buttonStyle(.borderless).accessibilityIdentifier("saveEnglishAudio")
                    .sheet(item: $audioExport) { ReadingExportView(export: $0, rate: speech.voice.rate) }
                }
            }
            if transient.unsaved[request.cacheKey] != nil {
                Text("This translation couldn’t be saved.").font(.footnote).foregroundStyle(.secondary)
                Button("Retry Save") { save(result) }
                    .buttonStyle(.borderless)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier(preview ? "retrySaveTranslation" : "retrySaveFullTranslation")
            }
        } else if !active {
            // Only the visible presentation should run inference or request an iOS download.
            progress
        } else if let failure = transient.failures[request.cacheKey] {
            TranslationFailureRow(failure: failure) { transient.failures[request.cacheKey] = nil }
        } else if let english = translations[request.englishKey] ?? transient.unsaved[request.englishKey] {
            if #available(iOS 18, *) {
                appleTranslation(english)
            }
        } else if let files = assets.installedFiles {
            progress.task { await translateEnglish(files) }
        } else {
            ModelDownloadStatus(assets: assets)
        }
    }

    private var languageMenu: some View {
        Menu {
            if #available(iOS 18, *) {
                let saved = Set(translations.keys.compactMap(request.cachedLanguage)
                                + transient.unsaved.keys.compactMap(request.cachedLanguage))
                let choices = TranslationLanguages(supported: Set(languages.primary + languages.more).union(saved))
                    .choices(for: request.target)
                let cached = closeInline != nil ? [] : saved.filter { !$0.staysInMoreLanguages }.sorted { $0.name < $1.name }
                let quick = choices.quick.filter { !cached.contains($0) }
                let more = choices.more.filter { !cached.contains($0) }
                if !cached.isEmpty {
                    languageButtons(cached)
                    if !quick.isEmpty { Divider() }
                }
                languageButtons(quick)
                if !more.isEmpty {
                    Divider()
                    Menu("More Languages") { languageButtons(more) }
                        .menuOrder(.fixed)
                }
            } else {
                languageButtons([.english])
            }
        } label: {
            HStack(spacing: 5) {
                Text(verbatim: request.target.name)
                Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
            }
            .font(.footnote.weight(.medium))
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .menuOrder(.fixed)
        .accessibilityIdentifier(preview ? "translationLanguage" : "fullTranslationLanguage")
    }

    private func languageButtons(_ choices: [TranslationTarget]) -> some View {
        ForEach(choices, id: \.self) { language in
            Toggle(isOn: Binding(
                get: { language == request.target },
                set: { selected in
                    if selected { select(language) }
                }
            )) {
                Text(verbatim: language.menuTitle)
            }
        }
    }

    private var progress: some View {
        ProgressView(section ?? "Translating…").controlSize(.small)
    }

    @MainActor private func translateEnglish(_ files: ModelFiles) async {
        defer { section = nil }
        do {
            let english = try await OptionalTranscriber.shared.translateToEnglish(request.source, files: files) { index, count in
                Task { @MainActor in section = "Translating… \(index) / \(count)" }
            }
            try Task.checkCancellation()
            guard assets.state == .ready else { return }
            if request.target == .english {
                save(english)
            } else {
                // Publishing the English cache entry starts the Apple stage without displaying it.
                guard let note = session.entries.first(where: { request.matches($0) }) else { return }
                do { try session.saveTranslation(english, for: TranslationRequest(note)) }
                catch { if !Task.isCancelled { transient.unsaved[request.englishKey] = english } }
            }
        } catch {
            if !Task.isCancelled { transient.failures[request.cacheKey] = TranslationFailure(error) }
        }
    }

    @available(iOS 18, *)
    private func appleTranslation(_ english: String) -> some View {
        let source = Locale.Language(identifier: "en")
        let target = Locale.Language(identifier: request.target.rawValue)
        return progress.translationTask(source: source, target: target) { translator in
            defer { section = nil }
            do {
                try Task.checkCancellation()
                guard transient.failures[request.cacheKey] == nil else { return }
                #if DEBUG && targetEnvironment(simulator)
                if ProcessInfo.processInfo.environment["MSPEECH_UI_TEST_CANCEL_PACK"] == "1" {
                    if transient.simulatePackCancellation {
                        transient.simulatePackCancellation = false
                        throw CocoaError(.userCancelled)
                    }
                    save("こんにちは")
                    return
                }
                #endif
                let status = try await TranslationLanguages.packStatus {
                    await LanguageAvailability().status(from: source, to: target)
                }
                guard status != .unsupported else {
                    transient.failures[request.cacheKey] = .unavailable
                    return
                }
                // translate asks for missing packs itself. A separate preparation
                // request can present the download sheet again after dismissal.
                guard transient.failures[request.cacheKey] == nil else { return }
                let parts = try TranslationDraft.sections(english, limit: 1200)
                var output: [String] = []
                for part in parts {
                    try Task.checkCancellation()
                    if parts.count > 1 { section = "Translating… \(output.count + 1) / \(parts.count)" }
                    let response = try await translator.translate(part)
                    try Task.checkCancellation()
                    guard !response.targetText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        transient.failures[request.cacheKey] = .unavailable
                        return
                    }
                    output.append(response.targetText)
                }
                save(output.joined(separator: "\n\n"))
            } catch {
                guard !Task.isCancelled else { return }
                transient.failures[request.cacheKey] = TranslationFailure(error)
            }
        }
    }

    @MainActor private func save(_ text: String) {
        guard !Task.isCancelled, session.entries.contains(where: request.matches) else { return }
        do {
            // A failed intermediate write can recover with the final result.
            try session.saveTranslation(text, for: request, intermediateEnglish: transient.unsaved[request.englishKey])
            transient.unsaved[request.englishKey] = nil
            transient.unsaved[request.cacheKey] = nil
        } catch {
            if !Task.isCancelled { transient.unsaved[request.cacheKey] = text }
        }
    }
}
