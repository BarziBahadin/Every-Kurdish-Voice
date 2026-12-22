// Writes the iPhone's command list for Android, and what its matcher and routing do with a shared set of sentences.
// Run with ./export.sh. Usage: export <words-to-check.md> <confusions.tsv> <voice-commands.json> <voice-commands-ios.json> <hash>...
import Foundation

/// Commands Android can't do honestly, so its app never shows or runs them. android/README.md says why.
/// Its matcher still knows their words (a spec without id or canonical), so that asking for one isn't taken for another command.
let leftOut: Set<VoiceCommandID> = [.openWeather]

struct Spec: Encodable {
    let id: String?, title: String, slots: [[String]], takesRest: Bool, careful: Bool, may: [String], unless: [String], canonical: String?, kurmanji: String?
    init(_ s: CommandSpec) {
        (id, title, slots, takesRest, careful) = (kept(s) ? s.id?.rawValue : nil, s.title, s.slots, s.takesRest, s.careful)
        (may, unless, canonical, kurmanji) = (s.may, s.unless, s.canonical, s.kurmanji)
    }
}
struct ListGroup: Encodable { let title: String, kurmanji: String, specs: [Spec] }
/// `useful`: titles, in the order of "What can I say?". `otherWays`: more ways to say a listed command.
struct Catalogue: Encodable { let groups: [ListGroup], otherWays: [Spec], useful: [String] }
struct Match: Encodable { let name: String, rest: String, score: Double }
/// `first`: whether the commands get the sentence before calling, reminders and answers; `beside`: while one of those waits for an answer;
/// `asked`: while the commands themselves do.
struct Result: Encodable { let text: String, kind: String, matches: [Match], first: Bool, beside: Bool, asked: Bool }
struct Export: Encodable { let sources: [String: String], leftOut: [String], results: [Result] }

/// «دەرگاکە دابخە» (close the door) read the steps aloud and «پەنجەرەکە ڤەکە» (open the window) opened Messenger, on the iPhone too;
/// «ئاوەکە زۆر ساردە» (the water is very cold) asked about drinking water.
/// shortcut: words added here; delete this when `VoiceCommandCatalog.swift` has them.
let notThese: [VoiceCommandID: [String]] = [.showSteps: ["دەرگا", "دەرگاکە"], .openMessenger: ["پەنجەرە", "پەنجەرەکە"], .drankWater: ["زۆر ساردە"]]
func fixed(_ spec: CommandSpec) -> CommandSpec {
    var spec = spec
    spec.unless += spec.id.flatMap { notThese[$0] } ?? []
    return spec
}

func kept(_ spec: CommandSpec) -> Bool { spec.id.map { !leftOut.contains($0) } ?? true }
let arguments = CommandLine.arguments
let groups = VoiceCommandCatalog.groups.map { ($0.title, $0.kurmanji, $0.specs.filter(kept).map(fixed)) }
let otherWays = (VoiceCommandCatalog.all.dropFirst(VoiceCommandCatalog.groups.reduce(0) { $0 + $1.specs.count }) + VoiceCommandCatalog.groups.flatMap(\.specs).filter { !kept($0) }).map(fixed)
let all = groups.flatMap(\.2) + otherWays
let matcher = CommandMatcher(specs: all)
/// What Android should do: the same, without the commands it leaves out.
func match(_ text: String) -> CommandResult {
    switch matcher.match(text) {
    case .run(let match) where !kept(match.spec): return .none
    case .choose(let list): let rest = list.filter { kept($0.spec) }; return rest.isEmpty ? .none : .choose(rest)
    case let found: return found
    }
}

let errors = ErrorModel(arguments[2])
var random = SeededRandom(17)
// Every title in both scripts, also those Android leaves out: they must do nothing here either.
var sentences = VoiceCommandCatalog.all.flatMap { [$0.title, $0.kurmanji, $0.canonical].compactMap { $0 } }
for line in try String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n") {
    let cells = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    if cells.count == 9, Int(cells[1]) != nil { sentences += cells[3...7].filter { !$0.isEmpty } }
}
// Other wordings of every command, alone, politely and in another order.
let polite = ["تکایە", "دەتوانیت", "بێ زەحمەت", "ji kerema xwe", "هیڤیە"]
for spec in all {
    let words = spec.slots.map { $0.randomElement(using: &random)! }
    sentences.append(words.joined(separator: " "))
    sentences.append(words.reversed().joined(separator: " "))
    sentences.append(([polite.randomElement(using: &random)!] + spec.slots.map { $0.randomElement(using: &random)! } + spec.may.prefix(1)).joined(separator: " "))
}
sentences += sentences.map { errors.corrupt($0, 0.15, &random) }
sentences += extra + safetySentences + reminderSentences
// Ordinary speech that once started something, and requests with words around them (matcher/main.swift).
sentences += ["دوێنێ شەو خەوێکی سەیرم بینی", "شوێنێکی خۆشم بینی", "باشە منیش بینیم", "دەمەوێت کامێرایەکی نوێ بکڕم بۆ کچەکەم", "ئەرێ گیان دەمەوێت ئێستا", "ez dixwazim niha",
              "دەتوانیت کامێراکەم بۆ بکەیتەوە", "ez dixwazim niha kamera veke ji min re", "ئەز دخوازم کامێرێ بۆ من ڤەکە", "تێبینی بنووسە نان بکڕە", "هەموو لیستەکەم بسڕەوە", "شەکر لە لیستەکەم لابە",
              "باشە هەوا چۆنە", "هەوا چۆنە", "دەرگاکە دابخە", "min niha dermanê xwe xwar"]
