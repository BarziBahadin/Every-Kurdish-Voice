// Self-check for VoiceCommandCatalog. Run with ./run-tests.sh (Mac only, no phone).
// The example sentences come from ../words-to-check.md, so that table can't drift from the code.
import Foundation

var failed = 0
func check(_ ok: Bool, _ what: String) { if !ok { failed += 1; print("FAIL", what) } }
func latin(_ text: String) -> Bool { text.unicodeScalars.contains { ("a"..."z").contains($0) || "çêîşû".unicodeScalars.contains($0) } }

let all = VoiceCommandCatalog.all
func name(_ spec: CommandSpec) -> String { spec.id?.rawValue ?? "«\(spec.canonical ?? "?")»" }

// MARK: The list itself
for id in VoiceCommandID.allCases {
    let count = VoiceCommandCatalog.groups.flatMap(\.specs).filter { $0.id == id }.count
    check(count == 1, "\(id.rawValue) appears \(count) times")
}

// "What can I say?": every command once, in groups with a name in both languages, the most useful ones first.
let groups = VoiceCommandCatalog.groups
check(Set(groups.map(\.title)).count == groups.count && groups.allSatisfy { !$0.specs.isEmpty && KurdishText.isKurmanji($0.kurmanji) == true }, "group titles")
check(VoiceCommandCatalog.useful.count == 12, "useful: \(VoiceCommandCatalog.useful.map(\.title))")
let listed = groups.flatMap(\.specs)
check(Set(listed.map { $0.title(kurmanji: false) }).count == listed.count && Set(listed.map { $0.title(kurmanji: true) }).count == listed.count, "no two commands with one title")
for spec in all { check(listed.contains { name($0) == name(spec) && $0.careful == spec.careful }, "\(name(spec)): another way of saying a command that isn't listed") }

/// No Latin form on purpose: none today. Add the command's name here with the reason.
let kurmanjiGaps: Set<String> = []
var seen: [Set<Set<String>>: String] = [:]
for spec in all {
    let n = name(spec)
    check((spec.id == nil) == (spec.canonical != nil), "\(n): canonical belongs to requests without an id")
    check(!spec.title.isEmpty && KurdishText.canWrite(spec.title), "\(n): title")
    check(!spec.slots.isEmpty, "\(n): no slots")
    for (i, slot) in spec.slots.enumerated() {
        check(!slot.isEmpty, "\(n): slot \(i) is empty")
        let clean = slot.map { KurdishText.letters($0.lowercased()) }
        for word in Set(clean) where clean.filter({ $0 == word }).count > 1 { check(false, "\(n): slot \(i) repeats \(word)") }
        for word in slot {
            check(!word.trimmingCharacters(in: .whitespaces).isEmpty, "\(n): slot \(i) has an empty word")
            check(KurdishText.canWrite(word), "\(n): \(word) is not writable Kurdish")
        }
        check(slot.contains(where: latin) || kurmanjiGaps.contains(n), "\(n): slot \(i) has no Kurmanji (Latin) form")
    }
    let key = Set(spec.slots.map { Set($0.map(KurdishText.letters)) })
    if let other = seen[key] { check(false, "\(n) has the same slots as \(other)") }
    seen[key] = n
}

// MARK: What asks for «بەڵێ» and what takes free words (from the spec and the brief, not from the code)
let contactsOrDeletes: Set<VoiceCommandID> = [.callAgain, .videoCall, .shareText, .deleteNote, .clearList, .undo, .tookMedicine, .saveHome, .cancelWake,
                                              .shareHealth, .removeFromList, .shareList, .shareNote, .clearNotes, .deleteDebt, .deleteSpending]
