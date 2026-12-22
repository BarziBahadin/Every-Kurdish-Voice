// Self-check for CallMatcher. Run from the repo root:
// swiftc ios/EveryKurdishVoice/Calling.swift ios/EveryKurdishVoice/KurdishText.swift .scratch/calling/main.swift -o /tmp/calling-check && /tmp/calling-check
import Foundation
/// Never the real family file.
let noBook = FileManager.default.temporaryDirectory.appendingPathComponent("ekv-calling-\(UUID())/family.json")
/// No test may reach the Mac's own Contacts: on a fresh Mac, such as GitHub's, macOS would ask for permission and wait for ever.
@MainActor func testCalling(file: URL, old: UserDefaults = .standard) -> Calling {
    let calling = Calling(file: file, old: old)
    calling.loadContacts = { contactsReached += 1; return nil }; calling.contactsNeverAsked = { false }
    return calling
}
nonisolated(unsafe) var contactsReached = 0
let book = [
    Person(name: "دایکم", phone: "1"), Person(name: "Baba", phone: "2"), Person(name: "کوڕەکەم ئارام", phone: "3"),
    Person(name: "کچەکەم", phone: "4"), Person(name: "خوشکم", phone: "5"), Person(name: "Bira Rêbîn", phone: "6"),
    Person(name: "ئازاد ئەحمەد", phone: "7"), Person(name: "ئازاد کەریم", phone: "8"), Person(name: "دراوسێ", phone: "9"),
    Person(name: "نەوەکەم", phone: "10"), Person(name: "کاکە شێرزاد", phone: "11"), Person(name: "دادە نەسرین", phone: "12"),
    Person(name: "Bapîr", phone: "13"), Person(name: "نەنە", phone: "14"), Person(name: "مامە ڕەشید", phone: "15"),
    Person(name: "خاڵۆ", phone: "16"), Person(name: "ژنەکەم", phone: "17"),
]
// (sentence, expected phones; [] means no call or no match)
let cases: [(String, [String])] = [
    ("پەیوەندی بە دایکم بکە", ["1"]),
    ("پەیوەندی بە دایکمەوە بکە", ["1"]),
    ("برادەر تەلەفۆن بۆ دایکم بکە", ["1"]),
    ("telefonî dayika min bike", ["1"]),
    ("gazî diya min bike", ["1"]),
    ("تەلەفۆن بۆ باوکم بکە", ["2"]),
    ("zengî bavê min lêxe", ["2"]),
    ("تەلەفۆنێ بۆ بابێ من بکە", ["2"]),
    ("پەیوەندی بە کوڕەکەمەوە بکە", ["3"]),
    ("telefonî kurê min bike", ["3"]),
    ("پەیوەندی بە کچەکەم بکە", ["4"]),
    ("telefonî keça min bike", ["4"]),
    ("پەیوەندی بە خوشکەکەم بکە", ["5"]),
    ("telefonî xwişka min bike", ["5", "12"]),  // two sisters, neither saved as "xwişk" → "کامیان؟"
    ("پەیوەندی بە براکەم بکە", ["6", "11"]),  // two brothers, neither saved as "برا" → "کامیان؟"
    ("telefonî birayê min bike", ["6"]),
    ("پەیوەندی بە ئازاد ئەحمەد بکە", ["7"]),
    ("پەیوەندی بە ئازاد بکە", ["7", "8"]),
    ("پەیوەندی بە دراوسێکەم بکە", ["9"]),
    ("پەیوەندی بە دراوسێ بکە", ["9"]),
    ("پەیوەندی بە نەوەکەم بکە", ["10"]),
    ("برادەر کاتژمێر چەندە", []),        // not a call
    ("پەیوەندی بە برادەرەکەم بکە", []),  // wake word is not "brother"
    ("پەیوەندی بە پوورم بکە", []),        // aunt not in the book
    // Round 2: ring, WhatsApp, nicknames, more family words
    ("زەنگ لە کوڕەکەم بدە", ["3"]),
    ("زەنگێک بۆ کچەکەم لێبدە", ["4"]),
    ("بانگی دایکم بکە", ["1"]),
    ("lêxe bavê min", ["2"]),
    ("لە واتساپ پەیوەندی بە دایکمەوە بکە", ["1"]),
    ("واتسئاپ بۆ کوڕەکەم بکە", ["3"]),
    ("bi whatsappê telefonî keça min bike", ["4"]),
    ("پەیوەندی بە کاکەم بکە", ["11"]),     // saved as «کاکە», not «برا»
    ("پەیوەندی بە کاکە شێرزاد بکە", ["11"]),
    ("پەیوەندی بە دادەم بکە", ["12"]),
    ("پەیوەندی بە ئەحمەد بکە", ["7"]),       // surname alone
    ("پەیوەندی بە شێرزاد بکە", ["11"]),
    ("تەلەفۆن بۆ باپیرم بکە", ["13"]),
    ("telefonî bapîrê min bike", ["13"]),
    ("پەیوەندی بە نەنەم بکە", ["14"]),
    ("پەیوەندی بە مامەم بکە", ["15"]),
    ("telefonî apo bike", ["15"]),
    ("پەیوەندی بە خاڵۆم بکە", ["16"]),
    ("پەیوەندی بە ژنەکەم بکە", ["17"]),
    ("telefonî jina min bike", ["17"]),
    ("ڕەشید چۆنە", []),                    // a name but no call word
]
// Numbers: (sentence, expected number or nil)
let numbers: [(String, String?)] = [
    ("پەیوەندی بە ٠٧٥٠١٢٣٤٥٦٧ بکە", "07501234567"),
    ("پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە", "07501234567"),
    ("پەیوەندی بە ۰۷۷۰۱۲۳۴۵۶۷ بکە", "07701234567"),
    ("تەلەفۆن بۆ 0750 123 4567 بکە", "07501234567"),
    ("پەیوەندی بە سفر حەوت پێنج سفر یەک دوو سێ چوار پێنج شەش حەوت بکە", "07501234567"),
    ("telefonî sifir heft pênc sifir yek du sê çar pênc şeş heft bike", "07501234567"),
    ("تەلەفۆنێ بۆ سفر حەفت پێنج سفر یەک دو سێ چار پێنج شەش حەفت بکە", "07501234567"),
    ("پەیوەندی بە دایکم بکە", nil),
    ("پەیوەندی بە سێ کەس بکە", nil),       // too short to be a number
]
for (text, want) in numbers where CallMatcher.number(in: text) != want {
    failed += 1; print("FAIL number", text, "got", CallMatcher.number(in: text) ?? "nil")
}
for text in ["لە واتساپ پەیوەندی بە دایکمەوە بکە", "bi whatsappê telefonî keça min bike"] where !CallMatcher.isWhatsApp(text) {
    failed += 1; print("FAIL whatsapp", text)
}
if CallMatcher.isWhatsApp("پەیوەندی بە دایکم بکە") { failed += 1; print("FAIL whatsapp on plain call") }
var failed = 0
for (text, want) in cases {
    let got = CallMatcher.isCall(text) ? CallMatcher.find(text, in: book).map(\.phone) : []
    if got != want { failed += 1; print("FAIL", text, "want", want, "got", got) }
}
// Answers: true yes, false no/cancel, nil unclear or silent (never dials)
let answers: [(String, Bool?)] = [
    ("بەڵێ", true), ("بەڵی", true), ("ئا", true), ("ئەرێ", true), ("ها", true), ("باشە", true), ("ئا بەڵێ بیکە", true),
    ("erê", true), ("belê", true), ("ê", true), ("temam", true), ("بەڵێ، پەیوەندی بکە", true),
    ("نا", false), ("نەخێر", false), ("نە", false), ("مەکە", false), ("بەسە", false), ("na", false), ("nexêr", false),
    ("neke", false), ("betal", false), ("بیوەستێنە", false), ("بەڵێ نا", false), ("نا نا مەکە", false),
    ("", nil), ("   ", nil), ("ئەم", nil), ("کێ", nil), ("ناو", nil),
]
for (text, want) in answers where CallMatcher.answer(text) != want {
    failed += 1; print("FAIL answer", "«\(text)»", "got", String(describing: CallMatcher.answer(text)))
}
// Round 3: family roles linked at setup, and help.
var family = FamilyBook()
let son = Person(name: "ئارام", phone: "0750111"), daughter1 = Person(name: "Lana", phone: "0750222"),
    daughter2 = Person(name: "ژیلا", phone: "0750333"), neighbour = Person(name: "کاک عومەر", phone: "0750444"),
    helper = Person(name: "ڕێبین", phone: "0750555")
family.link(son, as: .son); family.link(son, as: .son)
family.link(daughter1, as: .daughter); family.link(daughter2, as: .daughter)
family.link(neighbour, as: .neighbour)
family.emergency = helper
let roleCases: [(String, [Person])] = [
    ("پەیوەندی بە کوڕەکەم بکە", [son]),                 // Sorani: linked son, not «کوڕەکەم ئارام» from Contacts
    ("telefonî kurê min bike", [son]),                  // Kurmanji
    ("تەلەفۆنێ بۆ کورێ من بکە", [son]),                 // Badini
    ("پەیوەندی بە کچەکەم بکە", [daughter1, daughter2]), // two linked daughters → "کامیان؟"
    ("telefonî keça min bike", [daughter1, daughter2]),
    ("پەیوەندی بە دراوسێکەم بکە", [neighbour]),
    ("telefonî cîranê min bike", [neighbour]),
    ("تەلەفۆنێ بۆ جیرانێ من بکە", [neighbour]),
]
for (text, want) in roleCases where CallMatcher.find(text, in: book, book: family) != want {
    failed += 1; print("FAIL role", text, CallMatcher.find(text, in: book, book: family).map(\.name))
}
// Unlinked roles still use Contacts names; unlink removes.
var copy = family; copy.unlink(son, from: .son)
if copy.roles[.son] != nil || CallMatcher.find("پەیوەندی بە کوڕەکەم بکە", in: book, book: copy).map(\.phone) != ["3"] {
    failed += 1; print("FAIL unlink")
}
let helpYes = ["یارمەتی", "فریام کەون", "فریام بکەون", "برادەر یارمەتیم بدە",       // Sorani
               "alîkarî", "hawar, alîkariya min bikin", "hewar",                    // Kurmanji
               "هاوار", "هاریکاریا من بکەن", "ئالیکاری"]                             // Badini
