// Tests for VoiceCommands through its public interface. Matching, the phone and the clock are stand-ins.
// Expected dates were worked out by hand or with published tables, not with the app's code.
import Foundation

setvbuf(stdout, nil, _IONBF, 0)
typealias Commands = VoiceCommands
let baghdad = TimeZone(identifier: "Asia/Baghdad")!
var gregorian = Calendar(identifier: .gregorian)
gregorian.timeZone = baghdad
func at(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, year: Int = 2026) -> Date {
    gregorian.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

var checks = 0, failures = 0
var covered = Set<VoiceCommandID>()
func expect(_ ok: Bool, _ label: String, _ got: @autoclosure () -> Any = "") {
    checks += 1
    if !ok { failures += 1; print("FAIL \(label) got: \(got())") }
}

/// One phone with its own folder. `say` is a sentence the matcher is sure about, `hear` any other sentence.
@MainActor final class Phone {
    var now = at(12, 17, 11)
    var opened: [String] = [], opens = true
    var table: [String: CommandResult] = [:]
    var location = Commands.Located.at((36.19, 44.01)), located = 0
    var cameraAllowed = true
    var alarmResult = Commands.Scheduled.done, alarms: [UUID: Date] = [:]
    var contacts: [Person]? = [], contactsAsked = 0
    var battery: (level: Int, charging: Bool)? = (80, true), online = true, space: Int64? = 12_400_000_000
    var context = Commands.Context()
    var unlocked = true, undecided = false, ringing = Set<UUID>()
    /// Runs while the phone is busy: in the middle of every permission, place, alarm or open.
    var meanwhile: (() -> Void)?
    let folder: URL
    lazy var app = start()

    init(folder: URL? = nil) {
        self.folder = folder ?? URL(filePath: CommandLine.arguments[1]).appending(path: UUID().uuidString)
    }
    func start() -> Commands {
        Commands(match: { self.table[$0] ?? .none }, directory: folder, now: { self.now }, timeZone: baghdad,
                 opener: { self.opened.append($0.absoluteString); self.meanwhile?(); return self.opens },
                 device: .init(unlocked: { self.unlocked }, wouldAsk: { _ in self.undecided },
                               allowCamera: { self.meanwhile?(); return self.cameraAllowed },
                               locate: { self.located += 1; self.meanwhile?(); return self.location },
                               schedule: { id, date, _ in
                                   if self.alarmResult == .done { self.alarms[id] = date }
                                   self.meanwhile?()
                                   return self.alarmResult
                               },
                               cancelAlarm: { self.alarms[$0] = nil; self.ringing.remove($0) }, isRinging: { self.ringing.contains($0) },
                               contacts: { self.contactsAsked += 1; self.meanwhile?(); return self.contacts },
                               battery: { self.battery }, online: { self.online }, freeSpace: { self.space }))
    }
    func match(_ id: VoiceCommandID, rest: String = "", title: String? = nil) -> CommandMatch {
        CommandMatch(spec: CommandSpec(id: id, title: title ?? id.rawValue, slots: []), rest: rest, score: 1)
    }
    @discardableResult func say(_ id: VoiceCommandID, _ text: String = "فەرمان", rest: String = "") async -> Commands.Outcome {
        covered.insert(id)
        table[text] = .run(match(id, rest: rest))
        defer { table[text] = nil }
        return await app.receive(text, context: context)
    }
    @discardableResult func hear(_ text: String) async -> Commands.Outcome { await app.receive(text, context: context) }
    var reply: String { app.message }
}
func has(_ phone: Phone, _ parts: String..., label: String) async {
    let reply = await phone.reply
    expect(parts.allSatisfy(reply.contains), label, reply)
}
func decoded(_ url: String?) -> String { url?.removingPercentEncoding ?? "nothing opened" }

let son = Person(name: "ئازاد", phone: "0750 111 2222"), mother = Person(name: "نەسرین", phone: "+964 770 333 4444")
var family = FamilyBook()
family.link(son, as: .son)
family.link(mother, as: .mother)

// MARK: Messages: always «بەڵێ» first, never a guessed person
do {
    let p = Phone()
    p.context.book = family
    expect(await p.say(.sendFine, rest: "بە کوڕەکەم") == .handled, "message is handled")
    expect(p.app.confirming && p.app.waiting && p.opened.isEmpty, "nothing opens before «بەڵێ»")
    await has(p, "ئازاد", "من باشم", label: "question names the person and the words")
    expect(await p.hear("بەڵێ") == .handled, "yes is handled")
    expect(decoded(p.opened.first) == "sms:07501112222&body=من باشم", "yes opens the message", decoded(p.opened.first))
    expect(!p.app.waiting && p.contactsAsked == 0, "done, and Contacts was not needed")

    await p.say(.sendFine, rest: "بە کوڕەکەم"); await p.hear("نەخێر")
    expect(p.opened.count == 1 && !p.app.waiting, "no drops it")
    await p.say(.sendFine, rest: "بە کوڕەکەم"); await p.hear("")
    expect(p.opened.count == 1 && !p.app.waiting, "silence drops it")
    await p.say(.sendFine, rest: "بە کوڕەکەم"); p.now += 61
    expect(!p.app.confirming && !p.app.waiting, "the question ends by itself after 60 s")
    expect(await p.hear("بەڵێ") == .notMine && p.opened.count == 1, "yes after 60 s does nothing")
    await p.say(.sendFine, rest: "بە کوڕەکەم")
    expect(await p.hear("پەیوەندی بە دایکم بکە") == .notMine && p.opened.count == 1, "a call request is not a yes")
    await p.say(.sendFine, rest: "بە کوڕەکەم")
    await p.say(.openYouTube, "یوتیوب بکە")
    expect(p.opened.count == 2 && p.opened[1].hasPrefix("youtube:") && !p.app.waiting, "another command replaces the question", p.opened)
    await p.say(.sendFine, rest: "بە کوڕەکەم")
    expect(await p.hear("یارمەتی") == .notMine && !p.app.waiting, "a cry for help is never swallowed")

    await p.say(.sendFine)
    expect(p.app.people == [mother, son] && !p.app.confirming && p.app.waiting, "nobody named: the linked family", p.app.people)
    await p.hear("کوڕەکەم")
    expect(p.app.confirming && p.app.people.isEmpty, "a name said picks the person")
    await has(p, "ئازاد", label: "and asks about that person")
    await p.hear("نا")
    await p.say(.sendFine)
    await p.app.pick(mother, context: p.context)
    expect(p.app.confirming && p.opened.count == 2, "a tap still asks «بەڵێ»")
    await p.hear("ئەرێ")
    expect(decoded(p.opened.last).hasPrefix("sms:+9647703334444&body="), "mother's number", decoded(p.opened.last))

    let before = p.opened.count
    p.contacts = [Person(name: "شیلان ئەحمەد", phone: "0770"), Person(name: "شیلان عەلی", phone: "0771")]
    await p.say(.sendFine, rest: "بە شیلان")
    expect(p.app.people.count == 2 && !p.app.confirming, "two people with one name: ask which")
    await p.hear("نەخێر")
    await p.say(.sendFine, rest: "بە دلێر")
    expect(p.app.people == [mother, son], "unknown name: offer the family, never a guess")
    await has(p, "نەدۆزییەوە", label: "and say the name wasn't found")
    p.contacts = nil
    await p.say(.sendFine, rest: "بە دلێر")
    await has(p, "ڕێکخستنەکان", label: "Contacts refused: say where to allow it")
    expect(p.opened.count == before, "still nothing opened")

    let alone = Phone()
    await alone.say(.sendFine)
    expect(alone.app.confirming && alone.app.people.isEmpty && alone.opened.isEmpty, "no family: asks first")
    await alone.hear("بەڵێ")
    expect(decoded(alone.opened.first) == "sms:&body=من باشم", "then a message without a recipient", decoded(alone.opened.first))
}

// WhatsApp only when allowed and said
do {
    let p = Phone()
    p.context.book = family
    await p.say(.sendFine, "بە واتساپ بە کوڕەکەم بڵێ من باشم", rest: "بە واتساپ بە کوڕەکەم"); await p.hear("بەڵێ")
    expect(p.opened.last?.hasPrefix("sms:") == true, "WhatsApp said but not allowed: Messages", p.opened)
    p.context.whatsAppAllowed = true
    await p.say(.sendFine, rest: "بە کوڕەکەم"); await p.hear("بەڵێ")
    expect(p.opened.last?.hasPrefix("sms:") == true, "allowed but not said: Messages")
    await p.say(.sendFine, "بە واتساپ بە کوڕەکەم بڵێ من باشم", rest: "بە واتساپ بە کوڕەکەم"); await p.hear("بەڵێ")
    expect(decoded(p.opened.last) == "whatsapp://send?phone=9647501112222&text=من باشم", "Iraqi number, +964 rule", decoded(p.opened.last))
    p.opens = false
    await p.say(.sendFine, "بە واتساپ بە کوڕەکەم بڵێ من باشم", rest: "بە واتساپ بە کوڕەکەم"); await p.hear("بەڵێ")
    await has(p, "واتساپ نەکرایەوە", label: "WhatsApp missing is said")
}

// Every fixed message, in Sorani
do {
    let words: [(VoiceCommandID, String)] = [
        (.sendCallMe, "پەیوەندیم پێوە بکە"), (.sendOnMyWay, "لە ڕێگام"), (.sendWhereAreYou, "لە کوێیت"), (.sendNeedYou, "پێویستم پێتە"),
        (.sendGoodMorning, "بەیانیت باش"), (.sendGoodNight, "شەوت باش"), (.sendThanks, "سوپاس"), (.sendArrived, "گەیشتم"),
        (.sendLate, "دوا دەکەوم"), (.sendDinner, "نانی ئێوارە"), (.sendBread, "نان بهێنە"), (.sendBringMedicine, "دەرمانەکەم"),
        (.sendAtDoctor, "دکتۆر"), (.sendUnwell, "باش نیم"),
    ]
    for (id, body) in words {
        let p = Phone()
        p.context.book = family
        await p.say(id, rest: "بە دایکم")
        expect(p.opened.isEmpty, "\(id) asks first")
        await p.hear("بەڵێ")
        expect(decoded(p.opened.first).contains(body), "\(id) text", decoded(p.opened.first))
    }
    let k = Phone()
    k.context.book = family
    await k.say(.sendFine, "ji kurê min re bêje ez baş im", rest: "ji kurê min re")
    await k.hear("erê")
    expect(decoded(k.opened.first) == "sms:07501112222&body=Ez baş im.", "Latin request: Kurmanji message", decoded(k.opened.first))
}

// Location, call again, video
do {
    let p = Phone()
    p.context.book = family
    await p.say(.sendLocation, rest: "بۆ کوڕەکەم")
    expect(p.located == 0, "no location before «بەڵێ»")
    await p.hear("بەڵێ")
    expect(decoded(p.opened.first).contains("query=36.19") && decoded(p.opened.first).contains("44.01"), "location link", decoded(p.opened.first))
    p.location = .denied
    await p.say(.sendLocation, rest: "بۆ کوڕەکەم"); await p.hear("بەڵێ")
    expect(p.opened.count == 1, "refused location opens nothing")
    await has(p, "ڕێکخستنەکان", label: "and says to allow it")

    await p.say(.callAgain)
    expect(p.opened.count == 1 && !p.app.waiting, "no earlier call: nothing to repeat")
    p.context.lastDialled = "07501112222"
    await p.say(.callAgain)
    await has(p, "ئازاد", label: "call again names the person")
    expect(p.opened.count == 1, "and asks first")
    expect(await p.hear("بەڵێ") == .call(Person(name: "ئازاد", phone: "07501112222")) && p.opened.count == 1, "then the app calls, after the reply")

    await p.say(.videoCall, rest: "بە دایکم")
    expect(p.opened.count == 1, "video asks first"); await p.hear("بەڵێ")
    expect(p.opened.last == "facetime://+9647703334444", "FaceTime", p.opened)
    let alone = Phone()
    await alone.say(.videoCall)
    expect(!alone.app.waiting && alone.opened.isEmpty, "video needs a person")
}

// MARK: Not sure, ordinary speech, older requests
do {
    let p = Phone()
    p.context.book = family
    expect(await p.hear("دوێنێ چووم بۆ بازاڕ") == .notMine && p.reply.isEmpty, "ordinary speech")
    let three = [p.match(.openWhatsApp, title: "واتساپ بکەرەوە"), p.match(.openCamera, title: "کامێرا بکەرەوە"), p.match(.addToList, rest: "نان", title: "بخەرە لیستەکەم")]
    p.table["؟"] = .choose(three)
    expect(await p.hear("؟") == .handled && p.app.choices.count == 3 && p.app.waiting && !p.app.confirming, "three closest")
    expect(p.opened.isEmpty, "nothing runs while unsure")
    await p.hear("کامێرا")
    expect(p.app.camera == .photo && p.app.choices.isEmpty, "a word from one title runs it")
    await p.hear("؟"); await p.hear("یەکەم")
    expect(p.opened == ["whatsapp://"], "«یەکەم» runs the first", p.opened)
    await p.hear("؟"); await p.say(.addToList, "بیخەرە لیستەکەم")
    await p.say(.showList)
    await has(p, "نان", label: "saying a choice keeps the words heard before")
    await p.hear("؟"); await p.hear("نەخێر")
    expect(!p.app.waiting && p.opened.count == 1, "no closes the choices")
    await p.hear("؟"); await p.app.pick(three[0], context: p.context)
    expect(p.opened.count == 2, "a tap runs it")
    p.table["؟"] = .choose([p.match(.sendFine, rest: "بە کوڕەکەم")])
    await p.hear("؟"); await p.app.pick(p.app.choices[0], context: p.context)
    expect(p.app.confirming && p.opened.count == 2, "a tapped message still asks «بەڵێ»")
    p.app.clear()
    expect(!p.app.waiting, "clear")
    let old = CommandSpec(id: nil, title: "چرا", slots: [], canonical: "چراکە هەڵکە")
    p.table["چرا هەلکا"] = .run(CommandMatch(spec: old, rest: "", score: 1))
    expect(await p.hear("چرا هەلکا") == .reroute("چراکە هەڵکە"), "older request is rerouted")
}

// MARK: Notes, list and health: one local file
do {
    let p = Phone()
    let file = p.folder.appending(path: "commands.json")
    await p.say(.writeNote)
    expect(!FileManager.default.fileExists(atPath: file.path), "an empty note writes nothing")
    await p.say(.showNotes); await has(p, "نییە", label: "no notes yet")
    await p.say(.deleteNote); expect(!p.app.waiting, "no note to delete: no question")
    await p.say(.writeNote, rest: "کە کلیلەکە لای ئازادە"); await p.say(.writeNote, rest: "بۆ دکتۆر بچم")
    await p.say(.showNotes); await has(p, "کلیلەکە لای ئازادە", "بۆ دکتۆر بچم", label: "notes as said")
    await p.say(.deleteNote)
    await has(p, "بۆ دکتۆر بچم", label: "the question shows the last note")
    await p.say(.showNotes); await has(p, "بۆ دکتۆر بچم", label: "not deleted before «بەڵێ»")
    await p.say(.deleteNote); await p.hear("بەڵێ"); await p.say(.showNotes)
    expect(!p.reply.contains("بۆ دکتۆر بچم") && p.reply.contains("کلیلەکە"), "only the last note is deleted", p.reply)
    await p.say(.undo); await p.say(.showNotes); await has(p, "بۆ دکتۆر بچم", label: "undo brings it back")
    await p.say(.undo); await has(p, "نییە", label: "undo works once")

    await p.say(.addToList, rest: "نان و شیر"); await p.say(.addToList, rest: "٢ کیلۆ شەکر")
    await p.say(.showList); await has(p, "نان", "شیر", "٢ کیلۆ شەکر", label: "shopping list")
    expect(!p.reply.contains("نان و شیر"), "two things are two lines", p.reply)
    await p.say(.clearList); await p.hear("نا"); await p.say(.showList); await has(p, "شیر", label: "no keeps the list")
    await p.say(.clearList); await p.hear("بەڵێ"); await p.say(.showList); await has(p, "بەتاڵ", label: "yes empties it")
    await p.say(.clearList); expect(!p.app.waiting, "empty list: no question")

    await p.say(.writePressure, rest: ""); await p.say(.showPressure); await has(p, "نییە", label: "no numbers: nothing written")
    await p.say(.writePressure, rest: "١٨٠ لەسەر ١١٠")
    expect(p.reply == "نووسیم: ١٨٠ لەسەر ١١٠.", "pressure is repeated, not judged", p.reply)
    await p.say(.showPressure); await has(p, "١٨٠ لەسەر ١١٠", "ئەمڕۆ سەعات ١١ی بەیانی", label: "pressure")
    await p.say(.writeSugar, rest: "سەد و چل"); await p.say(.showSugar); await has(p, "سەد و چل", label: "sugar as said")

    await p.say(.didTakeMedicine); await has(p, "هیچم تۆمار نەکردووە", label: "no record is not a no")
    await p.say(.tookMedicine); p.now += 3600; await p.say(.didTakeMedicine)
    await has(p, "سەعات ١١ی بەیانی", label: "taken at 11")
    await p.say(.drankWater); await p.say(.drankWater); await p.say(.waterToday); await has(p, "٢", label: "two glasses")
    p.now = at(12, 18, 9)
    await p.say(.didTakeMedicine); await has(p, "هیچم تۆمار نەکردووە", label: "yesterday's medicine doesn't count")
    await p.say(.waterToday); expect(!p.reply.contains("٢"), "yesterday's water doesn't count", p.reply)

    let again = Phone(folder: p.folder)
    await again.say(.showSugar); await has(again, "سەد و چل", label: "kept after a restart")
    let values = try! file.resourceValues(forKeys: [.isExcludedFromBackupKey])
    expect(values.isExcludedFromBackup == true, "not in backups")

    try! Data("broken".utf8).write(to: file)
    let damaged = Phone(folder: p.folder)
    await damaged.say(.showSugar); await has(damaged, "نییە", label: "damaged file: starts empty")
    await damaged.say(.drankWater)
    let aside = try! FileManager.default.contentsOfDirectory(atPath: p.folder.path).filter { $0.contains("damaged") }
    expect(aside.count == 1 && (try! String(contentsOf: p.folder.appending(path: aside[0]), encoding: .utf8)) == "broken", "damaged file kept aside", aside)

    let locked = Phone(folder: p.folder)
    try! FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path)
    await locked.say(.drankWater); await has(locked, "نەمتوانی", label: "unreadable file: says so")
    try! FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    await locked.say(.waterToday); await has(locked, "١", label: "and it was not overwritten")
}

