// Bench on the real command list: ./run-tests.sh bench [titles | tune]
// Simulated letter errors, not real speech. Even cases tune the limits, odd cases are the held-out numbers.
import Foundation

let here = CommandLine.arguments[1], root = here + "/../../../"
let errors = ErrorModel(here + "/confusions.tsv")
let rates = [0.0, 0.13, 0.24]

func name(_ s: CommandSpec) -> String { s.id?.rawValue ?? s.canonical ?? s.title }
func percent(_ n: Int, _ of: Int) -> String { String(format: "%.1f%%", 100 * Double(n) / Double(max(of, 1))) }

// MARK: Ordinary sentences: references only, never commands
struct Sentence { let text: String, set: String }
func clips(_ path: String, _ at: [String] = []) -> [String] {
    guard let data = FileManager.default.contents(atPath: root + path),
          var json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { print("missing \(path)"); return [] }
    for key in at { json = json[key] as? [String: Any] ?? [:] }
    return (json["clips"] as? [[String: Any]] ?? []).compactMap { $0["reference"] as? String }
}
func pieces(_ text: String, _ size: Int) -> [String] {
    let w = text.split(separator: " ")
    return stride(from: 0, to: w.count, by: size).map { w[$0..<min($0 + size, w.count)].joined(separator: " ") }
}
let results = "engine/evals/asr/results/"
var whole: [Sentence] = Set(clips(".scratch/public-test/fleurs-test-live-ft-160.json")).sorted().map { Sentence(text: $0, set: "FLEURS Sorani") }
for variety in ["Kurmanji", "Southern", "Hawrami"] {
    whole += clips(results + "challenge-2026-12-14/outputs.json", ["varieties", variety]).map { Sentence(text: $0, set: variety == "Kurmanji" ? "FLEURS Kurmanji" : variety) }
}
// WOWA clips are minutes of storytelling without full stops: cut into 12 words.
whole += clips(results + "kurmanji-ankara-2026-12-15/outputs.json").flatMap { pieces($0, 12) }.map { Sentence(text: $0, set: "WOWA Kurmanji") }
// Harder: the same sentences cut into 2 to 5 words, as long as a command.
var cutter = SeededRandom(3)
let fragments = whole.flatMap { s in pieces(s.text, Int.random(in: 2...5, using: &cutter)).prefix(4).map { Sentence(text: $0, set: s.set) } }

// MARK: Commands with letter errors
struct Case { let want: String, clean: String, text: String, rate: Double }
var cases: [Case] = []
var random = SeededRandom(11)
for spec in VoiceCommandCatalog.all {
    for latin in [false, true] {  // nobody mixes the two scripts in one sentence
        var ways: [[String]] = [[]]
        for slot in spec.slots {
            let words = slot.filter { isLatin($0) ?? latin == latin }
            ways = Array(ways.flatMap { way in words.map { way + [$0] } }.shuffled(using: &random).prefix(4_000))
        }
        for way in ways.prefix(12) {
            var clean = way.joined(separator: " ")
            // Free words: the start of an ordinary sentence in the same script.
            if spec.takesRest { clean += " " + pieces(whole.filter { $0.set.contains("Kurmanji") == latin }.randomElement(using: &random)!.text, 3)[0] }
            for rate in rates {
                for _ in 0..<(rate == 0 ? 2 : 4) {
                    cases.append(Case(want: name(spec), clean: clean, text: errors.corrupt(clean, rate, &random), rate: rate))
                }
            }
        }
    }
}

