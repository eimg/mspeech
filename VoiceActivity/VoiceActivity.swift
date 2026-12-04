import ActivityKit
import SwiftUI
import WidgetKit

@main
struct VoiceActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VoiceAttributes.self) { context in
            Label(context.state.listening ? "Listening for MBoard" : "MBoard microphone session active",
                  systemImage: context.state.listening ? "waveform" : "mic")
                .padding().accessibilityElement(children: .combine)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Label(context.state.listening ? "Listening for MBoard" : "MBoard microphone session active",
                          systemImage: "mic.fill")
                }
            } compactLeading: {
                Image(systemName: "mic.fill")
            } compactTrailing: {
                Text("MY")
            } minimal: {
                Image(systemName: "mic.fill")
            }
        }
    }
}