// MARK: Timers, alarms
do {
    let p = Phone()
    await p.say(.timeLeft); await has(p, "نییە", label: "no timer")
    await p.say(.setTimer, "تایمەر دابنێ"); expect(p.alarms.isEmpty && !p.reply.isEmpty, "no time heard: asks for it")
    let spans: [(String, TimeInterval)] = [
        ("تایمەر بۆ ١٠ خولەک دابنێ", 600), ("تایمەر بۆ بیست و پێنج خولەک دابنێ", 1500), ("تایمەر بۆ سەعاتێک و نیو دابنێ", 5400),
        ("تایمەر بۆ ١ کاتژمێر و ٣٠ خولەک", 5400), ("تایمەر بۆ نیو سەعات", 1800), ("تایمەر ٣٠ چرکە", 30), ("تایمەر بۆ ٩٠ خولەک", 5400),
        ("tîmerê ji bo 10 deqeyan deyne", 600), ("تایمەر بۆ سەعات ٥ دابنێ", 6 * 3600),
    ]
    for (text, seconds) in spans {
        await p.say(.setTimer, text)
        expect(p.alarms.count == 1 && p.alarms.values.first == p.now + seconds, "\(text)", p.alarms.values.map { $0.timeIntervalSince(p.now) })
    }
    await p.say(.setTimer, "تایمەر بۆ ١٠ خولەک دابنێ"); await has(p, "١٠ خولەک", label: "timer reply")
    p.now += 180
    await p.say(.timeLeft); await has(p, "٧ خولەک", label: "seven minutes left")
    await p.say(.stopTimer); expect(p.alarms.isEmpty, "timer stopped")

    p.now = at(12, 17, 11)
    let wakes: [(String, Date)] = [
        ("سەعات ٧ هەڵمبستێنە", at(12, 18, 7)), ("سەعات حەوت و نیو هەڵمبستێنە", at(12, 18, 7, 30)), ("سەعات ٥ی ئێوارە هەڵمبستێنە", at(12, 17, 17)),
        ("سبەی سەعات ٦ هەڵمبستێنە", at(12, 18, 6)), ("دوای ٣٠ خولەک هەڵمبستێنە", at(12, 17, 11, 30)), ("saet 7 min şiyar bike", at(12, 18, 7)),
        ("سەعات ٢ هەڵمبستێنە", at(12, 17, 14)),
    ]
    for (text, date) in wakes {
        await p.say(.wakeMe, text)
        expect(p.alarms.count == 1 && p.alarms.values.first == date, "\(text)", p.alarms.values)
    }
    await p.say(.wakeMe, "سەعات ٧ هەڵمبستێنە"); await has(p, "سبەی سەعات ٧ی بەیانی", label: "wake-up is said back")
    await p.say(.wakeMe, "هەڵمبستێنە"); expect(p.alarms.count == 1, "no time: nothing changes")
    await p.say(.stopTimer); expect(p.alarms.count == 1 && p.app.confirming, "the wake-up alarm is not dropped without «بەڵێ»")
    await p.hear("بەڵێ"); expect(p.alarms.isEmpty, "then it is")
    p.alarmResult = .denied
    await p.say(.setTimer, "تایمەر بۆ ١٠ خولەک دابنێ"); await has(p, "ڕێکخستنەکان", label: "alarms refused")
    await p.say(.timeLeft); await has(p, "نییە", label: "and no timer is claimed")

    await p.say(.stopwatch); p.now += 200
    await p.say(.timeLeft); await has(p, "٣ خولەک و ٢٠ چرکە", label: "counted 3:20")
    await p.say(.stopTimer); await has(p, "٣ خولەک و ٢٠ چرکە", label: "stopped at 3:20")
    await p.say(.stopTimer); await has(p, "نییە", label: "nothing left to stop")
}

