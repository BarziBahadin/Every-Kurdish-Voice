import Foundation

/// Finds the wake word «برادەر» in live Sorani text and returns what was said after it.
/// Pure Foundation, so it is checked on the Mac (.scratch/wake-word/main.swift).
enum WakeWord {
    static let forms = ["برادەر", "برادەرە"]
    /// Letters that start an ending: «برادەرەکەم» is "my friend", not the wake word.
    private static let endingStarts: Set<Character> = ["ە", "ی", "م", "ت", "ا", "ێ"]

    static func normalize(_ text: String) -> String {
        var text = text
        for (from, to) in ["ي": "ی", "ى": "ی", "ك": "ک", "ة": "ە", "\u{200C}": "", "\u{200D}": ""] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        return text
    }

    /// The command after the wake word, or nil when there is no wake word yet.
    /// Live text can show «برادەر» before «ەکەم» arrives, so a wake word that is still the last
    /// word only counts once the text is `final`. Costs about one word of delay (0.3 to 0.6 s).
    static func command(in text: String, final: Bool = false) -> String? {
        let words = normalize(text).split(whereSeparator: \.isWhitespace)
            .map { String($0).trimmingCharacters(in: .punctuationCharacters) }
        for (i, word) in words.enumerated() {
            let next = i + 1 < words.count ? words[i + 1] : ""
            var used = 0
            if close(word) {
                used = 1
            } else if !next.isEmpty, close(word + next) {  // «برا دەر»
                used = 2
            } else if word.hasPrefix(forms[0]), word.count - forms[0].count >= 3,
                      !endingStarts.contains(word[word.index(word.startIndex, offsetBy: forms[0].count)]) {
                // «برادەربیرم»: glued to the next word.
                return ([String(word.dropFirst(forms[0].count))] + words[(i + 1)...]).joined(separator: " ")
            }
            if used > 0, i + used < words.count || final {
                return words[(i + used)...].joined(separator: " ")
            }
        }
        return nil
    }

    /// One edit away from a wake form, so «برادر» or «بەرادەر» still wakes.
    /// A word spelled «برادەر…» must be exact: «برادەری» ("friend of") is one edit from «برادەرە».
    private static func close(_ word: String) -> Bool {
        if word.hasPrefix(forms[0]) { return forms.contains(word) }
        return word.count >= 5 && forms.contains { distance(Array(word), Array($0)) <= 1 }
    }

    private static func distance(_ a: [Character], _ b: [Character]) -> Int {
        var row = Array(0...b.count)
        for (i, x) in a.enumerated() {
            var previous = row[0]
            row[0] = i + 1
            for (j, y) in b.enumerated() {
                (previous, row[j + 1]) = (row[j + 1], min(row[j + 1] + 1, row[j] + 1, previous + (x == y ? 0 : 1)))
            }
        }
        return row[b.count]
    }
}

/// Lets the speech model run only while there is sound. While nobody speaks this costs ~0.3% of
/// the model's CPU (Mac measurement, .scratch/wake-word/README.md).
/// Feed 16 kHz mono blocks; it returns the blocks to pass to the model, including 0.6 s from just
/// before the sound started, so the first syllable of «برادەر» isn't cut.
struct WakeGate {
    var threshold = 0.01  // RMS, 0…1. Use the calibrated SpeechWindow threshold when there is one.
    private var preRoll: [[Int16]] = []
    private var preRollSamples = 0
    private var quietSamples = 0
    private(set) var open = false
    static let preRollLimit = 9_600   // 0.6 s
    static let hangover = 32_000      // 2 s of quiet closes the gate (older speakers pause)

    /// Blocks for the model. `segmentEnded` turns true on the push that closes the gate:
    /// finish that model stream and check `WakeWord.command(in:final: true)`.
    mutating func push(_ block: [Int16]) -> (blocks: [[Int16]], segmentEnded: Bool) {
        let loud = Self.rms(block) > threshold
        if open {
            quietSamples = loud ? 0 : quietSamples + block.count
            if quietSamples >= Self.hangover {
                open = false
                quietSamples = 0
                return ([block], true)
            }
            return ([block], false)
        }
        preRoll.append(block)
        preRollSamples += block.count
        while preRollSamples - (preRoll.first?.count ?? 0) >= Self.preRollLimit {
            preRollSamples -= preRoll.removeFirst().count
        }
        guard loud else { return ([], false) }
        open = true
        defer { preRoll = []; preRollSamples = 0 }
        return (preRoll, false)
    }

    static func rms(_ block: [Int16]) -> Double {
        guard !block.isEmpty else { return 0 }
        let sum = block.reduce(0.0) { $0 + Double($1) * Double($1) }
        return (sum / Double(block.count)).squareRoot() / 32_768
    }
}
