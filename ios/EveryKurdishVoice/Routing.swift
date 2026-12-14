import Foundation

enum Routing {
    /// Calling is asked first unless the sentence is a reminder ("remind me to phone mum") or a fixed
    /// question such as prayer time («بانگی ئێوارە»), which share words with call requests.
    static func callingFirst(_ text: String, callWaiting: Bool) -> Bool {
        if callWaiting { return true }
        if ReminderParser.parse(text) != nil || ReminderCommand.parse(text) != nil { return false }
        let callTarget = CallMatcher.role(in: text) != nil || CallMatcher.number(in: text) != nil || CallMatcher.isHelp(text)
        return callTarget || QuickAnswer.answer(text) == nil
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
