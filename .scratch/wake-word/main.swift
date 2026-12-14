// Self-check for WakeWord and WakeGate. From the repo root:
// swiftc ios/EveryKurdishVoice/WakeWord.swift ios/EveryKurdishVoice/KurdishText.swift .scratch/wake-word/main.swift -o /tmp/wake-check && /tmp/wake-check
import Foundation
var failed = 0
func check(_ ok: Bool, _ what: String) { if !ok { failed += 1; print("FAIL", what) } }

// (text, final, expected command or nil)
let cases: [(String, Bool, String?)] = [
    // What the live Sorani model actually wrote for synthetic Sorani speech (mac-result.json)
    ("برادەر پەیوەندی بە دایکم بکە", true, "پەیوەندی بە دایکم بکە"),
    ("برادەر کاتژمێر چەندە", true, "کاتژمێر چەندە"),
    ("برادەر بیرم بە هەرەوە سەعات پێم دەمێنەکەم بخۆم", true, "بیرم بە هەرەوە سەعات پێم دەمێنەکەم بخۆم"),
    ("ئەمڕۆ هەوا زۆر خۆشە و دەچینە بازاڕ", true, nil),
    ("برادەرەکەم دوێنێ هاتە ماڵمان", true, nil),
    // Live partials: a lone last word waits for the next word
    ("برادەر", false, nil),
    ("برادەر", true, ""),
    ("برادەر پەیوەندی", false, "پەیوەندی"),
    // Spelling and spacing the model may produce
    ("برادەربیرم بخەرەوە", false, "بیرم بخەرەوە"),
    ("برا دەر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
    ("برادر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
    ("بەرادەر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
    ("برادەرە، کاتژمێر چەندە؟", false, "کاتژمێر چەندە"),
    ("برادەری من هات", true, nil),
    ("براكەم هات", true, nil),
    ("برادەرانم هاتن", true, nil),
    ("برادەریم لەگەڵ کرد", true, nil),
    ("ئێمە برادەرین", true, nil),
]
for (text, final, want) in cases {
    let got = WakeWord.command(in: text, final: final)
    check(got == want, "«\(text)» final=\(final) want \(want ?? "nil") got \(got ?? "nil")")
}

// FLEURS Sorani predictions from the live model: no wake word in any of them.
let url = URL(fileURLWithPath: ".scratch/live-sorani/mac-int8.json")
if let data = try? Data(contentsOf: url),
   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
   let clips = json["clips"] as? [[String: Any]] {
    for clip in clips { check(WakeWord.command(in: clip["prediction"] as! String, final: true) == nil, "false wake \(clip["id"]!)") }
} else { check(false, "read FLEURS predictions") }

// Gate: quiet stays shut, sound opens it with 0.6 s pre-roll, 2 s of quiet closes it.
var gate = WakeGate()
let quiet = [Int16](repeating: 0, count: 1600), loud = [Int16](repeating: 3000, count: 1600)
for _ in 0..<20 { check(gate.push(quiet).blocks.isEmpty, "quiet passes") }
let opened = gate.push(loud)
check(gate.open && opened.blocks.reduce(0) { $0 + $1.count } >= WakeGate.preRollLimit, "pre-roll on open")
var ended = false
for _ in 0..<20 where !ended { ended = gate.push(quiet).segmentEnded }
check(ended && !gate.open, "closes after 2 s quiet")

// Cost of the gate on 60 s of audio.
let start = Date()
var g = WakeGate()
for _ in 0..<600 { _ = g.push(quiet) }
print(String(format: "gate: %.2f ms CPU per 60 s of quiet audio", Date().timeIntervalSince(start) * 1000))
print(failed == 0 ? "ALL PASS (\(cases.count) texts, 20 FLEURS clips, gate)" : "\(failed) FAILED")