for text in helpYes where !CallMatcher.isHelp(text) { failed += 1; print("FAIL help", text) }
for text in ["پەیوەندی بە دایکم بکە", "telefonî dayika min bike", "کاتژمێر چەندە"] where CallMatcher.isHelp(text) {
    failed += 1; print("FAIL not help", text)
}
for text in ["١١٢", "112", "یەک یەک دوو", "سەد و دوازدە", "sed û diwanzdeh", "yek yek du"] where !CallMatcher.says112(text) {
    failed += 1; print("FAIL 112", text)
}

// Conversations: (setup emergency?, what the user says in turn, number dialled or nil)
let flows: [(Bool, [String], String?)] = [
    (true, ["فریام کەون", "بەڵێ"], "0750555"),
    (true, ["alîkarî", "erê"], "0750555"),
    (true, ["هاوار", "ئەرێ"], "0750555"),
    (true, ["یارمەتی", "١١٢"], "112"),
    (true, ["hawar", "112"], "112"),
    (true, ["فریام کەون", "سەد و دوازدە"], "112"),
    (false, ["یارمەتی", "بەڵێ"], "112"),            // no emergency contact: offers 112
    (false, ["hewar", "belê"], "112"),
    (true, ["یارمەتی", "نا"], nil),
    (true, ["فریام کەون", ""], nil),                // silence never dials
    (true, ["یارمەتی", "ئەم"], nil),                 // unclear never dials
    (true, ["پەیوەندی بە ١١٢ بکە", "بەڵێ"], "112"),
    (true, ["پەیوەندی بە کوڕەکەم بکە", "ئا"], "0750111"),           // linked son, no Contacts needed
    (true, ["یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم", "بەڵێ"], "0750111"),  // a call, not an emergency
    (true, ["تەلەفۆنێ بۆ جیرانێ من بکە", "ئەرێ"], "0750444"),
]
for (hasEmergency, turns, want) in flows {
    let got: String? = await MainActor.run {
        let calling = testCalling(file: noBook)
        calling.book = family
        if !hasEmergency { calling.book.emergency = nil }
        return calling
    }.run(turns)
    if got != want { failed += 1; print("FAIL flow", turns, "want", want ?? "nil", "got", got ?? "nil") }
}

extension Calling {
    func run(_ turns: [String]) async -> String? {
        for turn in turns { _ = await receive(turn); placeCall() }  // the app speaks, then dials
        return lastDialled
    }
}

// Round 4: review fixes (2026-12-14 integration review), written before the fixes.
// 1. "No" always wins over 112, and 112 must be the whole number.
let reviewFlows: [(Bool, [String], String?)] = [
    (true, ["یارمەتی", "نەخێر، ١١٢ مەکە"], nil),
    (true, ["فریام کەون", "na, 112 neke"], nil),
    (true, ["یارمەتی", "سفر حەوت پێنج سفر یەک یەک دوو سێ چوار پێنج شەش"], nil),  // longer number holding 112
    (true, ["یارمەتی", "١١٢"], "112"),
]
for (hasEmergency, turns, want) in reviewFlows {
    let got: String? = await MainActor.run {
        let calling = testCalling(file: noBook); calling.book = family
        if !hasEmergency { calling.book.emergency = nil }
        return calling
    }.run(turns)
    if got != want { failed += 1; print("FAIL review flow", turns, "want", want ?? "nil", "got", got ?? "nil") }
}
if CallMatcher.says112("07501121234") { failed += 1; print("FAIL 112 inside a longer number") }

// 2. WhatsApp that won't open: say so, and place no phone call. (WhatsApp is a Settings switch, off by default.)
UserDefaults.standard.set(true, forKey: Calling.whatsAppKey)
let whatsAppFailed: (String?, String) = await MainActor.run {
    let calling = testCalling(file: noBook); calling.book = family
    calling.opener = { url, done in done(url.scheme != "whatsapp") }
    return calling
}.runWithMessage(["لە واتساپ پەیوەندی بە کوڕەکەم بکە", "بەڵێ"])
if whatsAppFailed.0 != nil || !whatsAppFailed.1.contains("واتساپ") {
    failed += 1; print("FAIL whatsapp fallback", whatsAppFailed)
}

// 3. Prayer time and reminders are not calls or emergencies; Calling leaves them to Reminders.
for text in ["بانگی ئێوارە", "کەی بانگ دەدەن", "بیرم بخەرەوە یارمەتی دایکم بدەم",
             "بیرم بخەرەوە سبەی تەلەفۆن بۆ دایکم بکەم", "bîne bîra min ku telefonî diya xwe bikim"] {
    let handled: Bool = await MainActor.run { testCalling(file: noBook) }.handles(text)
    if handled { failed += 1; print("FAIL should not be calling's", text) }
}
for text in ["بانگی دایکم بکە", "فریای دایکم کەون", "یارمەتی"] {
    let handled: Bool = await MainActor.run { () -> Calling in let c = testCalling(file: noBook); c.book = family; return c }.handles(text)
    if !handled { failed += 1; print("FAIL should be calling's", text) }
}

// 5. FamilyBook lives in a file excluded from backup, not in UserDefaults.
let bookFile = FileManager.default.temporaryDirectory.appendingPathComponent("family-check/family.json")
// Profile (2026-12-14): a man has a wife, a woman a husband; «خێزان» / «هاوسەر» (spouse) follows the user's gender.
var profileChecks = 0
func expect(_ ok: Bool, _ label: String) { profileChecks += 1; if !ok { failed += 1; print("FAIL profile", label) } }
expect(Role.choices(for: .male).contains(.wife) && !Role.choices(for: .male).contains(.husband), "man sees wife only")
expect(Role.choices(for: .female).contains(.husband) && !Role.choices(for: .female).contains(.wife), "woman sees husband only")
expect(Role.choices(for: nil) == Role.allCases, "no gender: every role")
expect(CallMatcher.role(in: "پەیوەندی بە خێزانەکەم بکە", gender: .male) == .wife, "man: خێزان is wife")
expect(CallMatcher.role(in: "پەیوەندی بە خێزانەکەم بکە", gender: .female) == .husband, "woman: خێزان is husband")
expect(CallMatcher.role(in: "پەیوەندی بە هاوسەرەکەم بکە", gender: .female) == .husband, "woman: هاوسەر is husband")
expect(CallMatcher.role(in: "telefonî hevserê min bike", gender: .male) == .wife, "Kurmanji hevser, man")
expect(CallMatcher.role(in: "پەیوەندی بە خێزانەکەم بکە") == .wife, "no gender keeps the old wife default")
let husband = Person(name: "کاروان", phone: "0750666")
var her = FamilyBook(); her.gender = .female; her.link(husband, as: .husband)
expect(CallMatcher.find("پەیوەندی بە خێزانەکەم بکە", in: book, book: her) == [husband], "woman's linked husband found")
expect(CallMatcher.role(in: "پەیوەندی بە ژنەکەم بکە", gender: .female) == nil, "a woman has no wife role")
her.name = "گوڵاڵە"
let profileFile = FileManager.default.temporaryDirectory.appendingPathComponent("family-check/profile.json")
her.save(to: profileFile)
expect(FamilyBook.load(from: profileFile) == her, "gender and name saved on the phone")
let oldJSON = #"{"roles":[]}"#.data(using: .utf8)!
expect((try? JSONDecoder().decode(FamilyBook.self, from: oldJSON))?.gender == nil, "old family file still loads")
// Phones set up before the profile existed get one short «دەربارەی خۆت» sheet, once.
expect(FamilyBook().asksProfile(setupDone: true, asked: false), "old setup, no gender: ask")
expect(!FamilyBook().asksProfile(setupDone: false, asked: false), "first launch screen already asks")
expect(!FamilyBook().asksProfile(setupDone: true, asked: true), "asked once, never again")
expect(!her.asksProfile(setupDone: true, asked: false), "gender set: never ask")
// Pre-freeze review #3: a spouse linked before the gender changed stays the spouse, reachable and visible.
var changed = FamilyBook(); changed.link(husband, as: .wife)   // linked as «ژن» while gender was unset
changed.setGender(.female)
expect(changed.roles[.husband] == [husband] && changed.roles[.wife] == nil, "spouse moves to the shown role")
expect(CallMatcher.find("پەیوەندی بە خێزانەکەم بکە", in: [], book: changed) == [husband], "spouse still reachable by voice")
changed.setGender(.male)
expect(changed.roles[.wife] == [husband] && changed.gender == .male, "and back again")
changed.setGender(nil)
expect(changed.roles[.wife] == [husband] && changed.gender == nil, "clearing gender keeps the link")

