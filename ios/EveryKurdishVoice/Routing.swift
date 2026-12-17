import Foundation

enum Routing {
    /// Calling is asked first unless the sentence is a reminder ("remind me to phone mum") or a fixed
    /// question such as prayer time («بانگی ئێوارە»), which share words with call requests.
    static func callingFirst(_ text: String, callWaiting: Bool) -> Bool {
        if callWaiting { return true }
        if ReminderParser.parse(text) != nil || ReminderCommand.parse(text) != nil { return false }
        let callTarget = CallMatcher.role(in: text) != nil || CallMatcher.number(in: text) != nil || CallMatcher.isHelp(text)
        return callTarget || !QuickAnswer.knows(text)
    }

    /// The 100 fixed commands are asked before calling, reminders and answers, whose loose word checks would take
    /// some of them («پەیوەندی ڤیدیۆیی…» as a plain call). What the older code understands exactly stays with it:
    /// the matcher then only offers a guess, or the same request in other words (`canonical`).
    static func commandsFirst(_ text: String, _ found: CommandResult, waiting: Bool, otherQuestion: Bool = false) -> Bool {
        if waiting { return true }
        if ReminderParser.parse(text) != nil || ReminderCommand.parse(text) != nil { return false }
        // While a call or reminder waits for its answer, only a clear new command gets past it.
        if otherQuestion { if case .run(let match) = found { return match.spec.canonical == nil } else { return false } }
        switch found {
        case .none: return false
        case .run(let match) where match.spec.canonical == nil: return true
        case .run, .choose: return !CallMatcher.isCall(text) && !CallMatcher.isHelp(text) && !QuickAnswer.knows(text)
        }
    }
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

    /// `heard` goes back into `hold` if the app is busy again, so 30 s counts from the first time.
    mutating func take(at now: Date = .now) -> (command: String, heard: Date)? {
        defer { command = nil }
        guard let command, now.timeIntervalSince(heard) <= 30 else { return nil }
        return (command, heard)
    }
}
