import AVFoundation
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Fixed answers and phone commands: no model, no download, instant and always correct.
/// Sorani (Arabic script) by default; Kurmanji when the question is in Latin script. Commands also accept Badini wording.
/// shortcut: Badini questions get Sorani answers; add Badini wording when a speaker can check it.
/// The llama.cpp answer model was removed (owner: no model for now); it is in git history, commit 805a276.
enum QuickAnswer {
    typealias Place = (latitude: Double, longitude: Double)
    static let erbil: Place = (36.19, 44.01)

    /// What the app must do after speaking the reply. Run it with `perform()` on the main thread.
    enum Action: Equatable { case torch(on: Bool), brightness(up: Bool), stop }

    struct Reply: Equatable {
        let text: String
        var action: Action? = nil
    }

    /// The last reply spoken, for "repeat that". Other features (reminders, calling) may set it too.
    static var lastReply: String? { didSet { saidLocked = !unlocked() } }
    private static var saidLocked = false
    /// The same check as `VoiceCommands.Device.unlocked`; call on the main thread. The Mac tests replace it.
    static var unlocked: () -> Bool = {
#if canImport(UIKit)
        MainActor.assumeIsolated { UIApplication.shared.applicationState == .active }
#else
        true
#endif
    }
    /// Said instead of a private reply; not worth repeating itself.
    static let unlockFirst = (sorani: "سەرەتا مۆبایلەکە بکەرەوە.", kurmanji: "Pêşî telefonê veke.")

    /// Returns nil when the question or command is not one of the fixed ones. Call on the main thread (battery uses UIDevice).
    /// `place` is the phone's last known location; without it prayer times are given for Erbil.
    static func answer(_ question: String, now: Date = .now, place: Place? = nil, timeZone: TimeZone = .current) -> Reply? {
        guard let (reply, remember) = reply(to: question, now: now, place: place, timeZone: timeZone) else { return nil }
        if remember { lastReply = reply.text }
        return reply
    }

    /// True when `answer` would reply. Unlike `answer`, it leaves "repeat that" memory alone (for Routing).
    static func knows(_ question: String) -> Bool {
        reply(to: question, now: .now, place: nil, timeZone: .current) != nil
    }

    /// `remember` is false for "repeat" and "stop": "repeat" after them still says the answer before.
    private static func reply(to question: String, now: Date, place: Place?, timeZone: TimeZone) -> (Reply, remember: Bool)? {
        let q = normalize(question)
        let words = Set(q.split(separator: " ").map(String.init))
        // The Kurmanji recogniser writes Latin letters; a lone "x" is the times sign, not a letter.
        let kurmanji = words.contains { $0 != "x" && $0.unicodeScalars.contains { ("a"..."z").contains($0) || "çêîşû".unicodeScalars.contains($0) } }
        let has = { (phrases: [String]) in phrases.contains { q.contains($0) } }
        let hasWord = { (list: [String]) in list.contains { words.contains($0) } }
        let list = q.split(separator: " ").map(String.init)
        // Requests are short; a long sentence or someone else's words are talk.
        guard list.count <= 9, !hasWord(["وتی", "گوتی", "گۆت", "گۆتی", "got", "gotin"]) || has(["چیت گوت", "چیت وت", "te çi got"]) else {
            return arithmetic(q) == nil ? nil : fixedText(q, list, has: has, kurmanji: kurmanji, now: now, place: place, timeZone: timeZone).map { (Reply(text: $0), true) }
        }
        // «جارەکا دی», "careke din" also mean "once more": only alone or with "say".
        let again = has(["جارەکا دی", "careke din"]) && (list.count <= 2 || list.count <= 5 && has(["بێژ", "بێژە", "bêj", "bibêj"]))

        if again || has(["دووبارەی بکە", "دووبارە بیڵێ", "دووبارە بکە", "دوبارە بکە", "دووبارە بێژە", "دوبارە بێژە", "چیت گوت", "چیت وت",
                "جارێکی تر بیڵێ", "جارێکی تر بڵێ", "dubare bike", "dubare bibêje", "te çi got"]) {
            // On a locked phone only what was already said on a locked phone: a list read out before may be private.
            if lastReply != nil, !saidLocked, !unlocked() { return (Reply(text: kurmanji ? unlockFirst.kurmanji : unlockFirst.sorani), false) }
            return (Reply(text: lastReply ?? (kurmanji ? "Min hîn tiştek negotiye." : "هێشتا هیچم نەگوتووە.")), false)
        }
        let reply = command(q, words: words, has: has, hasWord: hasWord, kurmanji: kurmanji)
            ?? fixedText(q, list, has: has, kurmanji: kurmanji, now: now, place: place, timeZone: timeZone).map { Reply(text: $0) }
        return reply.map { ($0, $0.action != .stop) }
    }

