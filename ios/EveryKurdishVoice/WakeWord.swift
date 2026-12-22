import Foundation

/// Finds the wake word «برادەر» in live Sorani text and returns what was said after it.
/// Pure Foundation, so it is checked on the Mac (.scratch/wake-word/main.swift).
enum WakeWord {
    static let forms = ["برادەر", "برادەرە"]
    /// Letters that start an ending: «برادەرەکەم» is "my friend", not the wake word.
    private static let endingStarts: Set<Character> = ["ە", "ی", "م", "ت", "ا", "ێ"]

    static func normalize(_ text: String) -> String { KurdishText.letters(text) }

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

    static func distance(_ a: [Character], _ b: [Character]) -> Int {
        Int(distance(a, b, swap: { $0 == $1 ? 0 : 1 }, drop: { _ in 1 }))
    }

    /// With a price for every letter heard as another, and for every letter lost or added.
    static func distance(_ a: [Character], _ b: [Character], swap: (Character, Character) -> Double, drop: (Character) -> Double) -> Double {
        var row = b.reduce(into: [0.0]) { $0.append($0.last! + drop($1)) }
        for x in a {
            var previous = row[0]
            row[0] += drop(x)
            for (j, y) in b.enumerated() {
                (previous, row[j + 1]) = (row[j + 1], min(row[j + 1] + drop(x), row[j] + drop(y), previous + swap(x, y)))
            }
        }
        return row[b.count]
    }
}

/// Lets the speech model run only while there is sound, and decides when what was said is complete. While nobody
/// speaks this costs ~0.3% of the model's CPU (Mac measurement, .scratch/wake-word/README.md).
/// Feed 16 kHz mono blocks with `push` and give every chunk the model wrote to `heard`. Each opening is one model pass.
struct WakeGate {
    enum Request: Equatable {
        case command(String)  // what followed «برادەر»
        case answer(String)   // a strict yes or no to an open question, without «برادەر»

        var text: String {
            switch self { case .command(let text), .answer(let text): return text }
        }
    }

    struct Step {
        /// Blocks for the open pass, or for a new one.
        var feed: [[Int16]] = []
        /// The pass is over, after `feed`.
        var end: End?
        /// The first blocks of the next pass, when sound goes on.
        var next: [[Int16]] = []
    }

    /// The end of a pass. After quiet the model may still write its last word; otherwise `text` is all of it.
    struct End {
        fileprivate(set) var text: String?
        fileprivate var wholeAnswer: Bool

        func request(final: String, asked: Bool) -> Request? {
            let said = text ?? final
            if let command = WakeWord.command(in: said, final: true) { return command.isEmpty ? nil : .command(command) }
            return wholeAnswer && asked && CallMatcher.roomAnswer(said) != nil ? .answer(said) : nil
        }
    }

    var threshold = 0.01  // RMS, 0…1. Use the calibrated SpeechWindow threshold when there is one.
    private(set) var open = false
    static let preRollLimit = 9_600       // 0.6 s before the sound, so the first syllable of «برادەر» isn't cut
    static let hangover = 48_000          // 3 s of quiet ends a command (owner's rule: older speakers pause)
    static let still = 64_000             // the same 3 s in a noisy room: no new words; the model writes up to 1 s late
    static let limit = 320_000            // 20 s without «برادەر»: start a new pass
    static let overlap = 32_000           // 2 s go into both passes, so a wake word on the cut is whole in the next one
    static let longestCommand = 192_000   // 12 s after «برادەر» with a TV that never stops
    static let echo = 6_400               // 0.4 s: the app's own voice still in the room
    private static let gap = 3_200        // 0.2 s of quiet before the first word: nobody was in the middle of a sentence
    private static let lateWord = 24_000  // or 1.5 s without words (the model writes up to 1 s late)

    private var recent: [[Int16]] = []  // the pre-roll while shut, the overlap while open
    private var recentSamples = 0
    private var quietSamples = 0
    private var skip = 0
    private var pass = Pass()