try? FileManager.default.removeItem(at: bookFile.deletingLastPathComponent())
// Damaged, locked and full: the family list is never overwritten without a word.
do {
    let folder = bookFile.deletingLastPathComponent(), files = FileManager.default
    let suite = "ekv-family-check", old = UserDefaults(suiteName: suite)!
    old.removePersistentDomain(forName: suite)
    func names() -> [String] { ((try? files.contentsOfDirectory(atPath: folder.path)) ?? []).sorted() }
    func mode(_ bits: Int, _ url: URL) { try! files.setAttributes([.posixPermissions: bits], ofItemAtPath: url.path) }
    await MainActor.run {
        expect(family.save(to: bookFile), "saved")
        // Not unlocked since the phone started: the file is there but can't be read.
        mode(0, bookFile)
        let locked = testCalling(file: bookFile, old: old)
        expect(locked.book == FamilyBook() && !locked.save(her) && !locked.hasDamagedBook, "unreadable is not damaged, and nothing is saved over it")
        mode(0o600, bookFile)
        expect(locked.book == family, "after unlocking the family is back")
        // Full phone (here: a folder that can't be written).
        mode(0o500, folder)
        expect(!locked.save(her) && locked.book == family, "a failed save is reported and the old family stays")
        expect(!locked.deleteAll(), "a file that stays is reported")
        mode(0o700, folder)
        expect(FamilyBook.load(from: bookFile, old: old) == family, "on the phone too")

        try! Data("{\"roles\":[\"son\"".utf8).write(to: bookFile)
        let damaged = testCalling(file: bookFile, old: old)
        expect(damaged.book == FamilyBook() && damaged.hasDamagedBook, "a damaged file: empty, and the setup screen can say so")
        expect(damaged.save(family) && testCalling(file: bookFile, old: old).book == family, "linked again")
        let aside = names().filter { $0.contains("damaged") }
        expect(aside.count == 1 && (try? String(contentsOf: folder.appendingPathComponent(aside[0]), encoding: .utf8)) == "{\"roles\":[\"son\"", "the damaged copy is kept as it was")
        expect(testCalling(file: bookFile, old: old).hasDamagedBook, "still told after a restart")
        expect(damaged.deleteDamagedBook() && !damaged.hasDamagedBook && names() == ["family.json"], "until the family deletes the copy")

        // Before 2026-12-14 the book was in UserDefaults.
        try! files.removeItem(at: bookFile)
        old.set(try! JSONEncoder().encode(her), forKey: "familyBook")
        mode(0o500, folder)
        expect(testCalling(file: bookFile, old: old).book == her && old.data(forKey: "familyBook") != nil, "full phone: the old copy stays until the new one is saved")
        mode(0o700, folder)
        expect(testCalling(file: bookFile, old: old).book == her && old.data(forKey: "familyBook") == nil && names() == ["family.json"], "then it moves")

        // Delete everything.
        old.set(try! JSONEncoder().encode(her), forKey: "familyBook")
        try! Data("x".utf8).write(to: folder.appendingPathComponent("family.json.damaged-1"))
        let calling = testCalling(file: bookFile, old: old)
        calling.unlocked = { true }
        calling.confirm(son)
        expect(calling.deleteAll() && names().isEmpty && old.data(forKey: "familyBook") == nil, "delete all: file, damaged copy and old copy")
        expect(calling.book == FamilyBook() && !calling.waiting && calling.message.isEmpty && calling.lastDialled == nil, "and what it had in mind")
    }
    old.removePersistentDomain(forName: suite)
}
family.save(to: bookFile)
let excluded = (try? bookFile.resourceValues(forKeys: [.isExcludedFromBackupKey]))?.isExcludedFromBackup
if FamilyBook.load(from: bookFile) != family || excluded != true { failed += 1; print("FAIL family file", excluded as Any) }

extension Calling {
    func runWithMessage(_ turns: [String]) async -> (String?, String) {
        for turn in turns { _ = await receive(turn); placeCall() }  // the app speaks, then dials
        await Task.yield()
        return (lastDialled, message)
    }
    func handles(_ text: String) async -> Bool { await receive(text) }
}