// MARK: Today and the doctor
do {
    let p = Phone()
    expect(await p.say(.today) == .app(.todayReminders), "today opens the list")
    await has(p, "هیچ", label: "nothing today")
    await p.say(.doctorVisit); await has(p, "نییە", label: "no doctor's visit")
    p.context.reminders = [Reminder(title: "بچم بۆ لای دکتۆر", date: at(12, 20, 10)), Reminder(title: "دەرمان بخۆم", date: at(12, 1, 20), frequency: .daily),
                           Reminder(title: "مزگەوت", date: at(12, 18, 12), frequency: .weekly)]
    await p.say(.today)
    expect(p.reply.contains("دەرمان بخۆم") && !p.reply.contains("دکتۆر") && !p.reply.contains("مزگەوت"), "only today's", p.reply)
    await p.say(.doctorVisit); await has(p, "یەکشەممە سەعات ١٠ی بەیانی", label: "visit on Sunday 20 December")
}

// MARK: Prayer, sun and dates. 17 December 2026 is a Thursday, 8 Rajab 1448.
do {
    let p = Phone()
    await p.say(.nextPrayer); await has(p, "نیوەڕۆ", "١٢", "هەولێر", label: "noon prayer next")
    await p.say(.untilPrayer); await has(p, "١ کاتژمێر", label: "one hour to it")
    await p.say(.sunset); await has(p, "٤:٥١", "هەولێر", label: "sunset")
    await p.say(.sunrise); await has(p, "سبەی", "٧:", label: "sunrise has passed: tomorrow's")
    p.now = at(12, 17, 5); await p.say(.sunrise); await has(p, "ئەمڕۆ", "٧:٠٩", label: "sunrise today")
    p.now = at(12, 17, 23); await p.say(.nextPrayer); await has(p, "بەیانی", "سبەی", label: "after the night prayer: tomorrow's dawn")
    p.now = at(12, 17, 11); await p.say(.qibla)
    await p.say(.nextPrayer); expect(!p.reply.contains("هەولێر"), "own place: no note about Erbil")
    await p.say(.qibla); await has(p, "باشوور", "ڕۆژئاوا", "١٩٥", label: "qibla from Erbil is 195°")
    p.location = .at((59.33, 18.07))
    await p.say(.qibla); await has(p, "١٤٨", label: "qibla from Stockholm is 148°")
    p.location = .denied; await p.say(.qibla); await has(p, "ڕێکخستنەکان", label: "qibla without location")

    await p.say(.tomorrow); await has(p, "هەینی، ١٨ی کانوونی یەکەمی ٢٠٢٦", label: "tomorrow")
    await p.say(.yesterday); await has(p, "چوارشەممە، ١٦ی", label: "yesterday")
    await p.say(.untilNewroz); await has(p, "٩٤ ڕۆژ", label: "94 days to 21 March")
    await p.say(.ramadan); await has(p, "٨ی شوبات", "٥٣ ڕۆژ", "ڕۆژێک", label: "Ramadan 1448")
    await p.say(.eid); await has(p, "جەژنی ڕەمەزان", "٩ی ئازار", "ڕۆژێک", label: "Eid al-Fitr 1448")
    await p.say(.untilFriday); await has(p, "١ ڕۆژ", label: "Friday is tomorrow")
    await p.say(.month); await has(p, "١٢", "کانوونی یەکەم", label: "month")
    await p.say(.season); await has(p, "پاییز", label: "autumn until 21 December")
    await p.say(.timeAbroad, "لە ئەڵمانیا سەعات چەندە؟"); await has(p, "ئەڵمانیا", "سەعات ٩ی بەیانی", label: "Germany is 2 h behind in winter")
    await p.say(.timeAbroad, "لە ئەلمانیا سەعات چەندە"); await has(p, "سەعات ٩ی", label: "spelled with ل")
    await p.say(.timeAbroad, "لەوێ سەعات چەندە"); await has(p, "وڵات", label: "asks which country")
    await p.say(.age, "تەمەنم چەندە"); await has(p, "١٩٥٠", label: "asks for the birth year with an example")
    await p.say(.age, "لە هەزار و نۆسەد و پەنجا لەدایکبووم، تەمەنم چەندە"); await has(p, "٧٦", label: "1950 → 76 this year")
    await p.say(.age, "تەمەنم چەندە"); await has(p, "٧٦", label: "year remembered")
    p.now = at(3, 21, 9, year: 2027); await p.say(.untilNewroz); await has(p, "ئەمڕۆ نەورۆزە", label: "Newroz itself")
    p.now = at(2, 20, 9, year: 2027); await p.say(.ramadan); await has(p, "ئێستا ڕەمەزانە", label: "during Ramadan")
    p.now = at(12, 17, 11)
    await p.say(.tomorrow, "sibê çi roj e"); await has(p, "În, 18", label: "Latin request, Kurmanji reply")
}

