// Sends each sentence through the same steps as `route` in EveryKurdishVoiceApp.swift, with no question open:
// KurdishText.transcript, SpokenTime.repair, VoiceCommands.find, Routing.commandsFirst, then the older code.
// It only decides, it never acts. Reads one sentence per line, writes, with tabs between: microseconds
// for the matching, microseconds for the whole decision, what would happen.
import Foundation

let matcher = CommandMatcher(specs: VoiceCommandCatalog.all)
let folder = FileManager.default.temporaryDirectory.appending(path: "ekv-benchmark-\(UUID())")
let app = VoiceCommands(match: { matcher.match($0) }, directory: folder, opener: { _ in false },
                        device: .init(unlocked: { true }, wouldAsk: { _ in false }, allowCamera: { false }, locate: { .failed }, schedule: { _, _, _ in .failed },
                                      cancelAlarm: { _ in }, cancelAllAlarms: { true }, isRinging: { _ in false }, contacts: { nil }, battery: { nil },
                                      online: { false }, freeSpace: { nil }))
let now = Date(timeIntervalSince1970: 1_798_009_200), zone = TimeZone(identifier: "Asia/Baghdad")!
func reply(_ text: String) -> String? { QuickAnswer.answer(text, now: now, timeZone: zone)?.text }

/// The request behind a fixed answer: the reply is the same as the one to that request's own sentence.
let answers = Dictionary(VoiceCommandCatalog.all.compactMap { spec in spec.canonical.flatMap(reply).map { ($0, spec.title) } }, uniquingKeysWith: { a, _ in a })
func name(_ match: CommandMatch) -> String { match.spec.id?.rawValue ?? "older: \(match.spec.title)" }

@MainActor func decide(_ said: String) async -> (matching: Duration, outcome: () -> String) {
    let text = SpokenTime.repair(KurdishText.transcript(said))
    let start = ContinuousClock.now
    let found = await app.find(text)
    return (ContinuousClock.now - start, route(text, found))
}

func route(_ text: String, _ found: CommandResult) -> () -> String {
    if Routing.commandsFirst(text, found, waiting: false) {
        switch found {
        case .run(let match): return { "run\t" + name(match) }
        case .choose(let three): return { "choose\t" + three.prefix(3).map(name).joined(separator: "|") }
        case .none: break
        }
    }
    if Routing.callingFirst(text, callWaiting: false) {
        if CallMatcher.asksForHelp(text) { return { "run\tolder: help" } }
        if CallMatcher.isCall(text) { return { "run\tolder: call" } }
    }
    if ReminderParser.parse(text) != nil || ReminderCommand.parse(text) != nil { return { "run\tolder: reminder" } }
    if QuickAnswer.knows(text) { return { "run\tolder: " + (reply(text).flatMap { answers[$0] } ?? "answer «\(reply(text) ?? "")»") } }
    return { "none\t" }
}

var lines: [String] = []
while let line = readLine() { lines.append(line) }
for line in lines.prefix(100) { _ = await decide(line) }  // warm up
var out = ""
for line in lines {
    let start = ContinuousClock.now
    let (matching, outcome) = await decide(line)
    let all = ContinuousClock.now - start
    out += "\(matching / .microseconds(1))\t\(all / .microseconds(1))\t\(outcome().replacingOccurrences(of: "\n", with: " "))\n"
}
FileHandle.standardOutput.write(Data(out.utf8))
try? FileManager.default.removeItem(at: folder)