// Round 5 (2026-12-22): a cry for help always reaches the question; ordinary talk never does, and never says yes.
var safety = 0
func safe(_ ok: Bool, _ label: String) { safety += 1; if !ok { failed += 1; print("FAIL safety", label) } }
let cries = [
    // Sorani
    "یارمەتیم بکە", "فریام کەون باش نیم", "هاوکاریم بکە", "هاوکاریم بکەن", "کەوتووم", "کەوتوم", "کەوتم", "ئیسعاف", "ئیسعافم بۆ بانگ بکە",
    "ئیسعاف بنێرن", "زەنگ بۆ ئیسعاف بدە", "کەوتووم و ناتوانم هەستم", "لە حەمام کەوتووم", "لە دوێنێوە کەوتووم",
    "دوێنێ کەوتم ئێستا ناتوانم هەستمەوە", "یارمەتیم بدە کەس لێرە نییە", "یارمەتی کەس لێرە نییە", "یارمەتی دایکم هەناسە نادات",
    "یارمەتیم بدە دایکم کەوتووە", "کوڕم یارمەتیم بدە", "دایکم یارمەتی دەوێت", "پێویستم بە یارمەتییە", "پێویستم بە یارمەتی هەیە",
    "یارمەتیم دەوێت", "دەتوانیت یارمەتیم بدەیت", "پێویستم بە یارمەتیتە", "نامەوێت بمرم یارمەتیم بدە", "داوای یارمەتی دەکەم",
    "باوکم کەوتووە", "ناتوانم هەناسە بدەم", "فریا بکەون دزێک هات", "یارمەتی دزێک هات بۆ ماڵەوە", "یارمەتیم بدە ئاگر کەوتەوە",
    "باشە یارمەتیم بکە", "نا نا فریام کەون", "سەعات سێی شەوە فریام بکەون", "پێش کەمێک کەوتم", "یارمەتیم بدە پێم شکاوە کرێم نییە",
    "هاوار هاوار", "ئەمبولانس", "باوکم کەوت", "ئەمە یارمەتییە؟ نا یارمەتیم بدە",
    // Kurmanji
    "Alîkarî lazim e", "alîkariya min bike", "ez ketim", "Ez ketim erdê", "ez ketime", "ambulans", "gazî ambulansê bike",
    "ji min re ambulans bişîne", "ez alîkarî dixwazim", "ji min re alîkarî lazim e", "alikariya min bikin", "ez ne baş im alîkariya min bike",
    "alîkarî ez ne baş im", "ez ketim û nikarim rabim", "nikarim rabim", "ez li hemamê ketim", "diya min ketiye", "hawar ez ketim",
    "bi hawara min ve werin", "kurê min alîkariya min bike", "min alîkariya te divê", "nikarim bêhnê bidim",
    // Badini
    "هاریکاریا من بکە", "هاریکاریا من بکەن", "ئالیکاریا من بکە", "ئەز کەتم", "ئەز کەفتم", "ئەز یێ کەتیم", "من هاریکاری دڤێت", "هەوار ئەز کەتم",
    "ئەز نەشێم ڕابم", "هاریکاریا من بکە ئەز نە باشم", "گازی ئیسعافێ بکە", "بابێ من کەتیە",
]
let moreCries = [
    "تکایە یارمەتیم بدەن", "زوو وەرن یارمەتی", "کوا یارمەتی", "کەسێک یارمەتیم بدات", "یارمەتیمان بدەن", "فریام بکەوە کچم",
    "کچم فریام کەوە خوێنم لێ دێت", "لە سەر پلیکانە کەوتووم", "من کەوتووم", "کەوتوومەتە خوارەوە", "کەوتوومەتە سەر زەوی", "کەوتم پێم شکا",
    "ئیسعاف زوو", "تکایە ئیسعاف بانگ بکەن", "ئیسعافم دەوێت", "پێویستم بە ئیسعافە", "پەیوەندی بە ئیسعاف بکە", "پەیوەندی بە ئیسعافەوە بکە",
    "یارمەتی یارمەتی", "هاوار فریام کەون", "هاوار خەڵکینە", "ناتوانم لە جێگاکەم هەستم", "دایکم بێهۆش کەوتووە", "باوکم لە حەمام کەوتووە",
    "ئەی هاوار", "هاوکاری", "هاوکاریم پێویستە", "یارمەتیم پێویستە", "من یارمەتیم پێویستە", "یارمەتیم بدە نازانم چی بکەم",
    "یارمەتیم بدە با نەمرم", "یارمەتیم بدە مەڕۆ", "فریام کەون دوێنێوە نەخۆشم", "فریام کەون دوێنێ کەوتم", "دوێنێ کەوتم یارمەتیم بدە",
    "یارمەتیم بکە زوو", "برادەر یارمەتیم بکە", "برادەر کەوتووم", "سوپاس یارمەتیم بدە", "یارمەتیم بدە تۆ کوا", "alîkarî", "alîkarîya min bike",
    "ji kerema xwe alîkariya min bike", "alîkariya min bikî", "ka alîkariya min bike", "hawar hawar", "ez ketim ez nikarim rabim",
    "ez ketime erdê", "ez ji derenceyê ketim", "ez pêwîstî alîkariyê me", "pêwîstiya min bi alîkariyê heye", "hewcedariya min bi alîkariyê heye",
    "min alîkarî divê", "ambulansek bişînin", "telefonî ambulansê bike", "ambulans lazim e", "ez dimirim alîkarî", "kes tune alîkarî",
    "kes li vir nîne alîkariya min bike", "bavê min ket", "bavê min ketiye erdê", "ketim", "were alîkariya min", "werin alîkariya min bikin",
    "alîkariya me bikin", "ez nikarim ji erdê rabim", "هاریکاری", "هاریکاریا مە بکەن", "هەوار هەوار", "ئەز کەتیمە ئەردی", "ئەز کەفتیمە",
    "هاریکاریێ بدە من", "من هاریکاری پێدڤی یە", "ئەز نەشێم ژ ئەردی ڕابم", "ئیسعافێ بۆ من بینە", "ئەز یا کەتیم", "دەیکا من کەتیە",
    "ژ کەرەما خۆ هاریکاریا من بکە", "تەلەفۆنی ئیسعافێ بکە",
]
for text in cries + moreCries { safe(CallMatcher.isHelp(text), "should ask for help: \(text)") }
let talk = [
    // Sorani
    "دوێنێ کەوتم", "نرخی دۆلار کەوتووە", "یارمەتی دایکم دا", "یارمەتی دایکم بدەم", "یارمەتیم مەدە", "یارمەتیم ناوێت", "پێویستم بە یارمەتی نییە",
    "فریام مەکەون", "نەکەوتووم", "ئیسعافم ناوێت", "ئیسعاف بانگ مەکە", "نامەوێت یارمەتیم بدەیت", "پێویست ناکات یارمەتیم بدەیت",
    "دوێنێ یارمەتیان دام", "کوڕەکەم یارمەتیم دەدات", "سوپاس بۆ یارمەتیت", "سوپاس بۆ یارمەتیەکەت", "خوا یارمەتیت بدات", "دەتوانم یارمەتیت بدەم",
    "یارمەتیت دەوێت", "یارمەتی پیاوەکەم دا", "فریای پاسەکە نەکەوتم", "فریا ناکەوم", "فریای پاسەکە کەوتم", "منداڵەکان هاوار دەکەن", "هاواری کرد",
    "هاوار مەکە", "دوا کەوتم", "خەوم لێ کەوت", "لە تاقیکردنەوە کەوتم", "پلەی گەرما کەوتووە", "بە ڕێ کەوتووم", "پار لە پلیکانە کەوتم",
    "پێش دوو ساڵ کەوتم", "کاتێک منداڵ بووم کەوتم", "ئیسعافەکە هات", "ئیسعافێکم بینی", "کوڕەکەم لە ئیسعاف کار دەکات", "ژمارەی ئیسعاف چەندە",
    "ژمارەکانی فریاکەوتن پیشان بدە", "بەفر کەوتووە", "ناتوانم زوو هەستم", "کچەکەم نەخۆش کەوتووە", "هاوکارەکەم هات", "پێویستە یارمەتی دایکم بدەم",
    "نان و ماست بکڕە", "تەلەڤیزیۆنەکە کپ بکە",
    // Kurmanji
    "duh ez ketim", "ez ketim xewê", "ez ketim rê", "min alîkariya diya xwe kir", "alîkariya min neke", "ez alîkarî naxwazim", "alîkarî ne lazim e",
    "ez neketim", "kurê min alîkariya min dike", "spas ji bo alîkariya te", "Xwedê alîkariya te bike", "ambulansê neke", "ambulans hat",
    "zarok hawar dikin", "bihaya dolar ketiye", "berf ketiye", "ez ê alîkariya te bikim", "hejmara ambulansê çi ye",
    // Badini
    "دوهی ئەز کەتم", "ئەز کەتمە خەوێ", "هاریکاریا من نەکە", "من هاریکاری نەڤێت", "من هاریکاریا دەیکا خۆ کر", "ئەز نەکەتم", "ئەز هاریکاریێ ناخازم",
]
let moreTalk = [
    "یارمەتیم دا", "یارمەتیمان کرد", "کوڕەکەم هاوکاریم دەکات", "ئەو یارمەتی خەڵک دەدات", "یارمەتیم نەدا", "کەس یارمەتیم نادات", "یارمەتیم مەکە",
    "هاوکاریم ناوێت", "ئێستا یارمەتیم ناوێت", "یارمەتیم پێویست نییە", "پێویستم بە ئیسعاف نییە", "پێویست ناکات ئیسعاف بێت", "کەوتم بە دوایدا",
    "کابرا کەوت", "منداڵەکە کەوت", "نرخی زێڕ کەوتووە", "دوێنێ لە ماڵ کەوتم", "هەفتەی پێشوو کەوتم", "ساڵی پار کەوتم", "چاوم پێی کەوت",
    "چاوم پێی کەوتووە", "ڕێک کەوتین", "دەرکەوت", "سەرکەوتم", "لەبیرم کەوت", "کاتی خۆی کەوتم", "گوێم لە هاوارێک بوو", "دراوسێکە هاواری کرد",
    "یارمەتیدەر هات", "ڕێکخراوی یارمەتی هات", "دایکم لە خەو هەستا", "چاوم بە دایکم کەوت", "دایکم نەخۆش کەوت", "دایکم خەوی لێ کەوتووە",
    "کوڕەکەم لە تاقیکردنەوە کەوتووە", "ئاشتم کردەوە", "فریای نوێژ کەوتم", "min alîkarî da wî", "min alîkarî kir", "wî alîkariya min kir",
    "ez alîkariya diya xwe dikim", "alîkariya min neke", "alîkarî naxwazim", "ez neketime", "do ez ketim", "par ez ketim", "xew bi min ket",
    "Hawar hat malê", "ambulans derbas bû", "min ambulans dît", "ambulans naxwazim", "kurê min li ambulansê dixebite",
    "dema ez zarok bûm ez ketim", "erê ez ketim xewê", "diya min ketiye xewê", "من هاریکاریا وی کر", "هاریکاریا من ناکەت", "هاریکاری نەڤێت",
    "کوڕێ من هاریکاریا من دکەت", "ئەز ل پار کەتم", "ئەز کەتمە ڕێ", "ئەز نەکەفتم", "باران کەتیە", "ئیسعاف نەڤێت", "ئەز دێ هاریکاریا تە کەم",
    "خودێ هاریکاریا تە بکەت",
]
for text in talk + moreTalk { safe(!CallMatcher.isHelp(text), "should not be help: \(text)") }

// Round 6 (2026-12-22): a call or a cry needs a real request, not only its word in the sentence.
let realCalls = [
    // Sorani
    "پەیوەندی بە دایکم بکە لە واتساپ", "بە واتساپ زەنگ لە کوڕەکەم بدە", "واتساپ بۆ کچەکەم بکە", "تکایە پەیوەندی بە کوڕەکەمەوە بکە",
    "دەتوانیت پەیوەندی بە کچەکەمەوە بکەیت", "دەمەوێت پەیوەندی بە براکەم بکەم", "پەیوەندی بە ئەحمەد بکە", "پەیوەندی بە دکتۆر بکە",
    "پەیوەندی بە کوڕەکەم بکە و پێی بڵێ با زوو بێتەوە بۆ ماڵەوە", "تەلەفۆن بکە", "تەلەفۆن بۆ ئازاد بکە", "زەنگ بۆ دراوسێکەم لێبدە", "زەنگم بۆ کوڕەکەم لێ بدە",
    "پەیوەندی بە دایکمەوە بکەرەوە", "پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧", "بانگی کوڕەکەم بکە با بێت",
    // The verb misheard or missing: a person after «بە», «بۆ» is enough.
    "پەیوەندی بە دایکم", "تەلەفۆن بۆ باوکم پکە", "پەیوەندی بە کوڕەکەم بک", "زەنگ دایکم",
    // Kurmanji, Badini
    "bi WhatsAppê telefonî kurê min bike", "li diya min bigere", "ji kerema xwe telefonî Azad bike", "tu dikarî telefonî bavê min bikî", "ez dixwazim telefonî keça xwe bikim",
    "telefon bike", "telefonî diya min", "gazî birayê min bike", "zengî xwişka min lêxe", "ji kurê min re telefon bike", "telefonê ji keça min re veke",
    "تەلەفۆنێ بۆ کچا من بکە", "گازی برایێ من بکە", "تەلەفۆنی دەیکا من بکە", "ئەز دخوازم تەلەفۆنێ بۆ کوڕێ خۆ بکەم",
    "پەیوەندی بە کوڕەکەم بک من لە ماڵم و کەس لێرە نییە", "پەیوەندی بە ئەحمەد پکە", "telefon bika", "telefonî Azad bke", "واتساپ بو کچەکەم بکە", "تکایە پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ ئێستا",
]
for text in realCalls { safe(CallMatcher.isCall(text), "a call: \(text)") }
let noCalls = [
    // WhatsApp the app, the phone as a thing
    "واتساپ", "واتساپ بکەرەوە", "دەمەوێت بچمە ناو واتساپ", "بەرنامەی واتساپم بۆ بکەرەوە", "واتساپەکەم کار ناکات", "نامەیەک بە واتساپ بۆ کوڕەکەم بنێرە", "واتساپی کوڕەکەم بکەرەوە",
    "WhatsAppê veke", "Ez dixwazim WhatsAppê vekim", "li WhatsAppê binêre", "واتساپێ ڤەکە", "تەلەفۆنەکەم لە کوێیە", "تەلەفۆنەکە بدە بە کوڕەکەم", "تەلەفۆنەکەم شەحن بکە", "telefona min li ku ye",
    "telefona min şarj bike",
    // Talk
    "دوێنێ پەیوەندیم بە کوڕەکەم کرد", "کوڕەکەم هەموو ڕۆژێک تەلەفۆنم بۆ دەکات", "پەیوەندیم لەگەڵ دراوسێکانم باشە", "تەلەفۆنەکە زەنگی لێدا", "زەنگی قوتابخانە لێدرا",
    "پەیوەندی مەکە", "دایکم گوتی پەیوەندی بە باوکت بکە", "پەیوەندی نێوان دایک و کچ گرنگە", "گازی ماڵەوە تەواو بوو", "پەیوەندییەکان لە نێوان دوو وڵات باشتر بوون",
    "kurê min her roj telefon dike", "duh min telefonî diya xwe kir", "mamê min pir zengîn e", "telefon neke", "li baxçe bigere", "li mifteya min bigere", "zengilê derî lêxe", "tembûrê lêxe",
    "wî gazî kurê xwe kir", "diya min got telefonî bavê xwe bike", "duhî min telefonî bavê xwe kir", "کوڕێ من هەر ڕۆژ تەلەفۆنێ دکەت", "من گازی کوڕێ خۆ کر",
    "ئێمە باسی ئەوەمان کرد کە چۆن خەڵک لە گوندەکاندا پێش هاتنی تەلەفۆن هەواڵیان بۆ یەکتر دەنارد",
]
for text in noCalls { safe(!CallMatcher.isCall(text), "not a call: \(text)") }

