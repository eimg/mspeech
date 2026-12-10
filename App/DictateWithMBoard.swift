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

@available(iOS 18, *)
struct TranslateWithMBoard: AppIntent {
    static var title: LocalizedStringResource = "Translate with MBoard"
    static var description = IntentDescription("Translate selected Burmese text or a short field into your MSpeech default language and review it in MBoard.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
    @MainActor private static var inProgress = false

    @MainActor func perform() async throws -> some IntentResult {
        let invoked = Date()
        guard !Self.inProgress else { throw SpeechProblem("A translation is already in progress.") }
        guard let files = ModelAssets.english.installedFiles else {
            throw SpeechProblem("Open MSpeech → More → View Models and download the English translation model first.")
        }
        guard let bridge = TranslationBridge.shared else { throw SpeechProblem("The MBoard shared container is unavailable.") }
        Self.inProgress = true
        defer { Self.inProgress = false }
        let target = TranslationTarget.preferred()
        let request = try bridge.begin(at: invoked, includesWholeField: true)
        defer { bridge.finish(request) }
        for _ in 0..<40 {
            try Task.checkCancellation()
            if let reply = bridge.takeReply(request) {
                switch reply {
                case .noSelection: throw SpeechProblem("Select the Burmese passage to translate. This field is empty or MBoard cannot verify the whole text.")
                case .tooLong: throw SpeechProblem("Select at most 240 characters for translation.")
                case .selected(let source):
                    let translator = try await Self.installedTranslator(for: target)
                    guard bridge.exists(request) else { throw SpeechProblem("The active text changed. Try again.") }
                    let english = try await OptionalTranscriber.shared.translateToEnglish(source, files: files)
                    try Task.checkCancellation()
                    guard !english.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        throw SpeechProblem("No English translation was returned.")
                    }
                    guard bridge.exists(request) else { throw SpeechProblem("The active text changed. Try again.") }
                    let output: String
                    if let translator {
                        output = try await translator.translate(english).targetText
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
                    throw SpeechProblem("Reopen the MBoard keyboard and select the text again.")
                }
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw SpeechProblem("Open the text field with MBoard visible and Allow Full Access enabled, then try again.")
    }

    static func installedTranslator(for target: TranslationTarget) async throws -> TranslationSession? {
        guard target != .english else { return nil }
        guard #available(iOS 26, *) else {
            throw SpeechProblem("Keyboard translation to \(target.name) requires iOS 26. Translate in MSpeech or set the default language to English.")
        }
        let source = Locale.Language(identifier: "en")
        let destination = Locale.Language(identifier: target.rawValue)
        switch await LanguageAvailability().status(from: source, to: destination) {
        case .installed:
            return TranslationSession(installedSource: source, target: destination)
        case .supported:
            throw SpeechProblem("Translate a note to \(target.name) in MSpeech to download the Apple languages, then try again.")
        default:
            throw SpeechProblem("Apple Translation does not support \(target.name) on this device. Choose another default language in MSpeech.")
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
