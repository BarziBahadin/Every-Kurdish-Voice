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
                    Text(verbatim: context.state.failed ? "مایکرۆفۆن کار ناکات" : "گوێ دەگرم · بڵێ «برادەر»")
                        .font(.headline)
                    if context.state.failed {
                        Text(verbatim: "بەرنامەکە بکەرەوە و دووبارە هەوڵ بدە.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else if context.state.heard {
                        Text(verbatim: "تێگەیشتم")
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
                    .accessibilityLabel(Text(verbatim: "گوێ مەگرە"))
                }
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "ear").font(.title2)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(verbatim: context.state.failed ? "مایکرۆفۆن کار ناکات" : context.state.heard ? "تێگەیشتم" : "بڵێ «برادەر»")
                        .font(.headline)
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
                Label { Text(verbatim: "گوێ بگرە") } icon: { Image(systemName: "ear") }
            }
        }
        .displayName("گوێ بگرە")
    }
}
