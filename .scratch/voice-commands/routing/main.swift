// Which code gets a sentence: the fixed commands, or the older calling, reminder and answer code. Kurdish only.
import Foundation
var failed = 0, passed = 0
func check(_ ok: Bool, _ what: String) { if ok { passed += 1 } else { failed += 1; print("FAIL \(what)") } }
let matcher = CommandMatcher(specs: VoiceCommandCatalog.all)
func commandsFirst(_ s: String) -> Bool { Routing.commandsFirst(s, matcher.match(s), waiting: false) }

for spec in VoiceCommandCatalog.all where spec.id != nil {
    var ran = ""
    if case .run(let m) = matcher.match(spec.title) { ran = m.spec.id?.rawValue ?? m.spec.canonical ?? "" }
    check(commandsFirst(spec.title) && ran == spec.id!.rawValue, "command \(spec.id!.rawValue) «\(spec.title)» ran «\(ran)»")
}
// The sentences in docs/user-guide.md, with the words that stay free.
for (s, id, rest) in [("بە کوڕەکەم بڵێ من باشم", VoiceCommandID.sendFine, "کوڕەکەم"), ("تایمەر بۆ ١٠ خولەک دابنێ", .setTimer, "١٠ خولەک"),
                      ("نزیکترین دەرمانخانە لە کوێیە", .nearPharmacy, ""), ("پاشگەز بەرەوە", .undo, ""), ("تێبینی بنووسە تاقیکردنەوە", .writeNote, "تاقیکردنەوە")] {
    if case .run(let m) = matcher.match(s) { check(m.spec.id == id && (rest.isEmpty || m.rest.contains(rest)), "«\(s)» ran \(m.spec.title) rest «\(m.rest)»") }
    else { check(false, "«\(s)» did not run") }
}
for s in ["پەیوەندی بە دایکم بکە", "بانگی دایکم بکە", "پەیوەندی بە ئەحمەد بکە", "یارمەتی", "فریام بکەون", "پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە",
          "سەعات چەندە؟", "ئەمڕۆ چەندە؟", "بانگی ئێوارە کەیە؟", "بیرم بخەرەوە سبەی تەلەفۆن بۆ دایکم بکەم",
          "بیرم بخەرەوە سەعات پێنج دەرمانەکەم بخۆم", "بیرم بخەرەوە کامێراکە بکەمەوە", "بیرخستنەوەکانم پیشان بدە",
          "telefonî diya min bike", "Bîne bîra min saet 5 dermanê xwe vexwim",
          "دوێنێ لەگەڵ هاوڕێکانم چووین بۆ بازاڕ و هەندێک میوەمان کڕی", "هەوا زۆر سارد بوو و باران دەباری"] {
    check(!commandsFirst(s), "older code «\(s)» got \(matcher.match(s))")
}
// «WhatsApp» opens the app; it is a call only when someone is to be called (2026-12-22).
for s in ["واتساپ بکەرەوە", "واتساپم بۆ بکەرەوە", "WhatsAppê veke", "واتساپێ ڤەکە"] {
    if case .run(let m) = matcher.match(s) { check(commandsFirst(s) && m.spec.id == .openWhatsApp, "opens WhatsApp «\(s)»") } else { check(false, "opens WhatsApp «\(s)»") }
}
// The older code never takes these, even when no command matched.
for s in ["دەمەوێت بچمە ناو واتساپ", "li WhatsAppê binêre"] { check(!CallMatcher.isCall(s) && !QuickAnswer.knows(s), "no call «\(s)»") }
for s in ["پەیوەندی بە کوڕەکەم بکە لە واتساپ", "bi WhatsAppê telefonî kurê min bike"] { check(!commandsFirst(s) && Routing.callingFirst(s, callWaiting: false), "calls on WhatsApp «\(s)»") }
// "Remind me" straight before a question asks for something the app knows: a command that fits goes first.
let today = VoiceCommandCatalog.all.first { $0.id == .today }!, asked = CommandResult.run(CommandMatch(spec: today, rest: "", score: 1))
for s in ["بیرم بخەرەوە چی لە لیستەکەمدایە", "بیرم بخەرەوە سبەی چیم هەیە", "bîne bîra min çi di lîsteya min de heye"] {
    check(Routing.commandsFirst(s, asked, waiting: false), "a question, not a reminder «\(s)»")
}
for s in ["بیرم بخەرەوە سەعات پێنج بپرسم چی دەوێت", "بیرم بخەرەوە دەرمانەکەم بخۆم", "بیرم بخەرەوە سبەی سەعات ٩ چی بکڕم"] {
    check(!Routing.commandsFirst(s, asked, waiting: false), "still a reminder «\(s)»")
}
// While a call or reminder question waits: answers stay with it, a clear new command gets through.
for (s, want) in [("بەڵێ", false), ("نەخێر", false), ("بەڵێ پەیوەندی بکە", false), ("کوڕەکەم", false), ("یەکەم", false),
                  ("سبەی سەعات نۆی بەیانی", false), ("ڕۆژانە", false), ("ناو دەرمان", false), ("erê", false), ("یارمەتی", false),
                  ("تایمەر بۆ ١٠ خولەک دابنێ", true), ("کامێرا بکەرەوە", true)] {
    check(Routing.commandsFirst(s, matcher.match(s), waiting: false, otherQuestion: true) == want, "other question open: «\(s)» want \(want)")
}
// Help goes to Calling before commands, reminders and answers, also while any other question is open.
for s in ["یارمەتیم بکە", "هاریکاریا من بکە", "Alîkarî lazim e", "فریام کەون باش نیم", "کەوتووم", "ez ketim", "ambulans", "ئیسعاف بانگ بکە",
          "سەعات پێنجە یارمەتیم بدە", "فریام کەون دەرمانەکەم زۆر خوارد", "بە کوڕەکەم بڵێ یارمەتیم بدە"] {
    check(Routing.callingFirst(s, callWaiting: false), "Help to calling: «\(s)»")
    for (waiting, other) in [(false, false), (true, false), (false, true)] {
        check(!Routing.commandsFirst(s, matcher.match(s), waiting: waiting, otherQuestion: other), "Help before commands: «\(s)» \(waiting) \(other)")
    }
}
// No command's name is taken for Help, except the Help request itself.
for spec in VoiceCommandCatalog.all { check(CallMatcher.asksForHelp(spec.title) == (spec.title == "یارمەتیم بدە"), "title is Help? «\(spec.title)»") }
check(!CallMatcher.asksForHelp("یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم"), "help me call my son is a call")
// Medicine questions and deleting health notes, with the real matcher. The file is in a temporary folder.
let folder = FileManager.default.temporaryDirectory.appending(path: "ekv-routing-\(UUID())")
let app = VoiceCommands(match: { matcher.match($0) }, directory: folder, opener: { _ in false },
                        device: .init(unlocked: { true }, wouldAsk: { _ in false }, allowCamera: { false }, locate: { .failed }, schedule: { _, _, _ in .failed },
                                      cancelAlarm: { _ in }, cancelAllAlarms: { true }, isRinging: { _ in false }, contacts: { nil }, battery: { nil },
                                      online: { false }, freeSpace: { nil }))
