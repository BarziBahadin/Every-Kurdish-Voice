// Self-check for CallMatcher. Run from the repo root:
// swiftc ios/EveryKurdishVoice/Calling.swift ios/EveryKurdishVoice/KurdishText.swift .scratch/calling/main.swift -o /tmp/calling-check && /tmp/calling-check
import Foundation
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
        let calling = Calling()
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
        let calling = Calling(); calling.book = family
        if !hasEmergency { calling.book.emergency = nil }
        return calling
    }.run(turns)
    if got != want { failed += 1; print("FAIL review flow", turns, "want", want ?? "nil", "got", got ?? "nil") }
}
if CallMatcher.says112("07501121234") { failed += 1; print("FAIL 112 inside a longer number") }

// 2. WhatsApp that won't open: say so, and place no phone call. (WhatsApp is a Settings switch, off by default.)
UserDefaults.standard.set(true, forKey: Calling.whatsAppKey)
let whatsAppFailed: (String?, String) = await MainActor.run {
    let calling = Calling(); calling.book = family
    calling.opener = { url, done in done(url.scheme != "whatsapp") }
    return calling
}.runWithMessage(["لە واتساپ پەیوەندی بە کوڕەکەم بکە", "بەڵێ"])
if whatsAppFailed.0 != nil || !whatsAppFailed.1.contains("واتساپ") {
    failed += 1; print("FAIL whatsapp fallback", whatsAppFailed)
}

// 3. Prayer time and reminders are not calls or emergencies; Calling leaves them to Reminders.
for text in ["بانگی ئێوارە", "کەی بانگ دەدەن", "بیرم بخەرەوە یارمەتی دایکم بدەم",
             "بیرم بخەرەوە سبەی تەلەفۆن بۆ دایکم بکەم", "bîne bîra min ku telefonî diya xwe bikim"] {
    let handled: Bool = await MainActor.run { Calling() }.handles(text)
    if handled { failed += 1; print("FAIL should not be calling's", text) }
}
for text in ["بانگی دایکم بکە", "فریای دایکم کەون", "یارمەتی"] {
    let handled: Bool = await MainActor.run { () -> Calling in let c = Calling(); c.book = family; return c }.handles(text)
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

print(failed == 0 ? "ALL \(cases.count + numbers.count + answers.count + 3 + roleCases.count + 1 + helpYes.count + 3 + 6 + flows.count + reviewFlows.count + 1 + 1 + 8 + 1 + profileChecks) PASS" : "\(failed) FAILED")
