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
    /// Token 0 (the CTC blank) is always allowed.
    static func allowedTokens(_ pieces: [String]) -> [Bool] {
        pieces.enumerated().map { index, piece in index == 0 || canWrite(piece) }
    }

    private static let lookAlikes = [("ھ", "ه"), ("ه\u{200C}", "ە"), ("ي", "ی"), ("ى", "ی"), ("ك", "ک"), ("ة", "ە"),
                                     ("\u{200C}", ""), ("\u{200D}", ""), ("ـ", "")]

    static func letters(_ text: String) -> String {
        lookAlikes.reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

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
