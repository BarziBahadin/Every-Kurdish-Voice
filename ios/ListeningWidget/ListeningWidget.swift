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
            ListeningCard(state: context.state, language: context.attributes.language)
                // The app's teal with white words (7.6:1), readable on any wallpaper.
                .activityBackgroundTint(ListeningCard.teal)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "ear").font(.title2)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.failed ? "Microphone not working" : context.state.paused ? "Not listening now"
                         : context.state.heard ? "Understood" : "Say «برادەر»")
                        .font(.headline)
                        .environment(\.locale, Locale(identifier: context.attributes.language))
                }
            } compactLeading: {
                Image(systemName: context.state.failed || context.state.paused ? "mic.slash" : "ear")
            } compactTrailing: {
                Image(systemName: "waveform")
            } minimal: {
                Image(systemName: "ear")
            }
        }
    }
}

/// Only what the app is doing: never words or names, because the phone may be locked.
struct ListeningCard: View {
    let state: ListeningActivity.ContentState
    let language: String
    /// `Palette.lightBrand` and `Palette.gold`: the widget doesn't compile the app's theme.
    static let teal = Color(red: 0x0F / 255, green: 0x5E / 255, blue: 0x59 / 255)
    private static let gold = Color(red: 0xE3 / 255, green: 0xB6 / 255, blue: 0x61 / 255)

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: state.failed || state.paused ? "mic.slash" : "ear")
                .font(.system(size: 32, weight: .semibold))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(state.failed ? "Microphone not working" : state.paused ? "Not listening now" : "Listening · say «برادەر»")
                    .font(.system(size: 22, weight: .bold))
                if state.failed {
                    Text("Open the app and try again.").font(.system(size: 20))
                } else if state.heard, !state.paused {
                    Text("Understood").font(.system(size: 20))
                }
            }
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if #available(iOS 18.0, *), !state.failed {
                Button(intent: StopListeningIntent()) {
                    Image(systemName: "stop.fill").font(.system(size: 28))
                        .foregroundStyle(.black)
                        .frame(width: 64, height: 64)
                        .background(Self.gold, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Stop listening"))
            }
        }
        .foregroundStyle(.white)
        .padding()
        .environment(\.locale, Locale(identifier: language))
        // The iPhone's own language sets the direction here, and iOS has no Kurdish.
        .environment(\.layoutDirection, ["ku", "en"].contains(language) ? .leftToRight : .rightToLeft)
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
