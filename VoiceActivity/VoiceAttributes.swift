import ActivityKit

@available(iOS 16.2, *)
struct VoiceAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var listening: Bool
    }
}