    /// What is known about the open pass. Times are in samples.
    private struct Pass {
        var fresh = false     // it began in quiet, not in the middle of someone's talk
        var carried = 0       // audio from before it began
        var fed = 0
        var decoded = 0
        var text = ""
        var sinceWord = 0
        var sinceWake: Int?
        var asked = false     // a question was open when the first word came
    }

    /// `asked`: a yes/no question is open.
    mutating func push(_ block: [Int16], asked: Bool = false) -> Step {
        guard skip <= 0 else { skip -= block.count; return Step() }
        let loud = Self.rms(block) > threshold
        let before = recentSamples
        recent.append(block)
        recentSamples += block.count
        while recentSamples - recent[0].count >= (open ? Self.overlap : Self.preRollLimit) {
            recentSamples -= recent.removeFirst().count
        }
        guard open else {
            guard loud else { return Step() }
            open = true
            quietSamples = 0
            pass = Pass(fresh: before >= Self.gap, carried: recentSamples, fed: recentSamples, asked: asked)
            return Step(feed: recent)
        }
        quietSamples = loud ? 0 : quietSamples + block.count
        pass.fed += block.count
        if pass.text.isEmpty { pass.asked = asked }
        if quietSamples >= Self.hangover {
            open = false
            recent = []
            recentSamples = 0
            return Step(feed: [block], end: End(text: nil, wholeAnswer: pass.fresh && pass.asked))
        }
        let still = !pass.text.isEmpty && pass.sinceWord >= Self.still
        guard still || pass.sinceWake.map({ $0 >= Self.longestCommand }) ?? (pass.fed >= Self.limit) else { return Step(feed: [block]) }
        let end = End(text: pass.text, wholeAnswer: still && pass.fresh && pass.asked)
        pass = Pass(fresh: still, carried: recentSamples, fed: recentSamples, asked: asked)
        return Step(end: end, next: recent)
    }

    /// The model's text so far, after every decoded chunk of `samples`, also when no word changed. Time is counted in
    /// decoded audio, so a model that falls behind never ends a command early.
    mutating func heard(_ text: String, samples: Int) {
        // Until the first word two streams race (`FirstWordRace`), and each reports its chunks.
        pass.decoded += text.isEmpty ? samples / 2 : samples
        if text == pass.text {
            pass.sinceWord += samples
        } else {
            if pass.text.isEmpty, pass.decoded >= pass.carried + Self.lateWord { pass.fresh = true }
            pass.text = text
            pass.sinceWord = 0
        }
        pass.sinceWake = WakeWord.command(in: text, final: true).map { _ in (pass.sinceWake ?? -samples) + samples }
    }

    /// The app itself is speaking, or just acted on a request: forget the pass, and hear nothing until the echo is gone.
    mutating func deafen() {
        open = false
        recent = []
        recentSamples = 0
        skip = Self.echo
    }

    static func rms(_ block: [Int16]) -> Double {
        guard !block.isEmpty else { return 0 }
        let sum = block.reduce(0.0) { $0 + Double($1) * Double($1) }
        return (sum / Double(block.count)).squareRoot() / 32_768
    }
}

extension CallMatcher {
    /// Like `answer`, for speech without «برادەر» while a question is open: only words that say yes or no.
    /// Sounds like «ها» and «ئا», which a cough or a TV can make, «ئەرێ بۆ؟» ("why?"), and «باشە» ("fine"), which people
    /// say to each other all day, need «برادەر».
    static func roomAnswer(_ text: String) -> Bool? {
        let said = words(text), sure: Set = ["بەڵێ", "بەڵی", "بەلێ", "بەلی", "ئەرێ", "ئەڕێ", "erê", "ere", "belê", "beli"]
        switch answer(text) {
        case true?: return sure.contains(said[0]) && !said.contains { ["ئا", "ها", "هە", "ئێ", "ê", "بۆ"].contains($0) } ? true : nil
        case false?:
            return said.allSatisfy { w in
                noWords.contains(w) || yesWords.contains(w) || ["نە", "ne", "سوپاس", "spas"].contains(w) || callWords.contains { w.hasPrefix(normalize($0)) }
            } ? false : nil
        case nil: return nil
        }
    }
}
