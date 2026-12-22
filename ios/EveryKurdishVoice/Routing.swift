import Foundation

enum Routing {
    /// Calling is asked first unless the sentence is a reminder ("remind me to phone mum") or a fixed
    /// question such as prayer time («بانگی ئێوارە»), which share words with call requests.
    static func callingFirst(_ text: String, callWaiting: Bool) -> Bool {
        if callWaiting || CallMatcher.asksForHelp(text) { return true }
        if ReminderParser.parse(text) != nil || ReminderCommand.parse(text) != nil { return false }
        let callTarget = CallMatcher.role(in: text) != nil || CallMatcher.number(in: text) != nil || CallMatcher.isHelp(text)
        return callTarget || !QuickAnswer.knows(text)
    }

    /// Help never goes to a command, whatever question is open. Otherwise
    /// the 100 fixed commands are asked before calling, reminders and answers, whose loose word checks would take
    /// some of them («پەیوەندی ڤیدیۆیی…» as a plain call). What the older code understands exactly stays with it:
    /// the matcher then only offers a guess, or the same request in other words (`canonical`).
    static func commandsFirst(_ text: String, _ found: CommandResult, waiting: Bool, otherQuestion: Bool = false) -> Bool {
        if CallMatcher.asksForHelp(text) { return false }
        if waiting { return true }
        if ReminderCommand.parse(text) != nil { return false }
        if ReminderParser.parse(text) != nil {
            if case .run(let match) = found, match.spec.canonical == nil, !otherQuestion { return remindsOfAnswer(text) }
            return false
        }
        // While a call or reminder waits for its answer, only a clear new command gets past it.
        if otherQuestion { if case .run(let match) = found { return match.spec.canonical == nil } else { return false } }
        switch found {
        case .none: return false
        case .run(let match) where match.spec.canonical == nil: return true
        case .run, .choose: return !CallMatcher.isCall(text) && !CallMatcher.isHelp(text) && !QuickAnswer.knows(text)
        }
    }
}

extension Routing {
    /// "Remind me what is on my list": a question right after "remind me", with at most a day between.
    private static func remindsOfAnswer(_ text: String) -> Bool {
        let words = CallMatcher.words(text).map(CallMatcher.loose)
        let asking: Set = ["چی", "چیم", "چیمان", "چ", "چەند", "کەی", "کام", "ci", "çi", "cend", "çend", "kengi", "kijan"]
        let opening: Set = ["بیرم", "یادم", "ئاگادارم", "بخەرەوە", "بخەوە", "بێنەوە", "بێنەرەوە", "بهێنەوە", "بهێنەرەوە", "بکەرەوە", "بینە", "بیرا", "من", "bine", "bira", "min",
                             "تکایە", "کە", "ku", "ئەمرۆ", "سبەی", "سبەینێ", "iro", "sibe"]
        return words.first { !opening.contains($0) }.map(asking.contains) == true
    }
}

extension Routing {
    /// Verbs that tell the app to do something, as `CallMatcher.loose` leaves them. In Kurdish they end the sentence.
    private static let doIt: Set = ["بکەرەوە", "بکەوە", "بکە", "پیشان بدە", "پیشانم بدە", "نیشان بدە", "نیشانم بدە", "دابنێ", "دابخە", "بنێرە", "بنوسە", "بسرەوە", "بگەرێ",
                                    "بوەستێنە", "هەلکە", "بکوژێنەوە", "لێ بدە", "لێبدە", "بخوێنەوە", "بژمێرە", "بخەرەوە", "بگۆرە", "بدۆزەرەوە", "پێم بلێ",
                                    "ڤەکە", "بنڤیسە", "نیشا من بدە", "veke", "bike", "nişan bide", "deyne", "bişine", "binivise", "bigere", "bixwine", "rawestine", "vexe", "vemirine", "bibine", "ji min re beje"]
    /// How a request to the app starts.
    private static let asking = ["تکایە", "دەتوانیت", "دەتوانی", "ئەتوانی", "پێم بلێ", "پیشانم بدە", "نیشانم بدە", "بۆم بکە", "بۆم بکەرەوە", "هیڤیە",
                                 "ji kerema xwe", "tu dikari", "ji min re beje", "nişani min bide"]
    /// Someone else's words, or a greeting to pass on.
    private static let told: Set = ["وتی", "وتم", "گوتی", "گوتم", "گۆتی", "گۆت", "دەلێت", "دەلێ", "دەیگوت", "دەیوت", "سلاو", "سەلام", "got", "gotin", "dibeje", "silav"]