let free: Set<VoiceCommandID> = [.setTimer, .wakeMe, .writeNote, .addToList, .goTo, .searchGoogle, .searchYouTube,
                                 .writePressure, .writeSugar, .timeAbroad, .dollars, .age,
                                 .weekdayOf, .saveBirthday, .extendTimer, .percent, .discount, .split, .zakat, .miles, .pounds, .fahrenheit, .mithqal, .donum, .euros,
                                 .writeWeight, .writeTemperature, .writePain, .writeSleep, .writeSteps, .writePulse, .writeDoctorQuestion, .writeBloodGroup,
                                 .removeFromList, .findNote, .rememberThing, .whereThing, .writeDebt, .writeSpending, .saveMyNumber, .saveAddress, .familyNumber,
                                 .videoCall]  // VoiceCommands reads who to call from the rest
for spec in all {
    guard let id = spec.id else { continue }
    let message = id.rawValue.hasPrefix("send")
    check(spec.careful == (message || contactsOrDeletes.contains(id)), "\(id.rawValue): careful")
    check(spec.takesRest == (message || free.contains(id)), "\(id.rawValue): takesRest")
}

// MARK: Every canonical sentence reaches the older code and does the intended thing
let now = ISO8601DateFormatter().date(from: "2026-12-17T09:05:00Z")!  // a Thursday
let utc = TimeZone(identifier: "UTC")!
func reply(_ text: String) -> QuickAnswer.Reply? { QuickAnswer.answer(text, now: now, timeZone: utc) }
func says(_ words: String) -> (String) -> Bool { { QuickAnswer.knows($0) && reply($0)?.text.contains(words) == true } }
func does(_ action: QuickAnswer.Action) -> (String) -> Bool { { QuickAnswer.knows($0) && reply($0)?.action == action } }
func calls(_ role: Role, as gender: Gender? = nil) -> (String) -> Bool {
    { CallMatcher.isCall($0) && !CallMatcher.isHelp($0) && CallMatcher.role(in: $0, gender: gender) == role && Routing.callingFirst($0, callWaiting: false) }
}
let older: [(String, Bool, (String) -> Bool)] = [  // title, careful, proof
    ("پەیوەندی بە دایکم بکە", true, calls(.mother)), ("پەیوەندی بە باوکم بکە", true, calls(.father)),
    ("پەیوەندی بە کوڕەکەم بکە", true, calls(.son)), ("پەیوەندی بە کچەکەم بکە", true, calls(.daughter)),
    ("پەیوەندی بە براکەم بکە", true, calls(.brother)), ("پەیوەندی بە خوشکم بکە", true, calls(.sister)),
    ("پەیوەندی بە ژنەکەم بکە", true, calls(.wife)), ("پەیوەندی بە مێردەکەم بکە", true, calls(.husband)),
    ("پەیوەندی بە هاوسەرەکەم بکە", true, { calls(.wife, as: .male)($0) && calls(.husband, as: .female)($0) }),
    ("یارمەتیم بدە", true, { CallMatcher.isHelp($0) && Routing.callingFirst($0, callWaiting: false) }),
    ("چراکە هەڵکە", false, does(.torch(on: true))), ("چراکە بکوژێنەوە", false, does(.torch(on: false))),
    ("شاشەکە ڕووناکتر بکە", false, does(.brightness(up: true))), ("شاشەکە تاریکتر بکە", false, does(.brightness(up: false))),
    ("سەعات چەندە؟", false, says("ئێستا سەعات")), ("بەرواری ئەمڕۆ چەندە؟", false, says("کانوونی یەکەم")),
    ("ئەمڕۆ چ ڕۆژێکە؟", false, says("ئەمڕۆ پێنجشەممەیە")), ("کاتی بانگ", false, says("کاتی بانگی ئەمڕۆ")),
    ("پاتری چەندی ماوە؟", false, says("پاترییەکەت")),  // run-tests.sh gives the Mac a pretend battery
    ("بیرخستنەوەکانم چین؟", false, { ReminderCommand.parse($0) == .list && !CallMatcher.isCall($0) }),
]
let canonicals = all.filter { $0.canonical != nil }
check(canonicals.count == older.count, "\(canonicals.count) canonical requests, expected \(older.count)")
for (title, careful, proof) in older {
    guard let spec = canonicals.first(where: { $0.title == title }) else { check(false, "no request titled \(title)"); continue }
    check(spec.careful == careful, "\(title): careful")
    check(proof(spec.canonical!), "\(title): the older code doesn't do this for «\(spec.canonical!)»")
    // A Kurmanji speaker gets the Kurmanji sentence, so the answer is Kurmanji too.
    let answers = ["سەعات چەندە؟": "Niha saet", "بەرواری ئەمڕۆ چەندە؟": "Kanûn", "ئەمڕۆ چ ڕۆژێکە؟": "Îro pêncşem", "کاتی بانگ": "Demên nimêjê", "پاتری چەندی ماوە؟": "Batarya"]
    let kurmanji = spec.title(kurmanji: true)
    check((answers[title].map(says) ?? proof)(kurmanji), "\(title): the older code doesn't do this for «\(kurmanji)»")
}