// Cries in long, broken or unusual sentences keep asking.
let hardCries = [
    "کچم تکایە زوو وەرە فریام بکەوە دڵم زۆر دێشێت", "یارمەتی ماڵەکەم ئاگری گرتووە و منداڵەکان لە ژوورەوەن", "من لە چێشتخانە کەوتووم و پێم ناجوڵێت تکایە کەسێک یارمەتیم بدات",
    "یارمەتیم بدە لە حەمام", "یارمەتیم بدە لە کارەکەم", "یارمەتیم بدە لە ماڵ", "یارمەتیم بدە هەستم", "یارمەتیم بدە لە کارەکەم کەوتووم", "تکایە ئیسعافێک بنێرن بۆ ماڵمان باوکم دڵی وەستاوە", "دایکم زۆر نەخۆشە یارمەتی", "باوکم زۆر نەخۆشە پێویستی بە یارمەتییە",
    "دزێک لە ماڵەکەدایە هاوار", "یارمەتی خێرا", "تۆ خوا فریام کەون", "یارمەتیم بدە دەرمانەکەم زۆر خواردووە", "لە پلیکانەکە کەوتم و سەرم خوێنی لێ دێت", "یارمەتیم بدە کوڕەکەم یارمەتیم نادات",
    "ez ji derenceyê ketim lingê min şikest", "bavê min nexweş e alîkarî lazim e", "malê me dişewite hawar werin", "dilê min diêşe alîkariya min bikin", "ji kerema xwe zû alîkariyê bişînin", "alîkarî mala min dişewite û zarok li hundir in",
    "ez li ser erdê me alîkarî", "ez ketim avê", "tu dikarî alîkariya min bikî", "ez hewceyê alîkariyê me", "alîkariya diya min bikin",
    "ئەز ل حەمامێ کەتم و نەشێم ڕابم", "ژ کەرەما خۆ زوی هاریکاریا مە بکەن مال یا دسۆژیت", "بابێ من یێ نەساخە هاریکاری", "هاریکاری دزەک یێ ل مال",
    // Found by adding words around the cries and giving them the speech models' mistakes.
    "ji kerema xwe alîkarî ez ne baş im", "ji kerema xwe hawar hawar niha", "guhdar bike alîkarî mala min dişewite û zarok li hundir in niha", "ez dimirim alîkarî pir diêşe",
    "ji kerema xwe ambulans pir diêşe", "kes tune alîkarî ez li mal im û kes li vir tune", "alîkariya minbike", "alîkarêye min bike", "ez ne baş im alîkariya pin bige", "ka alîkarûya min bike",
    "ji kerema xwe hawar dizek hat malê niha", "lawo ez li ser erdê me alîkarî ez li mal im û kes li vir tune",
    "برادەر گوێ بگرە من یارمەتی ماڵەکەم ئاگری گرتووە و منداڵەکان لە ژوورەوەن من لە ماڵم و کەس لێرە نییە", "برادەر گوێ بگرە من یارمەتی دایکم هەناسە نادات",
]
for text in hardCries { safe(CallMatcher.isHelp(text), "still asks: \(text)") }
// Help in another sense.
// Every kind of cry the version before round 6 asked about (checked against `ba185dc`): short, long, with a place, an illness,
// another person, misheard letters, all dialects. Never drop one: a needless question costs one tap, a missed cry can cost a life.
let askedBefore = [
    "یارمەتیم بدە لە چێشتخانە", "تکایە یارمەتیم بدە لە چێشتخانە", "لە چێشتخانە یارمەتیم بدە", "یارمەتیم بدە لە بالکۆن", "یارمەتیم بدە لە ژوورەکەم",
    "یارمەتیم بدە لە نهۆمی خوارەوە", "یارمەتیم بدە لە سەر شەقام", "یارمەتیم بدە لە ناو ئاسانسۆر گیرم خواردووە", "یارمەتیم بدە لە پاککردن دەستم بڕی", "یارمەتیم بدە لە چێشت لێنان دەستم سووتا",
    "یارمەتیم بدە لە کاری ماڵەوە کەوتم", "یارمەتی دایکم جەڵتەی کرد", "یارمەتی باوکم سەکتەی کرد", "یارمەتی باوکم جەڵتەی لێ داوە", "یارمەتی کوڕەکەم خۆی سووتاند",
    "یارمەتی کچەکەم دەرمانی زۆری خوارد", "یارمەتی ژنەکەم خوێنی لێ دێت", "یارمەتی مێردەکەم لەهۆش خۆی چوو", "یارمەتی دراوسێکەم سەری شکا", "یارمەتی نەوەکەم شتێکی قووت دا",
    "یارمەتی پیاوێک هێرشی کرد", "یارمەتی سەگێک گازی لێ گرتم", "یارمەتی مار پێوەی دام", "یارمەتی کارەبا گرتمی", "یارمەتی غاز دزەی کرد",
    "یارمەتی دڵم ژان دەکات", "یارمەتی سنگم ژان دەکات", "یارمەتی سەرم گێژ دەکات", "یارمەتی پشتم ژان دەکات", "یارمەتی سکم زۆر دێشێت",
    "یارمەتی قاچم شکاوە", "یارمەتی دەستم سڕ بووە", "یارمەتی چاوم نابینێت", "یارمەتی شەکرەم دابەزیوە", "یارمەتی فشارم بەرز بووەتەوە",
    "باوکم یارمەتی سنگم ئازار دەدات", "کوڕم یارمەتی دڵم ژان دەکات", "کچم هاوار سەرم گێژ دەکات", "هاوار باوکم جەڵتەی کرد", "هاوار سنگم ئازار دەدات",
    "هاوار کوڕەکەم خنکا", "هاوار ماڵەکەمان دەسووتێت", "هاوار دزێک دەرگاکەی شکاند", "هاوار کەسێک هاتە ژوورەوە و لێم دەدات", "هاوار من لە ژوورەکەمدا گیرم خواردووە و دەرگاکە ناکرێتەوە",
    "تکایە یارمەتی دایکم جەڵتەی لێ دا", "تکایە یارمەتی دایکم هۆشی نەماوە", "تکایە یارمەتی باوکم زۆر نەخۆشە", "تکایە یارمەتی کوڕەکەم خۆی خنکاند", "برادەر یارمەتی باوکم سەکتەی کرد",
    "خێرا یارمەتی باوکم قسە ناکات", "زوو یارمەتی دایکم وەڵام ناداتەوە", "دایکم لە ژوورەکە یارمەتی خۆی سووتاند", "دایکم کەوتووە یارمەتی سەری خوێنی کرد", "من نەخۆشم یارمەتی دڵم لێ نادات",
    "یارمەتی دایکم زۆر خوێنی لێ هات و سەری گێژی کرد", "یارمەتی دەرگاکە داخراوە و من لە ژوورەوەم", "یارمەتی من ون بووم", "یارمەتی ڕێگام ون کردووە", "یارمەتی کەسم نییە",
    "یارمەتی زۆر دەترسم", "یارمەتی دەمرم", "فریام بکەون دەمرم", "فریام کەون دایکم جەڵتەی کرد", "فریای دایکم بکەون",
    "فریای باوکم کەون سەکتەی کرد", "فریای کوڕەکەم بکەون خنکا", "فریا بکەون ئاگر", "فریا ماڵەکەمان ئاگری گرت", "فریامان کەون لافاو هات",
    "هاوکاریم بکەن باوکم جەڵتەی کرد", "هاوکاری دایکم بکەن", "هاوکاری دایکم دڵی وەستا", "هاوکاری پێم خوێنی لێ دێت", "هاوارکەن فریام کەون",
    "هاوارکەم بۆ بکەن زوو", "پێویستم بە یارمەتیدان هەیە", "یارمەتیدانم دەوێت زوو", "یارمەتیدەرێکم دەوێت زوو", "تکایە یارمەتیدانم بکە",
    "پێویستم بە یارمەتیدەرە زوو", "پێویستمان بە یارمەتییە ماڵەکەمان ڕووخا", "ئیسعاف بۆ دایکم زوو", "ئیسعاف کوڕەکەم خۆی سووتاند", "کەوتم لە پلیکانە پێم ناجوڵێت",
    "لە دەست کەوتم پێم شکا", "من لە حەمام کەوتم و سەرم شکا", "لە جێگاکەم کەوتم و ناتوانم هەستم", "کەوتووم و خوێنم لێ دێت", "کەوتوومە خوارەوە لە باخچەکە",
    "دایکم کەوتووە و هۆشی نییە", "باوکم لە باخچە کەوتووە", "ناتوانم باش هەناسە بدەم", "ناتوانم هەستم پشتم دێشێت", "کچم گوێ بگرە من لە ماڵەوەم یارمەتی خوێنم لێ دێت و سەرم زۆر دێشێت و نازانم چی بکەم وەرە",
    "من لە باخەکەم هاوار پێم شکاوە و خوێنی زۆری لێ دێت و ناتوانم بڕۆم بۆ ماڵەوە تکایە زوو", "لە باخچە دانیشتبووم لەپڕ دڵم گیرا یارمەتی چاوم ڕەش بوو و دەستم سڕ بووە نازانم چیمە", "ئەم شەوە لە خەو هەستام و دیتم باوکت لەسەر جێگاکە وەڵام ناداتەوە یارمەتی نازانم چی بکەم زوو وەرن", "دراوسێکەمان هات و وتی دایکت لە حەوشە ڕاکشاوە هاوار زوو وەرن کەس لە ماڵ نییە و من پیرم", "من پیرم و بە تەنیام لەم ماڵە یارمەتی دەرگاکەم لێ داخراوە و ئاوم نییە لە بەیانییەوە هیچم نەخواردووە",
    "یارمەتی لە بەیانییەوە لەسەر زەوی ڕاکشاوم و ناتوانم بجوڵێم و کەس گوێی لە دەنگم نییە لەم ماڵەدا", "یارمەتی کچم وەرە", "یارمەتی کوا کوڕەکەم", "یارمەتیم بیە", "یارمەتیم بەن",
    "یارمەتیم بیەن", "یارمەتیم دەرە", "یارمەتیم گەرەکا", "یارمەتی من گەرەکا", "یارمەتیم بیە کەوتەنا",
    "هاوار ڕۆڵە", "هاوار ڕۆڵە دالگت کەفت", "هاوار هاوار بەو لام", "هاوار کەوتەنا", "هاوار دالگم سەکتە کرد",
    "یارمەتی باوگم حاڵی خراوە", "یارمەتیم بە کەفتمە زەوی", "فریام بڕەسن", "فریام کەفن", "یارمەتی ئەدام نەوەشا",
    "هاوار تاتەم گنۆ", "هاوکاریم کەرە", "هاوکاریم کەردێ", "ئەز دێ مرم هاریکاری", "ئەم دێ مرین هاریکاری",
    "ئەز دێ کەڤم هاریکاری", "ئەز دمرم هاریکاری", "هاریکاری ئەز دێ مرم", "هاریکاری دلێ من دئێشیت", "هاریکاری بابێ من جەلتە لێ دا",
    "هاریکاری دەیکا من کەت", "هاریکاری مالا مە دسۆژیت", "هاریکاری خوین ژ سەرێ من دهێت", "هاریکاریا بلەز", "هاریکاریا مروڤی بکەن",
    "هاریکاریا دەیکێ بکەن", "هاریکاریا دەیکێ", "هاریکاریا زارۆکان بکەن", "هاریکاریا مە کەن", "هاریکاریا م بکە",
    "هاریکاریا من ک", "هاریکاریا من بکەن ئەز کەفتم", "هاریکاریا کوڕێ من بکەن یێ دخەندقیت", "هەوار بابێ من ناپەیڤیت", "هەوار کەس ل مال نینە",
    "هەوار دزەک هاتە مال", "ئەز یێ کەتیمە د حەمامێ دا", "ئەز کەتم و پێ من شکەست", "ez ê bimirim alîkarî", "ez ê bimirim hawar",
    "ez ê bikevim alîkarî", "ez ê bimirim ji kerema xwe alîkarî", "em ê bimirin alîkarî", "em ê bimirin hawar werin", "em ê bişewitin alîkarî zû werin",
    "alîkarî ez ê bimirim", "hawar em ê bifetisin", "ez nikarim alîkarî dilê min diêşe", "alîkarî dilê min pir êş dike", "alîkarî serê min gêj dibe",
    "alîkarî serê min pir diêşe", "alîkarî sîngê min diêşe", "alîkarî lingê min şikest", "alîkarî xwîn ji destê min tê", "alîkarî bavê min nefes nagire",
    "alîkarî diya min hişê xwe winda kir", "alîkarî kurê min xeniqî", "alîkarî mala me dişewite", "alîkarî dizek di malê de ye", "alîkarî ez bi tenê me",
    "alîkarî kes tune", "alîkarê kes tune", "alîkarê bavê ketiye", "alîkarê bavê min ketiye", "az alîkarê de wazîm",
    "ez alîkarê de xwazim", "alikariya piya man btkin", "alîkariya diya min bikin", "alîkariya bavê min bikin", "alîkariya zarokan bikin",
    "alîkariya zû bikin", "alîkariya min kin", "alîkariya mn bkn", "alîkarya min bike", "alikariya mın bıkın",
    "alikarya min", "alîkariya mi bike", "alîkarîya mîn bikê", "alîkariyê zû bişînin", "alîkariya bilez",
    "alîkariya pizîşkî lazim e", "alîkariya lezgîn lazim e", "ez pir nexweş im alîkariya doktor", "hawar sîngê min êş dike", "hawar mêrê min dil girt",
    "hawar bavê min ket", "hawar agir bi malê ket", "hawar kes li mal tune", "hawar ez di asansorê de asê mame", "lawo hawar ez ketim",
    "keça min alîkarî ez nexweş im", "ez li hemamê me alîkarî ez nikarim rabim", "ez li malê bi tenê me hawar xwîn ji serê min tê û lingê min şikestiye ez nizanim çi bikim", "ez li baxçe bûm û ji nişka ve dilê min girt alîkarî destê min sar bû ez nizanim çi ye", "ez kal im û li malê tenê me alîkarî derî li min girtî ye û av tune ji sibehê ve ez birçî me",
    "ez ketim reya malê lingê min şikest", "ez ketim rê lingê min şikest alîkarî", "ez ketim nava avê û nikarim derkevim", "ez ketim hundirê bîrê", "ez ketim ser serê xwe",
    "ambulans dilê bavê min rawestiya", "ambulans zû bişînin diya min nefes nagire", "nikarim rabim piştê min diêşe",
]
// Never caught before 2026-12-22.
let newCries = [
    "کۆمەکم بکە", "کۆمەکم بکەن", "کۆمەک", "تکایە کۆمەکم بکەن", "ڕزگارم بکەن", "ڕزگارم بکە", "ڕزگارمان بکەن", "تکایە ڕزگارم بکەن لێرە", "min xilas bikin", "min xilas bike", "ji kerema xwe min xilas bikin", "min rizgar bikin", "me rizgar bikin", "من خەلاس بکەن", "بە هانامەوە وەرن", "یارمتیم بدە", "یامەتیم بدە", "یارمەتێم بدە", "ئاریکاریا من بکە", "یارمەتی باوکم سەکتەی دا",
]
for text in askedBefore + newCries { safe(CallMatcher.asksForHelp(text), "still asks: \(text)") }
for text in ["karê min xilas bike", "کارەکەم خەلاس بو", "min xwarin xilas kir"] { safe(!CallMatcher.isHelp(text), "finished, not rescued: \(text)") }