    private static func command(_ q: String, words: Set<String>, has: ([String]) -> Bool, hasWord: ([String]) -> Bool, kurmanji: Bool) -> Reply? {
        if words.count <= 3, hasWord(["بوەستە", "ڕاوەستە", "راوەستە", "وەستە", "بەسە", "بێدەنگبە", "raweste", "bisekine"])
            || has(["بێدەنگ بە", "bes e", "bêdeng be"]) && words.count <= 3 {
            return Reply(text: kurmanji ? "Baş e." : "باشە.", action: .stop)
        }
        guard words.count <= 7 else { return nil }
        if has(["چرا", "لایت", "فلاش", "گڵۆپ", "çira", "fener", "flaş", "lampe"]) {
            if has(["بکوژێنەوە", "بکوژێنە", "بکوژینە", "کوژاندنەوە", "ڤەمرینە", "دابخە", "بگرە", "vemirîne", "bitefîne", "bigire"]) {
                return Reply(text: kurmanji ? "Çira hate girtin." : "چراکە کوژایەوە.", action: .torch(on: false))
            }
            if has(["هەڵکە", "هەڵبکە", "هەلکە", "داگیرسێنە", "بکەرەوە", "ڤەکە", "veke", "vêxe", "pêxe"]) {
                return Reply(text: kurmanji ? "Çira hate vêxistin." : "چراکە داگیرسا.", action: .torch(on: true))
            }
        }
        if has(["ڕووناکی", "رووناکی", "روناکی", "روناهی", "ڕووناهی", "شاشە", "ronahî", "ronahiy", "ekran"]) {
            // "Brighter" first: «کەمێک زیاتر» (a bit more) contains «کەم» (less).
            if has(["زیاد", "زیاتر", "ڕووناکتر", "روناکتر", "زێدە", "زیدە", "بەرز", "zêde", "ronîtir", "bilind"]) {
                return Reply(text: kurmanji ? "Ekran ronîtir bû." : "شاشەکە ڕووناکتر کرا.", action: .brightness(up: true))
            }
            if hasWord(["کەم", "کێم", "kêm"]) || has(["کەمتر", "تاریکتر", "نزم", "tarîtir", "nizm"]) {
                return Reply(text: kurmanji ? "Ekran tarîtir bû." : "شاشەکە تاریکتر کرا.", action: .brightness(up: false))
            }
        }
        return nil
    }

    private static let questionWords: Set = ["کەی", "کەیە", "چی", "چییە", "چیە", "چ", "کام", "کامە", "کامەیە", "کەنگی", "çi", "çiye", "kengî", "kengê", "kîjan"]
    private static func isQuestion(_ word: String) -> Bool { questionWords.contains(word) || ["چەند", "چەن", "چقا", "çend", "çiqa"].contains(where: word.hasPrefix) }
    private static let tellMe = ["پێم", "بڵێ", "بێژە", "bêje", "bibêje", "بزانم"]
    private static let story: Set = ["کرد", "کردم", "کر", "بوو", "بووین", "بووم", "خوێند", "هات", "چوو", "دەکات", "دەکەم", "دەکەن", "دکەت", "دکەم",
                                     "kir", "bû", "bûn", "hat", "çû", "dike", "dikin", "dikim", "nakim", "nake", "ناکەم", "ناکات", "خوارد", "xwar"]
    private static let beforeAndAfter: Set = ["پێش", "دوای", "پاش", "لە", "ل", "پشتی", "بەری", "piştî", "berî", "li", "di", "ji"]