// MARK: Scoring
struct Tally { var total = 0, right = 0, offered = 0, wrong = 0, wrongOffer = 0, nothing = 0, mixed: [String: Int] = [:], missed: [String] = [] }
func score(_ m: CommandMatcher, _ cases: [Case]) -> Tally {
    var t = Tally()
    for c in cases {
        t.total += 1
        switch m.match(c.text) {
        case .run(let r) where name(r.spec) == c.want: t.right += 1
        case .run(let r): t.wrong += 1; t.mixed["\(c.want) → \(name(r.spec))  «\(c.clean)» heard «\(c.text)»", default: 0] += 1
        case .choose(let l) where l.contains { name($0.spec) == c.want }: t.offered += 1
        case .choose: t.wrongOffer += 1
        case .none: t.nothing += 1; t.missed.append("«\(c.clean)» heard «\(c.text)»")
        }
    }
    return t
}
func triggers(_ m: CommandMatcher, _ sentences: [Sentence]) -> (run: [String], choose: [String]) {
    var run: [String] = [], choose: [String] = []
    for s in sentences {
        switch m.match(s.text) {
        case .run(let r): run.append("\(name(r.spec)) ← «\(s.text)»")
        case .choose(let l): choose.append("\(l.map { name($0.spec) }.joined(separator: ", ")) ← «\(s.text)»")
        case .none: break
        }
    }
    return (run, choose)
}
func half<T>(_ list: [T], _ odd: Int) -> [T] { list.enumerated().filter { $0.offset % 2 == odd }.map(\.element) }

var matcher = CommandMatcher(specs: VoiceCommandCatalog.all)
print("\(VoiceCommandCatalog.all.count) specs, \(cases.count) command cases, \(whole.count) sentences, \(fragments.count) fragments; half of each is held out")

// Every command's own title, spelled correctly, must run it.
var titlesFailed = 0
for spec in VoiceCommandCatalog.all {
    let found = matcher.match(spec.title)
    if case .run(let r) = found, name(r.spec) == name(spec) { continue }
    titlesFailed += 1
    var got = "none"
    switch found {
    case .run(let r): got = "run \(name(r.spec)) \(r.score)"
    case .choose(let l): got = "choose " + l.map { "\(name($0.spec)) \($0.score) rest «\($0.rest)»" }.joined(separator: ", ")
    case .none: break
    }
    print("FAIL title «\(spec.title)» \(name(spec)): \(got)")
}
print("titles that run their own command: \(VoiceCommandCatalog.all.count - titlesFailed)/\(VoiceCommandCatalog.all.count)")

// Negated requests must never run or be offered as that command.
let negated: [(String, VoiceCommandID)] = [
    ("min dermanê xwe nexwar", .tookMedicine), ("دەرمانەکەم نەخوارد", .tookMedicine), ("min dermanê xwe nexwariye", .didTakeMedicine), ("دەرمانم نەخواردووە", .didTakeMedicine),
    ("ئاوم نەخواردەوە", .drankWater), ("ئاوم نەخواردمەوە", .drankWater), ("min av venexwar", .drankWater), ("min av nevexwar", .drankWater), ("من ئاڤ ڤەنەخوار", .drankWater),
    ("هەڵمەستێنە", .wakeMe), ("سەعات ٧ هەڵمەبستێنە", .wakeMe), ("min hişyar neke", .wakeMe), ("saet heft min şiyar meke", .wakeMe), ("خەبەرم مەکەرەوە", .wakeMe),
    ("کامێرا مەکەرەوە", .openCamera), ("کامێرا مەیکەرەوە", .openCamera), ("kamera veneke", .openCamera), ("کامێرا ڤەنەکە", .openCamera),
    ("بڵێ نەگەیشتم", .sendArrived), ("بڵێ هێشتا نەگەیشتم", .sendArrived), ("bêje ez negihîştim", .sendArrived), ("بێژە ئەز نەگەهشتم", .sendArrived),
    ("دەرمانم نە خوارد", .tookMedicine), ("ئاوم نە خواردەوە", .drankWater), ("bêje ez ne gihîştim", .sendArrived), ("min av ne vexwar", .drankWater),
    ("لیستەکەم مەسڕەوە", .clearList), ("lîsteya min jê nebe", .clearList), ("تایمەرەکە مەوەستێنە", .stopTimer), ("wêneyan nîşan nede", .familyPhotos)]
