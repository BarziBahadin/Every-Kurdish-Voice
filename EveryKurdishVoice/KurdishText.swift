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
}