@MainActor func say(_ s: String) async {
    let found = await app.find(s)
    if Routing.commandsFirst(s, found, waiting: app.waiting) { _ = await app.receive(s, found: found, context: .init()) }
}
for s in ["دەرمانم خوارد؟", "دەرمانم خوارد", "دەرمانەکەم خوارد", "ئایا دەرمانم خوارد", "ئایا دەرمانەکەم خوارد", "دەرمانم خوارد یان نا", "ئەرێ دەرمانم خوارد", "حەبەکەم خوارد",
          "gelo min dermanê xwe xwar", "ma min dermanê xwe xwar", "min derman xwar", "min niha dermanê xwe xwar"] {
    await say(s)
    check(app.healthRecords.isEmpty, "no dose without a yes: «\(s)» \(app.message)")
    app.clear()
}
for s in ["ئێستا دەرمانم خوارد", "ئێستا دەرمانەکەم خوارد"] {
    await say(s); check(app.healthRecords.count == 1, "logged at once: «\(s)» \(app.message)")
    _ = app.deleteAll()
}
await say("دەرمانەکەم خوارد"); await say("بەڵێ"); check(app.healthRecords.map(\.kind) == [.medicine], "a yes logs it: \(app.message)")
for s in ["دەرمانەکەم بسڕەوە", "تۆماری دەرمانەکەم بسڕەوە", "سڕینەوەی تۆماری دەرمان", "دەرمانەکەم بسرەوە", "tomara dermanê min jê bibe"] {
    await say(s); check(app.confirming, "delete one: «\(s)» \(app.message)"); app.clear()
}
for s in ["لیستەکەم بسڕەوە", "دوایین تێبینی بسڕەوە", "شەکر لە لیستەکەم بسڕەوە", "بیرخستنەوەی دەرمان بسڕەوە"] {
    if case .run(let m) = await app.find(s) { check(m.spec.title != "سڕینەوەی تۆمار", "not a health note: «\(s)»") }
}
try? FileManager.default.removeItem(at: folder)

