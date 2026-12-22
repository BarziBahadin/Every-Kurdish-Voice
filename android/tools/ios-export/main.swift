// Writes the iOS command list and what iOS does with a shared set of sentences, for the Android tests.
// Run with ./export.sh. Usage: export <words-to-check.md> <confusions.tsv> <commands.json> <ios-results.json> <hash>...
import Foundation

struct Spec: Encodable { let id: String?, title: String, slots: [[String]], takesRest: Bool, careful: Bool, canonical: String? }
/// A reminder sentence as the app reads it (speech repair first), on Monday 14 December 2026 at 10:00 in Baghdad.
/// Dates are seconds since 1970; `known` is the day or time kept for the editor when `date` is nil.
struct Request: Encodable { let title: String, date: Double?, frequency: String, end: Double?, others: [Double], known: Double? }
struct Match: Encodable { let name: String, rest: String, score: Double }
struct Result: Encodable {
    let text: String, kind: String, matches: [Match]
    /// Whether the fixed commands get the sentence before calling, reminders and answers; `beside`: while one of those waits for an answer.
    let first: Bool, beside: Bool
    let repaired: String, numbers: [String], seconds: Double?
    /// Calling: Help, a cry that keeps an open Help question, Help that opens the Help question, Help clear enough to call when said again, nothing but 112,
    /// the strict yes (nil: neither), and whether calling gets the sentence before reminders and answers.
    let help: Bool, cry: Bool, asksForHelp: Bool, clearHelp: Bool, only112: Bool, answer: Bool?, roomAnswer: Bool?, callingFirst: Bool, call: Bool
    /// A fixed answer exists.
    let knows: Bool
    /// Whether the commands keep the sentence while their own question is open.
    let commandsAsked: Bool
    let reminder: Request?
}
struct Export: Encodable { let sources: [String: String], results: [Result] }

let arguments = CommandLine.arguments
let all = VoiceCommandCatalog.all
let matcher = CommandMatcher(specs: all)

var sentences = all.map(\.title) + all.compactMap(\.canonical)
for line in try String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n") {
    let cells = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    if cells.count == 9, Int(cells[1]) != nil { sentences += cells[3...7].filter { !$0.isEmpty } }
}
// The same sentences with the letters the speech models get wrong.
let errors = ErrorModel(arguments[2])
var random = SeededRandom(17)
let misheard = sentences.flatMap { text in [0.12, 0.24].map { errors.corrupt(text, $0, &random) } }
sentences += misheard + extra + safetySentences + reminderSentences + realSentences + helpSentences + misheardRequests
var seen = Set<String>()
sentences = sentences.filter { seen.insert($0).inserted }

let baghdad = { var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: "Asia/Baghdad")!; return calendar }()
let reminderNow = baghdad.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10))!

func export(_ text: String) -> Result {
    let found = matcher.match(text)
    let (kind, matches): (String, [CommandMatch]) = switch found {
    case .run(let match): ("run", [match])
    case .choose(let list): ("choose", list)
    case .none: ("none", [])
    }
    return Result(text: text, kind: kind,
                  matches: matches.map { Match(name: $0.spec.id?.rawValue ?? $0.spec.canonical!, rest: $0.rest, score: $0.score) },
                  first: Routing.commandsFirst(text, found, waiting: false), beside: Routing.commandsFirst(text, found, waiting: false, otherQuestion: true),
                  repaired: SpokenTime.repair(text), numbers: KurdishNumbers.tokens(text), seconds: KurdishNumbers.seconds(in: text),
                  help: CallMatcher.isHelp(text), cry: CallMatcher.isCry(text), asksForHelp: CallMatcher.asksForHelp(text), clearHelp: CallMatcher.isClearHelp(text),
                  only112: CallMatcher.isOnly112(text), answer: CallMatcher.answer(text), roomAnswer: CallMatcher.roomAnswer(text), callingFirst: Routing.callingFirst(text, callWaiting: false),
                  call: CallMatcher.isCall(text), knows: QuickAnswer.knows(text),
                  commandsAsked: Routing.commandsFirst(text, found, waiting: true),
                  reminder: ReminderParser.parse(SpokenTime.repair(text), now: reminderNow, calendar: baghdad).map {
                      Request(title: $0.title, date: $0.date?.timeIntervalSince1970, frequency: $0.frequency.rawValue, end: $0.end?.timeIntervalSince1970,
                              others: $0.others.map(\.timeIntervalSince1970), known: $0.known?.timeIntervalSince1970)
                  })
}

func write(_ value: some Encodable, _ path: String, pretty: Bool) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = pretty ? [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted] : [.sortedKeys, .withoutEscapingSlashes]
    try (encoder.encode(value) + Data("\n".utf8)).write(to: URL(filePath: path))
}
let hashes = Dictionary(uniqueKeysWithValues: arguments[5...].map { $0.split(separator: "=") }.map { (String($0[0]), String($0[1])) })
try write(all.map { Spec(id: $0.id?.rawValue, title: $0.title, slots: $0.slots, takesRest: $0.takesRest, careful: $0.careful, canonical: $0.canonical) }, arguments[3], pretty: false)
try write(Export(sources: hashes, results: sentences.map(export)), arguments[4], pretty: false)
print("\(all.count) commands, \(sentences.count) sentences")
