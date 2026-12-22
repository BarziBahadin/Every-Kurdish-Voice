// The whole conversation with a pretend phone: what is asked, what is really scheduled, and what stays after a failure.
import Foundation
import UserNotifications

@MainActor
final class PretendPhone {
    var saved: [UNNotificationRequest] = [], shown = 2
    var failAfter = Int.max, unlocked = true, neverAsked = false
    var allowed = true, delivery = ReminderDelivery()
    lazy var reminders = Reminders(notifications: .init(
        allow: { self.allowed }, pending: { self.saved },
        add: { request in
            if self.failAfter == 0 { self.failAfter = .max; throw CocoaError(.featureUnsupported) }
            self.failAfter -= 1
            self.saved.removeAll { $0.identifier == request.identifier }
            self.saved.append(request)
        },
        remove: { ids in self.saved.removeAll { ids.contains($0.identifier) } }, removeShown: { self.shown = 0 }, neverAsked: { self.neverAsked }, delivery: { self.delivery }), unlocked: { self.unlocked })

    func say(_ texts: String...) async { for text in texts { await reminders.receive(text) } }
    func keep(_ item: Reminder) async { reminders.propose(item); await say("بەڵێ") }
    /// Title, repeat and clock time of everything scheduled.
    var list: [String] {
        reminders.items.map { item in
            let clock = Calendar.current.dateComponents([.hour, .minute], from: item.date)
            return "\(item.title) \(item.frequency) " + String(format: "%02d:%02d", clock.hour!, clock.minute!)
        }.sorted()
    }
}

@MainActor
struct ConversationTests {
    var passed = 0, failed = 0
    mutating func check(_ ok: Bool, _ what: String) { if ok { passed += 1 } else { failed += 1; print("FAIL conversation: \(what)") } }

    mutating func run() async {
        // Two times, one yes
        var phone = PretendPhone()
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی و ٨ی ئێوارە دەرمان بخۆم")
        // The app calls 20:00 «شەو» (`KurdishText.partOfDay`).
        check(phone.saved.isEmpty && phone.reminders.message.contains("٨ی بەیانی") && phone.reminders.message.contains("٨ی شەو"), "both times read back: \(phone.reminders.message)")
        check(phone.reminders.answers == ["بەڵێ", "نەخێر"], "yes and no buttons: \(phone.reminders.answers)")
        await phone.say("بەڵێ")
        check(phone.list == ["دەرمان بخۆم daily 08:00", "دەرمان بخۆم daily 20:00"], "two reminders: \(phone.list)")
        check(phone.reminders.answers.isEmpty, "no buttons after the answer")

        // Half of them is worse than none
        phone = PretendPhone()
        phone.failAfter = 1
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی و ٨ی ئێوارە دەرمان بخۆم", "بەڵێ")
        check(phone.saved.isEmpty && phone.reminders.message == Phrase.failed.text(.sorani), "one of two failed: \(phone.list) \(phone.reminders.message)")

        // A correction must know about the first reminder, whatever its reply says and whatever was opened since
        phone = PretendPhone()
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم")
        check(phone.reminders.settled == nil && phone.reminders.recent.isEmpty, "nothing saved yet")
        await phone.say("بەڵێ")
        check(phone.reminders.settled == phone.reminders.message && phone.reminders.added.count == 1, "saved, with its summary: \(phone.reminders.settled ?? "-")")
        phone.reminders.clear()
        check(phone.reminders.settled == nil && phone.reminders.added.isEmpty && phone.reminders.recent.count == 1, "the list was opened: still known")
        let first = phone.reminders.recent
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٩ی بەیانی دەرمان بخۆم", "بەڵێ")
        let told = phone.reminders.stillThere(first) ?? ""
        check(phone.list.count == 2 && told.contains("٨ی بەیانی") && !told.contains("٩ی"), "told which one is still there: \(told)")
        phone.reminders.propose(first, remove: true)
        await phone.say("بەڵێ")
        check(phone.list == ["دەرمان بخۆم daily 09:00"] && phone.reminders.stillThere(first) == nil, "undone: \(phone.list)")
        check(phone.reminders.settled != nil && phone.reminders.added.isEmpty, "a deletion is a change too")
        await phone.say("بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦", "بەڵێ")
        check(phone.reminders.settled != nil && phone.reminders.added.isEmpty, "a changed reminder isn't a second one")

        // No
        phone = PretendPhone()
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "نەخێر")
        check(phone.saved.isEmpty && phone.reminders.message == Phrase.nothingChanged.text(.sorani), "no saves nothing")

