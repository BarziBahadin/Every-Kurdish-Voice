import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(llama)
import llama
#endif

/// Fixed answers for everyday questions: no model, no download, instant and always correct.
/// Sorani (Arabic script) by default; Kurmanji when the question is in Latin script.
/// shortcut: Badini in Arabic script is answered in Sorani; add Badini wording when we have a speaker to check it.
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
    static var lastReply: String?

    /// Returns nil when the question or command is not one of the fixed ones.
    /// `place` is the phone's last known location; without it prayer times are given for Erbil.
    static func answer(_ question: String, now: Date = .now, place: Place? = nil, timeZone: TimeZone = .current) -> Reply? {
        let q = normalize(question)
        let kurmanji = q.unicodeScalars.contains { ("a"..."z").contains($0) && $0 != "x" || "çêîşû".unicodeScalars.contains($0) }
        let has = { (words: [String]) in words.contains { q.contains($0) } }
        // Commands: Sorani, Badini (Arabic script) and Kurmanji (Latin) wordings.
        if q.split(separator: " ").count <= 4, has(["دووبارە", "دوبارە", "چیت گوت", "چیت وت", "جارێکی تر بیڵێ", "جارەکا دی", "dubare", "careke din", "te çi got"]) {
            guard let last = lastReply else { return Reply(text: kurmanji ? "Min hîn tiştek negotiye." : "هێشتا هیچم نەگوتووە.") }
            return Reply(text: last)
        }
        let reply = command(q, has: has, kurmanji: kurmanji)
            ?? fixedText(q, has: has, kurmanji: kurmanji, now: now, place: place, timeZone: timeZone).map { Reply(text: $0) }
        if let reply, reply.action != .stop { lastReply = reply.text }
        return reply
    }

    private static func command(_ q: String, has: ([String]) -> Bool, kurmanji: Bool) -> Reply? {
        let ok = kurmanji ? "Baş e." : "باشە."
        if q.split(separator: " ").count <= 3,
           has(["بوەستە", "ڕاوەستە", "راوەستە", "وەستە", "بەسە", "بێدەنگ بە", "بێدەنگبە", "raweste", "bisekine", "bes e", "bêdeng be"]) {
            return Reply(text: ok, action: .stop)
        }
        if has(["چرا", "لایت", "فلاش", "گڵۆپ", "çira", "fener", "flaş", "lampe"]) {
            if has(["بکوژێنەوە", "بکوژێنە", "بکوژینە", "کوژاندنەوە", "ڤەمرینە", "دابخە", "بگرە", "vemirîne", "bitefîne", "bigire"]) {
                return Reply(text: kurmanji ? "Çira hate girtin." : "چراکە کوژایەوە.", action: .torch(on: false))
            }
            if has(["هەڵکە", "هەڵبکە", "هەلکە", "داگیرسێنە", "بکەرەوە", "ڤەکە", "veke", "vêxe", "pêxe"]) {
                return Reply(text: kurmanji ? "Çira hate vêxistin." : "چراکە داگیرسا.", action: .torch(on: true))
            }
        }
        if has(["ڕووناکی", "رووناکی", "روناکی", "روناهی", "ڕووناهی", "شاشە", "ronahî", "ronahiy", "ekran"]) {
            if has(["زیاد", "ڕووناکتر", "روناکتر", "زێدە", "زیدە", "بەرز", "zêde", "ronîtir", "bilind"]) {
                return Reply(text: kurmanji ? "Ekran ronîtir bû." : "شاشەکە ڕووناکتر کرا.", action: .brightness(up: true))
            }
            if has(["کەم", "کێم", "تاریکتر", "نزم", "kêm", "tarîtir", "nizm"]) {
                return Reply(text: kurmanji ? "Ekran tarîtir bû." : "شاشەکە تاریکتر کرا.", action: .brightness(up: false))
            }
        }
        return nil
    }

    private static func fixedText(_ q: String, has: ([String]) -> Bool, kurmanji: Bool, now: Date, place: Place?, timeZone: TimeZone) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: kurmanji ? "en_US_POSIX" : "ckb")
        formatter.timeZone = timeZone

        if has(["چی دەتوانیت", "چیت پێدەکرێت", "چی دەزانیت", "چ دەکەیت", "یارمەتیم بدە", "tu dikarî çi", "çi dikarî", "tu çi dizanî"]) {
            return kurmanji
                ? "Ez dikarim saet, dîrok, roj, demên nimêjê, bataryayê û hesabên hêsan ji te re bibêjim."
                : "دەتوانم کاتژمێر، بەروار، ڕۆژ، کاتی بانگ، پاتری و حیسابی ئاسانت پێ بڵێم."
        }
        if has(["بانگ", "نوێژ", "nimêj", "bang", "ezan"]) {
            return prayerAnswer(q, kurmanji: kurmanji, now: now, place: place, calendar: calendar, formatter: formatter)
        }
        if has(["پاتری", "باتری", "شەحن", "شارژ", "batarya", "şarj"]) {
            guard let level = batteryLevel() else { return nil }
            return kurmanji ? "Bataryaya te ji sedî \(level) e." : "پاترییەکەت لە سەدا \(digits(level))ی ماوە."
        }
        if let result = arithmetic(q) {
            if result.isEmpty { return kurmanji ? "Li sifirê nayê parvekirin." : "بە سفر دابەش ناکرێت." }
            return kurmanji ? "Dike \(result)." : "دەکاتە \(sorani(result))."
        }
        if has(["کۆچی", "هیجری", "مانگی"]) && has(["بەروار", "چەندە", "چەندی"]) || has(["hicrî", "hîcrî"]) {
            var hijri = Calendar(identifier: .islamicUmmAlQura)
            hijri.timeZone = timeZone
            let c = hijri.dateComponents([.day, .month, .year], from: now)
            return kurmanji
                ? "Îro bi hicrî \(c.day!) \(hijriMonthsKurmanji[c.month! - 1]) \(c.year!) e."
                : "ئەمڕۆ بە کۆچی \(digits(c.day!))ی \(hijriMonths[c.month! - 1])ی \(digits(c.year!))ە."
        }
        if has(["کوردی"]) && has(["بەروار", "ساڵ", "چەندە", "چەندی"]) || has(["dîroka kurdî", "bi kurdî"]) {
            let day = kurdishDate(now, timeZone: timeZone)
            return kurmanji
                ? "Îro \(day.day) \(day.month), sala kurdî \(day.year) e."
                : "ئەمڕۆ \(digits(day.day))ی \(day.month)ی \(digits(day.year))ی کوردییە."
        }
        let weekday = calendar.component(.weekday, from: now) // 1 = Sunday
        if has(["چ ڕۆژێکە", "چ ڕۆژە", "کام ڕۆژە", "چ ڕۆژێکی", "çi roj", "kîjan roj"]) {
            if kurmanji { return "Îro \(kurmanjiDays[weekday - 1]) e." }
            formatter.dateFormat = "EEEE"
            return "ئەمڕۆ \(formatter.string(from: now))یە."
        }
        if has(["بەروار", "چەندی مانگە", "ئەمڕۆ چەندە", "dîrok", "îro çend"]) {
            if kurmanji {
                let c = calendar.dateComponents([.day, .month, .year], from: now)
                return "Îro \(kurmanjiDays[weekday - 1]), \(c.day!) \(kurmanjiMonths[c.month! - 1]) \(c.year!) e."
            }
            formatter.dateFormat = "EEEE، d MMMM yyyy"
            return "ئەمڕۆ \(formatter.string(from: now))."
        }
        if has(["سەعات", "کاتژمێر", "کات چەندە", "saet", "seet", "dem çi"]) {
            formatter.dateFormat = "h:mm"
            let time = formatter.string(from: now)
            let hour = calendar.component(.hour, from: now)
            if kurmanji { return "Niha saet \(time) e." }
            let part = (5..<12).contains(hour) ? "بەیانییە" : (12..<15).contains(hour) ? "نیوەڕۆیە" : (15..<19).contains(hour) ? "ئێوارەیە" : "شەوە"
            return "ئێستا کاتژمێر \(time)ی \(part)."
        }
        return nil
    }

    // MARK: Prayer times

    private static func prayerAnswer(_ q: String, kurmanji: Bool, now: Date, place: Place?, calendar: Calendar, formatter: DateFormatter) -> String {
        let times = prayerTimes(on: now, at: place ?? erbil, calendar: calendar)
        formatter.dateFormat = "h:mm"
        let start = calendar.startOfDay(for: now)
        let clock = { (hours: Double) in formatter.string(from: start.addingTimeInterval((hours * 60).rounded() * 60)) }
        // Order: dawn, noon, afternoon, sunset, night.
        let names = kurmanji ? ["Sibê", "Nîvro", "Esr", "Êvar", "Şev"] : ["بەیانی", "نیوەڕۆ", "عەسر", "ئێوارە", "خەوتنان"]
        let keys: [[String]] = [["بەیانی", "فەجر", "sibê", "spêde"], ["نیوەڕۆ", "nîvro"], ["عەسر", "esr", "ikindî"],
                                ["ئێوارە", "مەغریب", "شێوان", "êvar", "mexrib"], ["خەوتنان", "عیشا", "şev", "eşa"]]
        let suffix = place == nil ? (kurmanji ? " (ji bo Hewlêrê)" : " (بۆ هەولێر)") : ""
        if let i = keys.firstIndex(where: { $0.contains { q.contains($0) } }) {
            return kurmanji ? "Nimêja \(names[i]) saet \(clock(times[i])) e\(suffix)." : "بانگی \(names[i]) کاتژمێر \(clock(times[i]))ە\(suffix)."
        }
        let list = zip(names, times).map { "\($0) \(clock($1))" }.joined(separator: kurmanji ? ", " : "، ")
        return kurmanji ? "Demên nimêjê îro\(suffix): \(list)." : "کاتی بانگی ئەمڕۆ\(suffix): \(list)."
    }

    /// Hours after local midnight for dawn, noon, afternoon (Shafi'i), sunset and night prayers.
    /// Muslim World League method (dawn 18°, night 17°), after the public PrayTimes.org formulas.
    static func prayerTimes(on date: Date, at place: Place, calendar: Calendar) -> [Double] {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        let timeZone = Double(calendar.timeZone.secondsFromGMT(for: date)) / 3600
        let rad = Double.pi / 180, lat = place.latitude * rad
        var (y, m) = (Double(c.year!), Double(c.month!))
        if m <= 2 { y -= 1; m += 12 }
        let a = (y / 100).rounded(.down)
        let julian = (365.25 * (y + 4716)).rounded(.down) + (30.6001 * (m + 1)).rounded(.down) + Double(c.day!) + 2 - a + (a / 4).rounded(.down) - 1524.5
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

    /// The result as text, or nil when the question is not a sum. Division by zero gives "".
    static func arithmetic(_ q: String) -> String? {
        guard ["چەند", "çend", "=", "دەکات", "dike"].contains(where: q.contains) else { return nil }
        var spaced = ""
        for ch in q { spaced += "+-×*÷/=".contains(ch) ? " \(ch) " : String(ch) }
        // Tokens: numbers (digits or words) and operators; compound numbers like «بیست و پێنج» are joined.
        var numbers: [Double] = [], ops: [Character] = []
        var lastWord: Double? = nil, pendingAnd = false
        for token in spaced.split(separator: " ").map(String.init) {
            if let value = Double(token) ?? numberWords[token] {
                let isWord = numberWords[token] != nil, last = lastWord ?? 0
                if isWord, last > 0, !pendingAnd, value == 100 || value == 1000, value > last, numbers.count == ops.count + 1 {
                    numbers[numbers.count - 1] *= value // «دوو سەد» = 200
                } else if isWord, pendingAnd, last >= 20, last.truncatingRemainder(dividingBy: 10) == 0, value < last {
                    numbers[numbers.count - 1] += value; ops.removeLast() // «بیست و پێنج» = 25, one number
                } else if numbers.count == ops.count {
                    numbers.append(value)
                } else { return nil }
                lastWord = isWord ? value : nil
                pendingAnd = false
            } else if let op = operators[token], numbers.count == ops.count + 1 {
                ops.append(op)
                pendingAnd = op == "+" && (token == "و" || token == "û")
            }
        }
        guard !ops.isEmpty, numbers.count == ops.count + 1 else { return nil }
        // × and ÷ before + and -.
        var terms = [numbers[0]], signs: [Character] = []
        for (op, n) in zip(ops, numbers.dropFirst()) {
            switch op {
            case "×": terms[terms.count - 1] *= n
            case "÷": if n == 0 { return "" }; terms[terms.count - 1] /= n
            default: terms.append(n); signs.append(op)
            }
        }
        var total = terms[0]
        for (sign, n) in zip(signs, terms.dropFirst()) { total += sign == "+" ? n : -n }
        return total.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")).grouping(.never))
    }

    // MARK: Helpers

    private static let kurmanjiDays = ["yekşem", "duşem", "sêşem", "çarşem", "pêncşem", "în", "şemî"]
    private static let kurmanjiMonths = ["Çile", "Sibat", "Adar", "Nîsan", "Gulan", "Hezîran", "Tîrmeh", "Tebax", "Îlon", "Cotmeh", "Mijdar", "Kanûn"]
    private static let hijriMonths = ["موحەڕەم", "سەفەر", "ڕەبیعی یەکەم", "ڕەبیعی دووەم", "جەمادی یەکەم", "جەمادی دووەم",
                                      "ڕەجەب", "شەعبان", "ڕەمەزان", "شەوال", "زولقەعدە", "زولحیججە"]
    private static let hijriMonthsKurmanji = ["Muherem", "Sefer", "Rebîulewel", "Rebîulaxir", "Cemaziyelewel", "Cemaziyelaxir",
                                              "Receb", "Şeban", "Remezan", "Şewal", "Zîlqede", "Zîlhicce"]
    private static let kurdishMonths = ["خاکەلێوە", "بانەمەڕ", "جۆزەردان", "پووشپەڕ", "گەلاوێژ", "خەرمانان",
                                        "ڕەزبەر", "گەڵاڕێزان", "سەرماوەز", "بەفرانبار", "ڕێبەندان", "ڕەشەمە"]

    /// Kurdish solar date: same months as the Persian calendar, year + 1321 (Nowruz 2026 begins 2726).
    static func kurdishDate(_ date: Date, timeZone: TimeZone) -> (day: Int, month: String, year: Int) {
        var persian = Calendar(identifier: .persian)
        persian.timeZone = timeZone
        let c = persian.dateComponents([.day, .month, .year], from: date)
        return (c.day!, kurdishMonths[c.month! - 1], c.year! + 1321)
    }

    private static func normalize(_ text: String) -> String {
        let eastern = Array("٠١٢٣٤٥٦٧٨٩"), persian = Array("۰۱۲۳۴۵۶۷۸۹")
        return String(text.lowercased().map { ch -> Character in
            if let i = eastern.firstIndex(of: ch) ?? persian.firstIndex(of: ch) { return Character(String(i)) }
            switch ch {
            case "ك": return "ک"
            case "ي", "ى": return "ی"
            case "ة": return "ە"
            case "؟", "?", "،", ",", ".", "!": return " "
            default: return ch
            }
        })
    }

    private static func digits(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "ckb")).grouping(.never)) }
    private static func sorani(_ ascii: String) -> String {
        let eastern = Array("٠١٢٣٤٥٦٧٨٩")
        return String(ascii.map { $0.wholeNumberValue.map { eastern[$0] } ?? ($0 == "." ? "٫" : $0) })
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

#if canImport(UIKit)
import AVFoundation

extension QuickAnswer.Action {
    /// Runs the command. Returns a Kurdish sentence to say if it failed, nil on success. `.stop` is the app's job.
    @MainActor func perform() -> String? {
        switch self {
        case .torch(let on):
            guard let camera = AVCaptureDevice.default(for: .video), camera.hasTorch, (try? camera.lockForConfiguration()) != nil else {
                return "ببورە، چراکە کار ناکات."
            }
            camera.torchMode = on ? .on : .off
            camera.unlockForConfiguration()
        case .brightness(let up):
            guard let screen = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.screen }).first else {
                return "ببورە، ناتوانم ڕووناکی بگۆڕم."
            }
            screen.brightness = min(1, max(0.05, screen.brightness + (up ? 0.25 : -0.25)))
        case .stop:
            break
        }
        return nil
    }
}
#endif

