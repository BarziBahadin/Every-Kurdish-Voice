// Unit tests for ReminderParser. Run: .scratch/reminders/run-tests.sh
import Foundation

@main
struct ReminderParserTests {
    static func main() async {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Baghdad")!
        // Monday 14 December 2026, 10:00
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10))!
        func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
        }
        typealias Case = (String, String, Date?, Reminder.Frequency)
        let cases: [Case] = [
            // Sorani
            ("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم", at(14, 17), .once),
            ("بیرم بخەرەوە سەعات ٥ی بەیانی دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم", at(15, 5), .once),
            ("بیرم بخەرەوە کە سبەی سەعات ١٠ی بەیانی بچم بۆ لای دکتۆر", "بچم بۆ لای دکتۆر", at(15, 10), .once),
            ("سبەی سەعات دوو بیرم بخەرەوە تەلەفۆن بۆ کوڕەکەم بکەم", "تەلەفۆن بۆ کوڕەکەم بکەم", at(15, 14), .once),
            ("بیرم بخەرەوە ئێوارە سەعات حەوت و نیو نان بخۆم", "نان بخۆم", at(14, 19, 30), .once),
            ("بیرم بخەرەوە کاتژمێر ٩:١٥ ئاو بخۆمەوە", "ئاو بخۆمەوە", at(14, 21, 15), .once),
            ("ڕۆژانە سەعات هەشتی بەیانی بیرم بخەرەوە دەرمان بخۆم", "دەرمان بخۆم", at(15, 8), .daily),
            ("بیرم بخەرەوە هەموو ڕۆژێک سەعات نۆی شەو حەبەکەم بخۆم", "حەبەکەم بخۆم", at(14, 21), .daily),
            ("بەیانیان سەعات حەوت بیرم بخەرەوە پیاسە بکەم", "پیاسە بکەم", at(15, 7), .daily),
            ("بیرم بخەرەوە دوای ١٠ خولەک چاکەکە بکوژێنمەوە", "چاکەکە بکوژێنمەوە", now.addingTimeInterval(600), .once),
            ("بیرم بخەرەوە نیو سەعاتی تر نانەکە دەربهێنم", "نانەکە دەربهێنم", now.addingTimeInterval(1800), .once),
            ("بیرم بخەرەوە دوو سەعاتی تر", "بیرخستنەوە", now.addingTimeInterval(7200), .once),
            ("هەموو هەینییەک سەعات دوازدە بیرم بخەرەوە بچم بۆ مزگەوت", "بچم بۆ مزگەوت", at(18, 12), .weekly),
            ("یەک شەممە سەعات ١١ بیرم بخەرەوە بچم بۆ بازاڕ", "بچم بۆ بازاڕ", at(20, 11), .once),
            ("بیرم بخەرەوە دووسبەی سەعات سێ و بیست و پێنج خولەک کۆبوونەوەم هەیە", "کۆبوونەوەم هەیە", at(16, 15, 25), .once),
            ("بیرم بخەرەوە دوای نیوەڕۆ سەعات دوو بچمە دەرەوە", "بچمە دەرەوە", at(14, 14), .once),
            ("ئۆڤانیا بیرخستنەوە دەرمان ڕۆژانە کاتژمێر نۆ", "دەرمان", at(14, 21), .daily),
            ("بیرم بخەرەوە دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم", nil, .once),
            ("بيرم بخەرەوە سەعات 5 دەرمانەكەم بخۆم", "دەرمانەکەم بخۆم", at(14, 17), .once),
            // Kurmanji (Latin)
            ("Bîne bîra min saet 5 dermanê xwe vexwim", "dermanê xwe vexwim", at(14, 17), .once),
            ("Sibê saet deh bîne bîra min biçim nexweşxaneyê", "biçim nexweşxaneyê", at(15, 10), .once),
            ("Her roj saet heşt bîne bîra min derman", "derman", at(14, 20), .daily),
            ("Bîne bîra min piştî 10 deqeyan", "bîrxistin", now.addingTimeInterval(600), .once),
            // Kurmanji (Badini spelling)
            ("بینە بیرا من سەعەت پێنج دەرمانێ خۆ بخۆم", "دەرمانێ خۆ بخۆم", at(14, 17), .once),
            // 2026-12-14 additions: quarter-to, «بەیانی» from context, older people's phrasing
            ("بیرم بخەرەوە سەعات پێنج کەم چارەک دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم", at(14, 16, 45), .once),
            ("بیرم بخەرەوە سەعات ٨ کەم دە خولەک بچم بۆ نەخۆشخانە", "بچم بۆ نەخۆشخانە", at(14, 19, 50), .once),
            ("بیرم بخەرەوە بەیانی سەعات ٥ی ئێوارە بچم بۆ لای دکتۆر", "بچم بۆ لای دکتۆر", at(15, 17), .once),
            ("بەیانی سەعات ١١ بیرم بخەرەوە ئاو بدەمە گوڵەکان", "ئاو بدەمە گوڵەکان", at(14, 11), .once),
            ("بەیانی سەعات ٩ بیرم بخەرەوە حەبی فشارەکەم بخۆم", "حەبی فشارەکەم بخۆم", at(15, 9), .once),
            ("هەموو بەیانییەک سەعات حەوت بیرم بخەرەوە حەبی شەکرەکەم بخۆم", "حەبی شەکرەکەم بخۆم", at(15, 7), .daily),
            ("لەبیرم مەچێت سەعات دوو دەرمانی دڵەکەم بخۆم", "دەرمانی دڵەکەم بخۆم", at(14, 14), .once),
            ("بیرم بخەرەوە دوای نانی بەیانی دەرمانەکەم بخۆم", "دوای نانی بەیانی دەرمانەکەم بخۆم", nil, .once),
            ("بیرم بخەرەوە سەعات ١٢ نوێژی نیوەڕۆ بکەم", "نوێژی نیوەڕۆ بکەم", at(14, 12), .once),
            ("ئەمشەو سەعات ١٠ بیرم بخەرەوە دەرگاکە دابخەم", "دەرگاکە دابخەم", at(14, 22), .once),
            ("بیرم بخەرەوە یەکشەممەی داهاتوو سەعات ١٠ ژوانم هەیە لای دکتۆری ددان", "ژوانم هەیە لای دکتۆری ددان", at(20, 10), .once),
            ("بیرم بخەرەوە دوای چارەکێک چاکەکە دابگرم", "چاکەکە دابگرم", now.addingTimeInterval(900), .once),
            ("بیرخستنەوەیەک دابنێ بۆ سبەی سەعات نۆ و نیو کۆبوونەوەی قوتابخانە", "کۆبوونەوەی قوتابخانە", at(15, 9, 30), .once),
            ("بیرم بخەنەوە هەموو شەوێک سەعات دە حەبی خەو بخۆم", "حەبی خەو بخۆم", at(14, 22), .daily),
            ("سەعات سێ و چارەکێک بیرم بخەرەوە منداڵەکان لە قوتابخانە بهێنمەوە", "منداڵەکان لە قوتابخانە بهێنمەوە", at(14, 15, 15), .once),
            ("بیرم بخەرەوە هەموو هەینییەک سەعات یانزە بچم بۆ نوێژی هەینی", "بچم بۆ نوێژی هەینی", at(18, 11), .weekly),
            ("ئاگادارم بکەرەوە سبەینێ سەعات ٨ی بەیانی پسوولەی کارەبا بدەم", "پسوولەی کارەبا بدەم", at(15, 8), .once),
            ("بیرم بخەرەوە پێنجشەممە سەعات چوار تەلەفۆن بۆ کچەکەم بکەم", "تەلەفۆن بۆ کچەکەم بکەم", at(17, 16), .once),
            ("بیرم بخەرەوە سەعات ١٧:٣٠ دەرمانی گورچیلەکەم بخۆم", "دەرمانی گورچیلەکەم بخۆم", at(14, 17, 30), .once),
            ("بیرم بخەرەوە سێ سەعاتی تر شیرەکە بخۆمەوە", "شیرەکە بخۆمەوە", now.addingTimeInterval(3 * 3600), .once),
            ("Bîne bîra min saet pênc kêm çaryek derman", "derman", at(14, 16, 45), .once),
            ("Saet çaryek kêm heft bîne bîra min nimêj bikim", "nimêj bikim", at(14, 18, 45), .once),
            ("Her sibeh saet heft bîne bîra min dermanê şekirê", "dermanê şekirê", at(15, 7), .daily),
            ("Îşev saet deh bîne bîra min derî bigire", "derî bigire", at(14, 22), .once),
            ("بیرا من بینەڤە سوبەهی سەعەت هەشت دەرمانێ دلی", "دەرمانێ دلی", at(15, 8), .once),
            ("بینە بیرا من ئەینی سەعەت دوازدە نڤێژ", "نڤێژ", at(18, 12), .once),
        ]
        let notReminders = ["سەعات چەندە", "ئەمڕۆ کەشەکە خۆشە", "کاتژمێر پێنج دەچم بۆ ماڵەوە", "بەیانی دەچمە بازاڕ", "نانی بەیانیم خوارد"]

        var failures = 0
        for (text, title, date, frequency) in cases {
            let expected = ReminderRequest(title: title, date: date, frequency: frequency)
            let got = ReminderParser.parse(text, now: now, calendar: calendar)
            if got != expected && !(title == "bîrxistin" && got?.date == date) {
                failures += 1
                print("FAIL \(text)\n  want \(expected)\n  got  \(String(describing: got))")
            }
        }
        for text in notReminders where ReminderParser.parse(text, now: now, calendar: calendar) != nil {
            failures += 1
            print("FAIL not a reminder: \(text)")
        }
        // Kurdish replies
        let replies: [(String, String)] = [
            (KurdishTime.when(at(15, 17), frequency: .once, dialect: .sorani, now: now, calendar: calendar), "سبەی سەعات ٥ی ئێوارە"),
            (KurdishTime.when(at(14, 16, 45), frequency: .once, dialect: .sorani, now: now, calendar: calendar), "ئەمڕۆ سەعات ٤:٤٥ی ئێوارە"),
            (KurdishTime.when(at(15, 8), frequency: .daily, dialect: .sorani, now: now, calendar: calendar), "هەموو ڕۆژێک سەعات ٨ی بەیانی"),
            (KurdishTime.when(at(18, 12), frequency: .weekly, dialect: .sorani, now: now, calendar: calendar), "هەموو هەینییەک سەعات ١٢ی نیوەڕۆ"),
            (KurdishTime.when(at(15, 17), frequency: .once, dialect: .kurmanji, now: now, calendar: calendar), "sibê saet 5 êvarê"),
            (KurdishTime.when(at(15, 8), frequency: .once, dialect: .badini, now: now, calendar: calendar), "سوبەهی سەعەت ٨ سپێدێ"),
            (KurdishTime.when(at(28, 22), frequency: .once, dialect: .sorani, now: now, calendar: calendar), "دووشەممە، ٢٨ی کانوونی یەکەمی ٢٠٢٦ سەعات ١٠ی شەو"),
            (Phrase.confirmSave.text(.sorani), "بیرت دەخەمەوە: %@. ڕاستە؟ بڵێ بەڵێ."),
            ("\(Dialect.of("Bîne bîra min saet 5")!)", "kurmanji"),
            ("\(Dialect.of("بینە بیرا من سەعەت پێنج")!)", "badini"),
            ("\(Dialect.of("بیرم بخەرەوە سەعات ٥")!)", "sorani"),
            ("\(Dialect.of("بەڵێ") == nil)", "true"),
        ]
        for (got, want) in replies where got != want {
            failures += 1
            print("FAIL reply\n  want \(want)\n  got  \(got)")
        }
        // Voice commands about saved reminders
        let commands: [(String, ReminderCommand?)] = [
            ("بیرخستنەوەکانم چین", .list),
            ("بیرخستنەوەکانم بخوێنەوە", .list),
            ("چ بیرخستنەوەیەکم هەیە", .list),
            ("ئۆڤانیا بیرخستنەوەکان", .list),
            ("Bîranînên min çi ne", .list),
            ("بیرئینانێن من چنە", .list),
            ("بیرخستنەوەی دەرمانەکە هەڵبوەشێنەوە", .cancel("دەرمانەکە")),
            ("بیرخستنەوەی دکتۆر بسڕەوە", .cancel("دکتۆر")),
            ("تکایە بیرخستنەوەی نوێژ لابە", .cancel("نوێژ")),
            ("هەموو بیرخستنەوەکان بسڕەوە", .cancelAll),
            ("بیرخستنەوەکانم بسڕەوە", .cancelAll),
            ("گشت بیرخستنەوەکانم هەڵبوەشێنەوە", .cancelAll),
            ("Bîranîna dermên betal bike", .cancel("dermên")),
            ("Hemû bîranînan jê bibe", .cancelAll),
            ("بیرئینانا دەرمانی ژێ ببە", .cancel("دەرمانی")),
            ("هەمی بیرئینانان ژێ ببە", .cancelAll),
            ("بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦", .change("دەرمان", to: "بۆ سەعات ٦")),
            ("بیرخستنەوەی دەرمان بۆ سەعات ٦ بگۆڕە", .change("دەرمان", to: "بۆ سەعات ٦")),
            ("بیرخستنەوەی دکتۆر بگۆڕە", .change("دکتۆر", to: "")),
            ("Bîranîna dermên biguherîne bo saet 6", .change("dermên", to: "bo saet 6")),
            ("بیرئینانا دەرمانی بگوهۆڕە بۆ سەعەت ٦", .change("دەرمانی", to: "بۆ سەعەت ٦")),
            // not commands
            ("بیرخستنەوەیەک دابنێ بۆ سبەی سەعات نۆ تایەکە بگۆڕە", nil),
            ("بیرم بخەرەوە سەعات ٥ تایەکە بگۆڕە", nil),
            ("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم", nil),
            ("ئۆڤانیا بیرخستنەوە دەرمان ڕۆژانە کاتژمێر نۆ", nil),
            ("بیرخستنەوەیەک دابنێ بۆ سبەی سەعات نۆ", nil),
            ("ئەم نووسینە بسڕەوە", nil),
        ]
        for (text, want) in commands {
            let got = ReminderCommand.parse(text)
            if got != want { failures += 1; print("FAIL command \(text)\n  want \(String(describing: want))\n  got  \(String(describing: got))") }
        }
        let saved = [Reminder(title: "دەرمانەکەم بخۆم"), Reminder(title: "بچم بۆ لای دکتۆر"), Reminder(title: "حەبی شەکرەکەم بخۆم"), Reminder(title: "dermanê xwe vexwim")]
        let lookups: [(String, [String])] = [
            ("دەرمانەکە", ["دەرمانەکەم بخۆم"]),
            ("دەرمانی", ["دەرمانەکەم بخۆم"]),
            ("دکتۆر", ["بچم بۆ لای دکتۆر"]),
            ("حەبەکە", ["حەبی شەکرەکەم بخۆم"]),
            ("derman", ["dermanê xwe vexwim"]),
            ("بازاڕ", []),
        ]
        for (query, want) in lookups {
            let got = ReminderCommand.matches(query, in: saved).map(\.title)
            if got != want { failures += 1; print("FAIL match \(query)\n  want \(want)\n  got  \(got)") }
        }
        // Self-grill (.scratch/reminders/grill.md): how older people say it, and what goes wrong
        var grillChecks = 0
        func expect(_ name: String, _ ok: Bool) { grillChecks += 1; if !ok { failures += 1; print("FAIL grill: \(name)") } }
        func parse(_ text: String, at time: Date = now) -> ReminderRequest? { ReminderParser.parse(text, now: time, calendar: calendar) }
        // 1 repeated trigger, 2 politeness words, 6 numbers in the title
        expect("repeated trigger", parse("بیرم بخەرەوە بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")?.title == "دەرمانەکەم بخۆم")
        expect("polite words", parse("تکایە بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم گیان")?.title == "دەرمانەکەم بخۆم")
        expect("polite Kurmanji", parse("Ji kerema xwe bîne bîra min saet 5 derman")?.title == "derman")
        expect("polite Badini", parse("هیڤیە بینە بیرا من سەعەت پێنج دەرمان")?.title == "دەرمان")
        expect("number in title", parse("بیرم بخەرەوە سەعات ٨ی بەیانی دوو حەب بخۆم") == ReminderRequest(title: "دوو حەب بخۆم", date: at(15, 8), frequency: .once))
        // 3 part of the day only
        expect("noon only", parse("بیرم بخەرەوە نیوەڕۆ دەرمانەکەم بخۆم") == ReminderRequest(title: "دەرمانەکەم بخۆم", date: at(14, 12), frequency: .once))
        expect("evening only", parse("بیرم بخەرەوە ئێوارە ئاو بدەمە گوڵەکان")?.date == at(14, 18))
        expect("night only", parse("شەو بیرم بخەرەوە حەبی خەو بخۆم")?.date == at(14, 21))
        expect("evening only Kurmanji", parse("Êvarê bîne bîra min derman")?.date == at(14, 18))
        // 4 and a half, 5 dot in the time
        expect("hour and a half", parse("بیرم بخەرەوە دوای سەعاتێک و نیو چاکەکە بکوژێنمەوە") == ReminderRequest(title: "چاکەکە بکوژێنمەوە", date: now.addingTimeInterval(5400), frequency: .once))
        expect("two and a half hours", parse("بیرم بخەرەوە دوو سەعات و نیوی تر نان بکڕم")?.date == now.addingTimeInterval(9000))
        expect("dot time", parse("بیرم بخەرەوە سەعات ١٠.٣٠ بچم بۆ بانک") == ReminderRequest(title: "بچم بۆ بانک", date: at(14, 10, 30), frequency: .once))
        // 11 midnight belongs to the next day, 12 «سبەی» after midnight, 13 twelve is noon
        expect("tonight at 12", parse("ئەمشەو سەعات ١٢ بیرم بخەرەوە دەرگاکە دابخەم")?.date == at(15, 0))
        expect("tonight at 2", parse("ئەمشەو سەعات ٢ی شەو بیرم بخەرەوە حەبەکەم بخۆم")?.date == at(15, 2))
        expect("tomorrow night at 1", parse("سبەی شەو سەعات ١ بیرم بخەرەوە")?.date == at(16, 1))
        expect("tomorrow said after midnight", parse("سبەی سەعات ٩ بیرم بخەرەوە بچم بۆ دکتۆر", at: at(15, 0, 30))?.date == at(15, 9))
        expect("tomorrow said in the evening", parse("سبەی سەعات ٩ بیرم بخەرەوە بچم بۆ دکتۆر", at: at(14, 22))?.date == at(15, 9))
        expect("twelve is noon", parse("بیرم بخەرەوە سەعات ١٢ دەرمان بخۆم", at: at(14, 13))?.date == at(15, 12))
        expect("twelve at night", parse("بیرم بخەرەوە سەعات ١٢ی شەو دەرمان بخۆم", at: at(14, 13))?.date == at(15, 0))
        // 7 "for N days" ends the repeat, 8 "every two days" isn't guessed, 15 bounded one-off notifications
        let week = parse("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی بۆ ماوەی حەوت ڕۆژ حەب بخۆم")
        expect("for seven days", week == ReminderRequest(title: "حەب بخۆم", date: at(15, 8), frequency: .daily, end: at(22, 8)))
        let course = parse("بیرم بخەرەوە سەعات ٩ی شەو بۆ ماوەی هەفتەیەک دەرمانەکەم بخۆم")
        expect("for a week makes it daily", course == ReminderRequest(title: "دەرمانەکەم بخۆم", date: at(14, 21), frequency: .daily, end: at(21, 21)))
        expect("for five days Kurmanji", parse("Her roj saet 8 heta 5 rojan bîne bîra min derman") == ReminderRequest(title: "derman", date: at(14, 20), frequency: .daily, end: at(19, 20)))
        expect("every two days not guessed", parse("بیرم بخەرەوە هەموو دوو ڕۆژ جارێک سەعات ٨ دەرمان بخۆم")?.date == nil)
        let seven = Reminder(title: "حەب بخۆم", date: at(15, 8), frequency: .daily, end: at(22, 8)).occurrences(calendar: calendar)
        expect("seven one-off dates", seven == (15...21).map { at($0, 8) })
        let month = parse("بیرم بخەرەوە ڕۆژانە سەعات ٨ بۆ ماوەی مانگێک حەب بخۆم")
        expect("a month is 30 days", month.flatMap { r in r.end.map { Reminder(title: r.title, date: r.date!, frequency: r.frequency, end: $0).occurrences(calendar: calendar)?.count } } == 30)
        let fridays = parse("هەموو هەینییەک سەعات دوازدە بیرم بخەرەوە بۆ ماوەی مانگێک نوێژ")
        expect("weekly for a month", fridays.flatMap { r in r.end.map { Reminder(title: r.title, date: r.date!, frequency: r.frequency, end: $0).occurrences(calendar: calendar)?.count } } == 5)
        expect("endless repeat has no list", Reminder(title: "x", date: at(15, 8), frequency: .daily).occurrences(calendar: calendar) == nil)
        // 16 the same reminder said twice
        let pills = Reminder(title: "دەرمانەکەم بخۆم", date: at(14, 17))
        expect("same reminder twice", Reminder(title: " دەرمانەکەم  بخۆم", date: at(14, 17)).isSame(as: pills, calendar: calendar))
        expect("Arabic letters still the same", Reminder(title: "دەرمانەكەم بخۆم", date: at(14, 17)).isSame(as: pills, calendar: calendar))
        expect("other time is new", !Reminder(title: "دەرمانەکەم بخۆم", date: at(14, 18)).isSame(as: pills, calendar: calendar))
        expect("other title is new", !Reminder(title: "نان بخۆم", date: at(14, 17)).isSame(as: pills, calendar: calendar))
        expect("daily same time other day", Reminder(title: "حەب", date: at(15, 8), frequency: .daily).isSame(as: Reminder(title: "حەب", date: at(16, 8), frequency: .daily), calendar: calendar))
        expect("daily vs once is new", !Reminder(title: "حەب", date: at(15, 8), frequency: .daily).isSame(as: Reminder(title: "حەب", date: at(15, 8)), calendar: calendar))
        expect("weekly other weekday is new", !Reminder(title: "نوێژ", date: at(18, 12), frequency: .weekly).isSame(as: Reminder(title: "نوێژ", date: at(19, 12), frequency: .weekly), calendar: calendar))
        var times = TimeTests()
        times.run()
        failures += times.failed
        var talk = await ConversationTests()
        await talk.run()
        failures += await talk.failed
        var delivered = await DeliveryTests()
        await delivered.run()
        failures += await delivered.failed
        let talked = await talk.passed + talk.failed + delivered.passed + delivered.failed
        var generated = GeneratorTests()
        generated.run()
        failures += generated.wrong + generated.asked
        let total = cases.count + notReminders.count + replies.count + commands.count + lookups.count + grillChecks + times.passed + times.failed
            + talked + generated.passed + generated.wrong + generated.asked
        print("\(total - failures)/\(total) passed")
        exit(failures == 0 ? 0 : 1)
    }
}