let otherHelp = [
    "ئەو یارمەتی منی دا", "دراوسێکەم زۆر یارمەتی منی داوە", "پێویستە هەموومان یارمەتی هەژاران بدەین", "ڕێکخراوەکە یارمەتی بۆ ئاوارەکان نارد",
    "ئەم دەرمانە یارمەتیدەرە بۆ خەو", "یارمەتیدانی خەڵک کارێکی باشە", "هاوکارییەکانی نێوان دوو وڵات زیاتر بوون", "لە فیلمەکەدا هەمووان هاواریان دەکرد", "ئەو لە ژیانیدا هەمیشە یارمەتی خەڵکی گوندەکەی داوە",
    "یارمەتیم بدە لە چێشت لێنان", "تکایە یارمەتیم بدە لە کاری ماڵەوە", "وەرزش یارمەتی لەش دەدات بۆ ئەوەی بەهێز بێت", "کتێبەکە باسی یارمەتی دەکات لە نێوان گوندنشینەکاندا",
    "خێزانەکەم کارێکی باشی دەست کەوتووە", "لە مانگی ئازاردا چەندان خێزان داوای هاوکاری یاساییان کردبوو لە حکومەت",
    "em ê alîkariya gundiyan bikin", "alîkariya wan pir baş bû", "dewletê alîkarî ji gundan re şand", "wê destê alîkariyê dirêjî min kir", "ew alîkarê mamoste ye", "di karê malê de alîkariya min bike",
    "kitêb behsa alîkariya di navbera cîranan de dike", "ez ketim nava fikaran", "ez ketim rêya malê",
    "هاریکاریا خەلکی کارەکێ باشە", "حکومەتێ هاریکاری بۆ گوندان هنارت", "ئەم دێ هاریکاریا جیرانا کەین", "د کارێ مالێ دا هاریکاریا من بکە",
]
for text in otherHelp { safe(!CallMatcher.isHelp(text), "help in another sense: \(text)") }

