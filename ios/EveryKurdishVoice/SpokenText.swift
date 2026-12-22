import Foundation

/// Which voice speaks: Sorani (also Southern Kurdish and Hawrami) or Kurmanji (also Badini).
enum VoiceVariety: String { case sorani, kurmanji }

/// Turns written Kurdish into what the voice should say. Pure text, so it is tested on the Mac:
/// .scratch/tts/tests/run.sh
enum SpokenText {
    /// Writes numbers out as words, because the voices can't read digits (Latin, Arabic or Persian).
    static func spoken(_ text: String, _ variety: VoiceVariety) -> String {
        var text = replacing(#"(?<!\d)(\d{1,2}):(\d{2})(?!\d)"#, in: text) { groups in
            let (hour, minute) = (number(groups[1]), number(groups[2]))
            guard hour < 24, minute < 60 else { return nil }
            return Reply.time(hour, minute, variety, withPart: hour == 0 || hour > 12)
        }
        // Dates: 14/12/2026, 14/12 or 2026-12-14 become "14, month 12, 2026".
        func date(_ day: Int, _ month: Int, _ year: Int?) -> String? {
            guard (1...31).contains(day), (1...12).contains(month) else { return nil }
            let sorani = variety == .sorani
            let parts = [Reply.words(day, variety), (sorani ? "مانگی " : "meha ") + Reply.words(month, variety)]
                + (year.map { [Reply.words($0, variety)] } ?? [])
            return parts.joined(separator: sorani ? "، " : ", ")
        }
        text = replacing(#"(?<!\d)(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)"#, in: text) { g in
            date(number(g[3]), number(g[2]), number(g[1]))
        }
        text = replacing(#"(?<![\d/])(\d{1,2})/(\d{1,2})(?:/(\d{4}))?(?![\d/])"#, in: text) { g in
            date(number(g[1]), number(g[2]), g[3].isEmpty ? nil : number(g[3]))
        }
        // Phone numbers start with 0 or +: digit by digit, pausing between groups.
        text = replacing(#"(?<![\d\w])(?:\+|(?=[0٠۰]))\d(?:[ \-]?\d){6,}(?!\d)"#, in: text) { groups in
            let written = groups[0].hasPrefix("+") ? String(groups[0].dropFirst()) : groups[0]
            var parts = written.split(whereSeparator: { $0 == " " || $0 == "-" }).map(String.init)
            if parts.count == 1, written.count == 11 {
                let d = Array(written)
                parts = [String(d[0..<4]), String(d[4..<7]), String(d[7...])]
            }
            return parts.map(digitByDigit(variety)).joined(separator: variety == .sorani ? "، " : ", ")
        }
        var result = "", digits = ""
        func flush() {
            // Past a billion, a number is more likely a code than an amount: read it digit by digit.
            if !digits.isEmpty { result += digits.count > 9 ? digitByDigit(variety)(digits) : Reply.words(number(digits), variety) }
            digits = ""
        }
        for character in text {
            if let value = character.wholeNumberValue, character.isNumber {
                digits += String(value)
            } else {
                flush()
                result.append(character)
            }
        }
        flush()
        return result
    }

    private static func digitByDigit(_ variety: VoiceVariety) -> (String) -> String {
        { $0.map { Reply.words($0.wholeNumberValue ?? 0, variety) }.joined(separator: " ") }
    }

    /// The value of a digit string in any script (1, ١ or ۱).
    private static func number(_ digits: String) -> Int {
        digits.reduce(0) { $0 * 10 + ($1.wholeNumberValue ?? 0) }
    }

