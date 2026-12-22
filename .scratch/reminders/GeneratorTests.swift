// Builds thousands of Sorani and Kurmanji sentences from known hours, minutes, days and dates, and compares what the
// parser reads with the number the sentence was built from. The words are written out here, not taken from the app.
// Reading the wrong time fails. Asking (no date) also fails, except where the sentence really is unclear.
import Foundation

struct GeneratorTests {
    let base = TimeTests()
    var passed = 0, wrong = 0, asked = 0
    private var shown = 0, turn = 0

    // 0...31 and the tens, as people say them.
    static let sorani = ["سفر", "یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "دوازدە", "سیازدە", "چواردە", "پازدە",
                         "شازدە", "حەڤدە", "هەژدە", "نۆزدە"]
    static let kurmanji = ["sifir", "yek", "du", "sê", "çar", "pênc", "şeş", "heft", "heşt", "neh", "deh", "yazdeh", "diwanzdeh", "sêzdeh", "çardeh", "panzdeh",
                           "şanzdeh", "hivdeh", "hejdeh", "nozdeh"]
    static func words(_ n: Int, _ latin: Bool) -> String {
        let small = latin ? kurmanji : sorani
        if n < 20 { return small[n] }
        let ten = (latin ? ["bîst", "sî", "çil", "pêncî"] : ["بیست", "سی", "چل", "پەنجا"])[n / 10 - 2]
        return n % 10 == 0 ? ten : ten + (latin ? " û " : " و ") + small[n % 10]
    }
    static func arabic(_ n: Int) -> String { String("\(n)".map { Character(UnicodeScalar(0x0660 + $0.wholeNumberValue!)!) }) }
    static func ways(_ n: Int, _ latin: Bool) -> [String] { latin ? [words(n, true), "\(n)"] : [words(n, false), arabic(n), "\(n)"] }

    mutating func expect(_ text: String, _ want: [Date], title: String, _ frequency: Reminder.Frequency = .once, now: Date? = nil) {
        let got = base.parse(text, now: now)
        let dates = got.map { [$0.date].compactMap { $0 } + $0.others } ?? []
        if dates == want, got?.title == title, got?.frequency == frequency { passed += 1; return }
        if dates.isEmpty { asked += 1 } else { wrong += 1 }
        shown += 1
        if shown <= 25 { print("FAIL generated «\(text)»\n  want \(want.map(base.show)) \(frequency)\n  got  \(dates.map(base.show)) «\(got?.title ?? "-")» \(got.map { "\($0.frequency)" } ?? "")") }
    }

    /// The sentence with the time first, in the middle or last: in turn, or all of them with EKV_ALL=1 (three times slower).
    static let all = ProcessInfo.processInfo.environment["EKV_ALL"] != nil
    mutating func orders(_ time: String, _ latin: Bool) -> [(String, String)] {
        let orders = Self.everyOrder(time, latin)
        turn += 1
        return Self.all ? orders : [orders[turn % orders.count]]
    }
    static func everyOrder(_ time: String, _ latin: Bool) -> [(String, String)] {
        latin ? [("Bîne bîra min \(time) dermanê xwe vexwim", "dermanê xwe vexwim"), ("\(time) bîne bîra min dermanê xwe vexwim", "dermanê xwe vexwim")]
              : [("بیرم بخەرەوە \(time) دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم"), ("\(time) بیرم بخەرەوە دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم"),
                 ("بیرم بخەرەوە دەرمانەکەم بخۆم \(time)", "دەرمانەکەم بخۆم")]
    }