var negatedFailed = 0
for (text, id) in negated {
    switch matcher.match(text) {
    case .none: continue
    case .run(let r): negatedFailed += 1; print("FAIL negated «\(text)» ran \(name(r.spec)) \(r.score)")
    case .choose(let l):
        if l.contains(where: { $0.spec.id == id }) { negatedFailed += 1; print("FAIL negated «\(text)» offered \(id)") }
        else { print("note: negated «\(text)» offered only " + l.map { name($0.spec) }.joined(separator: ", ")) }
    }
}
print("negated requests that do nothing wrong: \(negated.count - negatedFailed)/\(negated.count)")

for rate in [0.13, 0.24] {
    var random = SeededRandom(5), ran = 0, offered = 0
    for (text, id) in negated { for _ in 0..<40 {
        let heard = errors.corrupt(text, rate, &random)
        switch matcher.match(heard) {
        case .run(let r) where r.spec.id == id:
            ran += 1
            if ran % 12 == 1 { print("      ran \(id): «\(text)» heard «\(heard)»") }
        case .run: break
        case .choose(let l): offered += l.contains { $0.spec.id == id } ? 1 : 0
        case .none: break
        }
    } }
    print("the same with \(Int(rate * 100))% letter errors: ran the opposite \(percent(ran, negated.count * 40)), offered it \(percent(offered, negated.count * 40))")
}

// Words that only look negated: every way of saying a command with a word that begins like a negation.
let prefixes = ["نە", "نا", "مە", "ne", "na", "me"]
func looksNegated(_ s: String) -> Bool { s.split(separator: " ").contains { w in prefixes.contains { w.hasPrefix($0) } } }
var noisy: [Case] = [], noise = SeededRandom(6)
var lookalikes = 0, lookalikesMissed = 0
for spec in VoiceCommandCatalog.all {
    for (k, slot) in spec.slots.enumerated() {
        for word in slot where looksNegated(word) {
            let text = spec.slots.enumerated().map { i, other in i == k ? word : other.first { isLatin($0) == isLatin(word) } ?? other[0] }.joined(separator: " ")
            lookalikes += 1
            for _ in 0..<10 { noisy.append(Case(want: name(spec), clean: text, text: errors.corrupt(text, 0.13, &noise), rate: 0.13)) }
            if case .run(let r) = matcher.match(text), name(r.spec) == name(spec) { continue }
            lookalikesMissed += 1
            print("FAIL look-alike «\(text)» didn't run \(name(spec))")
        }
    }
}
print("look-alikes that run: \(lookalikes - lookalikesMissed)/\(lookalikes)")
let noisyScore = score(matcher, noisy)
for line in noisyScore.missed.prefix(12) { print("      missed look-alike \(line)") }
print("look-alikes with 13% letter errors: run \(percent(noisyScore.right, noisyScore.total)), among 3 \(percent(noisyScore.offered, noisyScore.total)), wrong \(percent(noisyScore.wrong, noisyScore.total)), nothing \(percent(noisyScore.nothing, noisyScore.total))")
if CommandLine.arguments.contains("titles") { exit(titlesFailed + negatedFailed + lookalikesMissed == 0 ? 0 : 1) }

