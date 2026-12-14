import ActivityKit
import AppIntents

/// Starting to listen without unlocking: the Action Button, a Control Center or Lock Screen control,
/// or a Shortcut runs `StartListeningIntent`. Apple: an `AudioRecordingIntent` "must start a Live
/// Activity when you begin the audio recording … If you don't start a Live Activity, the audio
/// recording stops." iOS 18 or later; the app still supports 16.4, where only the in-app button works.

/// Hooks the app sets at launch, so this file needs no app types.
@MainActor
final class Listening {
    static let shared = Listening()
    /// Start the microphone, WakeGate and the live Sorani model. Must work with the screen locked.
    var start: (() async throws -> Void)?
    var stop: (() -> Void)?
}

/// What the Live Activity shows on the Lock Screen while listening. Its layout lives in the
/// widget extension, which must also compile this type.
struct ListeningActivity: ActivityAttributes {
    /// The app's interface language (Settings), so the Lock Screen speaks it too. Kurmanji's strings live in ku.lproj.
    var language = "ckb"

    static var current: ListeningActivity {
        let code = UserDefaults.standard.string(forKey: "interfaceLanguage") ?? "ckb"
        return ListeningActivity(language: code == "kmr" ? "ku" : code)
    }

    struct ContentState: Codable, Hashable {
        // Only states, never the words: the Lock Screen shows this without unlocking.
        var heard = false  // «برادەر» and a command were understood
        var failed = false  // the microphone didn't start
    }
}

@available(iOS 18.0, *)
struct StartListeningIntent: AudioRecordingIntent {
    static let title: LocalizedStringResource = "گوێ بگرە"  // "Listen"
    static let description = IntentDescription("دەست دەکات بە گوێگرتن بۆ «برادەر»، تەنانەت کاتێک مۆبایلەکە قوفڵە.")
    static let openAppWhenRun = false
    static let authenticationPolicy = IntentAuthenticationPolicy.alwaysAllowed

    @MainActor
    func perform() async throws -> some IntentResult {
        // A failed activity stays listed while its error shows: start a fresh one.
        if !Activity<ListeningActivity>.activities.contains(where: { $0.activityState == .active }) {
            _ = try Activity.request(attributes: ListeningActivity.current,
                                     content: .init(state: .init(), staleDate: nil))
        }
        do {
            try await Listening.shared.start?()
        } catch {
            // Never leave "listening" on the Lock Screen when nothing listens.
            for activity in Activity<ListeningActivity>.activities {
                await activity.end(.init(state: .init(failed: true), staleDate: nil), dismissalPolicy: .after(.now + 60))
            }
            throw error
        }
        return .result()
    }
}

@available(iOS 18.0, *)
struct StopListeningIntent: AudioRecordingIntent {
    static let title: LocalizedStringResource = "گوێ مەگرە"  // "Stop listening"
    static let openAppWhenRun = false
    static let authenticationPolicy = IntentAuthenticationPolicy.alwaysAllowed

    @MainActor
    func perform() async throws -> some IntentResult {
        Listening.shared.stop?()
        for activity in Activity<ListeningActivity>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        return .result()
    }
}

/// Shows the actions in Shortcuts and the Action Button picker with no setup. Siri has no Kurdish,
/// so the spoken phrases are only a requirement of the API; the Action Button needs none.
@available(iOS 18.0, *)
struct ListeningShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartListeningIntent(), phrases: ["Start listening in \(.applicationName)"],
                    shortTitle: "گوێ بگرە", systemImageName: "ear")
        AppShortcut(intent: StopListeningIntent(), phrases: ["Stop listening in \(.applicationName)"],
                    shortTitle: "گوێ مەگرە", systemImageName: "ear.trianglebadge.exclamationmark")
    }
}