    /// Replaces each match of `pattern` with `transform(groups)`, or leaves it when that returns nil.
    private static func replacing(_ pattern: String, in text: String, _ transform: ([String]) -> String?) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        var result = text
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            let groups = (0..<match.numberOfRanges).map { i -> String in
                Range(match.range(at: i), in: text).map { String(text[$0]) } ?? ""
            }
            if let spoken = transform(groups), let range = Range(match.range, in: result) {
                result.replaceSubrange(range, with: spoken)
            }
        }
        return result
    }

    /// The exact text a voice receives: numbers in words, then letters the voice knows.
    /// Character voices read letters, not digits or Arabic-keyboard look-alikes.
    /// The Sorani voice knows Arabic punctuation (؟ ، ؛), so Latin marks become Arabic ones.
    /// It was trained on decomposed text: ئ is ي plus a hamza mark, so the text is decomposed too.
    /// Southern Kurdish and Hawrami use this voice too: their extra letters ۊ ڎ ۉ become the nearest Sorani ones.
    static func normalised(_ text: String, _ variety: VoiceVariety) -> String {
        let text = spoken(text, variety)
        switch variety {
        case .kurmanji:
            return text.lowercased()
        case .sorani:
            var text = KurdishText.letters(text)
            for (from, to) in [("ۊ", "وو"), ("ڎ", "د"), ("ۉ", "و"), ("?", "؟"), (",", "،"), (";", "؛")] {
                text = text.replacingOccurrences(of: from, with: to)
            }
            return text.decomposedStringWithCanonicalMapping
        }
    }

    /// Splits after sentence ends, keeping the mark for the tune, so long answers start playing quickly.
    static func sentences(_ text: String) -> [String] {
        var sentences: [String] = [], current = ""
        for character in text {
            if character != "\n" { current.append(character) }
            if ".!?؟\n".contains(character) {
                sentences.append(current)
                current = ""
            }
        }
        sentences.append(current)
        return sentences.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains(where: \.isLetter) }
    }
}

/// What the app says aloud: short, warm and simple, for older listeners.
/// Draft wording; a native speaker of each variety should check it (see .scratch/tts/phrases.md).
enum Reply {
    case listening, wait, done, cancelled, notUnderstood, notFound
    case confirm(String)               // repeats the request back before acting
    case calling(String)               // a name or a family word, e.g. کوڕەکەت / kurê te
    case reminderSet(hour: Int, minute: Int)  // 24-hour clock
    case reminderDue(String)
    case hint                          // sounded like a request, but nothing matched
    case saved                         // confirmed text that is no request
    case earlier(String)               // what the app did before the correction: its reply then
    case limit(Int)                    // the recording reached its longest length, in seconds

    func text(_ variety: VoiceVariety) -> String {
        let sorani = variety == .sorani
        switch self {
        case .listening: return sorani ? "بەڵێ، گوێم لێتە." : "Erê, ez guhdarî te dikim."
        case .wait: return sorani ? "تۆزێک چاوەڕێ بکە." : "Hinekî li bendê be."
        // "باشە، کرا." and "باشە، نایکەم." were often misheard in the round-trip check (phrase_check.py).
        case .done: return sorani ? "باشە، تەواو بوو." : "Temam, hat kirin."
        case .cancelled: return sorani ? "باشە، هیچ ناکەم." : "Baş e, ez nakim."
        case .notUnderstood:
            return sorani ? "ببورە، تێنەگەیشتم. تکایە دووبارەی بکەرەوە."
                          : "Bibore, min fêm nekir. Ji kerema xwe dîsa bêje."
        case .notFound: return sorani ? "ببورە، ئەو ناوەم نەدۆزییەوە." : "Bibore, min ew nav nedît."
        case .confirm(let request): return sorani ? "باشە، گوتت: \(request). ڕاستە؟" : "Baş e, te got: \(request). Rast e?"
        case .calling(let name): return sorani ? "ئێستا پەیوەندی بە \(name) دەکەم." : "Niha ez li \(name) digerim."
        case .reminderSet(let hour, let minute):
            let time = Self.time(hour, minute, variety)
            let clock = Self.minutesAfter(hour, minute, variety) ? "" : "سەعات "
            return sorani ? "باشە، \(clock)\(time)، بیرت دەخەمەوە." : "Baş e, saet \(time), ez ê bînim bîra te."
        // They name the buttons «چی بڵێم؟» and «دووبارە قسە بکە» as the screen does. Kurmanji not yet checked by a native speaker.
        case .hint: return sorani ? "تێنەگەیشتم چیت دەوێت. دەست لە «چی بڵێم؟» بدە." : "Min fêm nekir tu çi dixwazî. «Çi bêjim?» bitikîne."
        case .saved: return sorani ? "باشە، نووسینەکەم پاشەکەوت کرد. ئەمە داوایەک نییە کە بیزانم. دەست لە «چی بڵێم؟» بدە."
                                   : "Baş e, min nivîs tomar kir. Ev ne daxwazek e ku ez dizanim. «Çi bêjim?» bitikîne."
        case .earlier(let reply): return sorani ? "پێش ڕاستکردنەوەکە: «\(reply)»" : "Berî rastkirinê: «\(reply)»"
        case .limit(let seconds):
            return sorani ? "دوای \(Self.words(seconds, variety)) چرکە وەستام. ئەگەر ماوتە، دووبارە قسە بکە."
                          : "Piştî \(Self.words(seconds, variety)) çirkeyan min rawestand. Heke hîn heye, dîsa biaxive."
        case .reminderDue(let item): return sorani ? "کاتی \(item) هات." : "Wexta \(item) hat."
        }
    }