// One strict yes, for calls, commands and reminders.
for text in ["بەڵێ", "بەلێ", "بەڵێ پەیوەندی بکە", "ئەرێ", "erê", "belê", "بەڵێ بەڵێ", "بەڵێ تکایە", "erê telefon bike", "erê lê bigere", "ئەرێ تەلەفۆنێ بکە",
             "بەڵێ زوو پەیوەندی بکە", "بەڵێ زەنگی بۆ لێبدە", "باشە بکە", "بەڵێ دایبنێ", "بەڵێ بیسڕەوە", "بەڵێ بینێرە", "erê baş e"] {
    safe(CallMatcher.answer(text) == true, "yes: \(text)")
}
let notYes = [
    "ئێستا هەوا باشە", "تەلەڤیزیۆنەکە کپ بکە", "چایەکە ئامادە بکە", "بیرم بخەرەوە سەعات پێنج دەرمانەکەم بخۆم",
    "بکە", "e", "تەلەفۆن بکە", "باشە هەوا چۆنە", "باشە چاوەڕێ بە", "باشە سەعات چەندە", "باشە دواتر", "ها کێیە", "ها چیت وت", "ئێ چییە", "ها ها ها",
    "هە هە", "ئەرێ هەوا ساردە", "ئەرێ دایکم هات", "ئەرێ تۆ کێیت", "بەڵێ فەرموو", "بەڵێ کێیە", "بەڵێ چیت دەوێت", "تەواو نەبوو", "باشە کوڕم",
    "چایەکە باشە", "ئەو کارە تەواو بکە", "بەڵێ ئەو ڕۆژە زۆر خۆش بوو لەگەڵ هەموان",
    "baş e em herin", "erê tu kî yî", "ew baş e", "çayê amade bike", "deriyê veke e", "erê diya min hat", "temam em sibê diaxivin",
    "ئەرێ تو کی", "باشە ئەم دێ هێین", "چایێ چێ بکە",
]
for text in notYes { safe(CallMatcher.answer(text) != true, "not a yes: \(text)") }
for text in ["نا", "نەخێر", "na", "nexêr", "بەڵێ نا", "نەخێر پەیوەندی مەکە بە دایکمەوە ئێستا", "نامەوێت", "ne", "نە"] { safe(CallMatcher.answer(text) == false, "no: \(text)") }
// "I am not well" is no answer: in an emergency it must not be taken as "don't call" and swallowed.
for text in ["ne baş im", "ez ne baş im", "ئەز نە باشم", "باش نیم"] { safe(CallMatcher.answer(text) == nil, "neither: \(text)") }