    /// Nothing matched, but it sounds like a request to the app: then it hints at «چی بڵێم؟». Ordinary dictation gets nothing,
    /// so the sentence must be short, and the verb must be the plain "do it" form, at the end.
    static func looksLikeRequest(_ text: String) -> Bool {
        let words = CallMatcher.words(text).map(CallMatcher.loose)
        guard (2...8).contains(words.count), !words.contains(where: told.contains) else { return false }
        let said = words.joined(separator: " ") + " "
        return asking.contains { said.hasPrefix($0 + " ") } || (1...3).contains { doIt.contains(words.suffix($0).joined(separator: " ")) }
    }
}

extension Routing {
    /// Commands that change something a second time when they run again.
    private static let changing: Set<VoiceCommandID> = [
        .setTimer, .stopTimer, .stopwatch, .wakeMe, .tookMedicine, .writeNote, .addToList, .writePressure, .writeSugar, .drankWater,
        .biggerText, .smallerText, .undo,
    ]

    static func leavesSomething(_ found: CommandResult) -> Bool {
        if case .run(let match) = found, let id = match.spec.id { return changing.contains(id) }
        return false
    }

    /// Text the person typed or confirmed. A request the app understands as written stays so; only what is still misheard is repaired.
    static func asWritten(_ text: String, _ found: CommandResult) -> String {
        let repaired = SpokenTime.repair(text)
        // «بیرم بەخەرۆ … تەلەفۆن بۆ دایکم بکەم» looks like a call until "remind me" is written right.
        if case .run = found, ReminderParser.parse(text) != nil || ReminderParser.parse(repaired) == nil { return text }
        if ReminderCommand.parse(text) != nil { return text }
        if let request = ReminderParser.parse(text), request.date != nil || ReminderParser.parse(repaired)?.date == nil { return text }
        return repaired
    }
}

/// The text on the result screen, and whether «ئەمە ڕاستە» or a saved correction still has something to do.
/// A new recording starts a new one.
struct ReviewedText {
    enum Step: Equatable {
        case run
        /// The app has just done this: only its reply is said again.
        case sayAgain
        /// Done before a later correction, with the reply it got then.
        case done(String)
    }
    private var last = ""
    /// The app understood `last`, or already said that it is no request.
    var answered = false
    private var kept: [String: String] = [:]
    private var earlier: String?

    /// `text` is being carried out now. It counts as answered meanwhile, so a second tap does nothing.
    mutating func run(_ text: String) {
        last = Self.key(text)
        answered = true
    }

    /// `last` changed something that stays, such as a note or a timer.
    mutating func keep(_ reply: String) {
        answered = true
        kept[last] = reply
        earlier = reply
    }

    /// Once: what the app did for the text before this correction.
    mutating func takeEarlier() -> String? {
        defer { earlier = nil }
        return earlier
    }

    func step(_ text: String) -> Step {
        let key = Self.key(text)
        if key == last, answered { return .sayAgain }
        return kept[key].map(Step.done) ?? .run
    }

    /// Whether the button helps. `waiting`: the app shows the closest commands for `last`, so those are the buttons to tap.
    func offers(_ text: String, waiting: Bool) -> Bool {
        step(text) == .run && !(waiting && Self.key(text) == last)
    }

    /// The result screen tidies letters and the spaces around punctuation: that is no correction.
    private static func key(_ text: String) -> String {
        KurdishText.letters(text).map { $0.isPunctuation ? " \($0) " : String($0) }.joined().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

/// The person's corrections of one transcript. Another transcript on the screen never shows them.
struct Review {
    private var original = ""
    private(set) var revision: String?
    /// Spelling suggestions start after this many letters.
    private(set) var checked = 0
    var showOriginal = false

    mutating func follow(_ transcript: String) {
        guard transcript != original else { return }
        self = Review()
        original = transcript
    }

    mutating func correct(_ text: String, checked: Int = 0) {
        revision = text
        self.checked = checked
    }

    func displayed(_ transcript: String) -> String { transcript == original && !showOriginal ? revision ?? transcript : transcript }
}

/// A wake command heard while the app is busy waits here and runs when it is free.
/// After 30 s it is dropped: "call mum" should not happen minutes later.
struct PendingWake {
    private var command: String?
    private var heard = Date.distantPast

    mutating func hold(_ command: String, at now: Date = .now) {
        self.command = command
        heard = now
    }

    /// Help or Home: the person has moved on.
    mutating func drop() { command = nil }

    /// `heard` goes back into `hold` if the app is busy again, so 30 s counts from the first time.
    mutating func take(at now: Date = .now) -> (command: String, heard: Date)? {
        defer { command = nil }
        guard let command, now.timeIntervalSince(heard) <= 30 else { return nil }
        return (command, heard)
    }
}