    /// "nine and a half, morning": the voices can't read digits. The commas add short pauses,
    /// which made spoken times easier to hear in the Mac round-trip test (.scratch/tts/README.md).
    /// `withPart` adds the part of the day ("morning"); written times leave it out when 9:30 could be either.
    static func time(_ hour: Int, _ minute: Int, _ variety: VoiceVariety, withPart: Bool = true) -> String {
        let sorani = variety == .sorani
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        let and = sorani ? " و " : " û "
        let minutes = minute == 0 ? "" : minute == 30 ? and + (sorani ? "نیو" : "nîv")
            : and + words(minute, variety) + (sorani ? " خولەک" : " deqîqe")
        let clock = minutesAfter(hour, minute, variety)
            ? (minute == 30 ? "نیو سەعات" : words(minute, variety) + " خولەک") + " دوای " + words(twelve, variety)
            : words(twelve, variety) + minutes
        guard withPart else { return clock }
        let part = sorani ? KurdishText.partOfDay(hour).sorani : KurdishText.partOfDay(hour).kurmanji
        return clock + (sorani ? "، " : ", ") + part
    }

    /// Sorani "نۆ و …" blends into one word and the hour gets lost, so 9:30 is said
    /// "نیو سەعات دوای نۆ" (half an hour past nine). Other hours were heard fine.
    static func minutesAfter(_ hour: Int, _ minute: Int, _ variety: VoiceVariety) -> Bool {
        variety == .sorani && hour % 12 == 9 && minute > 0
    }

    /// A whole number in words: 0 to 999,999,999.
    static func words(_ n: Int, _ variety: VoiceVariety) -> String {
        let sorani = variety == .sorani
        let ones = sorani
            ? ["سفر", "یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "دوازدە",
               "سیازدە", "چواردە", "پازدە", "شازدە", "حەڤدە", "هەژدە", "نۆزدە"]
            : ["sifir", "yek", "du", "sê", "çar", "pênc", "şeş", "heft", "heşt", "neh", "deh", "yanzdeh", "diwanzdeh",
               "sêzdeh", "çardeh", "panzdeh", "şanzdeh", "hivdeh", "hejdeh", "nozdeh"]
        let tens = sorani ? ["", "", "بیست", "سی", "چل", "پەنجا", "شەست", "حەفتا", "هەشتا", "نەوەد"]
                          : ["", "", "bîst", "sî", "çil", "pêncî", "şêst", "heftê", "heştê", "nod"]
        let and = sorani ? " و " : " û "
        let (hundred, thousand, million) = sorani ? ("سەد", "هەزار", "ملیۆن") : ("sed", "hezar", "milyon")
        guard n >= 0, n < 1_000_000_000 else { return String(n) }
        if n < 20 { return ones[n] }
        if n < 100 { return tens[n / 10] + (n % 10 == 0 ? "" : and + ones[n % 10]) }
        // Above 99: join the parts with "and", and drop "one" before hundred and thousand.
        var parts: [String] = []
        if n >= 1_000_000 { parts.append(words(n / 1_000_000, variety) + " " + million) }
        let thousands = n / 1_000 % 1_000
        if thousands == 1 { parts.append(thousand) } else if thousands > 1 { parts.append(words(thousands, variety) + " " + thousand) }
        let hundreds = n / 100 % 10
        if hundreds == 1 { parts.append(hundred) } else if hundreds > 1 { parts.append(ones[hundreds] + " " + hundred) }
        if n % 100 > 0 { parts.append(words(n % 100, variety)) }
        return parts.joined(separator: and)
    }
}