// MARK: Maps and other apps
do {
    let p = Phone()
    for (id, query) in [(VoiceCommandID.nearPharmacy, "pharmacy"), (.nearHospital, "hospital"), (.nearMosque, "mosque"), (.nearShop, "grocery"),
                        (.nearPetrol, "gas station"), (.nearBakery, "bakery"), (.nearBank, "bank"), (.nearDoctor, "doctor"),
                        (.nearRestaurant, "restaurant"), (.nearPark, "park")] {
        await p.say(id)
        expect(decoded(p.opened.last) == "https://maps.apple.com/search?query=\(query)", "\(id)", decoded(p.opened.last))
    }
    await p.say(.goTo, rest: "بۆ هەولێر"); expect(decoded(p.opened.last) == "https://maps.apple.com/directions?destination=هەولێر", "go to Erbil", decoded(p.opened.last))
    await p.say(.whereAmI); expect(p.opened.last == "https://maps.apple.com/place?place-id=my-location", "where am I", p.opened.last ?? "")
    p.opens = false; await p.say(.nearBank); await has(p, "نەکرایەوە", label: "Maps missing is said"); p.opens = true

    let before = p.opened.count
    await p.say(.goHome); expect(p.app.confirming && p.opened.count == before && p.located == 0, "home unknown: asks first")
    await p.hear("نا"); await p.say(.goHome); expect(p.app.confirming, "no saves nothing")
    await p.hear("بەڵێ"); expect(p.located == 1 && p.opened.count == before, "home saved here")
    await p.say(.goHome); expect(p.opened.last == "https://maps.apple.com/directions?destination=36.19,44.01", "directions home", p.opened.last ?? "")
    p.app.forgetHome(); await p.say(.goHome); expect(p.app.confirming, "home can be forgotten")
    p.app.clear()

    for (id, link) in [(VoiceCommandID.openWhatsApp, "whatsapp:"), (.openYouTube, "youtube:"), (.openFacebook, "fb:"), (.openMessenger, "fb-messenger:"),
                       (.openViber, "viber:"), (.openInstagram, "instagram:"), (.openTikTok, "tiktok:"), (.openTelegram, "tg:"), (.openSnapchat, "snapchat:")] {
        await p.say(id); expect(p.opened.last?.hasPrefix(link) == true, "\(id)", p.opened.last ?? "")
    }
    p.opens = false; await p.say(.openViber); expect(p.reply == "ڤایبەر نەکرایەوە.", "app missing is said, without guessing why", p.reply); p.opens = true
    await p.say(.searchGoogle, rest: "نرخی زێڕ"); expect(decoded(p.opened.last) == "https://www.google.com/search?q=نرخی زێڕ", "Google", decoded(p.opened.last))
    await p.say(.searchYouTube, rest: "حەسەن زیرەک"); expect(decoded(p.opened.last) == "youtube://results?search_query=حەسەن زیرەک", "YouTube search", decoded(p.opened.last))
    let count = p.opened.count; await p.say(.searchGoogle); expect(p.opened.count == count && !p.reply.isEmpty, "nothing to search for: asks")
}