/// Answers a question in Sorani Kurdish with SoftMaxRD/Qwen3.5-2B-Kurdish-Sorani (Q4_K_M GGUF) on llama.cpp.
/// Keeps the conversation for follow-up questions. Not thread-safe: call from one background queue.
final class Assistant {
    static let modelFile = "qwen3.5-2b-sorani-q4_k_m.gguf"

    enum Failure: LocalizedError {
        case missingRuntime, missingModel, modelLoad, tooLong, inference

        var errorDescription: String? {
            switch self {
            case .missingRuntime: return "The answer engine is missing from this build."
            case .missingModel: return "Copy \(Assistant.modelFile) to Every Kurdish Voice in Files."
            case .modelLoad: return "The answer model could not be loaded."
            case .tooLong: return "The question is too long."
            case .inference: return "No answer was produced. Try again."
            }
        }
    }

    // The system prompt from the model card, plus: answer briefly and warmly (replies are read aloud).
    static let systemPrompt = "تۆ یاریدەدەرێکی زیرەک و بەتوانایت کە بە کوردیی سۆرانیی ستاندارد و ڕوون وەڵام دەدەیتەوە. وەڵامەکانت کورت و گەرم و دۆستانە بن."

#if canImport(llama)
    private let model: OpaquePointer
    private let context: OpaquePointer
    private let vocab: OpaquePointer
    private let sampler: UnsafeMutablePointer<llama_sampler>
    private let batch: OpaquePointer
    private let contextSize: Int32 = 4096
    private var position: Int32 = 0

