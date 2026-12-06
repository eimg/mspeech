import ActivityKit

@available(iOS 16.2, *)
struct VoiceAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var listening: Bool
        var switchToMBoard: Bool? = nil

        var title: String {
            if switchToMBoard == true { return "Switch to MBoard first" }
            return listening ? "Listening for MBoard" : "MBoard microphone session active"
        }
    }
}
