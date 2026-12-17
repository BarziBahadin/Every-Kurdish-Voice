import Foundation

/// Repairs what the speech model gets wrong in reminder and timer requests, before anything reads them:
/// «بیرم پخەرەوە دەدەقەیتر نان بخۆم» → «بیرم بخەرەوە دە دەقەی تر نان بخۆم».
/// It changes nothing unless it hears "remind me", or a timer together with a length of time, so dictation stays as said.
/// The sentences it was made from: .scratch/voice-commands/real/.
enum SpokenTime {
    private static let reminders: [(String, String)] = [
        ("بیرم", "بخەرەوە"), ("بیرم", "بخەرۆ"), ("بیرم", "بخەوە"), ("بیرم", "بهێنەرەوە"),
        ("یادم", "بخەرەوە"), ("یادم", "بخەرۆ"), ("ئاگادارم", "بکەرەوە"), ("ئاگادارم", "بکەرۆ"),
    ]
    private static let units = ["خولەک", "دەقە", "دەقیقە", "سەعات"]
    private static let numbers = ["یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "یانزە", "دوازدە", "دوانزە",
                                  "پازدە", "بیست", "سی", "چل", "پەنجا", "نیو"].sorted { $0.count > $1.count }

    /// Stop, cancel, how much is left, don't: not a new timer.
    private static let otherwise = ["وەست", "ڕاگر", "راگر", "کوژ", "لابە", "لادە", "بسڕ", "بسر", "ماوە", "چەند", "مەنێ", "مەنی"]

    static func repair(_ text: String) -> String {
        let words = KurdishText.letters(text).split { $0.isWhitespace || ($0.isPunctuation && $0 != ":") }.map(String.init)
        if let asked = remindMe(words) { return times(asked).words.joined(separator: " ") }
        guard let i = words.firstIndex(where: isTimer) else { return text }
        var (fixed, found) = times(words)
        guard found, let at = fixed.firstIndex(of: words[i]) else { return text }
        fixed[at] = "تایمەر"
        // A timer with a length of time is clear without "set", and that verb is often misheard.
        if !words.contains(where: { word in otherwise.contains { word.contains($0) } }) { fixed.append("دابنێ") }
        return fixed.joined(separator: " ")
    }

    /// The words with «بیرم بخەرەوە» written right, or nil when nobody asked for a reminder.
    private static func remindMe(_ words: [String]) -> [String]? {
        for i in words.indices.dropLast() where !["مە", "نە"].contains(where: words[i + 1].hasPrefix) {  // "don't remind me"
            for (first, second) in reminders where distance(words[i], first) <= 1 && distance(words[i], first) + distance(words[i + 1], second) <= 2 {
                var fixed = words
                fixed[i] = first
                fixed[i + 1] = first == "ئاگادارم" ? "بکەرەوە" : "بخەرەوە"
                return fixed
            }
        }
        return nil
    }

    /// «تایمەر», «پایمەر», «تایمەرێکم»: one wrong letter, and an ending.
    private static func isTimer(_ word: String) -> Bool {
        (5...7).contains { word.count >= $0 && word.count - $0 <= 4 && distance(String(word.prefix($0)), "تایمەر") <= 1 }
    }

    /// Splits and corrects lengths of time: «دەخولەک» → «دە خولەک», «دە دەقیتر» → «دە دەقەی تر».
    private static func times(_ words: [String]) -> (words: [String], found: Bool) {
        var out: [String] = [], found = false, i = 0
        while i < words.count {
            let numberBefore = out.last.map { numbers.contains($0) || $0.allSatisfy(\.isNumber) } ?? false
            // The model can also cut a word in two: «خووڵە ک».
            let cut = i + 1 < words.count && words[i + 1].count <= 2 && !numbers.contains(words[i + 1]) && !["و", "تر"].contains(words[i + 1])
            var read = length(words[i], numberBefore), used = 1
            if read == nil, cut { read = length(words[i] + words[i + 1], numberBefore); used = 2 }
            if let read {
                out += read
                found = true
            } else {
                out.append(words[i])
                used = 1
            }
            i += used
        }
        return (out, found)
    }

    private static func length(_ word: String, _ numberBefore: Bool) -> [String]? {
        let later = word.hasSuffix("تر") && word.count > 5
        let body = later ? String(word.dropLast(2)) : word
        func unit(_ said: some StringProtocol) -> String? {
            units.first { said.first == $0.first && [$0, $0 + "ی"].contains { distance(String(said), $0) <= 1 } }
        }
        let tail = later ? ["تر"] : []
        if let unit = unit(body) { return numberBefore || later ? [later ? unit + "ی" : unit] + tail : nil }
        for number in numbers where body.hasPrefix(number) {
            if let unit = unit(body.dropFirst(number.count)) { return [number, later ? unit + "ی" : unit] + tail }
        }
        return nil
    }

    private static func distance(_ a: String, _ b: String) -> Int { WakeWord.distance(Array(plain(a)), Array(plain(b))) }

    /// Letters the models swap freely count as the same: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی.
    private static func plain(_ word: String) -> String {
        String(word.map { ["ڵ": "ل", "ڕ": "ر", "ۆ": "و", "ێ": "ی"][$0] ?? $0 })
    }
}