        // Not understood: the editor opens with what is known, and says why
        await phone.say("بیرم بخەرەوە ٣١ی نیسان سەعات نۆ بچم بۆ دکتۆر")
        check(phone.reminders.draft != nil && !phone.reminders.waiting && phone.reminders.message == Phrase.setTime.text(.sorani), "a day that doesn't exist opens the editor")
        await phone.say("بیرم بخەرەوە سبەی بچم بۆ دکتۆر")
        check(phone.reminders.draft.map { Calendar.current.isDate($0.date, inSameDayAs: .now.addingTimeInterval(86400)) || Calendar.current.component(.hour, from: .now) < 4 } == true, "the editor has the day said")

        // Changing by voice
        for (text, want) in [("بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦", "دەرمان بخۆم daily 06:00"), ("بیرخستنەوەی دەرمان بۆ سەعات ٦ی ئێوارە بگۆڕە", "دەرمان بخۆم daily 18:00"),
                             ("کاتی بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات نۆ و نیو", "دەرمان بخۆم daily 09:30")] {
            phone = PretendPhone()
            await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "بەڵێ")
            await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٩ی شەو نوێژ بکەم", "بەڵێ")
            await phone.say(text)
            check(phone.reminders.confirming && phone.list.contains("دەرمان بخۆم daily 08:00"), "«\(text)» asks first: \(phone.reminders.message)")
            await phone.say("بەڵێ")
            check(phone.list == [want, "نوێژ بکەم daily 21:00"].sorted() && phone.saved.count == 2, "«\(text)»: \(phone.list)")
        }
        phone = PretendPhone()
        await phone.say("Bîne bîra min her roj saet 8ê sibehê derman", "erê", "Bîranîna derman biguherîne bo saet 6")
        check(phone.reminders.confirming, "Kurmanji change asks: \(phone.reminders.message)")
        await phone.say("erê")
        check(phone.list == ["derman daily 06:00"], "Kurmanji change: \(phone.list)")
        await phone.say("Bîranîna derman biguherîne", "saet 7")
        check(phone.reminders.confirming, "change, then the time: \(phone.reminders.message)")
        await phone.say("erê")
        check(phone.list == ["derman daily 07:00"], "change in two steps: \(phone.list)")
        await phone.say("Bîranîna derman biguherîne bo saet 5 an 6")
        check(!phone.reminders.confirming && phone.list == ["derman daily 07:00"], "an unclear change is not done")

        // A failed change keeps the old reminder
        phone = PretendPhone()
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "بەڵێ")
        phone.failAfter = 0
        await phone.say("بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦", "بەڵێ")
        check(phone.list == ["دەرمان بخۆم daily 08:00"] && phone.reminders.message == Phrase.failed.text(.sorani), "failed change: \(phone.list) \(phone.reminders.message)")

        // The iPhone keeps 64 notifications
        phone = PretendPhone()
        for n in 1...2 { await phone.keep(Reminder(title: "حەب \(n)", date: .now.addingTimeInterval(3600), frequency: .daily, end: .now.addingTimeInterval(29 * 86400 + 7200))) }
        check(phone.saved.count == 60, "two courses of 30: \(phone.saved.count)")
        await phone.keep(Reminder(title: "دکتۆر", date: .now.addingTimeInterval(3600), frequency: .daily, end: .now.addingTimeInterval(4 * 86400 + 7200)))
        check(phone.saved.count == 60 && phone.reminders.message == Phrase.full.text(.sorani), "65 don't fit: \(phone.saved.count) \(phone.reminders.message)")
        await phone.keep(Reminder(title: "دکتۆر", date: .now.addingTimeInterval(3600), frequency: .daily, end: .now.addingTimeInterval(3 * 86400 + 7200)))
        check(phone.saved.count == 64, "64 fit: \(phone.saved.count) \(phone.reminders.message)")
        // A changed one takes the place of its old copy, also when both don't fit at once; if that fails, the old one is still there
        var course = phone.reminders.items.first { $0.title == "حەب 1" }!
        course.title = "حەبی نوێ"
        phone.failAfter = 5
        await phone.keep(course)
        check(phone.saved.count == 64 && phone.reminders.items.contains { $0.title == "حەب 1" } && !phone.reminders.items.contains { $0.title == "حەبی نوێ" }, "a failed change near the limit: \(phone.saved.count) \(phone.list)")
        phone.failAfter = Int.max
        await phone.keep(phone.reminders.items.first { $0.title == "حەب 1" }.map { var new = $0; new.title = "حەبی نوێ"; return new }!)
        check(phone.saved.count == 64 && phone.reminders.items.contains { $0.title == "حەبی نوێ" } && !phone.reminders.items.contains { $0.title == "حەب 1" }, "a change near the limit: \(phone.saved.count) \(phone.list)")

        // Says how long it really runs
        phone = PretendPhone()
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی بۆ ماوەی دوو مانگ حەب بخۆم")
        let last = phone.reminders.message
        check(last.contains("تەنها ٣٠ جار، تا "), "two months: \(last)")
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی بۆ ماوەی حەوت ڕۆژ حەب بخۆم")
        check(phone.reminders.message.contains("، ٧ جار، تا ") && !phone.reminders.message.contains("تەنها"), "seven days: \(phone.reminders.message)")

        // Locked, and iOS never asked about notifications: nobody can see that question. The yes counts after unlocking.
        phone = PretendPhone()
        (phone.unlocked, phone.neverAsked) = (false, true)
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "بەڵێ")
        check(phone.saved.isEmpty && phone.reminders.confirming && phone.reminders.message.hasPrefix(Phrase.unlockFirst.text(.sorani)), "locked, never asked: \(phone.reminders.message)")
        phone.unlocked = true
        await phone.say("بەڵێ")
        check(phone.saved.count == 1, "yes after unlocking")

        // Locked: nothing saved is read aloud, but a new reminder can be set
        phone = PretendPhone()
        phone.unlocked = false
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "بەڵێ")
        check(phone.saved.count == 1, "setting works when locked")
        for text in ["بیرخستنەوەکانم چین", "بیرخستنەوەکانم بخوێنەوە", "ئۆڤانیا بیرخستنەوەی داهاتوو", "بیرخستنەوە لابە", "بیرخستنەوەی دەرمان لابە", "بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦"] {
            await phone.say(text)
            check([Phrase.unlockFirst.text(.sorani), Phrase.unlockFirst.text(.badini)].contains(phone.reminders.message), "locked «\(text)»: \(phone.reminders.message)")
        }
        phone.unlocked = true
        await phone.say("بیرخستنەوەکانم چین")
        check(phone.reminders.message.contains("دەرمان بخۆم"), "unlocked list")

        // "Delete all my data": waiting and already shown notifications, an open question, and what the app remembers
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٩ی بەیانی حەب بخۆم")
        check(phone.reminders.confirming, "a question is open")
        let deleted = await phone.reminders.deleteAll()
        check(deleted && phone.saved.isEmpty && phone.shown == 0 && phone.list.isEmpty, "all reminders go: \(phone.list) \(phone.shown)")
        check(!phone.reminders.waiting && phone.reminders.message.isEmpty, "and the question")
        await phone.say("بەڵێ")
        check(phone.saved.isEmpty, "a late yes adds nothing")
        // No time, locked: nobody can "set it here", so it asks for the whole sentence with an example that works.
        for (text, example) in [("بیرم بخەرەوە نان بکڕم", "بیرم بخەرەوە سەعات نۆ نان بکڕم"), ("Bîne bîra min nan bikirim", "bîne bîra min saet neh nan bikirim"),
                                ("بینە بیرا من نانی بکڕم ئەڤرۆ", "بینە بیرا من سەعەت نەه نانی بکڕم")] {
            phone = PretendPhone()
            phone.unlocked = false
            await phone.say(text)
            check(phone.reminders.message.contains(example) && !phone.reminders.message.contains(Phrase.setTime.text(phone.reminders.dialect)), "locked, no time: \(phone.reminders.message)")
            check(ReminderParser.parse(example)?.date != nil, "the example has a time: \(example)")
            await phone.say(example)
            check(phone.reminders.confirming, "then it asks to confirm: \(phone.reminders.message)")
        }

        // The buttons speak the person's dialect, and each of them works.
        for (text, yes, no) in [("Bîne bîra min saet neh nan bikirim", "Erê", "Na"), ("بینە بیرا من سەعەت نەه نانی بکڕم", "ئەرێ", "نەخێر")] {
            phone = PretendPhone()
            await phone.say(text)
            check(phone.reminders.answers == [yes, no], "\(yes) and \(no) buttons: \(phone.reminders.answers)")
            await phone.say(no)
            check(phone.saved.isEmpty && !phone.reminders.waiting, "«\(no)» saves nothing")
            await phone.say(text, yes)
            check(phone.saved.count == 1, "«\(yes)» saves")
        }
    }
}
