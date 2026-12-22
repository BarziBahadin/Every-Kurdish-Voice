import Foundation

/// The five Kurdish varieties the app offers, Sorani first (the default).
enum KurdishVariety: String, CaseIterable, Codable {
    case sorani, kurmanji, badini, southern, hawrami

    /// Shown at first launch, each in its own words.
    var name: String {
        switch self {
        case .sorani: "سۆرانی"
        case .kurmanji: "Kurmancî"
        case .badini: "بادینی"
        case .southern: "کوردیی باشووری"
        case .hawrami: "هەورامی"
        }
    }

    var code: String {
        switch self {
        case .sorani: "ckb"
        case .kurmanji, .badini: "kmr"
        case .southern: "sdh"
        case .hawrami: "hac"
        }
    }

    /// The app's `SpeechModel` case name. Badini uses the Kurmanji model, which won on Badini clips (docs/regional-benchmark.md).
    var recognizer: String {
        switch self {
        case .sorani: "soraniLive"
        case .kurmanji, .badini: "kurmanji"
        case .southern: "southern"
        case .hawrami: "hawrami"
        }
    }

    /// Used when the live Sorani model isn't installed.
    var fallbackRecognizer: String? { self == .sorani ? "omniASR" : nil }

    /// The `SpeechModel` case that listens: the one picked by hand while it is installed, else this dialect's own.
    /// With no file for the dialect it still names the dialect's model, so the app says it is missing
    /// and never listens with another dialect's model.
    func model(picked: String?, installed: Set<String>) -> String {
        if let picked, installed.contains(picked) { return picked }
        if !installed.contains(recognizer), let fallbackRecognizer, installed.contains(fallbackRecognizer) { return fallbackRecognizer }
        return recognizer
    }

    /// OmniASR writes stray Latin letters into Sorani, Southern and Hawrami, so only Kurmanji and Automatic keep them.
    func keepsLatin(model: String) -> Bool { model == "automatic" || family == .kurmanji }

    /// Spoken-reply voice folder (`Documents/tts/<voice>`). Only Sorani and Kurmanji voices exist; the nearest one is used.
    var voice: String {
        switch self {
        case .kurmanji, .badini: "kurmanji"
        case .sorani, .southern, .hawrami: "sorani"
        }
    }

    /// The variety behind a final transcript: the recogniser the app used, plus the script for Kurmanji vs Badini.
    /// nil when the app wasn't sure ("automatic") or nothing was said.
    static func heard(recognizer: String, text: String) -> KurdishVariety? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        switch recognizer {
        case "soraniLive", "omniASR": return .sorani
        case "kurmanji":
            // Spoken Badini written in Arabic script; the Kurmanji model writes Latin, so this rarely fires yet
            let arabic = text.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
            return arabic ? .badini : .kurmanji
        case "southern": return .southern
        case "hawrami": return .hawrami
        default: return nil
        }
    }

    /// Kurmanji and Badini share one recogniser, so hearing one while the other is chosen isn't a reason to switch.
    fileprivate var family: KurdishVariety { self == .badini ? .kurmanji : self }

    /// Wording of written replies. Southern Kurdish and Hawrami get Sorani until their own wording exists.
    var replyDialect: Dialect {
        switch self {
        case .kurmanji: .kurmanji
        case .badini: .badini
        case .sorani, .southern, .hawrami: .sorani
        }
    }
}

/// The person's language: Sorani until they choose at first launch; changeable later.
/// Pure logic over UserDefaults, so the tests can use a private store.
struct LanguageSettings {
    enum Step: Equatable { case stay, ask(KurdishVariety) }

    private let store: UserDefaults
    private static let chosenKey = "language.chosen"
    private static let declinedKey = "language.declined"
    private static let pickedModelKey = "language.pickedModel"
    /// Sentences in a row needed before asking, so one misheard sentence doesn't trigger a question.
    static let sentencesBeforeAsking = 2
    private var streak: (variety: KurdishVariety, count: Int)?
    private(set) var pendingSwitch: KurdishVariety?

    init(store: UserDefaults = .standard) {
        self.store = store
    }

    var chosen: KurdishVariety? { store.string(forKey: Self.chosenKey).flatMap(KurdishVariety.init) }
    var current: KurdishVariety { chosen ?? .sorani }
    var needsFirstChoice: Bool { chosen == nil }

    /// The `SpeechModel` case picked by hand in Settings; nil means the dialect decides.
    var pickedModel: String? {
        get { store.string(forKey: Self.pickedModelKey) }
        nonmutating set { store.set(newValue, forKey: Self.pickedModelKey) }
    }

    /// Choosing by hand also forgets earlier "no" answers and the picked speech model.
    mutating func choose(_ variety: KurdishVariety) {
        store.set(variety.rawValue, forKey: Self.chosenKey)
        store.removeObject(forKey: Self.declinedKey)
        pickedModel = nil
        streak = nil
        pendingSwitch = nil
    }

    private var declined: Set<String> { Set(store.stringArray(forKey: Self.declinedKey) ?? []) }

    /// Call with the variety detected in each final transcript (nil when unsure). `.ask` means put
    /// `switchQuestion(to:)` to the person and pass their answer to `answerSwitch(yes:)`.
    mutating func heard(_ variety: KurdishVariety?) -> Step {
        guard let variety, pendingSwitch == nil else { return .stay }
        guard variety.family != current.family, !declined.contains(variety.rawValue) else {
            if variety.family == current.family { streak = nil }
            return .stay
        }
        let count = streak?.variety == variety ? streak!.count + 1 : 1
        streak = (variety, count)
        guard count >= Self.sentencesBeforeAsking else { return .stay }
        streak = nil
        pendingSwitch = variety
        return .ask(variety)
    }

    /// A "no" is remembered, so the same question never comes back unless the person changes language by hand.
    mutating func answerSwitch(yes: Bool) {
        guard let variety = pendingSwitch else { return }
        pendingSwitch = nil
        if yes { choose(variety) }
        else { store.set(Array(declined.union([variety.rawValue])), forKey: Self.declinedKey) }
    }

    /// Neither yes nor no (another request came instead): forget the question without remembering a "no".
    mutating func dropSwitch() {
        pendingSwitch = nil
    }

    /// Asked in the dialect just heard. Kurmanji and Badini wording not yet checked by a native speaker.
    static func switchQuestion(to variety: KurdishVariety) -> String {
        switch variety.replyDialect {
        case .kurmanji: "Wisa xuya ye tu bi \(variety.name) diaxivî. Bila ziman bibe \(variety.name)? Bêje erê."
        case .badini: "وەسا دیارە تو ب \(variety.name) دئاخڤی. بلا زمان ببیتە \(variety.name)؟ بێژە ئەرێ."
        case .sorani: "وا دیارە بە \(variety.name) قسە دەکەیت. زمانەکە بگۆڕم بۆ \(variety.name)؟ بڵێ بەڵێ."
        }
    }
}