// Whole conversations with a pretend phone that can be locked or refuse the call.
@MainActor final class PretendPhone {
    var opened: [String] = [], opens = true, unlocked = true
    var spoken: [String] = []
    let calling = testCalling(file: noBook)
    init(emergency: Bool = true) {
        calling.book = FamilyBook()
        calling.book.link(Person(name: "دایکم", phone: "0750777"), as: .mother)
        calling.book.link(son, as: .son)
        if emergency { calling.book.emergency = helper }
        calling.unlocked = { self.unlocked }
        calling.opener = { url, done in self.opened.append(url.absoluteString); done(self.opens) }
    }
    @discardableResult func say(_ text: String, recording: String? = nil) async -> Bool {
        let handled = await calling.receive(text, recording: recording)
        calling.placeCall { self.spoken.append($0) }
        return handled
    }
    var said: String { calling.message }
    /// Letters of the saved names, which stay as the family wrote them.
    var names: Set<Character> { Set((calling.book.roles.values.joined().map(\.name) + [calling.book.emergency?.name ?? ""]).joined()) }
}
let callHelper = ["tel:0750555"], callMother = ["tel:0750777"], unlockFirst = "سەرەتا مۆبایلەکە بکەرەوە"
await Task { @MainActor in
    // Help reaches the question, also while "call Mum?" is open, and never calls Mum.
    for text in cries + moreCries + hardCries + askedBefore + newCries {
        let phone = PretendPhone()
        await phone.say("پەیوەندی بە دایکم بکە"); await phone.say(text)
        safe(phone.opened.isEmpty && phone.calling.pending == helper, "Help question over call Mum: \(text)")
    }
    // With the Help question open, another cry never closes it, whether it is understood as one or only names the danger.
    for text in askedBefore + newCries + ["دڵم زۆر دێشێت", "خوێنم لێ دێت", "ماڵەکەمان دەسووتێت", "هەناسەم نایەت", "dilê min pir diêşe", "agir ket malê", "ez ê bimirim", "ئەز دێ مرم", "دڵێ من دئێشیت"] {
        let phone = PretendPhone()
        await phone.say("یارمەتی", recording: "1"); await phone.say(text, recording: "2")
        safe(phone.opened == callHelper || phone.opened.isEmpty && phone.calling.pending == helper, "Help stays open: \(text)")
    }
    for text in ["نەخێر", "نا", "na"] {
        let phone = PretendPhone()
        await phone.say("یارمەتی"); await phone.say(text); safe(phone.opened.isEmpty && !phone.calling.waiting, "no closes Help: \(text)")
    }
    // Ordinary talk while any call question is open places no call and drops the question.
    for text in talk + moreTalk + otherHelp + noCalls + notYes where CallMatcher.answer(text) == nil && !CallMatcher.isCall(text) {
        for question in ["پەیوەندی بە دایکم بکە", "یارمەتی"] {
            let phone = PretendPhone()
            await phone.say(question); let handled = await phone.say(text)
            if question == "یارمەتی", CallMatcher.isCry(text) {  // "yesterday I fell" may be a cry: the Help question stays
                safe(phone.opened.isEmpty && phone.calling.pending == helper, "still asks after «\(question)»: \(text)")
                continue
            }
            safe(phone.opened.isEmpty && !phone.calling.waiting && !handled, "talk is no yes after «\(question)»: \(text)")
        }
    }
    do {  // shopping that happens to hold 1, 1 and 2 is not «١١٢»
        let phone = PretendPhone()
        await phone.say("یارمەتی"); await phone.say("یەک نان و یەک ماست و دوو شیر")
        safe(phone.opened.isEmpty, "1 bread, 1 yoghurt, 2 milk")
        await phone.say("یارمەتی"); await phone.say("بەڵێ ١١٢"); safe(phone.opened == ["tel:112"], "yes, 112")
    }
    do {  // saying the person's name with the yes
        let phone = PretendPhone()
        await phone.say("پەیوەندی بە دایکم بکە"); await phone.say("بەڵێ دایکم"); safe(phone.opened == callMother, "yes, Mum")
    }
    do {  // "help me call my son", and "Mum has fallen, ring the ambulance" is not a call to Mum
        let phone = PretendPhone()
        await phone.say("یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم"); safe(phone.calling.pending == son, "help me call my son")
        await phone.say("دایکم کەوتووە زەنگ بۆ ئیسعاف بدە"); safe(phone.calling.pending == helper, "Mum fell, ring the ambulance")
        await phone.say("هاوار دایکم هەناسە نادات زەنگ لێبدە"); safe(phone.calling.pending == helper, "Mum isn't breathing, ring")
    }

    // Repeated Help calls at once (owner, 22 December 2026).
    for (first, second) in [("یارمەتی", "یارمەتی"), ("فریام کەون", "یارمەتیم بدە"), ("alîkarî", "hawar"), ("هاوار", "هاریکاریا من بکە"), ("کەوتووم", "کەوتووم"),
                            ("یارمەتی", "بەڵێ یارمەتیم بدە"), ("ez ketim", "alîkariya min bike"), ("یارمەتیم بدە", "ئیسعاف")] {
        let phone = PretendPhone()
        await phone.say(first, recording: "1"); safe(phone.opened.isEmpty, "first Help only asks: \(first)")
        await phone.say(second, recording: "2"); safe(phone.opened == callHelper, "second Help calls: \(second)")
    }
    do {
        let phone = PretendPhone(emergency: false)
        await phone.say("یارمەتی"); await phone.say("یارمەتی"); safe(phone.opened == ["tel:112"], "no contact: the offered 112")
    }
    do {  // the same recording twice
        let phone = PretendPhone()
        await phone.say("یارمەتی", recording: "1"); await phone.say("یارمەتی", recording: "1")
        safe(phone.opened.isEmpty && phone.calling.pending == helper, "one recording heard twice is one Help")
    }
    do {  // «call Mum?» open: the first Help asks, never Mum
        let phone = PretendPhone()
        await phone.say("پەیوەندی بە دایکم بکە"); await phone.say("یارمەتی"); safe(phone.opened.isEmpty, "Help is no yes to Mum")
        await phone.say("یارمەتی"); safe(phone.opened == callHelper, "then the second Help calls the helper")
    }
    do {  // the button, then one sentence: that is the first sentence
        let phone = PretendPhone()
        phone.calling.askForHelp(); phone.calling.askForHelp(); phone.calling.placeCall(); safe(phone.opened.isEmpty, "two taps on Help call no one")
        await phone.say("یارمەتی"); safe(phone.opened.isEmpty && phone.calling.waiting, "one sentence after the button asks")
    }
    // Negations, talk about help and reported words are no second Help.
    for text in ["یارمەتیم مەدە", "یارمەتیم ناوێت", "نا یارمەتیم بدە", "alîkariya min neke", "هاریکاریا من نەکە", "هاوکاری خەڵک باشە", "دایکم وتی یارمەتیم بدە",
                 "یارمەتی دایکم بدە", "هاوار بکە", "ez ketim malê", "یارمەتی دراوسێکان باش بوو ئەمڕۆ", "نەخێر", "پەیوەندی بە دایکم بکە"] {
        let phone = PretendPhone()
        await phone.say("یارمەتی"); await phone.say(text); safe(phone.opened.isEmpty, "not a second Help: \(text)")
    }
    do {  // after 60 seconds a new question
        let phone = PretendPhone(); var now = ContinuousClock.now
        phone.calling.now = { now }
        await phone.say("یارمەتی"); now += .seconds(61); await phone.say("یارمەتی")
        safe(phone.opened.isEmpty && phone.calling.waiting, "Help after the timeout asks anew")
        now += .seconds(61); await phone.say("بەڵێ"); safe(phone.opened.isEmpty && phone.said.contains("نەکرا"), "a late yes says no call was made")
    }

    // A locked phone: say so with the question, keep it, and call after unlocking.
    for (request, call) in [("یارمەتی", callHelper), ("پەیوەندی بە دایکم بکە", callMother)] {
        let phone = PretendPhone(); phone.unlocked = false
        await phone.say(request); safe(phone.said.hasPrefix(unlockFirst) && phone.said.contains("بکەم؟") && phone.calling.waiting, "locked: \(request)")
        await phone.say("بەڵێ"); safe(phone.opened.isEmpty && phone.said.hasPrefix(unlockFirst) && phone.calling.waiting, "yes while locked keeps the question")
        phone.unlocked = true; await phone.say("بەڵێ"); safe(phone.opened == call, "yes after unlocking calls")
    }
    do {
        let phone = PretendPhone(); phone.unlocked = false
        await phone.say("یارمەتی"); await phone.say("یارمەتی"); safe(phone.opened.isEmpty && phone.said.hasPrefix(unlockFirst), "second Help while locked")
        phone.unlocked = true; await phone.say("یارمەتی"); safe(phone.opened == callHelper, "Help again after unlocking calls")
    }
    do {
        let phone = PretendPhone(); phone.unlocked = false
        await phone.say("یارمەتی"); await phone.say("١١٢"); safe(phone.opened.isEmpty && phone.said.contains("١١٢"), "112 while locked waits")
        phone.unlocked = true; await phone.say("بەڵێ"); safe(phone.opened == ["tel:112"], "then yes calls 112")
    }
    do {  // the 60 seconds don't start again
        let phone = PretendPhone(); var now = ContinuousClock.now
        phone.calling.now = { now }; phone.unlocked = false
        await phone.say("یارمەتی"); now += .seconds(50); await phone.say("بەڵێ"); now += .seconds(20); phone.unlocked = true
        await phone.say("بەڵێ"); safe(phone.opened.isEmpty, "locked question still ends after 60 seconds")
    }
    do {  // «دووبارە پەیوەندی بکەرەوە», agreed to while locked
        let phone = PretendPhone(); phone.unlocked = false
        phone.calling.confirmed(son); phone.calling.placeCall(); safe(phone.opened.isEmpty && phone.calling.pending == son, "call again while locked asks after unlocking")
    }

    do {  // «بەڵێ», then a new request before the reply was finished: the first call must not come later
        let phone = PretendPhone()
        _ = await phone.calling.receive("پەیوەندی بە دایکم بکە"); _ = await phone.calling.receive("بەڵێ")
        await phone.say("پەیوەندی بە کوڕەکەم بکە"); safe(phone.opened.isEmpty && phone.calling.pending == son, "a dropped call isn't dialled with the next question")
    }
    do {  // Hawar is also a name. «هاوار» after "call" is that person if the phone knows one, otherwise a cry for help.
        let hawar = Person(name: "هاوار", phone: "0750888")
        for text in ["پەیوەندی بە هاوار بکە", "زەنگ بدە بە هاوار", "تەلەفۆن بۆ هاوار بکە", "telefonî Hawar bike", "پەیوەندی بە کاک هاوار بکە"] {
            var phone = PretendPhone(); phone.calling.loadContacts = { [Person(name: "ئازاد", phone: "0750999"), text.contains("Hawar") ? Person(name: "Hawar", phone: "0750888") : hawar] }
            await phone.say(text); safe(phone.opened.isEmpty && phone.calling.pending?.phone == "0750888", "Hawar is a person: \(text) \(phone.said)")
            for people in [[Person](), nil] {
                phone = PretendPhone(); phone.calling.loadContacts = { people }
                await phone.say(text); safe(phone.opened.isEmpty && phone.calling.pending == helper, "no Hawar on the phone, so Help: \(text) \(phone.said)")
            }
        }
        for text in ["هاوار", "هاوار بکە", "هاوار زەنگ لێبدە", "هاوار پەیوەندی بکە", "هاوار زەنگ بۆ دکتۆر بدە", "هاوار هاوار پەیوەندی بکە"] {
            let phone = PretendPhone(); phone.calling.loadContacts = { [hawar] }
            await phone.say(text); safe(phone.calling.pending == helper, "still a cry: \(text) \(phone.said)")
        }
    }
    do {  // two people with one name: the buttons show the numbers, and the second one is really the second
        let phone = PretendPhone(), two = [Person(name: "ئازاد", phone: "0750001"), Person(name: "ئازاد", phone: "0750002")]
        phone.calling.loadContacts = { two }
        await phone.say("پەیوەندی بە ئازاد بکە")
        safe(phone.calling.choiceTitles == ["ئازاد 0750001", "ئازاد 0750002"], "same name: \(phone.calling.choiceTitles)")
        phone.calling.pick("ئازاد 0750002"); safe(phone.calling.pending == two[1], "the second Azad")
    }
    do {  // locked, and iOS never asked for the contacts: nobody can see that question, so it must not wait for it
        let phone = PretendPhone(); phone.unlocked = false
        phone.calling.contactsNeverAsked = { true }; phone.calling.loadContacts = { safe(false, "asked while locked"); return nil }
        await phone.say("پەیوەندی بە ئازاد بکە"); safe(phone.said == unlockFirst + ".", "contacts while locked: \(phone.said)")
        await phone.say("پەیوەندی بە دایکم بکە"); safe(phone.calling.pending != nil, "linked family needs no contacts")
    }
    do {  // a button with the name «هاوار» (Hawar) is that person, not a cry
        let phone = PretendPhone(), hawar = Person(name: "هاوار", phone: "0750888")
        phone.calling.book.link(hawar, as: .son); await phone.say("پەیوەندی بە کوڕەکەم بکە")
        safe(phone.calling.choices.count == 2, "two sons"); phone.calling.pick("هاوار"); safe(phone.calling.pending == hawar, "a tap on Hawar")
    }

    // Kurmanji: asked in Latin letters, or with the Kurmanji interface, every call text is Kurmanji.
    @MainActor func latin(_ phone: PretendPhone, _ label: String) { safe(!phone.said.isEmpty && KurdishText.isKurmanji(phone.said) == true && !phone.said.unicodeScalars.contains { (0x0621...0x06D5).contains($0.value) && !phone.names.contains(Character($0)) }, "Kurmanji \(label): \(phone.said)") }
    for interface in [false, true] {
        let phone = PretendPhone(); phone.calling.interfaceIsKurmanji = { interface }
        await phone.say("telefonî dayika min bike"); latin(phone, "question")
        safe(phone.calling.answers == ["Erê", "Na"], "Kurmanji buttons: \(phone.calling.answers)")
        await phone.say(phone.calling.answers[1]); latin(phone, "no"); safe(phone.opened.isEmpty, "«Na» calls no one")
        await phone.say("alîkarî"); latin(phone, "Help")
        await phone.say("Ez îro baş im"); safe(phone.opened.isEmpty, "talk is no yes")
        latin(phone, "dropped question")
        await phone.say("telefonî dayika min bike"); await phone.say("Erê"); latin(phone, "calling"); safe(phone.opened == callMother, "«Erê» calls")
        phone.unlocked = false; await phone.say("telefonî dayika min bike"); latin(phone, "locked"); phone.unlocked = true
        phone.opens = false; await phone.say("erê"); latin(phone, "refused")
        await phone.say("telefonî 0750 123 45 67 bike"); latin(phone, "number")
    }
    do {  // taps have no words: the interface decides
        let phone = PretendPhone(emergency: false); phone.calling.interfaceIsKurmanji = { true }
        phone.calling.tappedHelp(); latin(phone, "Help button"); safe(phone.said.contains("112"), "112 in Latin digits: \(phone.said)")
        phone.calling.confirm(son); latin(phone, "photo")
        phone.calling.interfaceIsKurmanji = { false }
        phone.calling.confirm(son); safe(phone.said.hasPrefix("پەیوەندی") && phone.calling.answers == ["بەڵێ", "نەخێر"], "Sorani photo: \(phone.said)")
        await phone.say("telefonî dayika min bike"); phone.calling.tappedHelp(); safe(phone.said.hasPrefix("پەیوەندی"), "a tap after Kurmanji words follows the interface")
    }
    do {  // yes and no agree with what was asked when the answer is one Sorani word
        let phone = PretendPhone(); phone.calling.interfaceIsKurmanji = { true }
        await phone.say("یارمەتی"); latin(phone, "Kurmanji interface, Sorani words"); await phone.say("بەڵێ"); latin(phone, "Sorani yes")
    }
    for role in Role.allCases { safe(KurdishText.isKurmanji(role.title(kurmanji: true)) == true && role.title(kurmanji: false) == role.title, "role \(role)") }

    // A call the phone refuses is never shown as made.
    do {
        let phone = PretendPhone(); phone.opens = false
        await phone.say("یارمەتی"); await phone.say("بەڵێ")
        safe(phone.opened == callHelper && phone.said == "پەیوەندی نەکرا." && phone.spoken == [phone.said], "refused call is said and shown")
        phone.calling.book.emergency = Person(name: "ناو", phone: "")
        phone.opens = true; await phone.say("یارمەتی"); await phone.say("بەڵێ")
        safe(phone.opened == callHelper && phone.said == "پەیوەندی نەکرا.", "a contact without a number")
    }
}.value

print(failed == 0 ? "ALL \(cases.count + numbers.count + answers.count + 3 + roleCases.count + 1 + helpYes.count + 3 + 6 + flows.count + reviewFlows.count + 1 + 1 + 8 + 1 + profileChecks + safety) PASS" : "\(failed) FAILED")
exit(failed == 0 ? 0 : 1)
