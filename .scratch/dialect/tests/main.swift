// Dialect tests, one per variety, on real clips (labels come from the datasets, not the code).
// Each test: DialectDetector.pick names the clip's variety for at least `target` of that variety's clips.
// Default: dev clips (the rule was picked on them). `heldout`: the held-out test-audio clips, report only.
// From the repo root:
// swiftc -O ios/EveryKurdishVoice/DialectDetector.swift ios/EveryKurdishVoice/LanguageSettings.swift .scratch/dialect/tests/main.swift -o /tmp/dt && /tmp/dt [heldout]
import Foundation

/// Stand-in for Reminders.swift's Dialect (that file needs SwiftUI).
enum Dialect { case sorani, kurmanji, badini }

typealias V = DialectDetector.Variety
struct Row: Decodable { let variety: String; let file: String; let live: String; let mean_logp: Double }
struct Spec: Decodable { let text: String; let mean_logp: Double }
let heldout = CommandLine.arguments.dropFirst().first == "heldout"
let dir = URL(fileURLWithPath: ".scratch/dialect")
let rows = try JSONDecoder().decode([Row].self, from: Data(contentsOf: dir.appendingPathComponent(heldout ? "heldout-live.json" : "live-output.json")))
let specs = try JSONDecoder().decode([String: [String: Spec]].self, from: Data(contentsOf: dir.appendingPathComponent(heldout ? "heldout-whisper.json" : "whisper-output.json")))
let lists = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: URL(fileURLWithPath: "ios/EveryKurdishVoice/Spelling.json")))
let detector = DialectDetector(lists: lists)

func detect(_ row: Row) -> V {
    var heard: [V: DialectDetector.Heard] = [.sorani: .init(text: row.live, confidence: row.mean_logp)]
    for (k, v) in specs[row.file]! { heard[V(rawValue: k)!] = .init(text: v.text, confidence: v.mean_logp) }
    return detector.pick(heard)
}

var failed = 0
func test(_ variety: String, expect want: V, target: Double = 0.8) {
    let clips = rows.filter { $0.variety == variety && specs[$0.file]?.count == 3 }
    guard !clips.isEmpty else { return print("SKIP", variety, "no clips") }
    let right = clips.filter { detect($0) == want }.count
    let share = Double(right) / Double(clips.count)
    let picks = Dictionary(grouping: clips, by: { detect($0).rawValue }).mapValues(\.count)
    print(share >= target ? "PASS" : "FAIL", variety, "\(right)/\(clips.count)", String(format: "%.0f%%", share * 100), picks)
    if share < target { failed += 1 }
}

print(heldout ? "held-out clips" : "dev clips")
test("Sorani", expect: .sorani)
test("Kurmanji", expect: .kurmanji)
test("Badini", expect: .kurmanji)
// Southern is weakest: short clips, few words in the Southern list, and close to Sorani (diagnosed in README).
test("Southern", expect: .southern, target: 0.7)
test("Hawrami", expect: .hawrami)
exit(failed == 0 ? 0 : 1)
