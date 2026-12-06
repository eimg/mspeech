import ActivityKit
import SwiftUI
import WidgetKit

@main
struct VoiceActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VoiceAttributes.self) { context in
            Label(context.state.title,
                  systemImage: context.state.switchToMBoard == true ? "keyboard" : (context.state.listening ? "waveform" : "mic"))
                .padding().accessibilityElement(children: .combine)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Label(context.state.title, systemImage: context.state.switchToMBoard == true ? "keyboard" : "mic.fill")
                }
            } compactLeading: {
                Image(systemName: context.state.switchToMBoard == true ? "keyboard" : "mic.fill")
            } compactTrailing: {
                Text(context.state.switchToMBoard == true ? "MBoard" : "MY")
            } minimal: {
                Image(systemName: context.state.switchToMBoard == true ? "keyboard" : "mic.fill")
            }
        }
    }
}
