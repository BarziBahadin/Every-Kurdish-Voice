import Foundation

/// Names the speaker's variety from one utterance (measured in .scratch/dialect/README.md).
/// After Stop, the same audio goes through the live Sorani model and the three Whisper specialists.
/// Each model gets a score: how sure it was compared with its usual level, plus the share of its
/// words that its own variety's list knows. The highest score wins, and that model's text is kept.
/// Raw confidences can't be compared across models: each model has its own usual level.
/// Pure Foundation: checked on the Mac with .scratch/dialect/tests/main.swift.
struct DialectDetector {
    enum Variety: String, CaseIterable {
        case sorani, kurmanji, southern, hawrami
        /// Spelling.json list for the variety.
        var code: String {
            switch self {
            case .sorani: return "ckb"
            case .kurmanji: return "kmr"
            case .southern: return "sdh"
            case .hawrami: return "hac"
            }
        }

        /// The app's variety. Badini shares the Kurmanji model, so it is never told apart here.
        var kurdish: KurdishVariety {
            switch self {
            case .sorani: return .sorani
            case .kurmanji: return .kurmanji
            case .southern: return .southern
            case .hawrami: return .hawrami
            }
        }
    }

    /// One model's result for the utterance.
    struct Heard {
        var text: String
        /// Mean token log-probability: sherpa-onnx `ys_log_probs` (Sorani), whisper.cpp `whisper_full_get_token_p` (others).
        var confidence: Double
    }

    let words: [Variety: Set<String>]

    /// Each model's median confidence over all dev clips, whatever the variety.
    static let usual: [Variety: Double] = [.sorani: -0.253, .kurmanji: -0.210, .southern: -0.146, .hawrami: -0.223]
    /// Word share counts half for Sorani and Kurmanji: their lists also catch common words of other varieties.
    static let wordWeight: [Variety: Double] = [.sorani: 0.5, .kurmanji: 0.5, .southern: 1, .hawrami: 1]
    /// Short Kurmanji words the list leaves out; the Kurmanji model writes Latin.
    static let kurmanjiSmallWords: Set<String> = Set(
        "ji li bi di de ku ew ez min me xwe ne na wî wê ê û bo jî ser ber re ra hev vê wan bû ye e yê ya ên tu em hûn wek ti kes dibe"
            .split(separator: " ").map(String.init))

    /// `lists` is Spelling.json: "ckb", "kmr" (Latin), "sdh", "hac" word lists.
    init(lists: [String: [String]]) {
        var words: [Variety: Set<String>] = [:]
        for variety in Variety.allCases {
            words[variety] = Set((lists[variety.code] ?? []).map(Self.normalize))
        }
        words[.kurmanji]?.formUnion(Self.kurmanjiSmallWords)
        self.words = words
    }

    /// The variety whose model heard the utterance best. Sorani when nothing was heard.
    func pick(_ heard: [Variety: Heard]) -> Variety {
        heard.max { score($0.key, $0.value) < score($1.key, $1.value) }?.key ?? .sorani
    }

    func score(_ variety: Variety, _ heard: Heard) -> Double {
        heard.confidence - Self.usual[variety]! + Self.wordWeight[variety]! * share(variety, heard.text)
    }

    /// Share of the words in `text` that the variety's list knows, 0…1.
    /// Arabic-script lists skip words under 3 letters, which every variety shares.
    func share(_ variety: Variety, _ text: String) -> Double {
        let tokens = Self.normalize(text).split { !$0.isLetter }.map(String.init)
            .filter { variety == .kurmanji || $0.count >= 3 }
        guard !tokens.isEmpty else { return 0 }
        return Double(tokens.filter { words[variety]!.contains($0) }.count) / Double(tokens.count)
    }

    /// Mean of the live Sorani model's per-token log-probabilities ("ys_probs" in its result JSON).
    static func meanLogProb(sherpaJSON json: String) -> Double? {
        guard let object = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
              let probs = object["ys_probs"] as? [Double], !probs.isEmpty else { return nil }
        return probs.reduce(0, +) / Double(probs.count)
    }

    static func normalize(_ text: String) -> String {
        var text = text.lowercased()
        for (from, to) in ["ي": "ی", "ى": "ی", "ك": "ک", "ة": "ە", "\u{200C}": "", "\u{200D}": ""] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        return text
    }
}

/// Detection runs once, on the person's first sentences: it costs four decodes per sentence.
/// Each result goes to `LanguageSettings.heard`, which asks once before switching.
struct DialectCheck {
    /// Enough for `LanguageSettings.sentencesBeforeAsking` (2) plus one misheard sentence.
    static let sentences = 3
    private static let key = "dialect.checked"
    private let store: UserDefaults

    init(store: UserDefaults = .standard) { self.store = store }

    var needed: Bool { store.integer(forKey: Self.key) < Self.sentences }
    func done() { store.set(store.integer(forKey: Self.key) + 1, forKey: Self.key) }
}
