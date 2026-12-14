// Wiring checks for dialect detection in the app: confidence from the live model, detect once, ask once.
// From the repo root:
// swiftc ios/EveryKurdishVoice/DialectDetector.swift ios/EveryKurdishVoice/LanguageSettings.swift .scratch/dialect/wiring/main.swift -o /tmp/dw && /tmp/dw
import Foundation

/// Stand-in for Reminders.swift's Dialect (that file needs SwiftUI).
enum Dialect { case sorani, kurmanji, badini }

var failures = 0
func check(_ ok: Bool, _ name: String) {
    print(ok ? "PASS" : "FAIL", name)
    if !ok { failures += 1 }
}

// 1. The live Sorani model's confidence comes from the result JSON's "ys_probs" (log-probabilities).
let json = #"{"text": "سڵاو", "tokens": ["▁س", "ڵاو"], "ys_probs": [-0.100000, -0.300000], "lm_probs": []}"#
check(abs((DialectDetector.meanLogProb(sherpaJSON: json) ?? 0) + 0.2) < 1e-9, "sherpa ys_probs mean")
check(DialectDetector.meanLogProb(sherpaJSON: #"{"text": "", "ys_probs": []}"#) == nil, "no tokens, no confidence")

// 2. Detect once: only the first sentences, remembered across launches.
let store = UserDefaults(suiteName: "dialect-wiring-test")!
store.removePersistentDomain(forName: "dialect-wiring-test")
let once = DialectCheck(store: store)
var runs = 0
while once.needed { once.done(); runs += 1; if runs > 10 { break } }
check(runs == DialectCheck.sentences, "runs on the first \(DialectCheck.sentences) sentences only")
check(!DialectCheck(store: store).needed, "remembered after a relaunch")

// 3. Detected variety feeds the ask-once switch. Badini counts as Kurmanji; Sorani never asks.
check(DialectDetector.Variety.southern.kurdish == .southern && DialectDetector.Variety.kurmanji.kurdish == .kurmanji, "variety mapping")
let langStore = UserDefaults(suiteName: "dialect-wiring-lang")!
langStore.removePersistentDomain(forName: "dialect-wiring-lang")
var settings = LanguageSettings(store: langStore)
check(settings.heard(DialectDetector.Variety.sorani.kurdish) == .stay, "Sorani heard: stay")
check(settings.heard(DialectDetector.Variety.southern.kurdish) == .stay, "first Southern sentence: stay")
check(settings.heard(DialectDetector.Variety.southern.kurdish) == .ask(.southern), "second Southern sentence: ask once")
settings.answerSwitch(yes: true)
check(settings.current == .southern && settings.current.recognizer == "southern", "yes picks the Southern Whisper model")

store.removePersistentDomain(forName: "dialect-wiring-test")
langStore.removePersistentDomain(forName: "dialect-wiring-lang")
print(failures == 0 ? "ALL PASS" : "\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