    /// The word asked about is in a question, or said alone: «سەعات چەندە», «کاتی بانگ». Otherwise it is only talk about it.
    private static func asks(_ words: [String]) -> Bool {
        let question = words.contains { isQuestion($0) || tellMe.contains($0) }
        if words.contains(where: story.contains) { return false }
        guard let first = words.first, !beforeAndAfter.contains(first) else { return question }
        return question || words.count <= (first.hasPrefix("کات") || first.hasPrefix("dem") ? 3 : 2)
    }

    private static func fixedText(_ q: String, _ words: [String], has: ([String]) -> Bool, kurmanji: Bool, now: Date, place: Place?, timeZone: TimeZone) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: kurmanji ? "en_US_POSIX" : "ckb")
        formatter.timeZone = timeZone

        if has(["چی دەتوانیت", "چیت پێدەکرێت", "چی دەزانیت", "چ دەکەیت", "tu dikarî çi", "çi dikarî", "tu çi dizanî"]) {
            return kurmanji
                ? "Ez dikarim saet, dîrok, roj, demên nimêjê, bataryayê û hesabên hêsan ji te re bibêjim. Herwiha çirayê vêxim, ekranê ronîtir an tarîtir bikim û gotina xwe dubare bikim."
                : "دەتوانم سەعات، بەروار، ڕۆژ، کاتی بانگ، پاتری و حیسابی ئاسانت پێ بڵێم. هەروەها چرا هەڵدەکەم، شاشە ڕووناکتر یان تاریکتر دەکەم و قسەکەم دووبارە دەکەمەوە."
        }
        if let result = arithmetic(q) {
            guard result.isFinite else { return kurmanji ? "Li sifirê nayê parvekirin." : "بە سفر دابەش ناکرێت." }
            let text = result.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")).grouping(.never))
            return kurmanji ? "Dike \(text)." : "دەکاتە \(kurdishDigits(text))."
        }
        guard asks(words) else { return nil }
        let starts = { (nouns: [String]) in words.contains { w in nouns.contains(where: w.hasPrefix) } }
        // «بانگ» / "bang" also means "call (someone)": only prayer times when asked when, or a prayer is named.
        if starts(["نوێژ", "nimêj", "ezan"]) || starts(["بانگ", "bang"]) && (has(["کەی", "کات", "چەند", "kengî", "çend", "saet", "dem"]) || prayerIndex(q) != nil) {
            return prayerAnswer(q, kurmanji: kurmanji, now: now, place: place, calendar: calendar, formatter: formatter)
        }
        if has(["پاتری", "باتری", "شەحن", "شارژ", "batarya", "şarj"]) {
            guard let level = batteryLevel() else { return nil }
            return kurmanji ? "Bataryaya te ji sedî \(level) e." : "پاترییەکەت لە سەدا \(kurdishDigits(String(level)))ی ماوە."
        }
        if has(["کۆچی", "هیجری", "hicrî", "hîcrî"]) {
            var hijri = Calendar(identifier: .islamicUmmAlQura)
            hijri.timeZone = timeZone
            let date = hijri.dateComponents([.day, .month, .year], from: now)
            return kurmanji
                ? "Îro bi hicrî \(date.day!) \(hijriMonthsKurmanji[date.month! - 1]) \(date.year!) e."
                : "ئەمڕۆ بە کۆچی \(kurdishDigits(String(date.day!)))ی \(hijriMonths[date.month! - 1])ی \(kurdishDigits(String(date.year!)))ە."
        }
        if has(["کوردی"]) && has(["بەروار", "ساڵ"]) || has(["dîroka kurdî", "sala kurdî"]) {
            let day = kurdishDate(now, timeZone: timeZone)
            return kurmanji
                ? "Îro \(day.day) \(day.month), sala kurdî \(day.year) e."
                : "ئەمڕۆ \(kurdishDigits(String(day.day)))ی \(day.month)ی \(kurdishDigits(String(day.year)))ی کوردییە."
        }
        let weekday = calendar.component(.weekday, from: now) // 1 = Sunday
        if has(["چ ڕۆژێکە", "چ ڕۆژە", "کام ڕۆژە", "چ ڕۆژێکی", "çi roj", "kîjan roj"]) {
            return kurmanji ? "Îro \(kurmanjiDays[weekday - 1]) e." : "ئەمڕۆ \(soraniDays[weekday - 1])یە."
        }
        if has(["بەروار", "چەندی مانگە", "مانگی چەندە", "مانگ چەندە", "ئەمڕۆ چەندە", "dîrok", "îro çend"]) {
            if kurmanji {
                let date = calendar.dateComponents([.day, .month, .year], from: now)
                return "Îro \(kurmanjiDays[weekday - 1]), \(date.day!) \(kurmanjiMonths[date.month! - 1]) \(date.year!) e."
            }
            // Own names, not iOS's ckb ones: CLDR writes «کانونی یەکەم» and «ھەینی»; standard Sorani and Reminders.swift don't.
            let date = calendar.dateComponents([.day, .month, .year], from: now)
            return "ئەمڕۆ \(soraniDays[weekday - 1])، \(kurdishDigits(String(date.day!)))ی \(soraniMonths[date.month! - 1])ی \(kurdishDigits(String(date.year!)))."
        }
        // «چەند سەعاتێک» is "some hours": the question comes after the clock word.
        let clock = words.lastIndex { w in ["سەعات", "کاتژمێر", "saet", "seet"].contains(where: w.hasPrefix) }
        let some = clock.map { i in words[..<i].contains { $0 == "چەند" || $0 == "çend" } } ?? false
        if clock != nil && !some || has(["کات چەندە", "dem çi"]) {
            if kurmanji {
                formatter.dateFormat = "HH:mm" // 24-hour: no morning/evening word needed
                return "Niha saet \(formatter.string(from: now)) e."
            }
            formatter.dateFormat = "h:mm"
            return "ئێستا سەعات \(formatter.string(from: now))ی \(partOfDay(calendar.component(.hour, from: now)))."
        }
        return nil
    }

    /// «بەیانییە», «ئێوارەیە», «شەوە»: the shared table plus "it is".
    private static func partOfDay(_ hour: Int) -> String {
        let word = KurdishText.partOfDay(hour).sorani
        return word + (word.hasSuffix("و") ? "ە" : "یە")
    }

    // MARK: Prayer times

    // Order everywhere: dawn, noon, afternoon, sunset, night.
    private static let prayerKeys: [[String]] = [["بەیانی", "فەجر", "sibê", "spêde"], ["نیوەڕۆ", "nîvro"], ["عەسر", "esr", "ikindî"],
                                                 ["ئێوارە", "مەغریب", "شێوان", "êvar", "mexrib"], ["خەوتنان", "عیشا", "şev", "eşa"]]
    private static func prayerIndex(_ q: String) -> Int? { prayerKeys.firstIndex { $0.contains { q.contains($0) } } }

    private static func prayerAnswer(_ q: String, kurmanji: Bool, now: Date, place: Place?, calendar: Calendar, formatter: DateFormatter) -> String {
        let times = prayerTimes(on: now, at: place ?? erbil, calendar: calendar)
        formatter.dateFormat = kurmanji ? "HH:mm" : "h:mm"
        let start = calendar.startOfDay(for: now)
        let clock = { (hours: Double) in formatter.string(from: start.addingTimeInterval((hours * 60).rounded() * 60)) }
        let names = kurmanji ? ["Sibê", "Nîvro", "Esr", "Êvar", "Şev"] : ["بەیانی", "نیوەڕۆ", "عەسر", "ئێوارە", "خەوتنان"]
        let suffix = place == nil ? (kurmanji ? " (ji bo Hewlêrê)" : " (بۆ هەولێر)") : ""
        if let i = prayerIndex(q) {
            return kurmanji ? "Nimêja \(names[i]) saet \(clock(times[i])) e\(suffix)." : "بانگی \(names[i]) سەعات \(clock(times[i]))ە\(suffix)."
        }
        let list = zip(names, times).map { "\($0) \(clock($1))" }.joined(separator: kurmanji ? ", " : "، ")
        return kurmanji ? "Demên nimêjê îro\(suffix): \(list)." : "کاتی بانگی ئەمڕۆ\(suffix): \(list)."
    }

    /// Hours after local midnight for dawn, noon, afternoon (Shafi'i), sunset and night prayers.
    /// Muslim World League method (dawn 18°, night 17°), after the public PrayTimes.org formulas.
    /// shortcut: no high-latitude rule (acos fails above ~48°N in winter); fine for Kurdistan.
    static func prayerTimes(on date: Date, at place: Place, calendar: Calendar) -> [Double] {
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        let timeZone = Double(calendar.timeZone.secondsFromGMT(for: date)) / 3600
        let rad = Double.pi / 180, lat = place.latitude * rad
        var (y, m) = (Double(day.year!), Double(day.month!))
        if m <= 2 { y -= 1; m += 12 }
        let a = (y / 100).rounded(.down)
        let julian = (365.25 * (y + 4716)).rounded(.down) + (30.6001 * (m + 1)).rounded(.down) + Double(day.day!) + 2 - a + (a / 4).rounded(.down) - 1524.5
            - place.longitude / (15 * 24)
        func sun(_ dayFraction: Double) -> (declination: Double, equation: Double) {
            let d = julian + dayFraction - 2451545
            let g = (357.529 + 0.98560028 * d) * rad, q = 280.459 + 0.98564736 * d
            let l = (q + 1.915 * sin(g) + 0.020 * sin(2 * g)) * rad, e = (23.439 - 0.00000036 * d) * rad
            let ra = atan2(cos(e) * sin(l), cos(l)) / rad / 15
            var equation = q / 15 - ra
            equation -= 24 * (equation / 24).rounded(.down)
            if equation > 12 { equation -= 24 }
            return (asin(sin(e) * sin(l)), equation)
        }
        func noon(_ hour: Double) -> Double { 12 - sun(hour / 24).equation }
        func angleTime(_ angle: Double, _ hour: Double, before: Bool) -> Double {
            let decl = sun(hour / 24).declination
            let t = acos((-sin(angle * rad) - sin(decl) * sin(lat)) / (cos(decl) * cos(lat))) / rad / 15
            return noon(hour) + (before ? -t : t)
        }
        let asrDecl = sun(13.0 / 24).declination
        let asrAngle = -atan(1 / (1 + tan(abs(lat - asrDecl)))) / rad
        let local = [angleTime(18, 5, before: true), noon(12), angleTime(asrAngle, 13, before: false),
                     angleTime(0.833, 18, before: false), angleTime(17, 18, before: false)]
        return local.map { $0 + timeZone - place.longitude / 15 }
    }

    // MARK: Simple maths: «یەک و یەک چەندە؟», «12 × 4 çend e?»

    private static let numberWords: [String: Double] = [
        "سفر": 0, "یەک": 1, "دوو": 2, "دو": 2, "سێ": 3, "چوار": 4, "پێنج": 5, "شەش": 6, "حەوت": 7, "هەشت": 8, "نۆ": 9, "دە": 10,
        "یازدە": 11, "دوازدە": 12, "سیازدە": 13, "سێزدە": 13, "چواردە": 14, "پازدە": 15, "شازدە": 16, "حەڤدە": 17, "هەڤدە": 17,
        "هەژدە": 18, "نۆزدە": 19, "بیست": 20, "سی": 30, "چل": 40, "پەنجا": 50, "شەست": 60, "حەفتا": 70, "هەشتا": 80, "نەوەد": 90,
        "سەد": 100, "هەزار": 1000,
        "sifir": 0, "yek": 1, "du": 2, "sê": 3, "çar": 4, "pênc": 5, "şeş": 6, "heft": 7, "heşt": 8, "neh": 9, "deh": 10,
        "yazdeh": 11, "diwazdeh": 12, "donzdeh": 12, "sêzdeh": 13, "çardeh": 14, "pazdeh": 15, "şazdeh": 16, "hivdeh": 17,
        "hejdeh": 18, "nozdeh": 19, "bîst": 20, "sî": 30, "çil": 40, "pêncî": 50, "şêst": 60, "heftê": 70, "heştê": 80,
        "not": 90, "nod": 90, "sed": 100, "hezar": 1000,
    ]
    private static let operators: [String: Character] = [
        "و": "+", "کۆ": "+", "زیاد": "+", "+": "+", "û": "+", "zêde": "+",
        "کەم": "-", "لێدەرکە": "-", "-": "-", "kêm": "-", "kêmî": "-",
        "جار": "×", "جاران": "×", "×": "×", "*": "×", "x": "×", "car": "×", "carî": "×",
        "دابەش": "÷", "دابەشی": "÷", "÷": "÷", "/": "÷", "parve": "÷", "dabeş": "÷",
    ]

    /// The result, or nil when the question is not a sum. Division by zero gives a non-finite number.
    static func arithmetic(_ q: String) -> Double? {
        guard ["چەند", "çend", "=", "دەکات", "dike"].contains(where: q.contains) else { return nil }
        var spaced = ""
        for ch in q { spaced += "+-×*÷/=".contains(ch) ? " \(ch) " : String(ch) }
        // Tokens: numbers (digits or words) and operators; compound numbers like «بیست و پێنج» are joined.
        var numbers: [Double] = [], ops: [Character] = []
        var lastWord: Double? = nil, pendingAnd = false, others = 0
        for token in spaced.split(separator: " ").map(String.init) {
            if let value = Double(token) ?? numberWords[token] {
                let isWord = numberWords[token] != nil, last = lastWord ?? 0
                let timesHundred = isWord && !pendingAnd && (value == 100 || value == 1000) && last > 0 && value > last && numbers.count == ops.count + 1
                let compound = isWord && pendingAnd && last >= 20 && last.truncatingRemainder(dividingBy: 10) == 0 && value < last
                if timesHundred {
                    numbers[numbers.count - 1] *= value // «دوو سەد» = 200
                } else if compound {
                    numbers[numbers.count - 1] += value; ops.removeLast() // «بیست و پێنج» = 25, one number
                } else if numbers.count == ops.count {
                    numbers.append(value)
                } else { return nil }
                lastWord = isWord ? value : nil
                pendingAnd = false
            } else if let op = operators[token], numbers.count == ops.count + 1 {
                ops.append(op)
                pendingAnd = op == "+" && (token == "و" || token == "û")
            } else if !["=", "+", "بە", "بکە", "دەکات", "دەکاتە", "دەبێتە", "ئەگەر", "e", "ye", "bi", "ji", "bike", "dike", "dibe", "ئێستا", "تکایە"].contains(token),
                      !isQuestion(token), !tellMe.contains(token) {
                others += 1
            }
        }
        // «سێ کوڕ و دوو کچم هەیە»: numbers of something are no sum.
        guard !ops.isEmpty, numbers.count == ops.count + 1, others == 0 else { return nil }
        // × and ÷ before + and -.
        var terms = [numbers[0]], signs: [Character] = []
        for (op, n) in zip(ops, numbers.dropFirst()) {
            switch op {
            case "×": terms[terms.count - 1] *= n
            case "÷": terms[terms.count - 1] /= n
            default: terms.append(n); signs.append(op)
            }
        }
        var total = terms[0]
        for (sign, n) in zip(signs, terms.dropFirst()) { total += sign == "+" ? n : -n }
        return total
    }

    // MARK: Helpers

    private static let kurmanjiDays = ["yekşem", "duşem", "sêşem", "çarşem", "pêncşem", "în", "şemî"]
    private static let kurmanjiMonths = ["Çile", "Sibat", "Adar", "Nîsan", "Gulan", "Hezîran", "Tîrmeh", "Tebax", "Îlon", "Cotmeh", "Mijdar", "Kanûn"]
    private static let soraniDays = ["یەکشەممە", "دووشەممە", "سێشەممە", "چوارشەممە", "پێنجشەممە", "هەینی", "شەممە"]
    private static let soraniMonths = ["کانوونی دووەم", "شوبات", "ئازار", "نیسان", "ئایار", "حوزەیران",
                                       "تەممووز", "ئاب", "ئەیلوول", "تشرینی یەکەم", "تشرینی دووەم", "کانوونی یەکەم"]
    private static let hijriMonths = ["موحەڕەم", "سەفەر", "ڕەبیعی یەکەم", "ڕەبیعی دووەم", "جەمادی یەکەم", "جەمادی دووەم",
                                      "ڕەجەب", "شەعبان", "ڕەمەزان", "شەوال", "زولقەعدە", "زولحیججە"]
    private static let hijriMonthsKurmanji = ["Muherem", "Sefer", "Rebîulewel", "Rebîulaxir", "Cemaziyelewel", "Cemaziyelaxir",
                                              "Receb", "Şeban", "Remezan", "Şewal", "Zîlqede", "Zîlhicce"]
    static let kurdishMonths = ["خاکەلێوە", "بانەمەڕ", "جۆزەردان", "پووشپەڕ", "گەلاوێژ", "خەرمانان",
                                        "ڕەزبەر", "گەڵاڕێزان", "سەرماوەز", "بەفرانبار", "ڕێبەندان", "ڕەشەمە"]

    /// Kurdish solar date: same months as the Persian calendar, year + 1321 (Nowruz 2026 begins 2726).
    static func kurdishDate(_ date: Date, timeZone: TimeZone) -> (day: Int, month: String, year: Int) {
        var persian = Calendar(identifier: .persian)
        persian.timeZone = timeZone
        let day = persian.dateComponents([.day, .month, .year], from: date)
        return (day.day!, kurdishMonths[day.month! - 1], day.year! + 1321)
    }

    private static let easternDigits = Array("٠١٢٣٤٥٦٧٨٩"), persianDigits = Array("۰۱۲۳۴۵۶۷۸۹")

    /// Lower case, Western digits, Kurdish letters for their Arabic look-alikes, punctuation as spaces.
    private static func normalize(_ text: String) -> String {
        String(KurdishText.letters(text.lowercased()).map { ch -> Character in
            if let i = easternDigits.firstIndex(of: ch) ?? persianDigits.firstIndex(of: ch) { return Character(String(i)) }
            switch ch {
            case "٫": return "." // Kurdish decimal mark: «٢٫٥»
            case "؟", "?", "،", ",", "!": return " "
            default: return ch
            }
        })
    }

    /// "12.5" → «١٢٫٥».
    private static func kurdishDigits(_ ascii: String) -> String {
        String(ascii.map { $0.wholeNumberValue.map { easternDigits[$0] } ?? ($0 == "." ? "٫" : $0) })
    }

    private static func batteryLevel() -> Int? {
#if canImport(UIKit)
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        return level < 0 ? nil : Int((level * 100).rounded())
#else
        return nil
#endif
    }
}