// MARK: With the real matcher, every title and example reaches its own command and never runs another
let matcher = CommandMatcher(specs: all)
var ran = 0, offered = 0
func reaches(_ text: String, _ want: String, _ label: String, mustRun: Bool = false) {
    switch matcher.match(text) {
    case .run(let match):
        if name(match.spec) == want { ran += 1 } else { check(false, "\(label) «\(text)» runs \(name(match.spec)), not \(want)") }
    case .choose(let list):
        check(!mustRun && list.contains { name($0.spec) == want }, "\(label) «\(text)» only offers \(list.map { "\(name($0.spec)) \(String(format: "%.2f", $0.score))" }), want \(want)")
        offered += 1
        print("offered, not run: \(label) «\(text)»", list.map { "\(name($0.spec)) \(String(format: "%.2f", $0.score))" })
    case .none: check(false, "\(label) «\(text)» is not recognised as \(want)")
    }
}
for spec in all { reaches(spec.title, name(spec), "title", mustRun: true) }
// The Kurmanji title on the button is a sentence that works too.
for spec in all {
    let title = spec.title(kurmanji: true)
    check(KurdishText.isKurmanji(title) == true && KurdishText.canWrite(title), "\(name(spec)) has no Kurmanji title")
    // For what the older code does, being asked "did you mean?" would do no harm, but the older code must get it first.
    if spec.id == nil, Routing.commandsFirst(title, matcher.match(title), waiting: false, otherQuestion: false) { reaches(title, name(spec), "Kurmanji title", mustRun: true) }
    if spec.id != nil { reaches(title, name(spec), "Kurmanji title", mustRun: true) }
}

let dialects = ["Sorani", "Kurmanji", "Badini", "Southern", "Hawrami"]
var filled = Array(repeating: 0, count: dialects.count), rows = 0
let table = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
for line in table.split(separator: "\n") {
    let cells = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    guard cells.count > 2, let number = Int(cells[1]) else { continue }
    rows += 1
    check(number == rows && cells.count == 9, "row \(cells[1]) is out of order or has a wrong number of cells")
    guard number == rows, cells.count == 9 else { continue }
    for (d, text) in cells[3...7].enumerated() where !text.isEmpty {
        filled[d] += 1
        check(KurdishText.canWrite(text), "row \(number) \(dialects[d]) is not writable Kurdish")
        reaches(text, VoiceCommandID.allCases[number - 1].rawValue, "\(number) \(dialects[d])")
    }
    check(!cells[3].isEmpty && !cells[4].isEmpty, "row \(number) needs Sorani and Kurmanji")
}
check(rows == VoiceCommandID.allCases.count, "words-to-check.md has \(rows) rows for \(VoiceCommandID.allCases.count) commands")

