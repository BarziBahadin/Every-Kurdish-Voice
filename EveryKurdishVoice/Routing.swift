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
