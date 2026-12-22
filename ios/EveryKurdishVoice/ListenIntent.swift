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
    /// Asks for the microphone if that is possible now; false when it isn't allowed.
    var microphoneAllowed: (() async -> Bool)?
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
        var heard = false  // the last request was understood
        var failed = false  // the microphone didn't start, or stopped
        var paused = false  // a phone call or Siri has the microphone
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
        // Without permission iOS records silence: never show "listening" then.
        let allowed = await Listening.shared.microphoneAllowed?() ?? true
        // A failed activity stays listed while its error shows: start a fresh one.
        if !Activity<ListeningActivity>.activities.contains(where: { $0.activityState == .active }) {
            _ = try Activity.request(attributes: ListeningActivity.current,
                                     content: .init(state: .init(failed: !allowed), staleDate: nil))
        }
        do {
            guard allowed else { throw MicrophoneDenied() }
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

private struct MicrophoneDenied: LocalizedError {
    var errorDescription: String? { ListeningActivity.current.language == "ku" ? "Di Mîhengan de destûrê bide mîkrofonê." : "لە ڕێکخستنەکان ڕێگە بە مایکرۆفۆن بدە." }  // "Allow the microphone in Settings."
}

/// A `LiveActivityIntent`, so iOS runs it in the app's process, where the microphone is. In the widget's process
/// `Listening.shared.stop` is nil: the Live Activity would go away and the microphone would stay on.
@available(iOS 18.0, *)
struct StopListeningIntent: LiveActivityIntent {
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
