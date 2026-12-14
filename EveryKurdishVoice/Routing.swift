import Foundation

enum Routing {
    /// Calling is asked first unless the sentence is a reminder ("remind me to phone mum") or a fixed
    /// question such as prayer time («بانگی ئێوارە»), which share words with call requests.
    /// Yes or no to «switch language?», in any dialect (بەڵێ، erê، ئەرێ …); nil for anything else.
    static func switchAnswer(_ text: String) -> Bool? { CallMatcher.answer(text) }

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

    mutating func take(at now: Date = .now) -> String? {
        defer { command = nil }
        return now.timeIntervalSince(heard) <= 30 ? command : nil
    }
}