extension QuickAnswer.Action {
    /// Runs the command. Returns a Kurdish sentence to say if it failed, nil on success. `.stop` is the app's job.
    @MainActor func perform(kurmanji: Bool = false) -> String? {
        switch self {
        case .torch(let on):
            return Self.setTorch(on: on, camera: AVCaptureDevice.default(for: .video), kurmanji: kurmanji)
        case .brightness(let up):
#if canImport(UIKit)
            if let screen = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.screen }).first {
                screen.brightness = Self.nextBrightness(from: screen.brightness, up: up)
                return nil
            }
#endif
            return kurmanji ? "Bibore, ez nikarim ronahiyê biguherim." : "ببورە، ناتوانم ڕووناکی بگۆڕم."
        case .stop:
            return nil
        }
    }

    /// nil on success, or the sentence to say when there is no torch (no camera, or a camera without a light).
    static func setTorch(on: Bool, camera: AVCaptureDevice?, kurmanji: Bool) -> String? {
        guard let camera, camera.hasTorch, (try? camera.lockForConfiguration()) != nil else {
            return kurmanji ? "Bibore, çira naxebite." : "ببورە، چراکە کار ناکات."
        }
        camera.torchMode = on ? .on : .off
        camera.unlockForConfiguration()
        return nil
    }

    /// One step is a quarter of the range; never fully black, so the user can still see the screen.
    static func nextBrightness(from current: Double, up: Bool) -> Double {
        min(1, max(0.05, current + (up ? 0.25 : -0.25)))
    }
}
