import AppIntents

/// App target only, never the widget extension: a second provider in the extension
/// can keep «گوێ بگرە» out of Shortcuts and the Action Button (checked by .scratch/simple-ui/check-app-intents.sh).
/// Shows the actions in Shortcuts and the Action Button picker with no setup. Siri has no Kurdish,
/// so the spoken phrases are only a requirement of the API; the Action Button needs none.
@available(iOS 18.0, *)
struct ListeningShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartListeningIntent(), phrases: ["گوێ بگرە لە \(.applicationName)", "Start listening in \(.applicationName)"],
                    shortTitle: "گوێ بگرە", systemImageName: "ear")
        AppShortcut(intent: StopListeningIntent(), phrases: ["گوێ مەگرە لە \(.applicationName)", "Stop listening in \(.applicationName)"],
                    shortTitle: "گوێگرتن بوەستێنە", systemImageName: "ear.trianglebadge.exclamationmark")
    }
}
