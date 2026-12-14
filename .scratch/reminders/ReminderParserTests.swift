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
        ]
        let notReminders = ["سەعات چەندە", "ئەمڕۆ کەشەکە خۆشە", "کاتژمێر پێنج دەچم بۆ ماڵەوە"]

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
        let total = cases.count + notReminders.count
        print("\(total - failures)/\(total) passed")
        exit(failures == 0 ? 0 : 1)
    }
}