// MARK: The phone and the app's own screens
do {
    let p = Phone()
    await p.say(.openCamera); expect(p.app.camera == .photo, "camera")
    await p.say(.selfie); expect(p.app.camera == .selfie, "selfie")
    await p.say(.magnify); expect(p.app.camera == .magnify, "magnifier")
    p.app.camera = nil; p.cameraAllowed = false
    await p.say(.openCamera); expect(p.app.camera == nil, "camera refused"); await has(p, "ڕێکخستنەکان", label: "and says to allow it")

    await p.say(.isCharging); await has(p, "٨٠", label: "charging"); let charging = p.reply
    p.battery = (80, false); await p.say(.isCharging); expect(p.reply != charging, "not charging is different")
    await p.say(.isOnline); let online = p.reply; p.online = false; await p.say(.isOnline); expect(p.reply != online, "offline is different")
    await p.say(.freeSpace); await has(p, "١٢ گێگابایت", label: "free space")
    await p.say(.emergencyNumbers); await has(p, "١١٢", label: "112")
    p.context.book.emergency = son; await p.say(.emergencyNumbers, "ژمارەکانی فریاکەوتن پیشان بدە"); await has(p, "١١٢", "ئازاد", "٠٧٥٠", label: "and the family's contact")
    expect(p.opened.isEmpty && !p.app.waiting, "showing numbers calls nobody")

    for (id, action) in [(VoiceCommandID.familyPhotos, Commands.AppAction.familyPhotos), (.showHistory, .history), (.biggerText, .biggerText), (.smallerText, .smallerText),
                         (.darkScreen, .darkScreen), (.lightScreen, .lightScreen), (.listenAgain, .listenAgain), (.changeDialect, .changeDialect),
                         (.dialPad, .dialPad), (.findPhone, .findPhone)] {
        expect(await p.say(id) == .app(action), "\(id)")
    }
    expect(await p.say(.copyText) == .handled, "nothing to copy")
    p.context.transcript = "سڵاو"
    expect(await p.say(.copyText) == .app(.copy("سڵاو")), "copy")
    expect(await p.say(.shareText) == .handled && p.app.confirming, "share asks first")
    expect(await p.hear("بەڵێ") == .app(.share("سڵاو")), "then shares")

    await p.say(.dollars, "١٠٠ دۆلار بکە بە دینار"); await has(p, "نرخ", label: "no rate yet: asks for it")
    await p.say(.dollars, "نرخی سەد دۆلار سەد و پەنجا هەزارە"); await p.say(.dollars, "٢٠ دۆلار بکە بە دینار")
    await has(p, "٣٠ هەزار", label: "20 dollars at 150,000 per hundred")
    await p.say(.dollars, "نرخی دۆلار ١٤٥٠"); await p.say(.dollars, "سەد دۆلار بکە بە دینار"); await has(p, "١٤٥ هەزار", label: "a rate per dollar")
    expect(await p.say(.showCommands) == .app(.commandList) && p.reply.count < 120 && !p.reply.isEmpty, "the list of commands is a screen", p.reply)
}

