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
                Image(systemName: "ear")
                    .font(.title)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: "گوێ دەگرم · بڵێ «برادەر»")
                        .font(.headline)
                    if !context.state.heard.isEmpty {
                        Text(verbatim: context.state.heard)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                Spacer()
                if #available(iOS 18.0, *) {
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
                    Text(verbatim: context.state.heard.isEmpty ? "بڵێ «برادەر»" : context.state.heard)
                        .font(.headline)
                }
            } compactLeading: {
                Image(systemName: "ear")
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
