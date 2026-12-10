import ActivityKit
import AppIntents
import AVFoundation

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
    static var description = IntentDescription("Translate selected Burmese text to English on this device and preview it in MBoard.")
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
        let request = try bridge.begin(at: invoked)
        defer { bridge.finish(request) }
        for _ in 0..<40 {
            try Task.checkCancellation()
            if let reply = bridge.takeReply(request) {
                switch reply {
                case .noSelection: throw SpeechProblem("Select Burmese text while the MBoard keyboard is visible.")
                case .tooLong: throw SpeechProblem("Select at most 240 characters for translation.")
                case .selected(let source):
                    let english = try await OptionalTranscriber.shared.translateToEnglish(source, files: files)
                    try Task.checkCancellation()
                    guard !english.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        throw SpeechProblem("No English translation was returned.")
                    }
                    guard bridge.exists(request) else { throw SpeechProblem("The selection changed. Select the text again.") }
                    try bridge.publish(english, for: request)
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
        throw SpeechProblem("Select text with MBoard visible and Allow Full Access enabled, then try again.")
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