// MARK: Only the person's own dose and glass is logged
do {
    let p = Phone()
    await p.say(.tookMedicine, "دەرمانەکەی دایکم خوارد", rest: "دایکم")
    expect(p.app.choices.map(\.spec.id) == [.tookMedicine, .didTakeMedicine], "mum took hers: ask which", p.app.choices.map(\.spec.id))
    await p.hear("نا"); await p.say(.didTakeMedicine); await has(p, "هیچم تۆمار نەکردووە", label: "nothing was logged")
    await p.say(.tookMedicine, "ئێستا دەرمانەکەم خوارد", rest: "ئێستا"); await p.say(.didTakeMedicine)
    await has(p, "سەعات ١١", label: "small words are fine")
    let q = Phone()
    await q.say(.tookMedicine, "دوێنێ دەرمانەکەم خوارد", rest: "دوێنێ"); await q.app.pick(q.app.choices[0], context: q.context)
    await has(q, "نووسیم", label: "a tap on the choice logs it")
    await q.say(.drankWater, "دایکم ئاوی خواردەوە", rest: "دایکم"); expect(q.app.choices.count == 2, "the same for water")
}

// MARK: clear() stops work in progress
do {
    let p = Phone()
    p.context.book = family
    p.meanwhile = { p.app.clear() }
    await p.say(.sendLocation, rest: "بۆ کوڕەکەم")
    expect(await p.hear("بەڵێ") == .cancelled && p.located == 1 && p.opened.isEmpty, "cleared while locating: nothing is sent", p.opened)
    expect(await p.say(.setTimer, "تایمەر بۆ ١٠ خولەک") == .cancelled && p.alarms.isEmpty, "cleared while setting a timer: no alarm stays", p.alarms)
    expect(await p.say(.openCamera) == .cancelled && p.app.camera == nil, "cleared while asking for the camera")
    expect(await p.say(.sendFine, rest: "بە دلێر") == .cancelled && !p.app.waiting, "cleared while reading Contacts")
    expect(await p.say(.qibla) == .cancelled, "cleared while locating for the qibla")
    p.opens = false
    expect(await p.say(.openViber) == .cancelled && !p.reply.contains("نەکرایەوە"), "cleared while opening an app: says nothing more", p.reply)
    await p.say(.goHome); expect(await p.hear("بەڵێ") == .cancelled && !p.app.knowsHome, "cleared while saving home")
    p.meanwhile = nil; p.opens = true
    let wait = Phone()
    wait.meanwhile = { wait.meanwhile = nil; Task { await wait.hear("دوێنێ چووم بۆ بازاڕ") } }
    await wait.say(.openYouTube); expect(wait.opened.count == 1, "a newer sentence doesn't crash the old one")
}