    init(modelURL: URL = URL.documentsDirectory.appendingPathComponent(Assistant.modelFile)) throws {
        guard FileManager.default.fileExists(atPath: modelURL.path) else { throw Failure.missingModel }
        llama_backend_init()
        guard let model = modelURL.path.withCString({ llama_model_load_from_file($0, llama_model_default_params()) }) else {
            throw Failure.modelLoad
        }
        var params = llama_context_default_params()
        params.n_ctx = UInt32(contextSize)
        params.n_batch = UInt32(contextSize) // the whole prompt goes in one llama_process call
        guard let context = llama_init_from_model(model, params), let batch = llama_batch_ext_init(context) else {
            llama_model_free(model)
            throw Failure.modelLoad
        }
        self.model = model
        self.context = context
        self.batch = batch
        vocab = llama_model_get_vocab(model)

        // Settings from the model card: temperature 0.2, top-p 0.9, repetition penalty 1.05.
        sampler = llama_sampler_chain_init(llama_sampler_chain_default_params())
        llama_sampler_chain_add(sampler, llama_sampler_init_top_k(40))
        llama_sampler_chain_add(sampler, llama_sampler_init_penalties(llama_vocab_n_tokens(vocab), 64, 1.05, 0, 0))
        llama_sampler_chain_add(sampler, llama_sampler_init_top_p(0.9, 1))
        llama_sampler_chain_add(sampler, llama_sampler_init_temp(0.2))
        llama_sampler_chain_add(sampler, llama_sampler_init_dist(LLAMA_DEFAULT_SEED))
    }