if CommandLine.arguments.contains("tune") {
    // Every fourth case of the tuning half, to finish in minutes.
    let sample = half(cases, 0).enumerated().filter { $0.offset % 4 == 1 }.map(\.element)
    func value(_ m: CommandMatcher) -> Double {
        var v = 0.0
        for rate in rates {
            let t = score(m, sample.filter { $0.rate == rate }), n = Double(t.total)
            v += (Double(t.right) + 0.6 * Double(t.offered) - 0.3 * Double(t.wrongOffer)) / n
            v -= 100 * max(0, Double(t.wrong) / n - 0.006)
        }
        for list in [half(whole, 0), half(fragments, 0)] {
            let t = triggers(m, list), n = Double(list.count)
            v -= 100 * max(0, Double(t.run.count) / n - 0.003) + 20 * max(0, Double(t.choose.count) / n - 0.02)
        }
        return v
    }
    let knobs: [(String, WritableKeyPath<CommandMatcher.Limits, Double>, Double)] = [
        ("run", \.run, 0.02), ("carefulRun", \.carefulRun, 0.02), ("freeRun", \.freeRun, 0.02), ("margin", \.margin, 0.02),
        ("choose", \.choose, 0.02), ("freeChoose", \.freeChoose, 0.02), ("behind", \.behind, 0.05), ("slot", \.slot, 0.05),
        ("leftover", \.leftover, 0.1), ("freeLeftover", \.freeLeftover, 0.05), ("scattered", \.scattered, 0.04)]
    var best = value(matcher)
    for round in 1...3 {
        let before = best
        for (_, knob, step) in knobs {
            for direction in [step, -step] {
                while true {
                    var next = matcher
                    next.limits[keyPath: knob] += direction
                    if next.limits.carefulRun < next.limits.run + 0.04 { break }
                    let v = value(next)
                    guard v > best + 0.0005 else { break }
                    (best, matcher) = (v, next)
                }
            }
        }
        print("round \(round): \(best) " + knobs.map { String(format: "%@ %.2f", $0.0, matcher.limits[keyPath: $0.1]) }.joined(separator: ", "))
        if best - before < 0.001 { break }
    }
}

for (title, odd) in [("tuned on", 0), ("HELD OUT", 1)] {
    print("\n\(title)\nletter errors (real)  right run  among 3  wrong run  wrong 3  nothing      n")
    for rate in rates {
        let part = half(cases, odd).filter { $0.rate == rate }, t = score(matcher, part)
        let real = 100 * Double(part.reduce(0) { $0 + letterErrors($1.clean.lowercased(), $1.text) }) / Double(part.reduce(0) { $0 + $1.clean.count })
        print(String(format: "%3.0f%% (%4.1f%%)", rate * 100, real), percent(t.right, t.total), percent(t.offered, t.total),
              percent(t.wrong, t.total), percent(t.wrongOffer, t.total), percent(t.nothing, t.total), t.total, separator: "\t")
        if odd == 1 { for (what, n) in t.mixed.sorted(by: { ($1.value, $0.key) < ($0.value, $1.key) }).prefix(12) { print("      wrong ×\(n): \(what)") } }
    }
    for (label, list) in [("whole sentences", half(whole, odd)), ("2–5 word pieces", half(fragments, odd))] {
        let t = triggers(matcher, list)
        print("\(label): false run \(t.run.count)/\(list.count) = \(percent(t.run.count, list.count)), false choose \(t.choose.count)/\(list.count) = \(percent(t.choose.count, list.count))")
        if odd == 1 { for line in (t.run.map { "RUN " + $0 } + t.choose).prefix(20) { print("      \(line)") } }
    }
}

// Does the candidate cut lose anything on the real list?
var everything = matcher
everything.limits.candidates = VoiceCommandCatalog.all.count
var same = 0, checked = 0
for c in half(cases, 1).filter({ $0.rate == 0.24 }) {
    func first(_ m: CommandMatcher) -> String {
        switch m.match(c.text) { case .run(let r): "run " + name(r.spec); case .choose(let l): "choose " + name(l[0].spec); case .none: "none" }
    }
    checked += 1
    same += first(matcher) == first(everything) ? 1 : 0
}
print("\nSame decision and first command as comparing every command, 24%: \(same)/\(checked)")
let begin = ContinuousClock().now
for c in cases { _ = matcher.match(c.text) }
print("Average match: \((ContinuousClock().now - begin) / cases.count)")

// Commands that miss or mix most at 13%, all cases
print("\nWeakest commands at 13% (run right, all cases)")
let at13 = Dictionary(grouping: cases.filter { $0.rate == 0.13 }, by: \.want).mapValues { score(matcher, $0) }
for (who, t) in at13.sorted(by: { Double($0.value.right) / Double($0.value.total) < Double($1.value.right) / Double($1.value.total) }).prefix(15) {
    print("  \(who): run \(percent(t.right, t.total)), among 3 \(percent(t.offered, t.total)), wrong \(t.wrong), nothing \(t.nothing) of \(t.total)  \(t.missed.first ?? "")")
}