// The hint: a request nothing understood gets one, ordinary dictation never does.
for s in ["تەلەڤیزیۆنەکە بکەرەوە", "دەرگاکە دابخە", "گۆرانییەکی خۆش لێ بدە", "ڕادیۆکە بوەستێنە", "تکایە هەواڵەکانم بۆ بخوێنەوە", "دەتوانیت گۆرانی بڵێیت",
          "فیلمێکم بۆ بدۆزەرەوە", "پیشانم بدە چۆن بیکەم", "نرخی زێڕم پێم بڵێ", "پەنجەرەکە ڤەکە", "Televîzyonê veke", "Ji kerema xwe stranekê bêje", "Muzîkê vêxe", "Tu dikarî stranekê bibêjî"] {
    check(Routing.looksLikeRequest(s), "hint for «\(s)»")
}
let ordinary = ["ئەمڕۆ لەگەڵ براکەم چووین بۆ بازاڕ و نانمان خوارد", "دوێنێ باران زۆر باری و کەس نەچووە دەرەوە", "ئەو وێنەیەم زۆر پێ جوانە", "ئاوەکە زۆر ساردە",
                "هەوا زۆر سارد بوو و باران دەباری", "دوێنێ لەگەڵ هاوڕێکانم چووین بۆ بازاڕ", "من ئەمڕۆ زۆر ماندووم", "کچەکەم هەفتەی داهاتوو دێتەوە", "چۆنی دایە گیان", "سوپاس بۆ خوا باشم",
                "دایکم گوتی دەرگاکە دابخە", "باوکم دەڵێت ڕادیۆکە بکوژێنەوە", "سڵاو لە هەمووان بکە", "کوڕەکەم دەرگاکەی کردەوە", "دەمەوێت سبەی بچم بۆ لای دکتۆر", "نانەکە لە فڕنەکەدایە",
                "تەلەفۆنەکەم لە ماڵەوە بەجێهێشت", "ساڵی پار باخچەکەمان زۆر سەوز بوو", "نەوەکانم هەموو ڕۆژێک یاری دەکەن", "ئێمە لە گوندێکی بچووک گەورە بووین", "بەیانیان چا و پەنیر دەخۆم",
                "دەبێت دەرگاکە بکەینەوە بۆ ئەوەی هەوا بێت", "مامۆستاکە وتی کتێبەکە بخوێنەوە", "هاوسێکەمان مێوانی زۆر بوو", "بەڵێ", "نەخێر", "سبەی",
                "Ez îro bi birayê xwe re çûm bazarê", "Hewa pir sar bû", "Diya min got derî veke", "Zarok li baxçe dilîzin", "Em ê sibê herin gund", ""]
