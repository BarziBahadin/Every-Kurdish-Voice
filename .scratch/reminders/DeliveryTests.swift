// Does a saved reminder reach the person? The phone's settings, a new time zone, and what a tap shows. See delivery.md.
import Foundation
import UserNotifications

@MainActor
struct DeliveryTests {
    var passed = 0, failed = 0
    mutating func check(_ ok: Bool, _ what: String) { if ok { passed += 1 } else { failed += 1; print("FAIL delivery: \(what)") } }

    mutating func run() async {
        let ask = "بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم"

        // Allowed, but hidden, silent or held for the summary: it is saved, and the app says so
        for (what, delivery, warning) in [("banners off", ReminderDelivery(seen: false), Phrase.quiet), ("sound off", ReminderDelivery(heard: false), .quiet),
                                          ("scheduled summary", ReminderDelivery(onTime: false), .late)] {
            let phone = PretendPhone()
            phone.delivery = delivery
            await phone.say(ask, "بەڵێ")
            check(phone.saved.count == 1 && phone.reminders.message.hasSuffix(warning.text(.sorani)) && phone.reminders.needsSettings, "\(what), when set: \(phone.reminders.message)")
        }

        // Not allowed: nothing is saved, and the app says both
        var phone = PretendPhone()
        (phone.allowed, phone.delivery.allowed) = (false, false)
        await phone.say(ask, "بەڵێ")
        check(phone.saved.isEmpty && phone.reminders.message == Phrase.nothingChanged.text(.sorani) + " " + Phrase.allowNotifications.text(.sorani)
              && phone.reminders.needsSettings, "not allowed: \(phone.reminders.message)")

        // Switched off later: the app says so when it opens, and stops once it is fixed
        phone = PretendPhone()
        phone.delivery.allowed = false
        await phone.reminders.checkDelivery()
        check(phone.reminders.message.isEmpty, "no reminders, no warning")
        phone.delivery.allowed = true
        await phone.say(ask, "بەڵێ")
        check(!phone.reminders.needsSettings, "all is well: no warning")
        phone.reminders.clear()
        phone.delivery.allowed = false
        await phone.reminders.checkDelivery(show: false)
        check(phone.reminders.message.isEmpty, "not over another answer")
        await phone.reminders.checkDelivery()
        check(phone.reminders.message == Phrase.allowNotifications.text(.sorani) && phone.reminders.needsSettings, "permission removed, on opening: \(phone.reminders.message)")
        phone.delivery.allowed = true
        await phone.reminders.checkDelivery()
        check(phone.reminders.message.isEmpty && !phone.reminders.needsSettings, "fixed in Settings: \(phone.reminders.message)")
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٩ی شەو نوێژ بکەم")
        phone.delivery.allowed = false
        await phone.reminders.checkDelivery()
        check(phone.reminders.confirming && !phone.reminders.message.contains(Phrase.allowNotifications.text(.sorani)), "an open question stays")

        // The phone travels: the notification keeps its clock time, so the app must show that time and not move it on a change
        let home = NSTimeZone.default
        NSTimeZone.default = TimeZone(identifier: "Asia/Baghdad")!
        phone = PretendPhone()
        await phone.say(ask, "بەڵێ", "بیرم بخەرەوە ڕۆژانە سەعات ٩ی بەیانی بۆ ماوەی حەوت ڕۆژ حەب بخۆم", "بەڵێ")
        NSTimeZone.default = TimeZone(identifier: "Europe/Berlin")!
        await phone.reminders.refresh()
        check(phone.list == ["دەرمان بخۆم daily 08:00", "حەب بخۆم daily 09:00"].sorted(), "same clock time in Berlin: \(phone.list)")
        let left = phone.reminders.items.first { $0.title == "حەب بخۆم" }?.occurrences()?.count
        check(left == 7, "still seven days: \(left ?? -1)")
        NSTimeZone.default = home

        // Shown while the app is open: it must also stay in Notification Centre
        check(Reminders.whileOpen.contains([.banner, .sound, .list]), "a missed banner stays in the list")

        // A tap removes the notification, so the app says what it was
        phone = PretendPhone()
        await phone.say(ask, "بەڵێ")
        let data = phone.saved[0].content.userInfo["reminder"] as? Data
        phone.reminders.clear()
        phone.reminders.opened(data, at: .now)
        check(phone.reminders.tapped?.contains("«دەرمان بخۆم»، ئەمڕۆ سەعات") == true, "tapped: \(phone.reminders.tapped ?? "-")")
        // It has its own place: the next sentence, a question and Home leave it, and it leaves the question alone
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٩ی شەو نوێژ بکەم")
        phone.reminders.clear()
        check(phone.reminders.tapped != nil, "a new sentence and clear() keep it")
        await phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٩ی شەو نوێژ بکەم")
        let question = phone.reminders.message
        phone.reminders.opened(data, at: .now)
        check(phone.reminders.confirming && phone.reminders.message == question, "tapped during a question: \(phone.reminders.message)")
        check(phone.reminders.tapped?.components(separatedBy: "دەرمان بخۆم").count == 2, "the same one tapped twice shows once")
        // Gone once it was really on screen, or with all the data
        phone.reminders.leftTapped(shownFor: .milliseconds(300))
        check(phone.reminders.tapped != nil, "0.3 s on screen isn't seen")
        phone.reminders.leftTapped(shownFor: .seconds(3))
        check(phone.reminders.tapped == nil, "seen")
        phone.reminders.opened(data, at: .now)
        _ = await phone.reminders.deleteAll()
        check(phone.reminders.tapped == nil, "deleted with the rest")

        // The next reminder on Home: one that has just rung moves behind the others, while the list is still in its old order
        func at(_ offset: TimeInterval) -> Date { .now.addingTimeInterval(offset) }
        let rang = Reminder(title: "a", date: at(-120), frequency: .daily), soon = Reminder(title: "b", date: at(3600), frequency: .daily)
        check(Reminder.next(in: [rang, soon])?.item.title == "b", "the one that rang isn't next")
        let over = Reminder(title: "c", date: at(-10 * 86400 + 600), frequency: .daily, end: at(-3 * 86400))
        check(Reminder.next(in: [over, soon])?.item.title == "b", "a course that has ended isn't next")
        check(Reminder.next(in: [Reminder(title: "d", date: at(-7200))]) == nil, "nothing left")
    }
}
