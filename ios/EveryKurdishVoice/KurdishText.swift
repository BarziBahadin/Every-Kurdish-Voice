import Foundation

/// The one place that turns Arabic-keyboard look-alikes into Kurdish letters, for every matcher
/// (calling, wake word, answers, spoken text). Order matters: ه plus a zero-width non-joiner is ە,
/// so that pair is replaced before the joiners are removed; ھ (another keyboard's h) first of all.
enum KurdishText {
    /// Letters Kurdish is written with: Arabic script (Sorani, Southern, Hawrami), Latin Kurmanji, digits,
    /// punctuation and the zero-width non-joiner. Anything else (Cyrillic, Han, Greek…) is not Kurdish.
    private static let kurmanjiLetters = Set("çÇêÊîÎûÛşŞ".unicodeScalars)

    static func canWrite(_ piece: String) -> Bool {
        piece.unicodeScalars.allSatisfy { scalar in
            (0x20...0x7E).contains(scalar.value) || (0x0600...0x06FF).contains(scalar.value)
                || scalar.value == 0x200C || kurmanjiLetters.contains(scalar)
        }
    }

    /// One flag per token of a multilingual model's vocabulary: true when the token can appear in Kurdish.
    /// Token 0 (the CTC blank) is always allowed. `latin: false` also blocks Latin letters.
    static func allowedTokens(_ pieces: [String], latin: Bool = true) -> [Bool] {
        pieces.enumerated().map { index, piece in
            index == 0 || canWrite(piece) && (latin || !piece.unicodeScalars.contains(where: isLatin))
        }
    }

    private static func isLatin(_ scalar: Unicode.Scalar) -> Bool {
        ("a"..."z").contains(scalar) || ("A"..."Z").contains(scalar) || kurmanjiLetters.contains(scalar)
    }

    /// Latin letters mean Kurmanji; the first letter decides. nil without letters («١١٢»).
    static func isKurmanji(_ text: String) -> Bool? {
        text.unicodeScalars.first(where: \.properties.isAlphabetic).map(isLatin)
    }

    /// The language chosen in Settings (Kurmanji and Badini share one), for what is shown or said without a sentence to follow.
    static var interfaceIsKurmanji: Bool { UserDefaults.standard.string(forKey: "interfaceLanguage") == "kmr" }

    private static let lookAlikes = [("ھ", "ه"), ("ه\u{200C}", "ە"), ("ي", "ی"), ("ى", "ی"), ("ك", "ک"), ("ة", "ە"),
                                     ("\u{200C}", ""), ("\u{200D}", ""), ("ـ", "")]

    static func letters(_ text: String) -> String {
        lookAlikes.reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    /// Every transcript (Live Sorani, Whisper, OmniASR) passes here before it is shown or saved.
    /// Kurdish letters are normalised; anything Kurdish can't be written with (Cyrillic, Han, emoji…) is
    /// dropped, and the drop is logged in Debug. An empty result means nothing Kurdish was heard.
    static func transcript(_ text: String) -> String {
        var dropped = ""
        let kept = letters(text).unicodeScalars.compactMap { scalar -> Character? in
            if let digit = persianDigits.firstIndex(of: scalar) { return Character(UnicodeScalar(0x0660 + digit)!) }
            if canWrite(String(scalar)) { return Character(scalar) }
            dropped.unicodeScalars.append(scalar)
            return nil
        }
#if DEBUG
        if !dropped.isEmpty { print("EKV_NOT_KURDISH dropped=«\(dropped)»") }
#endif
        return String(kept).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static let persianDigits = Array("۰۱۲۳۴۵۶۷۸۹".unicodeScalars)

    /// Morning, noon, evening or night for an hour of the day: the one table for answers, reminders and the voice.
    static func partOfDay(_ hour: Int) -> (sorani: String, kurmanji: String, badini: String) {
        switch hour {
        case 5..<12: ("بەیانی", "sibehê", "سپێدێ")
        case 12..<15: ("نیوەڕۆ", "nîvro", "نیڤرۆ")
        case 15..<20: ("ئێوارە", "êvarê", "ئێڤارێ")
        default: ("شەو", "şevê", "شەڤێ")
        }
    }
}