for s in ordinary { check(!Routing.looksLikeRequest(s), "no hint for «\(s)»") }
check(ordinary.count >= 30, "enough ordinary sentences")
print("the matcher alone takes", ordinary.filter { if case .none = matcher.match($0) { false } else { true } })

// Home cancels every kind of open question: a later «بەڵێ» does nothing and nothing stays on the screen.
final class Saved: @unchecked Sendable { var count = 0 }
await Task { @MainActor in
    var opened: [String] = []
    let saved = Saved()
    let calling = Calling()
    calling.book = FamilyBook()
    calling.book.link(Person(name: "دایکم", phone: "0750777"), as: .mother)
    calling.book.link(Person(name: "ئارام", phone: "0750111"), as: .son)
    calling.book.link(Person(name: "ئازاد", phone: "0750112"), as: .son)
    calling.opener = { url, done in opened.append(url.absoluteString); done(true) }
    calling.unlocked = { true }
    let reminders = Reminders(notifications: .init(allow: { true }, pending: { [] }, add: { _ in saved.count += 1 }, remove: { _ in }, removeShown: {}), unlocked: { true })
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let commands = VoiceCommands(match: { matcher.match($0) }, directory: folder, opener: { opened.append($0.absoluteString); return true },
                                 device: .init(unlocked: { true }, wouldAsk: { _ in false }, allowCamera: { false }, locate: { .failed }, schedule: { _, _, _ in .failed }, cancelAlarm: { _ in }, cancelAllAlarms: { true },
                                               isRinging: { _ in false }, contacts: { [] }, battery: { nil }, online: { false }, freeSpace: { nil }))
    let context = VoiceCommands.Context(book: calling.book, lastDialled: "0750777")
    for request in ["پەیوەندی بە دایکم بکە", "پەیوەندی بە کوڕەکەم بکە", "یارمەتی", "بیرم بخەرەوە سەعات ٩ دەرمان بخۆم", "دووبارە پەیوەندی بکەرەوە"] {
        if commandsFirst(request) { _ = await commands.receive(request, context: context) }
        else if Routing.callingFirst(request, callWaiting: false) { _ = await calling.receive(request) }
        else { await reminders.receive(request) }
        check(calling.waiting || reminders.waiting || commands.waiting, "«\(request)» asks something")
        VoiceCommands.cancelQuestions(calling, reminders, commands)
        check(!calling.waiting && !reminders.waiting && !commands.waiting && calling.message.isEmpty && reminders.message.isEmpty && reminders.draft == nil, "Home cancels «\(request)»")
        for yes in ["بەڵێ", "یەکەم"] {
            _ = await commands.receive(yes, context: context); _ = await calling.receive(yes); await reminders.receive(yes)
            calling.placeCall()
        }
        check(opened.isEmpty && saved.count == 0, "«بەڵێ» after Home does nothing: «\(request)» \(opened)")
    }
    // «بەڵێ» was said, then Home while the reply is spoken: the call is not dialled.
    _ = await calling.receive("پەیوەندی بە دایکم بکە"); _ = await calling.receive("بەڵێ")
    VoiceCommands.cancelQuestions(calling, reminders, commands); calling.placeCall()
    check(opened.isEmpty, "Home before dialling")
}.value
// MARK: «ئەمە ڕاستە» and a saved correction (`ReviewedText`): the text on the result screen is a new request.
await Task { @MainActor in
    /// The app's real parts, asked in the order of `DictationSession.handle`.
    @MainActor final class Screen {
        var opened: [String] = [], saved = Saved(), alarms = 0, runs = 0, told: String?, reviewed = ReviewedText()
        let calling = Calling(), reminders: Reminders, commands: VoiceCommands
        init() {
            let saved = saved
            reminders = Reminders(notifications: .init(allow: { true }, pending: { [] }, add: { _ in saved.count += 1 }, remove: { _ in }, removeShown: {}), unlocked: { true })
            var alarm: () -> Void = {}
            commands = VoiceCommands(match: { matcher.match($0) }, directory: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString), opener: { _ in true },
                                     device: .init(unlocked: { true }, wouldAsk: { _ in false }, allowCamera: { false }, locate: { .failed }, schedule: { _, _, _ in alarm(); return .done }, cancelAlarm: { _ in }, cancelAllAlarms: { true },
                                                   isRinging: { _ in false }, contacts: { [] }, battery: { nil }, online: { false }, freeSpace: { nil }))
            alarm = { [unowned self] in alarms += 1 }
            calling.book = FamilyBook()
            calling.book.link(Person(name: "دایکم", phone: "0750777"), as: .mother)
            calling.unlocked = { true }
            calling.interfaceIsKurmanji = { false }
        }
        /// What a recording does; `confirmed` is the button or a saved correction.
        func hear(_ said: String, confirmed: Bool = false) async {
            runs += 1
            reviewed.run(said)
            var text = confirmed ? Routing.asWritten(said, matcher.match(said)) : SpokenTime.repair(said)
            let found = await commands.find(text)
            if Routing.commandsFirst(text, found, waiting: commands.waiting, otherQuestion: calling.waiting || reminders.waiting) {
                let outcome = await commands.receive(text, found: found, context: .init(book: calling.book))
                if case .reroute(let sentence) = outcome { text = sentence } else if outcome != .notMine {
                    if Routing.leavesSomething(found), !commands.waiting { reviewed.keep(commands.message) }
                    if !commands.choices.isEmpty { reviewed.answered = false }
                    return
                }
            }
            if Routing.callingFirst(text, callWaiting: calling.waiting), await calling.receive(text) { return }
            await reminders.receive(text)
            if reminders.waiting || !reminders.message.isEmpty || reminders.draft != nil { return }
            reviewed.answered = QuickAnswer.knows(text)
        }
        /// What the button or Save does.
        @discardableResult func confirm(_ text: String) async -> ReviewedText.Step {
            let step = reviewed.step(text)
            if step == .run {
                VoiceCommands.cancelQuestions(calling, reminders, commands)
                told = reviewed.takeEarlier()
                await hear(text, confirmed: true)
                reviewed.answered = true
            }
            return step
        }
        var asking: Bool { calling.waiting || reminders.waiting || commands.waiting }
    }
    let plain = "هەوا زۆر سارد بوو و باران دەباری"

    var s = Screen()
    await s.hear("تایمەرم زۆر جوانە"); let before = s.alarms
    await s.confirm("تایمەر بۆ ١٠ خولەک دابنێ")
    check(before == 0 && s.alarms == 1, "a corrected command runs: \(s.alarms)")
    check(await s.confirm("تایمەر بۆ ١٠ خولەک دابنێ") == .sayAgain && s.alarms == 1, "a second tap doesn't run it again")

    s = Screen()
    await s.hear(plain)
    check(s.reviewed.offers(plain, waiting: false), "the button is there for text the app didn't act on")
    await s.confirm("بیرم بخەرەوە سەعات ٩ دەرمان بخۆم")
    check(s.reminders.confirming && s.saved.count == 0, "a corrected reminder asks first")

    s = Screen()
    await s.hear(plain); await s.confirm("پەیوەندی بە دایکم بکە")
    check(s.calling.pending?.phone == "0750777" && s.calling.outgoing == nil, "a corrected call asks first")
    check(!s.reviewed.offers("پەیوەندی بە دایکم بکە", waiting: false), "no button once the app understood")
    check(await s.confirm("پەیوەندی بە دایکم بکە ") == .sayAgain && s.calling.confirming && s.calling.outgoing == nil, "the button is never the «بەڵێ»")

    s = Screen()
    await s.hear("یارمەتی"); await s.confirm("فریام بکەون")
    check(s.calling.askingHelp && s.calling.confirming && s.calling.outgoing == nil, "corrected Help asks again: it is not Help said twice")

    s = Screen()
    await s.hear(plain)
    check(await s.confirm(plain) == .run && !s.asking && s.calling.message.isEmpty && s.reminders.message.isEmpty, "plain dictation does nothing else")
    check(!s.reviewed.offers(plain, waiting: false), "confirmed dictation is finished")
    check(await s.confirm(plain) == .sayAgain && s.runs == 2, "and doesn't run a third time")

    for open in ["پەیوەندی بە دایکم بکە", "یارمەتی", "بیرم بخەرەوە سەعات ٩ دەرمان بخۆم", "بە دایکم بڵێ من باشم"] {
        s = Screen()
        await s.hear(open)
        check(s.asking, "«\(open)» asks")
        await s.confirm("بەڵێ")
        check(!s.asking && s.calling.outgoing == nil && s.saved.count == 0, "a corrected «بەڵێ» doesn't answer «\(open)»")
        s = Screen()
        await s.hear(open); await s.confirm("پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە")
        check(s.calling.pending?.phone != "0750777" && s.calling.confirming && !s.reminders.waiting && !s.commands.waiting, "the correction replaces the question of «\(open)»")
    }

    // The misheard sentence already wrote a note: the correction runs, and the app can say what it did before.
    s = Screen()
    let wrong = "تێبینی بنووسە نان", right = "تێبینی بنووسە نانی گەرم"
    await s.hear(wrong); let reply = s.commands.message
    check(await s.confirm(wrong) == .sayAgain && !reply.isEmpty, "a note is written once")
    check(await s.confirm(right) == .run && s.told == reply && s.commands.message != reply, "told what was done before")
    check(await s.confirm(wrong) == .done(reply), "going back to the old text doesn't do it twice")

    // Someone types a correction; a wake command arrives and takes the screen. The correction still belongs to its own text.
    var review = Review()
    review.follow(wrong); review.correct("تێبینی بنووسە نان.")
    check(review.displayed(wrong) == "تێبینی بنووسە نان." && review.displayed("سەعات چەندە") == "سەعات چەندە", "a correction belongs to one text")
    review.follow(wrong)
    check(review.displayed(wrong) == "تێبینی بنووسە نان.", "the same text keeps it")
    review.follow("سەعات چەندە")
    check(review.displayed("سەعات چەندە") == "سەعات چەندە", "another text starts fresh")
    s = Screen()
    await s.hear(wrong); let typing = s.reviewed, noted = s.commands.message
    s.reviewed = ReviewedText(); await s.hear("سەعات چەندە")
    s.reviewed = typing
    check(await s.confirm(right) == .run && s.told == noted, "after a wake command, still told what the first text did")

    // Only spacing or keyboard letters changed: the same text. Joined words, ":" and "?" are real corrections.
    var text = ReviewedText()
    text.run("دایكم  هات،باش بوو")
    check(text.step("دایکم هات، باش بوو ") == .sayAgain, "same words")
    for (a, b) in [("دەخولەک", "دە خولەک"), ("سەعات 530", "سەعات 5:30"), ("دەرمانەکەم خوارد", "دەرمانەکەم خوارد؟")] {
        text.run(a); check(text.step(b) == .run, "«\(b)» corrects «\(a)»")
    }
    text.run(plain); text.answered = false
    check(text.offers(plain, waiting: false) && !text.offers(plain, waiting: true) && text.offers("سەعات چەندە", waiting: true), "no button while its own choices are shown")
}.value
// Typed text that is already a request stays exactly as typed; what is still misheard is repaired.
for s in ["بیرم بخەرەوە سەعات ٥، دەرمانەکەم بخۆم", "تایمەر بۆ ١٠ خولەک دابنێ", "بیرخستنەوەکانم پیشان بدە", "دە خولەک چاوەڕێم کرد"] {
    check(Routing.asWritten(s, matcher.match(s)) == s, "as typed «\(s)» → «\(Routing.asWritten(s, matcher.match(s)))»")
}
check(ReminderParser.parse(Routing.asWritten("بیرم پخەرەوە دەدەقەیتر نانی گەرم بخۆم", .none))?.date != nil, "one word corrected, the rest still misheard")
print("routing passed \(passed), failed \(failed)"); exit(failed == 0 ? 0 : 1)
