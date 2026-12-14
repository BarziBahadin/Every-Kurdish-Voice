import Foundation

/// The one place that turns Arabic-keyboard look-alikes into Kurdish letters, for every matcher
/// (calling, wake word, answers, spoken text). Order matters: ه plus a zero-width non-joiner is ە,
/// so that pair is replaced before the joiners are removed; ھ (another keyboard's h) first of all.
enum KurdishText {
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