// MARK: An alarm that is ringing
do {
    let p = Phone()
    await p.say(.wakeMe, "سەعات ٧ هەڵمبستێنە"); await p.say(.setTimer, "تایمەر بۆ ١٠ خولەک")
    p.now += 601; p.ringing = Set(p.alarms.filter { $0.value <= p.now }.keys)
    expect(p.ringing.count == 1, "the timer rings")
    await p.say(.stopTimer)
    expect(p.ringing.isEmpty && p.alarms.count == 1 && !p.app.waiting, "stopped; the wake-up alarm is not touched or offered", p.reply)
    p.now = at(12, 18, 7, 1); p.ringing = Set(p.alarms.keys)
    await p.say(.stopTimer); expect(p.alarms.isEmpty && !p.app.waiting, "a ringing wake-up stops without «بەڵێ»", p.reply)
    p.alarmResult = .unsupported
    await p.say(.setTimer, "تایمەر بۆ ١٠ خولەک"); await has(p, "iPhone", label: "older iOS: says what is missing")
    expect(!p.reply.contains("دووبارە"), "and not to try again", p.reply)
}

// MARK: Phone locked or app in the background
do {
    let p = Phone()
    p.context.book = family; p.context.transcript = "سڵاو"
    await p.say(.writeNote, rest: "کلیل"); await p.say(.addToList, rest: "نان")
    await p.say(.writePressure, rest: "١٢٠ لەسەر ٨٠"); await p.say(.writeSugar, rest: "١١٠")
    p.unlocked = false
    let blocked: [VoiceCommandID] = [
        .openWhatsApp, .openCamera, .selfie, .magnify, .goHome, .goTo, .nearBank, .whereAmI, .sendFine, .sendLocation, .videoCall, .shareText,
        .familyPhotos, .showHistory, .dialPad, .changeDialect, .showCommands, .today, .searchGoogle, .searchYouTube,
        .showNotes, .showList, .showPressure, .showSugar, .deleteNote, .undo,
    ]
    for id in blocked {
        expect(await p.say(id, rest: id == .sendFine ? "بە کوڕەکەم" : "هەولێر") == .handled && p.reply == "سەرەتا مۆبایلەکە بکەرەوە.", "locked: \(id)", p.reply)
    }
    expect(p.opened.isEmpty && !p.app.waiting && p.app.camera == nil && p.located == 0, "and nothing else happened", p.opened)
    await p.say(.tomorrow); await has(p, "هەینی", label: "locked: spoken answers work")
    expect(await p.say(.findPhone) == .app(.findPhone), "locked: a lost phone can still ring")
    await p.say(.setTimer, "تایمەر بۆ ١٠ خولەک"); expect(p.alarms.count == 1, "locked: a timer works once alarms are allowed")
    p.undecided = true
    await p.say(.wakeMe, "سەعات ٧ هەڵمبستێنە"); expect(p.alarms.count == 1, "locked: no permission question")
    await has(p, "سەرەتا مۆبایلەکە بکەرەوە", label: "but the reason")
    await p.say(.qibla); expect(p.located == 0, "locked: no location question")
    p.unlocked = true; await p.say(.sendFine, rest: "بە کوڕەکەم"); p.unlocked = false
    await p.hear("بەڵێ"); expect(p.opened.isEmpty, "locked between the question and «بەڵێ»"); await has(p, "سەرەتا", label: "says so")
}