// MARK: Every command, misheard: its two titles with one letter in eight wrong, the way the models write them
let errors = ErrorModel(CommandLine.arguments[2])
var random = SeededRandom(5), heard = 0, understood = 0, mistaken: [String] = []
for spec in all {
    for title in [spec.title(kurmanji: false), spec.title(kurmanji: true)] {
        var found = 0
        for _ in 0..<25 {
            let text = errors.corrupt(title, 0.13, &random)
            switch matcher.match(text) {
            case .run(let match) where name(match.spec) == name(spec): found += 1
            case .choose(let list) where list.contains { name($0.spec) == name(spec) }: found += 1
            case .run(let match): mistaken.append("\(name(spec)) → \(name(match.spec)) «\(text)»")
            default: break
            }
        }
        heard += 25
        understood += found
        // Low for the shortest sentences: two short words heard badly are asked again rather than guessed (see `evidence`).
        check(found >= 7, "\(name(spec)): «\(title)» with wrong letters is understood only \(found) of 25 times")
    }
}
check(mistaken.count * 200 <= heard, "\(mistaken.count) of \(heard) misheard titles run another command: \(mistaken.prefix(20))")
print("misheard titles: \(understood) of \(heard) understood, \(mistaken.count) run another command")

// Ordinary speech and free words.
for text in ["ئەمڕۆ لەگەڵ براکەم چووین بۆ بازاڕ و نانمان خوارد", "دوێنێ باران زۆر باری و کەس نەچووە دەرەوە", "ئەو وێنەیەم زۆر پێ جوانە",
             "ئاوەکە زۆر ساردە", "چۆنی دایە گیان", "هەوا زۆر سارد بوو و باران دەباری", "من دەرمانخانەکەم نەدۆزییەوە دوێنێ", "Ez îro bi birayê xwe re çûm bazarê"] {
    if case .run(let match) = matcher.match(text) { check(false, "ordinary speech «\(text)» runs \(name(match.spec))") }
}
// A question about a dose must never be logged as a dose, nor home time become a foreign clock.
for (text, never) in [("ئایا دەرمانەکەم خواردووە", VoiceCommandID.tookMedicine), ("دەرمانەکانم خواردووە ئەمڕۆ", .tookMedicine),
                      ("Ma min dermanê xwe xwar?", .tookMedicine), ("ئێستا سەعات چەندە", .timeAbroad), ("سەعات چەندە ئێستا", .timeAbroad),
                      ("Niha saet çend e", .timeAbroad), ("ساڵی چەندە", .age)] {
    if case .run(let match) = matcher.match(text) { check(match.spec.id != never, "«\(text)» runs \(never.rawValue)") }
}
for (text, want) in [("لە ئەڵمانیا سەعات چەندە", "ئەڵمانیا"), ("سەد دۆلار بە دینار چەندە", "سەد"), ("نان بخەرە لیستەکەم", "نان"),
                     ("پەیوەندی ڤیدیۆیی بە کوڕەکەم بکە", "کوڕەکەم"), ("بە کوڕەکەم بڵێ من باشم", "کوڕەکەم")] {
    if case .run(let match) = matcher.match(text) { check(match.rest.contains(want), "«\(text)» lost \(want): rest «\(match.rest)»") }
    else { check(false, "«\(text)» does not run") }
}

// MARK: For the integrator: sentences the older code answers first (not a failure of this file)
var taken: [String] = []
for spec in all where spec.id != nil {
    let t = spec.title
    let by = CallMatcher.isHelp(t) ? "help" : CallMatcher.isCall(t) ? "call" : QuickAnswer.knows(t) ? "answer" : ReminderParser.parse(t) != nil ? "reminder" : nil
    if let by { taken.append("\(name(spec))→\(by)") }
}
print("older code takes these titles if it is asked first:", taken.joined(separator: ", "))
print("\(all.count) specs (\(canonicals.count) canonical); examples", zip(dialects, filled).map { "\($0) \($1)" }.joined(separator: ", "))
print("\(ran) sentences run, \(offered) offered as buttons")
print(failed == 0 ? "All catalogue checks passed" : "\(failed) FAILED")
exit(failed == 0 ? 0 : 1)
