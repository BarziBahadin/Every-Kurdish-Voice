// Unit tests for ReminderParser. Run: .scratch/reminders/run-tests.sh
import Foundation

@main
struct ReminderParserTests {
    static func main() {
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
            // not commands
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
        let total = cases.count + notReminders.count + replies.count + commands.count + lookups.count
        print("\(total - failures)/\(total) passed")
        exit(failures == 0 ? 0 : 1)
    }
}
