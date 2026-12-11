import ActivityKit
import AppIntents
import AVFoundation
import Translation

@available(iOS 18, *)
struct DictateWithMBoard: AudioRecordingIntent, LiveActivityIntent {
    static var title: LocalizedStringResource = "Dictate with MBoard"
    static var description = IntentDescription("Start or stop continuous Burmese dictation for the active MBoard keyboard.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @MainActor func perform() async throws -> some IntentResult {
        let invoked = Date()
        guard MBoardCompanion.supportsDictation else {
            throw SpeechProblem("ဤ shortcut အတွက် MBoard ဗားရှင်း 0.2.2 နှင့်အထက် လိုအပ်ပါသည်။")
        }
        let keyboard = KeyboardDictation.shared
        guard RecordingSession.shared.phase == .ready, !keyboard.starting else {
            throw SpeechProblem("Finish the current recording first.")
        }
        if try await !keyboard.startFromShortcut(invoked: invoked) {
            let hint = ActivityContent(state: VoiceAttributes.ContentState(listening: false, switchToMBoard: true),
                                       staleDate: Date().addingTimeInterval(2))
            guard let activity = try? Activity.request(attributes: VoiceAttributes(), content: hint, style: .transient) else {
                throw SpeechProblem("Switch to MBoard first")
            }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        return .result()
    }
}

extension TranslationBridge.SetupIssue: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .missingModel:
            return "Open MSpeech → Menu → View Models and finish downloading the English translation model. If paused, tap Resume Download."
        case .missingLanguage(let name):
            return "Translate a note to \(name) in MSpeech to download the Apple languages, then try again."
        case .unsupported(let name):
            return "Apple Translation does not support \(name) on this device. Choose another default language in MSpeech."
        case .requiresNewerOS(let name):
            return "Keyboard translation to \(name) requires iOS 26. Translate in MSpeech or set the default language to English."
        }
    }
}

extension TranslationDraft.Failure: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .tooLong:
            return "This draft needs too many translation steps. Try fewer lines or a shorter excerpt."
        case .invalidInput:
            return "Part of the draft couldn’t be translated. Check the text or try a shorter excerpt."
        }
    }
}

@available(iOS 18, *)
struct TranslateWithMBoard: AppIntent {
    static var title: LocalizedStringResource = "Translate with MBoard"
    static var description = IntentDescription("Translate the Burmese draft in the active field and review it in MBoard. Leave the cursor at the end without selecting text.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
    @MainActor private static var inProgress = false

    @MainActor func perform() async throws -> some IntentResult {
        let invoked = Date()
        try Self.requireIdleKeyboard()
        guard !Self.inProgress else { throw SpeechProblem("A translation is already in progress.") }
        guard let bridge = TranslationBridge.shared else { throw SpeechProblem("The MBoard shared container is unavailable.") }
        Self.inProgress = true
        defer { Self.inProgress = false }
        let (files, translator) = try await Self.prepareTranslation(files: ModelAssets.english.installedFiles,
            target: TranslationTarget.preferred(), bridge: bridge, invoked: invoked)
        try Task.checkCancellation()
        try Self.requireIdleKeyboard()
        let request = try bridge.begin(at: invoked, includesWholeField: true, supportsLongDrafts: true)
        defer { bridge.finish(request) }
        let deadline = invoked.addingTimeInterval(TranslationBridge.captureTimeout)
        while Date() < deadline, bridge.exists(request) {
            try Task.checkCancellation()
            if let reply = bridge.takeReply(request) {
                switch reply {
                case .noSelection: throw SpeechProblem("Leave the cursor at the end without selecting text. MBoard needs to verify the entire draft.")
                case .tooLong: throw SpeechProblem("Keep the draft within 2,000 characters and 32 KiB. Each Burmese syllable counts once. Older keyboards accept 240 characters.")
                case .selected(let source):
                    guard bridge.exists(request) else { throw SpeechProblem("The active text changed. Try again.") }
                    let english = try await OptionalTranscriber.shared.translateToEnglish(source, files: files, keyboardDraft: true) {
                        !bridge.exists(request)
                    }
                    try Task.checkCancellation()
                    guard bridge.exists(request) else { throw SpeechProblem("The active text changed. Try again.") }
                    let output: String
                    if let translator {
                        output = try await TranslationDraft.translateLines(english) { line in
                            guard bridge.exists(request) else { throw SpeechProblem("The active text changed. Try again.") }
                            return try await translator.translate(line).targetText
                        }
                    } else {
                        output = english
                    }
                    try Task.checkCancellation()
                    guard !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        throw SpeechProblem("No translation was returned.")
                    }
                    guard bridge.exists(request) else { throw SpeechProblem("The active text changed. Try again.") }
                    try bridge.publish(output, for: request)
                    for _ in 0..<40 {
                        if bridge.wasReceived(request) { return .result() }
                        guard bridge.exists(request) else { break }
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    throw SpeechProblem("Reopen MBoard and try again without selecting text.")
                }
            }
            if Date().timeIntervalSince(invoked) >= 4, !bridge.isReading(request) { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        try Task.checkCancellation()
        guard bridge.exists(request) else { throw SpeechProblem("The active text changed. Try again.") }
        if bridge.isReading(request) {
            throw SpeechProblem("MBoard couldn’t finish reading the draft in time. Try a shorter excerpt.")
        }
        throw SpeechProblem("Use MBoard 0.4.0 or later with Allow Full Access. Finish dictation and open the text field with MBoard visible, then try again.")
    }

    @MainActor private static func requireIdleKeyboard() throws {
        guard !KeyboardDictation.shared.active, !KeyboardDictation.shared.starting else {
            throw SpeechProblem("Stop Dictate with MBoard before translating.")
        }
    }

    static func prepareTranslation(files: ModelFiles?, target: TranslationTarget, bridge: TranslationBridge,
                                   invoked: Date) async throws -> (ModelFiles, TranslationSession?) {
        do {
            guard let files else { throw TranslationBridge.SetupIssue.missingModel }
            return (files, try await installedTranslator(for: target))
        } catch let issue as TranslationBridge.SetupIssue {
            try? bridge.report(issue, invoked: invoked)
            throw issue
        }
    }

    static func installedTranslator(for target: TranslationTarget) async throws -> TranslationSession? {
        guard target != .english else { return nil }
        guard #available(iOS 26, *) else {
            throw TranslationBridge.SetupIssue.requiresNewerOS(target.name)
        }
        let source = Locale.Language(identifier: "en")
        let destination = Locale.Language(identifier: target.rawValue)
        let status = try await TranslationLanguages.packStatus {
            await LanguageAvailability().status(from: source, to: destination)
        }
        switch status {
        case .installed:
            return TranslationSession(installedSource: source, target: destination)
        case .supported:
            throw TranslationBridge.SetupIssue.missingLanguage(target.name)
        default:
            throw TranslationBridge.SetupIssue.unsupported(target.name)
        }
    }
}

@available(iOS 18, *)
struct SpeechShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: DictateWithMBoard(), phrases: ["Dictate with MBoard using \(.applicationName)"],
                    shortTitle: "Dictate with MBoard", systemImageName: "mic.fill")
        AppShortcut(intent: TranslateWithMBoard(), phrases: ["Translate with MBoard using \(.applicationName)"],
                    shortTitle: "Translate with MBoard", systemImageName: "character.book.closed")
    }
}