    mutating func run() {
        let calendar = base.calendar, now = base.now
        // The next time the clock shows this, after 10:00 on 14 December.
        func next(_ hour: Int, _ minute: Int) -> Date { base.at(12, hour * 60 + minute > 600 ? 14 : 15, hour, minute) }

        for latin in [false, true] {
            // In N minutes, N hours, and both
            for n in 1...59 {
                for said in Self.ways(n, latin) {
                    for time in latin ? ["piştî \(said) deqeyan"] : ["دوای \(said) خولەک", "\(said) خولەکی تر", "پاش \(said) دەقە", "دوای \(said) دەقیقە"] {
                        for (text, title) in orders(time, latin) { expect(text, [now.addingTimeInterval(Double(n) * 60)], title: title) }
                    }
                }
            }
            for n in 1...48 {
                for said in Self.ways(n, latin) {
                    for time in latin ? ["piştî \(said) saetan"] : ["دوای \(said) سەعات", "\(said) سەعاتی تر", "دوای \(said) کاتژمێر"] {
                        for (text, title) in orders(time, latin) { expect(text, [now.addingTimeInterval(Double(n) * 3600)], title: title) }
                    }
                    let half = latin ? "piştî \(said) saet û nîv" : "دوای \(said) سەعات و نیو"
                    for (text, title) in orders(half, latin) { expect(text, [now.addingTimeInterval((Double(n) + 0.5) * 3600)], title: title) }
                }
            }
            for h in 1...12 { for m in [1, 5, 10, 21, 25, 30, 45, 59] {
                let time = latin ? "piştî \(Self.words(h, true)) saet û \(Self.words(m, true)) deqeyan" : "دوای \(Self.words(h, false)) سەعات و \(Self.words(m, false)) خولەک"
                for (text, title) in orders(time, latin) { expect(text, [now.addingTimeInterval(Double(h * 60 + m) * 60)], title: title) }
            } }

            // Clock times with a part of the day: every hour and minute
            let parts: [(String, [(Int, Int)])] = latin
                ? [("sibehê", (1...11).map { ($0, $0) }), ("êvarê", (3...11).map { ($0, $0 + 12) }), ("şevê", (6...11).map { ($0, $0 + 12) } + [(1, 1), (2, 2)])]
                : [("بەیانی", (1...11).map { ($0, $0) }), ("نیوەڕۆ", [(12, 12), (1, 13), (2, 14), (3, 15)]), ("ئێوارە", (3...11).map { ($0, $0 + 12) }),
                   ("شەو", (6...11).map { ($0, $0 + 12) } + [(12, 0), (1, 1), (2, 2)]), ("دوای نیوەڕۆ", (1...6).map { ($0, $0 + 12) })]
            for (part, hours) in parts { for (h, h24) in hours { for m in 0...59 where m % 15 == 0 || (m + h) % 6 == 0 {
                var times: [String]
                if latin {
                    times = m == 0 ? ["saet \(Self.words(h, true)) \(part)", "saet \(h)ê \(part)", "di saet \(h) \(part) de"]
                        : ["saet \(h):\(String(format: "%02d", m)) \(part)", "saet \(Self.words(h, true)) û \(Self.words(m, true)) deqe \(part)"]
                    if m == 30 { times.append("saet \(Self.words(h, true)) û nîv \(part)") }
                    if m == 15 { times.append("saet \(Self.words(h, true)) û çaryek \(part)") }
                } else {
                    times = m == 0 ? Self.ways(h, false).map { "سەعات \($0)ی \(part)" } + ["\(part) سەعات \(Self.words(h, false))", "کاتژمێر \(Self.arabic(h))ی \(part)"]
                        : ["سەعات \(Self.arabic(h)):\(Self.arabic(m / 10))\(Self.arabic(m % 10))ی \(part)", "سەعات \(Self.words(h, false)) و \(Self.words(m, false)) خولەکی \(part)",
                           "سەعات \(Self.arabic(h)) و \(Self.arabic(m)) خولەکی \(part)"]
                    if m > 12 { times.append("سەعات \(Self.words(h, false)) و \(Self.words(m, false))ی \(part)") }
                    if m == 30 { times += ["سەعات \(Self.words(h, false)) و نیوی \(part)", "\(part) سەعات \(Self.words(h, false)) و نیو"] }
                    if m == 15 { times.append("سەعات \(Self.words(h, false)) و چارەکی \(part)") }
                    if m > 30 { let to = 60 - m, up = h == 12 ? 1 : h + 1  // «نۆ کەم دە خولەک» is 8:50
                        if hours.contains(where: { $0.0 == up && $0.1 == h24 + 1 }) { times.append("سەعات \(Self.words(up, false)) کەم \(Self.words(to, false)) خولەکی \(part)") } }
                }
                // «بەیانی سەعات ٨» is this morning or the next, so the first word alone is fine too
                for time in times { for (text, title) in orders(time, latin) { expect(text, [next(h24, m)], title: title) } }
            } } }

            // Every day of the year, with the time
            let months = latin ? ["Çileyê", "Sibatê", "Adarê", "Nîsanê", "Gulanê", "Hezîranê", "Tîrmehê", "Tebaxê", "Îlonê", "Cotmehê", "Mijdarê", "Berfanbarê"]
                : ["کانوونی دووەم", "شوبات", "ئازار", "نیسان", "ئایار", "حوزەیران", "تەممووز", "ئاب", "ئەیلوول", "تشرینی یەکەم", "تشرینی دووەم", "کانوونی یەکەم"]
            for month in 1...12 { for day in 1...31 {
                let year = month == 12 && day >= 14 ? 2026 : 2027
                let real = day <= [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]
                var times: [String]
                if latin { times = ["di \(day)ê \(months[month - 1]) de saet nehê sibehê", "\(Self.words(day, true)) \(months[month - 1]) saet 9 sibehê"] }
                else {
                    times = Self.ways(day, false).map { "\($0)ی \(months[month - 1]) سەعات نۆی بەیانی" }
                        + ["لە \(Self.arabic(day))ی مانگی \(Self.arabic(month)) سەعات ٩ی بەیانی", "\(Self.arabic(day))/\(Self.arabic(month)) سەعات ٩ی بەیانی",
                           "سەعات ٩ی بەیانی \(Self.words(day, false))ی \(months[month - 1])", "\(Self.words(day, false))ی \(Self.words(month, false)) سەعات نۆی بەیانی",
                           "\(Self.arabic(day))ی \(months[month - 1])ی \(Self.arabic(year)) سەعات نۆی بەیانی"]
                }
                let want = real && !(month == 12 && day == 14) ? [base.at(month, day, 9, year: year)] : []  // 14 December at 9 has passed
                for time in times { for (text, title) in orders(time, latin) {
                    if want.isEmpty { if base.parse(text)?.date == nil { passed += 1 } else { wrong += 1; print("FAIL generated: no such day «\(text)»") } }
                    else { expect(text, want, title: title) }
                } }
            } }

            // In N days, weekdays, tomorrow
            for n in 2...59 { for said in Self.ways(n, latin) {
                let want = calendar.date(byAdding: .day, value: n, to: base.at(12, 14, 17))!
                for time in latin ? ["piştî \(said) rojan saet pêncê êvarê"] : ["دوای \(said) ڕۆژ سەعات پێنجی ئێوارە", "\(said) ڕۆژی تر سەعات پێنجی ئێوارە", "سەعات پێنجی ئێوارە دوای \(said) ڕۆژ"] {
                    for (text, title) in orders(time, latin) { expect(text, [want], title: title) }
                }
                let course = latin ? "Her roj saet 5ê êvarê heta \(said) rojan bîne bîra min derman" : "ڕۆژانە سەعات ٥ی ئێوارە بۆ ماوەی \(said) ڕۆژ بیرم بخەرەوە دەرمان"
                let got = base.parse(course)
                if got?.date == base.at(12, 14, 17), got?.end == want, got?.frequency == .daily { passed += 1 }
                else { wrong += 1; print("FAIL generated course «\(course)» end \(base.show(got?.end))") }
            } }
            let weekdays = latin ? ["duşemê", "sêşemê", "çarşemê", "pêncşemê", "înê", "şemiyê", "yekşemê"]
                : ["دووشەممە", "سێشەممە", "چوارشەممە", "پێنجشەممە", "هەینی", "شەممە", "یەکشەممە"]
            for (n, weekday) in weekdays.enumerated() { for h in 1...11 {
                let evening = base.at(12, 14 + n, h + 12)
                for (text, title) in orders(latin ? "roja \(weekday) saet \(h)ê êvarê" : "ڕۆژی \(weekday) سەعات \(Self.words(h, false))ی ئێوارە", latin) { expect(text, [evening], title: title) }
                for (text, title) in orders(latin ? "her \(weekday) saet \(h)ê êvarê" : "هەموو \(weekday)یەک سەعات \(Self.words(h, false))ی ئێوارە", latin) { expect(text, [evening], title: title, .weekly) }
            } }

            // Twice a day, every pair of hours
            for a in 1...11 { for b in 3...11 {
                let times = latin ? ["her roj saet \(a)ê sibehê û \(b)ê êvarê", "her roj saet \(Self.words(a, true)) sibehê û saet \(Self.words(b, true)) êvarê"]
                    : ["ڕۆژانە سەعات \(Self.arabic(a))ی بەیانی و \(Self.arabic(b))ی ئێوارە", "هەموو ڕۆژێک سەعات \(Self.words(a, false))ی بەیانی و سەعات \(Self.words(b, false))ی ئێوارە",
                       "ڕۆژانە بەیانی سەعات \(Self.words(a, false)) و ئێوارە سەعات \(Self.words(b, false)) و نیو"]
                for time in times { for (text, title) in orders(time, latin) {
                    expect(text, [next(a, 0), next(b + 12, time.hasSuffix("نیو") ? 30 : 0)], title: title, .daily)
                } }
            } }
        }
        print("generated: \(passed) right, \(wrong) wrong, \(asked) asked without need")
    }
}