// MARK: Undo
do {
    let p = Phone()
    await p.say(.writeNote, rest: "کلیل لای ئازادە"); await p.say(.undo)
    expect(p.app.confirming, "undoing an added note asks"); await has(p, "کلیل لای ئازادە", label: "and says which")
    await p.hear("نا"); await p.say(.showNotes); await has(p, "کلیل", label: "no keeps it")
    await p.say(.undo); await p.hear("بەڵێ"); await p.say(.showNotes); await has(p, "نییە", label: "yes removes it")
    await p.say(.addToList, rest: "نان"); await p.say(.addToList, rest: "شیر"); await p.say(.undo)
    expect(p.reply.contains("شیر") && !p.reply.contains("نان"), "names only the last item", p.reply)
    await p.hear("نا")
    await p.say(.clearList); await p.hear("بەڵێ"); await p.say(.undo)
    expect(!p.app.confirming, "restoring asks nothing"); await p.say(.showList); await has(p, "نان", "شیر", label: "the list is back")
    await p.say(.writePressure, rest: "١٢٠ لەسەر ٨٠"); await p.say(.undo); await has(p, "١٢٠ لەسەر ٨٠", label: "a reading is named"); await p.hear("نا")

    await p.say(.writeNote, rest: "کلیل"); await p.say(.setTimer, "تایمەر بۆ ١٠ خولەک"); await p.say(.undo)
    expect(p.alarms.isEmpty && !p.app.waiting, "the timer was the last thing")
    await p.say(.undo); expect(!p.app.waiting, "not the note before it")
    await p.say(.showNotes); await has(p, "کلیل", label: "the note stays")
    await p.say(.wakeMe, "سەعات ٧ هەڵمبستێنە"); await p.say(.undo)
    expect(p.alarms.count == 1 && p.app.confirming, "a wake-up asks"); await p.hear("بەڵێ"); expect(p.alarms.isEmpty, "then goes")
    await p.say(.writeNote, rest: "دووەم"); await p.say(.darkScreen); await p.say(.undo)
    expect(!p.app.waiting, "after another change the note is not the last thing")
}

// MARK: Home for Settings
do {
    let p = Phone()
    await p.say(.goHome); await p.hear("بەڵێ")
    let fresh = Phone(folder: p.folder)
    expect(fresh.app.knowsHome, "knowsHome reads the file itself")
    try! FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: p.folder.path)
    expect(!fresh.app.forgetHome() && fresh.reply.contains("نەمتوانی") && fresh.app.knowsHome, "a failed save is reported", fresh.reply)
    try! FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: p.folder.path)
    expect(fresh.app.forgetHome() && !fresh.app.knowsHome, "then it works")
}

print("\(checks - failures)/\(checks) checks passed")
let missing = VoiceCommandID.allCases.filter { !covered.contains($0) }
if !missing.isEmpty { print("Not covered: \(missing.map(\.rawValue).joined(separator: ", "))") }
exit(failures == 0 && missing.isEmpty ? 0 : 1)
