import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Lock Screen view for the listening Live Activity, which iOS requires while an
/// `AudioRecordingIntent` records, and a Control Center / Lock Screen button that starts listening.
@main
struct ListeningWidgets: WidgetBundle {
    var body: some Widget {
        ListeningLiveActivity()
        if #available(iOS 18.0, *) {
            ListenControl()
        }
    }
}

struct ListeningLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ListeningActivity.self) { context in
            HStack(spacing: 14) {
                Image(systemName: context.state.failed ? "mic.slash" : "ear")
                    .font(.title)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.state.failed ? "Microphone not working" : "Listening · say «برادەر»")
                        .font(.headline)
                    if context.state.failed {
                        Text("Open the app and try again.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else if context.state.heard {
                        Text("Understood")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if #available(iOS 18.0, *), !context.state.failed {
                    Button(intent: StopListeningIntent()) {
                        Image(systemName: "stop.fill")
                            .font(.title3)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel(Text("Stop listening"))
                }
            }
            .padding()
            .environment(\.locale, Locale(identifier: context.attributes.language))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "ear").font(.title2)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.failed ? "Microphone not working" : context.state.heard ? "Understood" : "Say «برادەر»")
                        .font(.headline)
                        .environment(\.locale, Locale(identifier: context.attributes.language))
                }
            } compactLeading: {
                Image(systemName: context.state.failed ? "mic.slash" : "ear")
            } compactTrailing: {
                Image(systemName: "waveform")
            } minimal: {
                Image(systemName: "ear")
            }
        }
    }
}

@available(iOS 18.0, *)
struct ListenControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.barzy.everykurdishvoice.listen") {
            ControlWidgetButton(action: StartListeningIntent()) {
                // shortcut: Sorani, because controls follow the iPhone's language and iOS has no Kurdish; an App Group could pass the app's choice.
                Label { Text(verbatim: "گوێ بگرە") } icon: { Image(systemName: "ear") }
            }
        }
        .displayName("گوێ بگرە")
    }
}