    deinit {
        llama_sampler_free(sampler)
        llama_batch_ext_free(batch)
        llama_free(context)
        llama_model_free(model)
    }

    /// Forgets the conversation. Reminders and other app data are untouched.
    func newConversation() {
        llama_memory_clear(llama_get_memory(context), true)
        llama_sampler_reset(sampler)
        position = 0
    }

    /// Text question in, Sorani text answer out. Blocks for a few seconds; never call on the main thread.
    func answer(_ question: String, maxTokens: Int32 = 256) throws -> String {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        // ChatML as in the model's chat_template.jinja, with thinking off (empty <think> block).
        let turn = "<|im_start|>user\n\(question)<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n"
        var prompt = tokens(position == 0 ? system + turn : "<|im_end|>\n" + turn)
        // shortcut: when the context fills up, start over and forget earlier turns; upgrade to summarising if follow-ups suffer.
        if position + Int32(prompt.count) + maxTokens > contextSize {
            newConversation()
            prompt = tokens(system + turn)
        }
        guard Int32(prompt.count) + maxTokens <= contextSize else { throw Failure.tooLong }
        try process(prompt)

        var bytes: [UInt8] = []
        for _ in 0..<maxTokens {
            let token = llama_sampler_sample(sampler, context, -1)
            if llama_vocab_is_eog(vocab, token) { break }
            bytes += piece(token)
            try process([token])
        }
        // Decode once at the end: one Kurdish letter can be split across two tokens.
        let text = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw Failure.inference }
        return text
    }

    private var system: String { "<|im_start|>system\n\(Assistant.systemPrompt)<|im_end|>\n" }

    private func process(_ tokens: [llama_token]) throws {
        llama_batch_ext_clear(batch)
        for token in tokens {
            let index = llama_batch_ext_add_token(batch, 0, token)
            guard index >= 0 else { throw Failure.tooLong }
            var pos = position
            llama_batch_ext_set_pos(batch, index, &pos)
            position += 1
        }
        llama_batch_ext_set_output_logits(batch, Int32(tokens.count) - 1, true)
        guard llama_process(context, LLAMA_PROCESS_TYPE_DECODE, batch) == 0 else { throw Failure.inference }
    }

    private func tokens(_ text: String) -> [llama_token] {
        let utf8 = Array(text.utf8CString)
        var result = [llama_token](repeating: 0, count: utf8.count + 1)
        let count = llama_tokenize(vocab, utf8, Int32(utf8.count - 1), &result, Int32(result.count), false, true)
        return Array(result.prefix(Int(max(count, 0))))
    }

    private func piece(_ token: llama_token) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 64)
        let count = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        return buffer.prefix(Int(max(count, 0))).map { UInt8(bitPattern: $0) }
    }
#else
    init(modelURL: URL? = nil) throws { throw Failure.missingRuntime }
    func newConversation() {}
    func answer(_ question: String, maxTokens: Int32 = 256) throws -> String { throw Failure.missingRuntime }
#endif
}