// Requests no command can do and ordinary dictation (routing/main.swift).
sentences += ["تەلەڤیزیۆنەکە بکەرەوە", "دەرگاکە دابخە", "گۆرانییەکی خۆش لێ بدە", "ڕادیۆکە بوەستێنە", "تکایە هەواڵەکانم بۆ بخوێنەوە", "دەتوانیت گۆرانی بڵێیت", "فیلمێکم بۆ بدۆزەرەوە", "پیشانم بدە چۆن بیکەم", "نرخی زێڕم پێم بڵێ", "پەنجەرەکە ڤەکە", "Televîzyonê veke", "Ji kerema xwe stranekê bêje", "Muzîkê vêxe", "Tu dikarî stranekê bibêjî", "ئەمڕۆ لەگەڵ براکەم چووین بۆ بازاڕ و نانمان خوارد", "دوێنێ باران زۆر باری و کەس نەچووە دەرەوە", "ئەو وێنەیەم زۆر پێ جوانە", "ئاوەکە زۆر ساردە", "هەوا زۆر سارد بوو و باران دەباری", "دوێنێ لەگەڵ هاوڕێکانم چووین بۆ بازاڕ", "من ئەمڕۆ زۆر ماندووم", "کچەکەم هەفتەی داهاتوو دێتەوە", "چۆنی دایە گیان", "سوپاس بۆ خوا باشم", "دایکم گوتی دەرگاکە دابخە", "باوکم دەڵێت ڕادیۆکە بکوژێنەوە", "سڵاو لە هەمووان بکە", "کوڕەکەم دەرگاکەی کردەوە", "دەمەوێت سبەی بچم بۆ لای دکتۆر", "نانەکە لە فڕنەکەدایە", "تەلەفۆنەکەم لە ماڵەوە بەجێهێشت", "ساڵی پار باخچەکەمان زۆر سەوز بوو", "نەوەکانم هەموو ڕۆژێک یاری دەکەن", "ئێمە لە گوندێکی بچووک گەورە بووین", "بەیانیان چا و پەنیر دەخۆم", "دەبێت دەرگاکە بکەینەوە بۆ ئەوەی هەوا بێت", "مامۆستاکە وتی کتێبەکە بخوێنەوە", "هاوسێکەمان مێوانی زۆر بوو", "بەڵێ", "نەخێر", "سبەی", "Ez îro bi birayê xwe re çûm bazarê", "Hewa pir sar bû", "Diya min got derî veke", "Zarok li baxçe dilîzin", "Em ê sibê herin gund"]
var seen = Set<String>()
sentences = sentences.filter { seen.insert($0).inserted }

func export(_ text: String) -> Result {
    let found = match(text)
    let (kind, matches): (String, [CommandMatch]) = switch found {
    case .run(let match): ("run", [match])
    case .choose(let list): ("choose", list)
    case .none: ("none", [])
    }
    return Result(text: text, kind: kind, matches: matches.map { Match(name: $0.spec.id?.rawValue ?? $0.spec.canonical!, rest: $0.rest, score: $0.score) },
                  first: Routing.commandsFirst(text, found, waiting: false), beside: Routing.commandsFirst(text, found, waiting: false, otherQuestion: true),
                  asked: Routing.commandsFirst(text, found, waiting: true))
}
func write(_ value: some Encodable, _ path: String) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    try (encoder.encode(value) + Data("\n".utf8)).write(to: URL(filePath: path))
}
try write(Catalogue(groups: groups.map { ListGroup(title: $0.0, kurmanji: $0.1, specs: $0.2.map(Spec.init)) }, otherWays: otherWays.map(Spec.init),
                    useful: VoiceCommandCatalog.useful.map(\.title)), arguments[3])
let hashes = Dictionary(uniqueKeysWithValues: arguments[5...].map { $0.split(separator: "=") }.map { (String($0[0]), String($0[1])) })
let clock = ContinuousClock(), start = clock.now
_ = sentences.map(matcher.match)
print("\(all.count) specs, \(sentences.count) sentences, \((clock.now - start) / sentences.count) per match on this Mac")
try write(Export(sources: hashes, leftOut: leftOut.map(\.rawValue).sorted(), results: sentences.map(export)), arguments[4])
