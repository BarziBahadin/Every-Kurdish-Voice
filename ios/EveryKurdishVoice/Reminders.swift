import AVFoundation
import SwiftUI
import UserNotifications

struct Reminder: Identifiable, Codable, Equatable {
    enum Frequency: String, Codable, CaseIterable { case once, daily, weekly }
    var id = UUID()
    var title = ""
    var date = Date.now.addingTimeInterval(3600)
    var frequency = Frequency.once
    /// For "every day for a week": repeats stop before this date.
    var end: Date? = nil

    /// Same words, same repeat, same clock time (and weekday when weekly): saying it twice shouldn't make two.
    func isSame(as other: Reminder, calendar: Calendar = .current) -> Bool {
        let fields: Set<Calendar.Component> = switch frequency {
        case .once: [.year, .month, .day, .hour, .minute]
        case .daily: [.hour, .minute]
        case .weekly: [.weekday, .hour, .minute]
        }
        return frequency == other.frequency
            && ReminderParser.words(title).keys == ReminderParser.words(other.title).keys
            && calendar.dateComponents(fields, from: date) == calendar.dateComponents(fields, from: other.date)
    }

    /// A repeat with an end uses this many of the 64 notifications an iPhone keeps, at most.
    static let most = 30

    /// One-off dates that replace an endless repeat when there's an end (at most `most`); nil means repeat forever or once.
    func occurrences(calendar: Calendar = .current) -> [Date]? {
        guard let end, frequency != .once else { return nil }
        let step = frequency == .daily ? 1 : 7
        return Array(sequence(first: date) { calendar.date(byAdding: .day, value: step, to: $0) }
            .prefix { $0 < end }.prefix(Self.most))
    }

    /// The same clock time in this time zone: the notification follows the clock on the wall, so the list must too.
    func kept(from zone: TimeZone, calendar: Calendar = .current) -> Reminder {
        guard zone != calendar.timeZone else { return self }
        var there = calendar, new = self
        there.timeZone = zone
        func move(_ date: Date) -> Date {
            calendar.date(from: there.dateComponents([.era, .year, .month, .day, .hour, .minute, .second], from: date)) ?? date
        }
        new.date = move(date)
        new.end = end.map(move)
        return new
    }

    var trigger: UNCalendarNotificationTrigger {
        var fields: Set<Calendar.Component> = [.hour, .minute]
        switch frequency {
        case .once: fields.formUnion([.year, .month, .day])
        case .weekly: fields.insert(.weekday)
        case .daily: break
        }
        return UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents(fields, from: date),
                                             repeats: frequency != .once)
    }

    /// The one that rings first from now on. The list is sorted when it loads, so one that has rung since is still at its start.
    static func next(in items: [Reminder], now: Date = .now) -> (item: Reminder, date: Date)? {
        items.compactMap { item in
            let date = item.occurrences().map { $0.first { $0 > now } } ?? item.trigger.nextTriggerDate()
            return date.map { (item, $0) }
        }.min { $0.1 < $1.1 }
    }

    var summary: String { summary(.interface) }

    func summary(_ dialect: Dialect, now: Date = .now, calendar: Calendar = .current) -> String {
        let when = trigger.nextTriggerDate().map {
            KurdishTime.when($0, frequency: frequency, dialect: dialect, now: now, calendar: calendar)
        } ?? Phrase.pastTime.text(dialect)
        guard let dates = occurrences(calendar: calendar), let last = dates.last, let end else { return "«\(title)»، \(when)" }
        // How long it really runs: "only 30 times, until …" when more was asked.
        let times = KurdishTime.digits("\(dates.filter { $0 > now }.count)", dialect), until = KurdishTime.fullDate(last, dialect: dialect, calendar: calendar)
        let cut = dates.count == Self.most && calendar.date(byAdding: .day, value: frequency == .daily ? 1 : 7, to: last)! < end
        let only = cut ? ["تەنها ", "tenê ", "بتنێ "][dialect.index] : ""
        return "«\(title)»، \(when)" + ["، \(only)\(times) جار، تا \(until)", ", \(only)\(times) caran, heta \(until)", "، \(only)\(times) جاران، هەتا \(until)"][dialect.index]
    }
}

/// What the iPhone's settings let a reminder do. iOS answers "allowed" even with banners and sound switched off.
struct ReminderDelivery {
    var allowed = true, seen = true, heard = true, onTime = true
    var warning: Phrase? { !allowed ? .allowNotifications : !(seen && heard) ? .quiet : !onTime ? .late : nil }
}

/// The phone's notifications. The Mac tests replace them.
struct ReminderNotifications {
    var allow: () async throws -> Bool
    var pending: () async -> [UNNotificationRequest]
    var add: (UNNotificationRequest) async throws -> Void
    var remove: ([String]) -> Void
    /// Reminders already shown stay in Notification Centre until they are removed.
    var removeShown: () -> Void
    /// The permission question was never shown. The Mac tests have no such question.
    var neverAsked: () async -> Bool = { false }
    var delivery: () async -> ReminderDelivery = { ReminderDelivery() }
    /// iOS keeps this many waiting notifications and drops the rest without a word.
    static let limit = 64

    static func live(_ center: UNUserNotificationCenter) -> Self {
        Self(allow: { try await center.requestAuthorization(options: [.alert, .sound]) }, pending: { await center.pendingNotificationRequests() },
             add: { try await center.add($0) }, remove: { center.removePendingNotificationRequests(withIdentifiers: $0) },
             removeShown: { center.removeAllDeliveredNotifications() },
             neverAsked: { await center.notificationSettings().authorizationStatus == .notDetermined },
             delivery: {
                 let now = await center.notificationSettings()
                 return ReminderDelivery(allowed: now.authorizationStatus == .authorized,
                                         seen: now.alertSetting != .disabled && now.alertStyle != .none && now.lockScreenSetting != .disabled,
                                         heard: now.soundSetting != .disabled, onTime: now.scheduledDeliverySetting != .enabled)
             })
    }
}

@MainActor
final class Reminders: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    private let center: ReminderNotifications
    /// False when the phone is locked or the app is in the background: saved reminders are then not read aloud.
    private let unlocked: () -> Bool

    init(notifications: ReminderNotifications? = nil, unlocked: (() -> Bool)? = nil) {
        center = notifications ?? .live(.current())
#if os(iOS)
        self.unlocked = unlocked ?? { UIApplication.shared.applicationState == .active }
#else
        self.unlocked = unlocked ?? { true }
#endif
        super.init()
        if notifications == nil { UNUserNotificationCenter.current().delegate = self }
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--test-reminders") { Task { await selfTest() } }
#endif
    }

#if DEBUG
    /// Phone check: Kurdish sentences through the parser, then one real notification via the spoken-yes path.
    private func selfTest() async {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Baghdad")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10))!
        func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
        }
        let cases: [(String, ReminderRequest?)] = [
            ("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم", .init(title: "دەرمانەکەم بخۆم", date: at(14, 17), frequency: .once)),
            ("بیرم بخەرەوە کە سبەی سەعات ١٠ی بەیانی بچم بۆ لای دکتۆر", .init(title: "بچم بۆ لای دکتۆر", date: at(15, 10), frequency: .once)),
            ("ڕۆژانە سەعات هەشتی بەیانی بیرم بخەرەوە دەرمان بخۆم", .init(title: "دەرمان بخۆم", date: at(15, 8), frequency: .daily)),
            ("بیرم بخەرەوە دوای ١٠ خولەک چاکەکە بکوژێنمەوە", .init(title: "چاکەکە بکوژێنمەوە", date: now.addingTimeInterval(600), frequency: .once)),
            ("هەموو هەینییەک سەعات دوازدە بیرم بخەرەوە بچم بۆ مزگەوت", .init(title: "بچم بۆ مزگەوت", date: at(18, 12), frequency: .weekly)),
            ("Bîne bîra min saet 5 dermanê xwe vexwim", .init(title: "dermanê xwe vexwim", date: at(14, 17), frequency: .once)),
            ("بینە بیرا من سەعەت پێنج دەرمانێ خۆ بخۆم", .init(title: "دەرمانێ خۆ بخۆم", date: at(14, 17), frequency: .once)),
            ("سەعات چەندە", nil),
        ]
        var passed = 0
        for (text, expected) in cases {
            let got = ReminderParser.parse(text, now: now, calendar: calendar)
            if got == expected { passed += 1 }
            print("EKV_REMINDER_PARSE ok=\(got == expected) text=\(text) title=\(got?.title ?? "-") date=\(got?.date.map { "\($0)" } ?? "-") repeat=\(got?.frequency.rawValue ?? "-")")
        }
        print("EKV_REMINDER_PARSE_TOTAL passed=\(passed)/\(cases.count)")
        await receive("بیرم بخەرەوە دوای یەک خولەک دەرمانەکەم بخۆم")
        print("EKV_REMINDER_PROPOSAL confirming=\(confirming) message=\(message)")
        await receive("بەڵێ")
        print("EKV_REMINDER_SCHEDULE message=\(message)")
        let pending = await center.pending()
        print("EKV_REMINDER_PENDING count=\(pending.count) next=\(pending.compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }.min().map { "\($0)" } ?? "-")")
    }
#endif

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        Self.whileOpen
    }
    nonisolated static let whileOpen: UNNotificationPresentationOptions = [.banner, .sound, .list]  // .list: a banner nobody saw stays in Notification Centre

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                             withCompletionHandler done: @escaping () -> Void) {
        let data = response.notification.request.content.userInfo["reminder"] as? Data, date = response.notification.date
        DispatchQueue.main.async {
            MainActor.assumeIsolated { self.opened(data, at: date) }
            done()
        }
    }

    /// A tap takes the reminder out of Notification Centre, so the app says what it was. It waits in its own place:
    /// `clear()`, a new sentence or another message must not lose it.
    func opened(_ data: Data?, at date: Date) {
        guard let data, let item = try? JSONDecoder().decode(Reminder.self, from: data) else { return }
        let said = Phrase.notificationTitle.text(dialect) + ": «\(item.title)»، " + KurdishTime.when(date, frequency: .once, dialect: dialect)
        if let tapped, tapped != said { self.tapped = tapped.components(separatedBy: "\n").contains(said) ? tapped : tapped + "\n" + said } else { tapped = said }
    }

    /// A tapped reminder that the person has seen for a moment. Shorter doesn't count: a question may have come up at once.
    func leftTapped(shownFor time: Duration) { if time >= .seconds(2) { tapped = nil } }

    /// The reply when a reminder was just saved, changed or deleted.
    var settled: String? { changed && !message.isEmpty ? message : nil }
    /// Just saved as new: Undo can delete these again.
    var added: [Reminder] { settled == nil ? [] : new }
    /// Which of `first`, saved before the person corrected the sentence, still ring. A corrected dose must not become two.
    func stillThere(_ first: [Reminder]) -> String? {
        let left = remaining(first)
        return left.isEmpty ? nil : Phrase.stillThere.text(dialect) + " " + summary(left)
    }

    func remaining(_ some: [Reminder]) -> [Reminder] { some.filter { item in items.contains { $0.id == item.id } } }

    private enum FollowUp {
        case period(Reminder, Int, Int, Date?)
        /// `to`: the new time, when it was said together with the change.
        case choose([Reminder], remove: Bool, to: String)
        case edit(Reminder)
        case confirm([Reminder], remove: Bool)
        case cancelAll([Reminder])
    }
    private var followUp: FollowUp?
    var waiting: Bool { followUp != nil }
    var confirming: Bool {
        switch followUp {
        case .confirm, .cancelAll: return true
        default: return false
        }
    }
    /// The answers to the open question that can be tapped instead of said.
    var answers: [String] {
        switch followUp {
        case .confirm, .cancelAll: [["بەڵێ", "نەخێر"], CallMatcher.yesNo(kurmanji: true), ["ئەرێ", "نەخێر"]][dialect.index]
        case .period: [["بەیانی", "ئێوارە"], ["Sibehê", "Êvarê"], ["سپێدێ", "ئێڤارێ"]][dialect.index]
        case let .choose(matches, _, _): matches.indices.map { KurdishTime.digits("\($0 + 1)", dialect) }
        case .edit, nil: []
        }
    }

    private let morning = ["am", "morning", "بەیانی", "sibehê", "سپێدێ"]
    private let evening = ["pm", "evening", "ئێوارە", "شەو", "êvarê", "şev", "ئێڤارێ", "شەڤ"]
    private let frequencies: [String: Reminder.Frequency] = [
        "once": .once, "جارێک": .once, "daily": .daily, "ڕۆژانە": .daily,
        "weekly": .weekly, "هەفتانە": .weekly
    ]

    private func number(_ token: String) -> Int? {
        let digits = token.compactMap(\.wholeNumberValue)
        if digits.count == token.count, (1...2).contains(digits.count) {
            return digits.reduce(0) { $0 * 10 + $1 }
        }
        let english = ["one","two","three","four","five","six","seven","eight","nine","ten","eleven","twelve"]
        let sorani = ["یەک","دوو","سێ","چوار","پێنج","شەش","حەوت","هەشت","نۆ","دە","یازدە","دوازدە"]
        return (english.firstIndex(of: token) ?? sorani.firstIndex(of: token)).map { $0 + 1 }
    }

    private func proposeTime(_ item: Reminder, hour: Int, minute: Int, period: String, day: Date?) {
        let clockHour = hour % 12 + (evening.contains(period) ? 12 : 0)
        var fields = DateComponents(hour: clockHour, minute: minute)
        if let day {
            fields.year = Calendar.current.component(.year, from: day)
            fields.month = Calendar.current.component(.month, from: day)
            fields.day = Calendar.current.component(.day, from: day)
        } else if item.frequency == .weekly, items.contains(where: { $0.id == item.id && $0.frequency == .weekly }) {
            fields.weekday = Calendar.current.component(.weekday, from: item.date)
        }
        guard let date = Calendar.current.nextDate(after: .now, matching: fields, matchingPolicy: .strict) else {
            message = Phrase.futureTime.text(dialect)
            return
        }
        var updated = item
        updated.date = date
        propose(updated)
    }

    private func schedule(_ words: [String]) {
        var item = Reminder()
        var parts = words
        let period = parts.last ?? ""
        let explicit = morning.contains(period) || evening.contains(period)
        if explicit { parts.removeLast() }
        let time = (parts.popLast() ?? "").components(separatedBy: ":")
        let minute = time.count == 1 ? 0 : number(time[1])
        guard time.count <= 2, let hour = number(time[0]), (1...12).contains(hour),
              let minute, (0...59).contains(minute),
              let marker = parts.popLast(), ["at", "کاتژمێر", "سەعات"].contains(marker) else {
            openEditor(Reminder(title: words.joined(separator: " ")))
            return
        }
        var day: Date?
        if let last = parts.last, ["tomorrow", "سبەی", "sibê"].contains(last) {
            day = Calendar.current.date(byAdding: .day, value: 1, to: .now)
            item.frequency = .once
            parts.removeLast()
        } else if let last = parts.last, let frequency = frequencies[last] {
            item.frequency = frequency
            parts.removeLast()
        }
        item.title = parts.joined(separator: " ")
        guard !item.title.isEmpty else { draft = item; return }
        if explicit { proposeTime(item, hour: hour, minute: minute, period: period, day: day) }
        else { ask(.period(item, hour, minute, day), Phrase.morningOrEvening.text(dialect)) }
    }

    /// The time wasn't clear: the person sets it, starting from what was understood.
    private func openEditor(_ item: Reminder, known: Date? = nil) {
        draft = item
        if let known { draft?.date = known }
        message = (unlocked() ? Phrase.setTime : .sayTime).text(dialect)
    }

    private func select(_ item: Reminder, remove: Bool, to time: String = "") {
        if remove { propose(item, remove: true) }
        else if !time.isEmpty {
            if let updated = ReminderParser.changed(item, to: time) { propose(updated) } else { openEditor(item) }
        } else {
            ask(.edit(item), item.summary(dialect) + "\n" + Phrase.editHelp.text(dialect))
        }
    }

    @Published var showingList = false
    @Published var draft: Reminder?
    @Published var message = ""
    /// Tapped in Notification Centre and not seen yet.
    @Published var tapped: String?
    /// New reminders since the last sentence that wasn't an answer (`DictationSession.reset`).
    var recent: [Reminder] = []
    private var new: [Reminder] = []
    private var changed = false
    @Published private(set) var items: [Reminder] = []
    private var expiry: Task<Void, Never>?
    private var deadline = ContinuousClock.now
    private let speaker = AVSpeechSynthesizer()
    private var warning: Phrase?
    private var lastReminder: UUID?
    private var lastDay: Date?
    @Published private(set) var voiceUnavailable = false
    /// Replies follow the dialect of the last sentence that showed one; a lone "بەڵێ" keeps it. Before any, the interface's.
    var dialect: Dialect { spoken ?? .interface }
    private var spoken: Dialect?

    func newConversation() {
        clear()
        lastReminder = nil
        lastDay = nil
    }

    func stopSpeaking() {
        speaker.stopSpeaking(at: .immediate)
        voiceUnavailable = false
    }

    func readReply(language: String) {
        stopSpeaking()
        guard !message.isEmpty else { return }
        guard let voice = AVSpeechSynthesisVoice.speechVoices().first(where: {
            $0.language.split(separator: "-").first.map(String.init) == language
        }) else {
            voiceUnavailable = true
            return
        }
        let utterance = AVSpeechUtterance(string: message)
        utterance.voice = voice
#if os(iOS)
        speaker.usesApplicationAudioSession = false
#endif
        speaker.speak(utterance)
    }

    private func answer(_ request: String) async -> Bool {
        switch request {
        case "time", "کاتژمێر چەندە", "saet çend e":
            message = KurdishTime.clock(.now, dialect: dialect)
        case "date", "ئەمڕۆ", "îro", "tomorrow", "سبەی", "sibê":
            let tomorrow = ["tomorrow", "سبەی", "sibê"].contains(request)
            lastDay = Calendar.current.date(byAdding: .day, value: tomorrow ? 1 : 0, to: .now)
            message = lastDay.map { KurdishTime.fullDate($0, dialect: dialect) } ?? ""
        case "next reminder", "بیرخستنەوەی داهاتوو", "next", "دواتر":
            guard unlocked() else { message = Phrase.unlockFirst.text(dialect); return true }
            let followUp = ["next", "دواتر"].contains(request)
            await refresh()
            guard !Task.isCancelled else { return true }
            let next: Reminder?
            if followUp {
                guard let index = items.firstIndex(where: { $0.id == lastReminder }) else { return false }
                next = items.dropFirst(index + 1).first
            } else { next = items.first }
            lastReminder = next?.id
            message = next?.summary(dialect) ?? Phrase.noMore.text(dialect)
        default: return false
        }
        return true
    }

    func refresh() async {
        let requests = await center.pending()
        var seen = Set<UUID>()
        items = requests.compactMap { request in
            guard let data = request.content.userInfo["reminder"] as? Data,
                  var item = try? JSONDecoder().decode(Reminder.self, from: data),
                  request.identifier.hasPrefix(item.id.uuidString), seen.insert(item.id).inserted else { return nil }
            if let zone = (request.content.userInfo["zone"] as? String).flatMap(TimeZone.init(identifier:)) { item = item.kept(from: zone) }
            return item
        }.sorted { ($0.trigger.nextTriggerDate() ?? .distantFuture) < ($1.trigger.nextTriggerDate() ?? .distantFuture) }
    }

    /// The message ends with something only the iPhone's Settings can fix.
    var needsSettings: Bool { warning.map { message.hasSuffix($0.text(dialect)) } ?? false }

    /// When the app opens: reminders are waiting, but the phone would hide, mute or delay them. `show`: nothing else is on screen.
    func checkDelivery(show: Bool = true) async {
        await refresh()
        let now = items.isEmpty ? nil : await center.delivery().warning
        if let warning, message == warning.text(dialect) { message = "" }  // fixed, or said again below
        warning = now
        if show, message.isEmpty, let now { message = now.text(dialect) }
    }

    func clear() {
        stopSpeaking()
        expiry?.cancel()
        followUp = nil
        draft = nil
        message = ""
        changed = false
        showingList = false
    }

    /// Every waiting and already shown notification of the app. False when one is still waiting.
    func deleteAll() async -> Bool {
        newConversation()
        tapped = nil
        recent = []
        center.remove(await center.pending().map(\.identifier))
        center.removeShown()
        await refresh()
        return await center.pending().isEmpty
    }

    private func commit(_ items: [Reminder], cancel: Bool) async {
        assert(followUp == nil, "Consume the confirmation before changing a reminder")
        if cancel {
            await removeScheduled(items.map(\.id))
            message = Phrase.cancelled.text(dialect)
            (new, changed) = ([], true)
        } else {
            do { try await save(items) } catch {
                message = Phrase.failed.text(dialect)
                print("Reminder scheduling failed: \(error)")
            }
        }
        await refresh()
    }

    /// All of them or none. A changed reminder is added under a new name first; only then the old one goes.
    private func save(_ items: [Reminder]) async throws {
        if !unlocked(), await center.neverAsked() {  // nobody can see iOS's question: ask again, for after unlocking
            propose(items)
            message = Phrase.unlockFirst.text(dialect) + " " + message
            return
        }
        guard try await center.allow() else {
            warning = .allowNotifications
            message = Phrase.nothingChanged.text(dialect) + " " + Phrase.allowNotifications.text(dialect)
            return
        }
        guard !Task.isCancelled else { return }
        let waiting = await center.pending(), pending = waiting.map(\.identifier)
        let old = pending.filter { id in items.contains { id.hasPrefix($0.id.uuidString) } }
        var requests: [UNNotificationRequest] = [], added: [Reminder] = []
        for item in items {
            var item = item
            if old.contains(where: { $0.hasPrefix(item.id.uuidString) }) { item.id = UUID() } else { added.append(item) }
            let key = item.id.uuidString
            let content = UNMutableNotificationContent()
            content.title = Phrase.notificationTitle.text(dialect)
            content.body = item.title
            content.sound = .default
            content.userInfo = ["reminder": try JSONEncoder().encode(item), "zone": Calendar.current.timeZone.identifier]
            // "for N days" becomes N one-off notifications ("<id>#<n>"), so the repeat ends by itself
            let dates = item.occurrences()?.filter { $0 > .now }
            let triggers = dates.map { $0.map { UNCalendarNotificationTrigger(
                dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: $0), repeats: false) } }
                ?? [item.trigger]
            guard triggers.contains(where: { $0.nextTriggerDate() != nil }) else {
                message = Phrase.futureTime.text(dialect)
                return
            }
            requests += triggers.enumerated().map { UNNotificationRequest(identifier: dates == nil ? key : "\(key)#\($0)", content: content, trigger: $1) }
        }
        guard pending.count - old.count + requests.count <= ReminderNotifications.limit else {
            message = Phrase.full.text(dialect)
            return
        }
        // Both copies don't fit at once: the old one goes first, and comes back if the new one fails.
        let swap = pending.count + requests.count > ReminderNotifications.limit
        if swap { center.remove(old) }
        do { for request in requests { try await center.add(request) } } catch {
            center.remove(requests.map(\.identifier))
            if swap { for request in waiting where old.contains(request.identifier) { try await center.add(request) } }
            throw error
        }
        center.remove(old)
        (new, changed) = (added, true)
        recent += added
        warning = await center.delivery().warning
        message = ([Phrase.scheduled.text(dialect), summary(items)] + (warning.map { [$0.text(dialect)] } ?? [])).joined(separator: " ")
    }

    /// Several times of one reminder are read back together: «دەرمان»، … ٨ی بەیانی. «دەرمان»، … ٨ی ئێوارە.
    private func summary(_ items: [Reminder]) -> String {
        items.map { $0.summary(dialect) }.joined(separator: dialect == .kurmanji ? " û " : " و ")
    }

    private func removeScheduled(_ ids: [UUID]) async {
        let keys = ids.map(\.uuidString)
        let pending = await center.pending().map(\.identifier)
        center.remove(pending.filter { id in keys.contains { id.hasPrefix($0) } })
    }

    func propose(_ item: Reminder, remove: Bool = false) { propose([item], remove: remove) }

    func propose(_ new: [Reminder], remove: Bool = false) {
        let known = new.contains { item in items.contains { $0.id == item.id } }
        let action: Phrase = remove ? .confirmCancel : known ? .confirmUpdate : .confirmSave
        ask(.confirm(new, remove: remove), action.text(dialect).replacingOccurrences(of: "%@", with: summary(new)))
    }

    private func ask(which matches: [Reminder], remove: Bool, to time: String = "") {
        guard unlocked() else { message = Phrase.unlockFirst.text(dialect); return }
        let choices = matches.enumerated().map { "\(KurdishTime.digits(String($0.offset + 1), dialect)). \($0.element.summary(dialect))" }
        ask(.choose(matches, remove: remove, to: time), Phrase.whichNumber.text(dialect) + "\n" + choices.joined(separator: "\n"))
    }

    private func ask(_ next: FollowUp, _ prompt: String) {
        clear()
        followUp = next
        message = prompt
        deadline = .now + .seconds(60)
        expiry = Task {
            try? await Task.sleep(for: .seconds(60))
            guard !Task.isCancelled else { return }
            clear()
            message = Phrase.expired.text(dialect)
        }
    }

    /// A locked phone doesn't tell what is saved.
    private func pick(_ query: String, _ matches: [Reminder], remove: Bool, to time: String = "") {
        if !unlocked() { message = Phrase.unlockFirst.text(dialect) }
        else if matches.isEmpty { message = Phrase.noMatch.text(dialect) }
        else if matches.count == 1 { select(matches[0], remove: remove, to: time) }
        else { ask(which: matches, remove: remove, to: time) }
    }

    func receive(_ text: String) async {
        stopSpeaking()
        changed = false
        if let heard = Dialect.of(text) { spoken = heard }
        let words = text.lowercased().split { $0.isWhitespace || ($0.isPunctuation && $0 != ":") }.map(String.init)
        if let step = followUp {
            clear()
            message = Phrase.nothingChanged.text(dialect)
            let answer = CallMatcher.answer(text)
            guard ContinuousClock.now < deadline, let first = words.first, answer != false else { return }
            switch step {
            case let .period(item, hour, minute, day):
                if words.count == 1, morning.contains(first) || evening.contains(first) {
                    proposeTime(item, hour: hour, minute: minute, period: first, day: day)
                    return
                }
            case let .choose(matches, remove, time):
                if words.count == 1, let index = ReminderParser.number(first), (1...matches.count).contains(index) {
                    select(matches[index - 1], remove: remove, to: time)
                    return
                }
            case let .edit(item):
                var updated = item
                if ["rename", "ناو", "nav", "ناڤ"].contains(first), words.count > 1 {
                    updated.title = words.dropFirst().joined(separator: " ")
                } else if words == ["جارێک"], let next = item.trigger.nextTriggerDate() {
                    (updated.date, updated.frequency, updated.end) = (next, .once, nil)
                } else if let changed = ReminderParser.changed(item, to: text) {
                    updated = changed
                } else { message = Phrase.timeUnclear.text(dialect); return }
                propose(updated)
                return
            case let .confirm(items, cancel):
                if answer == true {
                    message = ""
                    await commit(items, cancel: cancel)
                    return
                }
            case let .cancelAll(all):
                if answer == true {
                    await removeScheduled(all.map(\.id))
                    message = Phrase.cancelledAll.text(dialect)
                    (new, changed) = ([], true)
                    await refresh()
                    return
                }
            }
            // Not an answer: the question is dropped and the sentence is handled as a new request.
            // The app says «nothing changed» only if nothing else answers it.
        }
        message = ""
        if let command = ReminderCommand.parse(text) {
            await refresh()
            guard !Task.isCancelled else { return }
            switch command {
            case .list:
                guard unlocked() else { message = Phrase.unlockFirst.text(dialect); return }
                message = items.isEmpty ? Phrase.noReminders.text(dialect)
                    : ([Phrase.yourReminders.text(dialect)] + items.enumerated().map {
                        KurdishTime.digits("\($0.offset + 1)", dialect) + ". " + $0.element.summary(dialect)
                    }).joined(separator: "\n")
            case .cancelAll:
                if items.isEmpty { message = Phrase.noReminders.text(dialect); return }
                ask(.cancelAll(items), Phrase.confirmCancelAll.text(dialect)
                    .replacingOccurrences(of: "%@", with: KurdishTime.digits("\(items.count)", dialect)))
            case let .cancel(query):
                pick(query, ReminderCommand.matches(query, in: items), remove: true)
            case let .change(query, time):
                pick(query, query.isEmpty ? items : ReminderCommand.matches(query, in: items), remove: false, to: time)
            }
            return
        }
        if let request = ReminderParser.parse(text) {
            var item = Reminder(title: request.title, frequency: request.frequency, end: request.end)
            guard let date = request.date else { openEditor(item, known: request.known); return }
            await refresh()
            let new = ([date] + request.others).map { time in
                item.id = UUID()
                item.date = time
                // each time of a course ends after the same number of days
                item.end = request.end.map { $0.addingTimeInterval(time.timeIntervalSince(date)) }
                return item
            }.filter { item in !items.contains { $0.isSame(as: item) } }
            if new.isEmpty { message = Phrase.duplicate.text(dialect) } else { propose(new) }
            return
        }
        if lastReminder != nil, ["next", "دواتر"].contains(words.joined(separator: " ")) {
            _ = await answer(words.joined(separator: " "))
            return
        }
        if let lastDay, ["day after", "ڕۆژی دواتر"].contains(words.joined(separator: " ")) {
            self.lastDay = Calendar.current.date(byAdding: .day, value: 1, to: lastDay)
            message = self.lastDay.map { KurdishTime.fullDate($0, dialect: dialect) } ?? ""
            return
        }
        let command: [String]
        if words.starts(with: ["every", "kurdish", "voice"]) {
            command = Array(words.dropFirst(3))
        } else if let first = words.first, ["ئۆڤانیا", "ovanya"].contains(first) {
            command = Array(words.dropFirst())
        } else { return }
        guard let verb = command.first else { return }
        if await answer(command.joined(separator: " ")) { return }
        let title = command.dropFirst().joined(separator: " ")
        switch verb {
        case "reminders", "بیرخستنەوەکان":
            await refresh()
            guard !Task.isCancelled else { return }
            showingList = true
        case "remind", "بیرخستنەوە":
            schedule(Array(command.dropFirst()))
        case "edit", "cancel", "دەستکاری", "هەڵوەشاندنەوە":
            await refresh()
            guard !Task.isCancelled else { return }
            let matches = items.filter {
                title.isEmpty || $0.title.lowercased().split { $0.isWhitespace || ($0.isPunctuation && $0 != ":") }
                    .joined(separator: " ") == title
            }
            let remove = verb == "cancel" || verb == "هەڵوەشاندنەوە"
            if matches.isEmpty {
                message = Phrase.noMatch.text(dialect)
            } else if matches.count == 1 {
                select(matches[0], remove: remove)
            } else {
                ask(which: matches, remove: remove)
            }
        default: break
        }
    }
}

struct ReminderList: View {
    @ObservedObject var reminders: Reminders
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CalmList {
                if !reminders.message.isEmpty { Text.big(reminders.message, 22) }
                ForEach(reminders.items) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text.big(item.summary, 24).fixedSize(horizontal: false, vertical: true)
                        ButtonPair {
                            QuietButton(title: "Edit", icon: "pencil") { reminders.message = ""; reminders.draft = item }
                            // Asks first, on the main screen.
                            QuietButton(title: "Cancel reminder", icon: "trash", tint: .deleteRed) { reminders.propose(item, remove: true) }
                        }
                    }
                }
            }
            .calmList()
            .overlay(alignment: .top) {
                if reminders.items.isEmpty, reminders.message.isEmpty { EmptyNote(icon: "bell", title: "No reminders scheduled") }
            }
            .safeAreaInset(edge: .bottom) {
                MainButton(kind: .add, title: "New reminder") { reminders.message = ""; reminders.draft = Reminder() }
                    .environment(\.mainHeight, 84)
                    .padding(.horizontal, 20).padding(.vertical, 8)
                    .background(Color.calmBackground)
            }
            .navigationTitle("Reminders")
            // Not Home: that would clear the warning that reminders are muted, which the main screen shows with its button.
            .toolbar { ToolbarItem(placement: .primaryAction) { CloseButton("Done") { dismiss() } } }
            .task { await reminders.checkDelivery() }
            .sheet(item: $reminders.draft) { ReminderEditor(reminders: reminders, item: $0) }
        }
    }
}

struct ReminderEditor: View {
    @ObservedObject var reminders: Reminders
    @State var item: Reminder
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CalmForm {
                if let tapped = reminders.tapped { Text.big(tapped, 24) }
                if !reminders.message.isEmpty { Text.big(reminders.message, 22) }
                Section {
                    TextField("Reminder title", text: $item.title, prompt: Text("Reminder title").foregroundStyle(Color.ink2))
                        .frame(minHeight: 60)
                }
                Section {
                    Picker("Repeat", selection: $item.frequency) {
                        ForEach(Reminder.Frequency.allCases, id: \.self) { frequency in
                            Text(LocalizedStringKey(frequency.rawValue.capitalized)).tag(frequency)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: { GroupTitle("Repeat") }
                Section {
                    // Two wheels: in one, the Kurdish day names push the minutes and am/pm off the card.
                    if item.frequency != .daily { wheel(.date) }
                    wheel(.hourAndMinute)
                } header: { GroupTitle("When") }
                if !item.title.isEmpty { Text.big(item.summary, 24) }
            }
            .calmList()
            .safeAreaInset(edge: .bottom) {
                let wait = item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || item.trigger.nextTriggerDate() == nil
                MainButton(kind: .confirm, title: "Review for voice confirmation") {
                    item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    reminders.propose(item)
                }
                .environment(\.mainHeight, 84)
                .disabled(wait)
                .opacity(wait ? 0.4 : 1)
                .padding(.horizontal, 20).padding(.vertical, 8)
                .background(Color.calmBackground)
            }
            .navigationTitle("Reminder")
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton("Back") { dismiss() } } }
        }
    }

    private func wheel(_ part: DatePickerComponents) -> some View {
        DatePicker("When", selection: $item.date, displayedComponents: part)
#if os(iOS)
            .datePickerStyle(.wheel)  // nothing small to hit, and no second window
#endif
            .labelsHidden()
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Kurdish replies

enum Dialect {
    case sorani, kurmanji, badini  // kurmanji: Latin letters; badini: Kurmanji in Arabic script

    static var interface: Dialect { KurdishText.interfaceIsKurmanji ? .kurmanji : .sorani }

    /// nil when one short word can't tell (Sorani «ئەرێ» is also Badini "yes").
    static func of(_ text: String) -> Dialect? {
        let words = text.split { $0.isWhitespace || $0.isPunctuation }
        guard let first = words.first?.unicodeScalars.first else { return nil }
        if first.value < 0x0600 { return first.properties.isAlphabetic ? .kurmanji : nil }
        guard words.count > 1 else { return nil }
        let badini: Set = ["بیرا", "سەعەت", "سوبەهی", "سپێدێ", "ئەز", "دێ", "ئەڤرۆ", "ئینە"]
        return text.contains("ڤ") || words.contains(where: { badini.contains(String($0)) }) ? .badini : .sorani
    }
}

/// Every reminder reply, in each dialect. Kurmanji and Badini wording not yet checked by a native speaker.
enum Phrase {
    case confirmSave, confirmUpdate, confirmCancel, scheduled, cancelled, nothingChanged, expired
    case allowNotifications, futureTime, pastTime, timeUnclear, morningOrEvening, noMatch, whichNumber
    case editHelp, noMore, failed, notificationTitle
    case yourReminders, noReminders, confirmCancelAll, cancelledAll, duplicate
    case setTime, sayTime, full, unlockFirst, notSaved, historyNotSaved, quiet, late, stillThere

    func text(_ dialect: Dialect) -> String {
        let (sorani, kurmanji, badini): (String, String, String) = switch self {
        case .confirmSave: ("بیرت دەخەمەوە: %@. ڕاستە؟ بڵێ بەڵێ.",
                            "Ez ê bînim bîra te: %@. Rast e? Bêje erê.",
                            "دێ ئینمە بیرا تە: %@. ڕاستە؟ بێژە ئەرێ.")
        case .confirmUpdate: ("بیرخستنەوەکە بگۆڕم بۆ: %@؟ بڵێ بەڵێ.",
                              "Bîranînê biguherim bo: %@? Bêje erê.",
                              "بیرئینانێ بگوهۆڕم بۆ: %@؟ بێژە ئەرێ.")
        case .confirmCancel: ("ئەم بیرخستنەوەیە بسڕمەوە: %@؟ بڵێ بەڵێ.",
                              "Vê bîranînê jê bibim: %@? Bêje erê.",
                              "ڤێ بیرئینانێ ژێ ببەم: %@؟ بێژە ئەرێ.")
        case .scheduled: ("باشە، لە بیرم دەبێت.", "Baş e, ez ê ji bîr nekim.", "باشە، دێ ژ بیر نەکەم.")
        case .cancelled: ("باشە، بیرخستنەوەکە سڕایەوە.", "Baş e, bîranîn hat jêbirin.", "باشە، بیرئینان هاتە ژێبرن.")
        case .nothingChanged: ("هیچ نەگۆڕا.", "Tiştek nehat guhertin.", "چ نەهاتە گوهۆڕین.")
        case .expired: ("کاتەکەی بەسەرچوو، هیچ نەگۆڕا.", "Dem derbas bû, tiştek nehat guhertin.", "دەم بۆری، چ نەهاتە گوهۆڕین.")
        case .allowNotifications: ("تکایە لە ڕێکخستنەکانی مۆبایلەکەت ڕێگە بە ئاگادارکردنەوە بدە.",
                                   "Ji kerema xwe di mîhengên telefonê de destûrê bide agahdariyan.",
                                   "هیڤیە د ڕێکخستنێن مۆبایلێ دا دەستویرێ بدە ئاگەهداریان.")
        case .futureTime: ("ئەو کاتە ڕابردووە. کاتێکی تر بڵێ.", "Ew dem derbas bûye. Demeke din bêje.", "ئەو دەمە بۆریە. دەمەکێ دی بێژە.")
        case .pastTime: ("کاتەکەی ڕابردووە", "dem derbas bûye", "دەم بۆریە")
        case .timeUnclear: ("کاتەکەم تێنەگەیشت، هیچ نەگۆڕا.", "Min dem fêm nekir, tiştek nehat guhertin.", "من دەم تێنەگەهشت، چ نەهاتە گوهۆڕین.")
        case .morningOrEvening: ("بەیانی یان ئێوارە؟", "Sibehê an êvarê?", "سپێدێ یان ئێڤارێ؟")
        case .noMatch: ("بیرخستنەوەیەکی وام نەدۆزییەوە.", "Min bîranînek wisa nedît.", "من بیرئینانەکا وەسا نەدیت.")
        case .whichNumber: ("کامیان؟ ژمارەکەی بڵێ.", "Kîjan? Hejmarê bêje.", "کیژ؟ ژمارێ بێژە.")
        case .editHelp: ("کاتێکی نوێ بڵێ، بۆ نموونە «سبەی سەعات نۆی بەیانی»، یان «ڕۆژانە»، یان «ناو» و ناوێکی نوێ.",
                         "Demeke nû bêje, mînak «sibê saet neh», an «rojane», an «nav» û navekî nû.",
                         "دەمەکێ نوو بێژە، بۆ نموونە «سوبەهی سەعەت نەهـ»، یان «ڕۆژانە»، یان «ناڤ» و ناڤەکێ نوو.")
        case .noMore: ("بیرخستنەوەی ترت نییە.", "Bîranînek din tune.", "چ بیرئینانێن دی نینن.")
        case .failed: ("ببورە، نەمتوانی دایبنێم. دووبارە هەوڵ بدەرەوە.", "Bibore, min nikarî ew deyne. Dîsa biceribîne.", "ببورە، من نەشیا دانم. دیسا هەوڵ بدە.")
        case .notificationTitle: ("بیرخستنەوە", "Bîranîn", "بیرئینان")
        case .yourReminders: ("ئەمانە بیرخستنەوەکانتن:", "Ev bîranînên te ne:", "ئەڤە بیرئینانێن تەنە:")
        case .noReminders: ("هیچ بیرخستنەوەیەکت نییە.", "Tu bîranînên te tune ne.", "چ بیرئینانێن تە نینن.")
        case .confirmCancelAll: ("هەموو بیرخستنەوەکانت بسڕمەوە؟ %@ دانەن. بڵێ بەڵێ.",
                                 "Hemû bîranînên te jê bibim? %@ hene. Bêje erê.",
                                 "هەمی بیرئینانێن تە ژێ ببەم؟ %@ دانەنە. بێژە ئەرێ.")
        case .duplicate: ("ئەم بیرخستنەوەیەت پێشتر هەیە، دووبارەم نەکردەوە.", "Ev bîranîn jixwe heye, min dubare nekir.", "ئەڤ بیرئینانە یا هەی، من دووبارە نەکر.")
        case .setTime: ("کاتەکەم بە تەواوی تێنەگەیشت. لێرە دایبنێ، یان دووبارە بیڵێ.", "Min dem baş fêm nekir. Li vir deyne, an dîsa bêje.",
                         "من دەم باش تێنەگەهشت. ل ڤێرە دانە، یان دیسا بێژە.")
        // On a locked phone: the example is one the app understands.
        case .sayTime: ("کاتەکەم تێنەگەیشت. دووبارە بیڵێ، لەگەڵ کاتەکەی. بۆ نموونە: بیرم بخەرەوە سەعات نۆ نان بکڕم.",
                        "Min dem fêm nekir. Dîsa bêje, bi demê re. Mînak: bîne bîra min saet neh nan bikirim.",
                        "من دەم تێنەگەهشت. دیسا بێژە، دگەل دەمی. بۆ نموونە: بینە بیرا من سەعەت نەه نانی بکڕم.")
        case .full: ("جێگە نەما: مۆبایلەکە تەنها ٦٤ ئاگاداری هەڵدەگرێت. دامنەنا. سەرەتا بیرخستنەوەیەک بسڕەوە.",
                     "Cih nema: telefon tenê 64 agahdariyan digire. Min ew danenî. Pêşî bîranînekê jê bibe.",
                     "جهـ نەما: مۆبایل بتنێ ٦٤ ئاگەهداریان دگریت. من نەدانا. ئێکەم بیرئینانەکێ ژێ ببە.")
        case .quiet: ("ئاگاداربە: لەوانەیە بیرخستنەوەکان نەبینیت یان نەبیستیت. لە ڕێکخستنەکانی مۆبایلەکەت، پیشاندان و دەنگی ئاگادارکردنەوەکان بکەرەوە.",
                      "Hişyar be: dibe ku tu bîranînan nebînî an nebihîzî. Di mîhengên telefonê de, nîşandan û dengê agahdariyan veke.",
                      "هشیار بە: دبیت تو بیرئینانان نەبینی یان گوهـ لێ نەبی. د ڕێکخستنێن مۆبایلێ دا، نیشادان و دەنگێ ئاگەهداریان ڤەکە.")
        case .late: ("ئاگاداربە: لەوانەیە بیرخستنەوەکان درەنگ بگەن. لە ڕێکخستنەکانی مۆبایلەکەت، کورتەی کاتدار بۆ ئەم ئەپە بکوژێنەوە.",
                     "Hişyar be: dibe ku bîranîn dereng bên. Di mîhengên telefonê de, kurteya demkirî ji bo vê sepanê vemirîne.",
                     "هشیار بە: دبیت بیرئینان درەنگ بهێن. د ڕێکخستنێن مۆبایلێ دا، کورتیا دەمکری بۆ ڤی ئەپی ڤەمرینە.")
        case .stillThere: ("بیرخستنەوەی پێشوو هێشتا ماوە:", "Bîranîna berê hîn heye:", "بیرئینانا بەرێ هێشتا مایە:")
        case .unlockFirst: ("سەرەتا مۆبایلەکە بکەرەوە.", "Pêşî telefonê veke.", "ئێکەم مۆبایلێ ڤەکە.")
        case .notSaved: ("نەمتوانی پاشەکەوتی بکەم. لەوانەیە مۆبایلەکە پڕ بێت.", "Min nikarî tomar bikim. Dibe ku telefon tijî be.",
                         "من نەشیا پاشکەفت بکەم. دبیت مۆبایل تژی بیت.")
        case .historyNotSaved: ("نەمتوانی قسەکەت لە مێژوودا پاشەکەوت بکەم. لەوانەیە مۆبایلەکە پڕ بێت.",
                                "Min nikarî gotina te di dîrokê de tomar bikim. Dibe ku telefon tijî be.",
                                "من نەشیا ئاخفتنا تە د دیرۆکێ دا پاشکەفت بکەم. دبیت مۆبایل تژی بیت.")
        case .cancelledAll: ("باشە، هەموو بیرخستنەوەکان سڕانەوە.", "Baş e, hemû bîranîn hatin jêbirin.", "باشە، هەمی بیرئینان هاتنە ژێبرن.")
        }
        switch dialect {
        case .sorani: return sorani
        case .kurmanji: return kurmanji
        case .badini: return badini
        }
    }
}

/// Dates and clock times said the way people say them: «سبەی سەعات ٥ی ئێوارە».
enum KurdishTime {
    private static let weekdays: [Dialect: [String]] = [  // index 0 = Sunday
        .sorani: ["یەکشەممە", "دووشەممە", "سێشەممە", "چوارشەممە", "پێنجشەممە", "هەینی", "شەممە"],
        .kurmanji: ["Yekşem", "Duşem", "Sêşem", "Çarşem", "Pêncşem", "În", "Şemî"],
        .badini: ["یەکشەمب", "دووشەمب", "سێشەمب", "چارشەمب", "پێنجشەمب", "ئەینی", "شەمبی"],
    ]
    private static let months: [Dialect: [String]] = [
        .sorani: ["کانوونی دووەم", "شوبات", "ئازار", "نیسان", "ئایار", "حوزەیران", "تەممووز", "ئاب", "ئەیلوول", "تشرینی یەکەم", "تشرینی دووەم", "کانوونی یەکەم"],
        .kurmanji: ["Çile", "Sibat", "Adar", "Nîsan", "Gulan", "Hezîran", "Tîrmeh", "Tebax", "Îlon", "Cotmeh", "Mijdar", "Berfanbar"],
    ]

    static var monthNames: [[String]] { Array(months.values) }

    static func digits(_ text: String, _ dialect: Dialect) -> String {
        guard dialect != .kurmanji else { return text }
        return String(text.map { $0.wholeNumberValue.map { Character(UnicodeScalar(0x0660 + $0)!) } ?? $0 })
    }

    static func clock(_ date: Date, dialect: Dialect, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date), minute = calendar.component(.minute, from: date)
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let time = digits(minute == 0 ? "\(h12)" : String(format: "%d:%02d", h12, minute), dialect)
        let part = KurdishText.partOfDay(hour)
        switch dialect {
        case .sorani: return "سەعات \(time)ی \(part.sorani)"
        case .kurmanji: return "saet \(time) \(part.kurmanji)"
        case .badini: return "سەعەت \(time) \(part.badini)"
        }
    }

    static func fullDate(_ date: Date, dialect: Dialect, calendar: Calendar = .current) -> String {
        var gregorian = Calendar(identifier: .gregorian)  // like the month names, whatever calendar the phone uses
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.weekday, .day, .month, .year], from: date)
        let weekday = weekdays[dialect]![parts.weekday! - 1]
        let month = (months[dialect] ?? months[.sorani]!)[parts.month! - 1]
        if dialect == .kurmanji { return "\(weekday), \(parts.day!) \(month) \(parts.year!)" }
        return "\(weekday)، " + digits("\(parts.day!)", dialect) + "ی \(month)ی " + digits("\(parts.year!)", dialect)
    }

    static func when(_ date: Date, frequency: Reminder.Frequency, dialect: Dialect, now: Date = .now, calendar: Calendar = .current) -> String {
        let time = clock(date, dialect: dialect, calendar: calendar)
        let weekday = weekdays[dialect]![calendar.component(.weekday, from: date) - 1]
        switch frequency {
        case .daily:
            return ["هەموو ڕۆژێک", "her roj", "هەمی ڕۆژان"][dialect.index] + " " + time
        case .weekly:
            return ["هەموو \(weekday)یەک", "her \(weekday)", "هەر \(weekday)"][dialect.index] + " " + time
        case .once:
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 99
            let day = switch days {
            case 0: ["ئەمڕۆ", "îro", "ئەڤرۆ"][dialect.index]
            case 1: ["سبەی", "sibê", "سوبەهی"][dialect.index]
            case 2..<7: weekday
            default: fullDate(date, dialect: dialect, calendar: calendar)
            }
            return day + " " + time
        }
    }
}

extension Dialect {
    fileprivate var index: Int { self == .sorani ? 0 : self == .kurmanji ? 1 : 2 }
}

// MARK: - Voice commands about saved reminders

/// "What are my reminders?", "cancel the medicine reminder", "cancel all reminders".
enum ReminderCommand: Equatable {
    case list, cancelAll, cancel(String), change(String, to: String)

    private static let nouns = ["بیرخستنەوە", "biranin", "بیرئینان", "ئاگادارکردنەوە"]
    private static let questions: Set = ["چین", "چییە", "چیە", "چی", "چ", "کامانەن", "کامەن", "بخوێنەوە", "بڵێ", "پیشان",
                                         "پیشانم", "هەیە", "هەن", "ci", "kijan", "bixwine", "bibeje", "hene", "چنە", "چنن", "بخوینە", "بێژە", "هەنە"]
    private static let cancelWords: Set = ["هەڵبوەشێنەوە", "هەڵیبوەشێنەوە", "هەڵیانبوەشێنەوە", "بسڕەوە", "بیسڕەوە", "بیانسڕەوە", "لابە",
                                           "لایبە", "لایانبە", "هەڵوەشاندنەوە", "ڕەتکەرەوە", "betal", "rake", "jebibe", "ڕاکە", "بەتال", "ژێببە"]
    private static let cancelPhrases: [[String]] = [["بەتاڵ", "بکەرەوە"], ["بەتاڵی", "بکەرەوە"], ["je", "bibe"], ["ژێ", "ببە"]]
    private static let changeWords: Set = ["بگۆڕە", "بیگۆڕە", "گۆڕە", "بگۆڕ", "بیگۆڕ", "بگوازەوە", "بیگوازەوە", "بگوهۆڕە", "بگوهۆڕ", "بگوهێڕە",
                                           "biguherine", "biguhere", "biguhure"]
    private static let all: Set = ["هەموو", "هەمووی", "هەموویان", "گشت", "گشتی", "تەواوی", "hemu", "gis", "هەمی", "هەمییان"]
    private static let filler: Set = ["ی", "بۆ", "کە", "من", "min", "ya", "yen", "یا", "یێ", "ئەو", "ew", "وێ", "تکایە", "bike", "بکە", "بکەرەوە", "bibe", "ببە", "ئۆڤانیا", "برادەر", "ovanya", "bradar"]

    static func parse(_ text: String) -> ReminderCommand? {
        let (raw, w) = ReminderParser.words(text)
        guard let noun = w.firstIndex(where: { word in nouns.contains { word.hasPrefix($0) } }) else { return nil }
        if let verb = w.indices.last(where: { $0 > noun && changeWords.contains(w[$0]) }), !["یەک", "ek"].contains(where: w[noun].hasSuffix) {
            // «… بگۆڕە بۆ سەعات ٦» or «… بۆ سەعات ٦ بگۆڕە»
            let time = verb < w.count - 1 ? verb + 1 : w[noun..<verb].firstIndex { ["بۆ", "bo"].contains($0) } ?? verb
            let name = (noun + 1..<min(verb, time)).filter { !filler.contains(w[$0]) }.map { raw[$0] }
            return .change(name.joined(separator: " "), to: raw[time...].filter { $0 != raw[verb] }.joined(separator: " "))
        }
        var used: Set = [noun]
        var cancel = false
        for i in w.indices where cancelWords.contains(w[i]) { cancel = true; used.insert(i) }
        for phrase in cancelPhrases {
            for i in w.indices.dropLast(phrase.count - 1) where Array(w[i..<i + phrase.count]) == phrase {
                cancel = true
                used.formUnion(i..<i + phrase.count)
            }
        }
        let plural = ["کان", "کانم", "کانت", "یەکم", "nen", "nan", "ێن"].contains { w[noun].hasSuffix($0) }
        if !cancel {
            // "what are my reminders": the plural noun or a question word, and no time (a time means a new reminder)
            let asks = w.contains(where: questions.contains)
            return (plural || asks) && ReminderParser.parse("بیرخستنەوە " + text)?.date == nil ? .list : nil
        }
        if w.contains(where: all.contains) { return .cancelAll }
        let query = w.indices.filter { !used.contains($0) && !filler.contains(w[$0]) }.map { raw[$0] }
        return query.isEmpty && plural ? .cancelAll : .cancel(query.joined(separator: " "))
    }

    /// Reminders whose title shares a word stem with the spoken words: «دەرمانەکە» finds «دەرمانەکەم بخۆم».
    static func matches(_ query: String, in items: [Reminder]) -> [Reminder] {
        let wanted = Set(ReminderParser.words(query).keys.map(stem).filter { $0.count >= 3 })
        guard !wanted.isEmpty else { return items.count == 1 ? items : [] }
        return items.filter { item in
            ReminderParser.words(item.title).keys.map(stem).contains { word in
                wanted.contains { word == $0 || (word.count >= 3 && $0.hasPrefix(word)) || word.hasPrefix($0) }
            }
        }
    }

    private static func stem(_ word: String) -> String {
        let endings = ["ەکانم", "ەکانی", "ەکان", "ەکەم", "ەکەی", "ەکەت", "ەکە", "یەکە", "ێکی", "ێک", "ەی", "ی", "م", "ێ", "ان", "an", "a", "e"]
        var word = word
        while let ending = endings.first(where: { word.hasSuffix($0) && word.count - $0.count >= 3 }) {
            word.removeLast(ending.count)
        }
        return word
    }
}

// MARK: - Kurdish reminder sentences

/// What a spoken reminder sentence asks for. `date` is nil when no usable time was heard.
struct ReminderRequest: Equatable {
    var title: String
    var date: Date?
    var frequency: Reminder.Frequency
    var end: Date? = nil
    /// "At 8 in the morning and 8 in the evening": the times after the first.
    var others: [Date] = []
    /// When `date` is nil: the day or time that was understood, for the editor.
    var known: Date? = nil
}

/// Rule-based parser for sentences such as "بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم".
/// Sorani first; Kurmanji in Latin and Badini spelling where the words are known.
/// Examples and tests: .scratch/reminders/.
enum ReminderParser {
    private enum Period { case morning, noon, evening, night }

    private static let triggers: [[String]] = [
        ["بیرم", "بخەرەوە"], ["بیرم", "بخەوە"], ["بیرم", "بێنەوە"], ["بیرم", "بهێنەرەوە"], ["بیرم", "بهێنەوە"],
        ["یادم", "بخەرەوە"], ["ئاگادارم", "بکەرەوە"], ["بیرخەرەوە"], ["بیرخستنەوە"],
        ["bine", "bira", "min"], ["bira", "min", "bine"], ["bina", "min", "bine"], ["binin", "bira", "min"],
        ["بینە", "بیرا", "من"], ["بیرا", "من", "بینە"], ["بینە", "بیرا", "من", "ڤە"],
        ["بیرم", "بخەنەوە"], ["بیرم", "بخەیتەوە"], ["بیرم", "بێنیتەوە"], ["یادم", "بێنەوە"], ["ئاگادارم", "بکەوە"],
        ["ئاگادارم", "بکە"], ["لەبیرم", "مەچێت"], ["لەبیرم", "نەچێت"], ["لە", "بیرم", "نەچێت"], ["لە", "بیرم", "مەچێت"],
        ["بیرخستنەوەیەک", "دابنێ"], ["بیرخستنەوەیەک", "دانێ"],
        ["bini", "bira", "min"], ["min", "agahdar", "bike"], ["ji", "bir", "nekim"], ["biraninek", "deyne"],
        ["بیرا", "من", "بینەڤە"], ["ئاگەهدارم", "بکە"], ["من", "ئاگەهدار", "بکە"],
    ]
    private static let wakeWords: Set = ["ئۆڤانیا", "ovanya", "برادەر", "bradar"]
    /// Please, dear, my son…: never part of the title.
    private static let polite: Set = ["تکایە", "تکایا", "گیان", "بەقوربانت", "کوڕم", "کچم", "ئازیزم", "هیڤیە", "lutfen", "hiviye", "delalo", "kuro", "keco"]
    private static let politePhrases: [[String]] = [["ji", "kerema", "xwe"], ["ئەگەر", "دەکرێت"], ["eger", "dibe"]]
    private static let daily: [[String]] = [
        ["ڕۆژانە"], ["هەموو", "ڕۆژێک"], ["هەموو", "ڕۆژێ"], ["هەموو", "ڕۆژ"], ["هەر", "ڕۆژێک"],
        ["rojane"], ["her", "roj"], ["her", "roje"], ["هەر", "ڕۆژ"],
    ]
    private static let weekly: [[String]] = [
        ["هەفتانە"], ["هەموو", "هەفتەیەک"], ["هەموو", "هەفتەیێک"], ["هەر", "هەفتەیەک"],
        ["heftane"], ["her", "hefte"], ["her", "heftî"],
    ]
    /// Plural parts of the day mean "every morning", "every evening".
    private static let dailyPeriods: [String: Period] = [
        "بەیانیان": .morning, "ئێواران": .evening, "شەوان": .night, "sibehan": .morning, "evaran": .evening,
        "بەیانییەک": .morning, "ئێوارەیەک": .evening, "شەوێک": .night, "نیوەڕۆیەک": .noon,
    ]
    /// "Tonight" and "this evening" name both the day and the part of it.
    private static let todayPeriods: [String: Period] = ["ئەمشەو": .night, "isev": .night, "iseve": .night, "ئێمشەڤ": .night, "ئەمئێوارە": .evening]
    /// «نانی بەیانی» is breakfast and «نوێژی ئێوارە» a prayer: part of the title, not a time.
    private static let mealsAndPrayers: Set = ["نانی", "نوێژی", "ژەمی", "خواردنی", "نڤێژا", "nimeja", "xwarina", "taste"]
    private static let periodPhrases: [([String], Period)] = [
        (["دوای", "نیوەڕۆ"], .evening), (["پاش", "نیوەڕۆ"], .evening), (["pisti", "nivro"], .evening),
        (["دوای", "نیوەڕۆی"], .evening), (["پاش", "نیوەڕۆی"], .evening), (["nive", "seve"], .night), (["niva", "seve"], .night),
        (["پێش", "نیوەڕۆ"], .morning), (["beri", "nivro"], .morning), (["سەر", "لە", "بەیانی"], .morning),
        (["sibe", "zu"], .morning), (["بەیانی", "زوو"], .morning),
    ]
    /// Parts of the day with no usual hour: right after an hour they are clear, alone they are not.
    private static let vaguePeriods: [String: Period] = [
        "سەرلەبەیانی": .morning, "پێشنیوەڕۆ": .morning, "دوانیوەڕۆ": .evening, "پاشنیوەڕۆ": .evening, "عەسر": .evening, "عەسرێ": .evening,
        "نیوەشەو": .night, "nivesev": .night,
    ]
    private static let periods: [String: Period] = [
        "بەیانی": .morning, "بەیانیی": .morning, "سپێدێ": .morning, "sibehe": .morning, "sibeh": .morning,
        "نیوەڕۆ": .noon, "نیوەڕۆی": .noon, "نیڤرۆ": .noon, "نیڤڕۆ": .noon, "nivro": .noon,
        "ئێوارە": .evening, "ئێوارێ": .evening, "ئێوارەی": .evening, "ئێڤارێ": .evening, "evare": .evening, "evar": .evening,
        "شەو": .night, "شەوی": .night, "شەڤ": .night, "شەڤێ": .night, "sev": .night, "seve": .night,
    ]
    private static let days: [String: Int] = [
        "ئەمڕۆ": 0, "iro": 0, "ئیرۆ": 0,
        "سبەی": 1, "سبەینێ": 1, "سبەینی": 1, "sibe": 1, "سوبەهی": 1, "سبێ": 1,
        "دووسبەی": 2, "dusibe": 2,
    ]
    private static let weekdays: [(String, Int)] = [  // Calendar weekday: 1 = Sunday
        ("یەکشەممە", 1), ("دووشەممە", 2), ("سێشەممە", 3), ("چوارشەممە", 4), ("پێنجشەممە", 5), ("هەینی", 6), ("جومعە", 6), ("شەممە", 7),
        ("yeksem", 1), ("dusem", 2), ("sesem", 3), ("carsem", 4), ("pencsem", 5), ("ini", 6), ("semi", 7),
        ("یەکشەمب", 1), ("دووشەمب", 2), ("سێشەمب", 3), ("چارشەمب", 4), ("پێنجشەمب", 5), ("ئەینی", 6), ("شەمبی", 7),
    ]
    static let clockMarkers: Set = [
        "سەعات", "سەعاتی", "کاتژمێر", "کاتژمێری", "سەعەت", "ساعەت", "ساعەتا", "سەعەتا",
        "saet", "saeta", "seet", "seeta", "demjimer", "demjimera",
    ]
    static let relativePrepositions: Set = ["دوای", "پاش", "پشتی", "لەدوای", "لەپاش", "pisti", "pas", "di"]
    private static let connectors: Set = ["کە", "بۆ", "لە", "و", "تا", "با", "ku", "ji", "bo", "u", "de", "دا", "bila"]
    private static let quarterTo: [[String]] = [["کەم", "چارەک"], ["کەم", "چارەکێک"], ["چارەک", "کەم"], ["چارەکێک", "کەم"], ["kem", "caryek"], ["caryek", "kem"]]
    private static let numberWords: [String: Int] = [
        "سفر": 0, "یەک": 1, "دوو": 2, "دو": 2, "سێ": 3, "چوار": 4, "چار": 4, "پێنج": 5, "شەش": 6, "حەوت": 7, "حەفت": 7,
        "هەشت": 8, "نۆ": 9, "نەه": 9, "دە": 10, "دەه": 10, "یازدە": 11, "دوازدە": 12, "سیازدە": 13, "چواردە": 14,
        "پازدە": 15, "شازدە": 16, "حەڤدە": 17, "هەژدە": 18, "نۆزدە": 19, "یانزە": 11, "دوانزە": 12, "سیانزە": 13, "بیست": 20, "سی": 30, "چل": 40, "پەنجا": 50, "شەست": 60,
        "یانزدە": 11, "دوانزدە": 12, "سێزدە": 13, "پانزە": 15, "پانزدە": 15, "شانزە": 16, "شانزدە": 16,
        "yek": 1, "du": 2, "se": 3, "car": 4, "penc": 5, "ses": 6, "heft": 7, "hest": 8, "neh": 9, "deh": 10,
        "yazdeh": 11, "diwanzdeh": 12, "dwanzdeh": 12, "sezdeh": 13, "cardeh": 14, "panzdeh": 15, "sanzdeh": 16,
        "didu": 2, "diduyan": 2, "sise": 3, "sisiyan": 3, "hivdeh": 17, "hejdeh": 18, "nozdeh": 19, "bist": 20, "si": 30, "cil": 40, "penci": 50, "sest": 60,
        "yanzdeh": 11, "donzdeh": 12, "panze": 15,
    ]

    /// Normalised words: Arabic letter forms mapped to Kurdish, Latin folded to plain letters (ê → e, ş → s).
    static func words(_ text: String) -> (raw: [String], keys: [String]) {
        var text = KurdishText.letters(text.lowercased()).replacingOccurrences(of: "٫", with: ":")
        text = text.replacing(#/(\d)[.،](\d)/#) { "\($0.1):\($0.2)" }  // «١٠.٣٠» → «١٠:٣٠»
        var raw = text.split { $0.isWhitespace || ($0.isPunctuation && $0 != ":") }.map(String.init)
        // "یەک شەممە" → "یەکشەممە", «دوو سبەی» → «دووسبەی»
        var i = 0
        while i + 1 < raw.count {
            let names = ["یەک", "دوو", "سێ", "چوار", "پێنج"]
            if raw[i + 1].hasPrefix("شەممە"), let name = names.enumerated().first(where: { $1 == raw[i] || raw[i].map(\.wholeNumberValue) == [$0 + 1] })?.element {
                raw[i] = name + raw.remove(at: i + 1)
            } else if raw[i] == "دوو", raw[i + 1].hasPrefix("سبەی") {
                raw[i] = "دووسبەی"
                raw.remove(at: i + 1)
            }
            i += 1
        }
        let keys = raw.map { word in
            word.unicodeScalars.first.map { $0.value < 0x0600 } == true
                ? word.folding(options: .diacriticInsensitive, locale: nil) : word
        }
        return (raw, keys)
    }

    static func number(_ word: String) -> Int? {
        var word = word
        for _ in 0..<2 {
            let digits = word.compactMap(\.wholeNumberValue)
            if !word.isEmpty, digits.count == word.count, digits.count <= 2 { return digits.reduce(0) { $0 * 10 + $1 } }
            if let value = numberWords[word] { return value }
            // ezafe or case ending: "٥ی", "پێنجی", "pence"
            if word.count > 2, word.hasSuffix("an"), !["caran", "cilan"].contains(word) { word.removeLast(2); continue }  // "saet 8an"; "cilan" is clothes
            guard word.count > 1, let last = word.last, "یێەea".contains(last) else { return nil }
            word.removeLast()
        }
        return nil
    }

    private static func weekday(_ word: String) -> Int? {
        weekdays.first { name, _ in
            word == name || (word.hasPrefix(name) && ["یەک", "ێک", "ی", "ان", "یە", "ە", "دا", "e", "an", "ye", "a", "ya", "yan"].contains(String(word.dropFirst(name.count))))
        }?.1
    }

    static func unitSeconds(_ word: String) -> TimeInterval? {
        if ["خولەک", "دەقیقە", "دەقە", "deq"].contains(where: word.hasPrefix) { return 60 }
        if ["سەعات", "کاتژمێر", "سەعەت", "ساعەت", "saet", "seet", "demjimer"].contains(where: word.hasPrefix) { return 3600 }
        if ["چارەک", "caryek"].contains(where: word.hasPrefix) { return 900 }
        return nil
    }

    /// Whole words only: «مانگا» is a cow and «ڕۆژوو» is fasting.
    static func dayUnit(_ word: String) -> Int? {
        let endings: Set = ["", "ی", "ێ", "ە", "ەکە", "ێک", "ێکی", "یەک", "یەکی", "یێک", "دا", "ێکدا", "ان", "انی", "یان", "ەی",
                            "e", "a", "ek", "eke", "eki", "en", "an", "yek", "yeke", "yeki", "ya", "ye", "yan", "yen"]
        return [("ڕۆژ", 1), ("roj", 1), ("هەفتە", 7), ("hefte", 7), ("مانگ", 30), ("meh", 30), ("heyv", 30)].first { name, _ in
            word.hasPrefix(name) && endings.contains(String(word.dropFirst(name.count)))
        }?.1
    }

    private static func clock(_ word: String) -> (Int, Int?)? {
        let parts = word.split(separator: ":").map(String.init)
        guard (1...2).contains(parts.count), let hour = number(parts[0]), (0...23).contains(hour) else { return nil }
        if parts.count == 1 { return (hour, nil) }
        guard let minute = number(parts[1]), (0...59).contains(minute) else { return nil }
        return (hour, minute)
    }

    /// nil means the sentence isn't a reminder request.
    static func parse(_ text: String, now: Date = .now, calendar: Calendar = .current) -> ReminderRequest? {
        var reading = Reading(text, now: now, calendar: calendar)
        return reading.request()
    }

    /// The reminder with the time said now («سەعات ٦», «سبەی», «ڕۆژانە»). What isn't said stays: the day, the repeat.
    /// nil when it isn't clear.
    static func changed(_ item: Reminder, to text: String, now: Date = .now, calendar: Calendar = .current) -> Reminder? {
        var said = Reading("بیرخەرەوە " + text, now: now, calendar: calendar)
        guard let request = said.request(), !said.unsure, said.title.isEmpty, said.clocks.count <= 1 else { return nil }
        let calendar = said.calendar
        var new = item
        if said.interval != nil {
            guard item.frequency == .once, let date = request.date else { return nil }
            new.date = date
            return new
        }
        let day = said.namedDay
        guard day != nil || !said.clocks.isEmpty || said.frequency != .once else { return nil }
        if said.frequency != .once { new.frequency = said.frequency }
        if day != nil, new.frequency == .daily { return nil }
        let old = calendar.dateComponents([.hour, .minute], from: item.date)
        var hour = old.hour!, minute = old.minute!
        if let clock = said.clocks.first {
            minute = clock.minute
            if let period = clock.period {
                guard let exact = Reading.hour24(clock.hour, period) else { return nil }
                if period == .night, exact < 5, new.frequency != .daily { return nil }  // which day's night?
                hour = exact
            } else if clock.hour == 0 || clock.hour >= 12 {
                hour = clock.hour
            } else {  // the half of the day nearest to the old time: 8 in the morning → «سەعات ٩» is the morning
                func apart(_ h: Int) -> Int {
                    let minutes = abs(h * 60 + minute - old.hour! * 60 - old.minute!)
                    return min(minutes, 24 * 60 - minutes)
                }
                hour = apart(clock.hour) < apart(clock.hour + 12) ? clock.hour : clock.hour + 12
            }
        }
        guard let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day ?? item.date),
              new.frequency != .once || date > now else { return nil }
        new.date = date
        if let days = said.days { new.end = calendar.date(byAdding: .day, value: days, to: date) }
        else if let end = item.end { new.end = end.addingTimeInterval(date.timeIntervalSince(item.date)) }
        return new
    }

    /// «٨.٣٠» is 8:30, «٢٥/١٢» is a date, «8'an» is one word. Before punctuation is dropped.
    static func written(_ text: String) -> String {
        text.replacing(#/(\d)['’](\p{L})/#) { "\($0.1)\($0.2)" }
            .replacing(#/(\d)[.،٫](\d)/#) { "\($0.1):\($0.2)" }
            .replacing(#/\b(\d{1,2})\/(\d{1,2})\b/#) { "\($0.1) مانگی \($0.2)" }
    }

    // MARK: Reading a sentence

    private static let and: Set = ["و", "u"]
    private static let every: Set = ["هەموو", "هەر", "her", "hemu"]
    private static let at: Set = ["لە", "ل", "di", "li"]
    private static let within: Set = ["دا", "de"]
    private static let half: Set = ["نیو", "نیوی", "نیوێک", "نیوێکی", "نیڤ", "نیڤێ", "niv", "nive"]
    private static let quarter: Set = ["چارەک", "چارەکی", "چارەکێک", "چارەکێکی", "caryek", "caryeke"]
    private static let later: Set = ["تر", "دیکە", "تریش", "دی", "din", "sunda", "pase"]
    private static let next: Set = ["داهاتوو", "داهاتی", "ئایندە", "be"]
    private static let after: Set = ["دوای", "پاش", "پشتی", "لەدوای", "لەپاش", "pisti", "pas"]
    private static let before: Set = ["پێش", "پێشی", "لەپێش", "بەر", "beri"]
    private static let until: Set = ["تا", "هەتا", "حەتا", "heta", "ta"]
    private static let or: Set = ["یان", "یا", "an", "نا", "نەخێر", "نەک", "na", "بۆ", "bo"]
    private static let dayWords: Set = ["ڕۆژی", "ڕۆژێکی", "ڕۆژانی", "بەرواری", "ڕێکەوتی", "roja", "rojen"]
    private static let countWords: Set = ["جار", "جاران", "car", "caran", "cara"]
    /// Month names that are also names of people or ordinary words («حەبی ئازار»): alone they are not a day.
    private static let ordinaryMonths: Set = ["ئازار", "گەلاوێژ", "گوڵان", "gulan", "nisan", "adar", "heziran", "berfanbar"]
    private static let vagueMonths = ["کانوون", "تشرین", "گوڵان", "ciri", "چریا", "kanun"].map(loosely)
    private static let feasts = ["نەورۆز", "newroz", "جەژن", "cejn"]
    private static let otherMonths: [(String, Int)] = [
        ("مایس", 5), ("ئادار", 3), ("مارت", 3), ("kanun", 12),
        ("جانیوەری", 1), ("یەنایەر", 1), ("فێبریوەری", 2), ("مارس", 3), ("ئەپریل", 4), ("جوون", 6), ("جولای", 7), ("ئۆگەست", 8), ("ئۆگست", 8),
        ("سێپتەمبەر", 9), ("ئۆکتۆبەر", 10), ("نۆڤەمبەر", 11), ("دیسەمبەر", 12),
    ]

    /// ڵ/ل, ڕ/ر, ێ/ی and doubled letters are written either way.
    private static func loosely(_ word: String) -> String {
        [("ڵ", "ل"), ("ڕ", "ر"), ("ێ", "ی"), ("ۆ", "و"), ("وو", "و"), ("مم", "م")].reduce(word) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    private static let monthNames: [(words: [String], number: Int, kurdish: Bool)] = {
        func words(_ name: String) -> [String] { ReminderParser.words(name).keys.map(loosely) }
        return KurdishTime.monthNames.flatMap { $0.enumerated().map { (words($1), $0 + 1, false) } }
            + otherMonths.map { (words($0.0), $0.1, false) }
            + QuickAnswer.kurdishMonths.enumerated().map { (words($1), $0 + 1, true) }
    }()

    /// The name, alone or with an ending: «شوباتی», «ئازاردا», "Adarê".
    private static func isName(_ word: String, _ name: String) -> Bool {
        word.hasPrefix(name) && ["", "ی", "دا", "یدا", "e", "a", "ye", "ya"].contains(String(word.dropFirst(name.count)))
    }

    private static func isOne(_ word: String) -> Bool {
        ["ێک", "ێکی", "یەک", "یەکی", "ek", "eke", "eki"].contains(where: word.hasSuffix)
    }

    /// One look at the words of a sentence. Each step takes the words it understands; the rest is the title.
    /// Words that could be a time and weren't understood make it `unsure`: then there is no date, and the app asks.
    private struct Reading {
        struct Clock { var hour: Int, minute: Int, period: Period?, start: Int, end: Int, before = false }
        struct Part { var period: Period, start: Int, end: Int, daily = false, today = false, vague = false, morning = false }

        let now: Date
        let calendar: Calendar
        private var raw: [String], w: [String]
        /// Numbers with an ending, «٢٥ی», «بیستی», "25ê": usually the day of a month.
        private var ordinal: Set<Int> = []
        private var used: Set<Int> = []
        private(set) var unsure = false
        private(set) var frequency = Reminder.Frequency.once
        private(set) var clocks: [Clock] = []
        private(set) var interval: TimeInterval?
        /// "For N days."
        private(set) var days: Int?
        private(set) var title = ""
        private var parts: [Part] = []
        private var timesADay: Int?
        /// The start of the day said. `fixed`: a date, not "today" or "tomorrow".
        private var day: Date?, fixed = false
        private var weekdayNumber: Int?
        private var guess: Date?

        init(_ text: String, now: Date, calendar: Calendar) {
            self.now = now
            var gregorian = Calendar(identifier: .gregorian)  // the month names are Gregorian, whatever the phone uses
            gregorian.timeZone = calendar.timeZone
            self.calendar = gregorian
            (raw, w) = ReminderParser.words(ReminderParser.written(text))
            joinNumbers()
        }

        /// «بیست و پێنج» becomes one word, 25. The title keeps the words as said.
        private mutating func joinNumbers() {
            var i = 0
            while i < w.count {
                defer { i += 1 }
                guard KurdishNumbers.value(w[i]) != nil else { continue }
                var last = raw[i]
                // "saet heştê û deh": eight, not eighty
                let next = i + 1 < w.count && and.contains(w[i + 1]) ? i + 2 : i + 1
                if next < w.count, KurdishNumbers.value(w[next]) != nil,
                   i == 0 || !clockMarkers.contains(w[i - 1]) || !["hefte", "heste", "هەشتێ"].contains(w[i]) {
                    for end in stride(from: min(i + 7, w.count), to: i + 1, by: -1) {
                        let joined = KurdishNumbers.tokens(raw[i..<end].joined(separator: " "))
                        guard joined.count == 1, let n = Int(joined[0]) else { continue }
                        last = raw[end - 1]
                        raw.replaceSubrange(i..<end, with: [raw[i..<end].joined(separator: " ")])
                        w.replaceSubrange(i..<end, with: ["\(n)"])
                        break
                    }
                }
                if last.first!.isNumber ? !last.last!.isNumber : "یێê".contains(last.last!) && numberWords[last.folding(options: .diacriticInsensitive, locale: nil)] == nil { ordinal.insert(i) }
            }
        }

        // MARK: Words

        private func free(_ i: Int) -> String? { w.indices.contains(i) && !used.contains(i) ? w[i] : nil }
        private func has(_ i: Int, _ words: Set<String>) -> Bool { free(i).map(words.contains) == true }
        private func num(_ i: Int) -> Int? {
            guard let word = free(i) else { return nil }
            let digits = word.compactMap(\.wholeNumberValue)
            return digits.count == word.count && digits.count <= 6 ? digits.reduce(0) { $0 * 10 + $1 } : ReminderParser.number(word)
        }
        private func unit(_ i: Int) -> TimeInterval? { free(i).flatMap(unitSeconds) }
        private mutating func take(_ range: Range<Int>) { used.formUnion(range) }
        private mutating func take(_ phrases: [[String]]) -> Bool {
            for phrase in phrases where phrase.count <= w.count {
                for i in 0...(w.count - phrase.count) where phrase.indices.allSatisfy({ free(i + $0) == phrase[$0] }) {
                    take(i..<i + phrase.count)
                    return true
                }
            }
            return false
        }
        /// "2 or 3 hours", "20 and 5 minutes", "2 3 hours": the number before `i` belongs to it, but not clearly.
        /// Not in «سەعات ٨ بۆ سێ ڕۆژ».
        private func numberBefore(_ i: Int) -> Bool {
            num(i - 1) != nil || (has(i - 1, and.union(or).union(until)) && num(i - 2) != nil && !has(i - 3, clockMarkers))
        }
        private func date(_ hour: Int, _ minute: Int, on day: Date) -> Date? {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
        }
        private func dayAfter(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now))! }
        /// «سبەی» said before sleeping, after midnight, is the day that has begun.
        private var tomorrow: Date { dayAfter(calendar.component(.hour, from: now) < 4 ? 0 : 1) }

        private mutating func set(day new: Date?, fixed: Bool = false) {
            guard let new else { unsure = true; return }
            if let day, day != new { unsure = true }
            day = new
            self.fixed = self.fixed || fixed
        }

        /// The day named, also as a weekday.
        var namedDay: Date? {
            day ?? weekdayNumber.flatMap { calendar.nextDate(after: calendar.startOfDay(for: now).addingTimeInterval(-1), matching: DateComponents(weekday: $0), matchingPolicy: .nextTime) }
        }

        // MARK: The steps

        mutating func request() -> ReminderRequest? {
            guard take(triggers) else { return nil }
            while take(triggers) {}
            while take(politePhrases) {}
            used.formUnion(w.indices.filter { wakeWords.contains(w[$0]) })
            readWeekdays()  // before «هەموو ڕۆژێک»: «هەموو ڕۆژێکی هەینی»
            if take(daily) { frequency = .daily } else if take(weekly) { frequency = .weekly }
            readTimesADay()
            readDates()
            readDayLengths()
            let lengths = readTimeLengths()
            readClocks()
            readParts()
            readDays()
            checkLengths(lengths)
            checkLeftovers()

            var words = w.indices.filter { !used.contains($0) }.map { raw[$0] }
            while let first = words.first, connectors.contains(first) || polite.contains(first) { words.removeFirst() }
            while let last = words.last, connectors.contains(last) || polite.contains(last) { words.removeLast() }
            title = words.joined(separator: " ")

            matchParts()
            if days != nil, frequency == .once { frequency = .daily }
            var dates = resolve()
            if let timesADay, timesADay != dates.count || frequency != .daily { unsure = true }
            let needsDay = frequency == .weekly && namedDay == nil  // «هەموو هەفتەیەک»: which day?
            var known = dates.first ?? guess ?? namedDay.flatMap { date(9, 0, on: $0) }
            if unsure || needsDay { dates = [] }
            if !dates.isEmpty || known.map({ $0 <= now }) == true { known = nil }
            let end = days.flatMap { days in dates.first.flatMap { calendar.date(byAdding: .day, value: days, to: $0) } }
            return ReminderRequest(title: title.isEmpty ? "بیرخستنەوە" : title, date: dates.first, frequency: frequency, end: end,
                                   others: Array(dates.dropFirst()), known: known)
        }

        private mutating func readWeekdays() {
            var found: [Int] = [], inTitle: Set<Int> = []
            for i in w.indices {
                guard let word = free(i), let number = weekday(word) ?? (["în", "înê"].contains(raw[i]) || (["in", "ine"].contains(word) && has(i - 1, every.union(dayWords))) ? 6 : nil) else { continue }
                if i > 0, mealsAndPrayers.contains(w[i - 1]) { inTitle.insert(number); continue }  // «نوێژی هەینی»
                if !found.contains(number) { found.append(number) }
                var start = i, end = i + 1
                if word.hasSuffix("ان") || word.hasSuffix("eman") { frequency = .weekly }
                if has(start - 1, dayWords) {
                    start -= 1
                    if ["ڕۆژانی", "rojen"].contains(w[start]) { frequency = .weekly }
                }
                if has(start - 1, every) { start -= 1; frequency = .weekly }
                else if has(start - 1, ["ئەم"]) { start -= 1 }
                if has(start - 1, at) { start -= 1 }
                if has(end, next.union(["تر", "دی"])) { end += 1 }
                if has(end, within) { end += 1 }
                if has(start - 1, after.union(before).union(until).union(["جگە", "بێجگە", "bili"])) { unsure = true }
                take(start..<end)
                if has(start - 1, and) { used.insert(start - 1) }
            }
            if found.count > 1 { unsure = true }
            if found.isEmpty, inTitle.count == 1 { titleWeekday = inTitle.first }
            weekdayNumber = found.first  // the first one said
        }
        private var titleWeekday: Int?

        /// «ڕۆژی دوو جار», «سێ جار لە ڕۆژێکدا»: must agree with the number of times said.
        private mutating func readTimesADay() {
            for i in w.indices {
                guard let n = num(i), has(i + 1, countWords) else { continue }
                timesADay = n
                take(i..<i + 2)
                if has(i - 1, ["ڕۆژی", "ڕۆژێ", "roje"]) { used.insert(i - 1); frequency = .daily }
                else if has(i + 2, at), free(i + 3).flatMap(dayUnit) == 1 {
                    take(i + 2..<i + 4)
                    if has(i + 4, within) { used.insert(i + 4) }
                    frequency = .daily
                }
            }
        }

        // MARK: Days

        /// A month's name at `i`, in one or two words.
        private func month(_ i: Int) -> (number: Int, kurdish: Bool, end: Int)? {
            guard let first = free(i).map(loosely) else { return nil }
            guard let found = monthNames.first(where: { month in
                isName(first, month.words[0]) && (month.words.count == 1 || free(i + 1).map { isName(loosely($0), month.words[1]) } == true)
            }) else { return nil }
            let end = i + found.words.count
            // "Çileya Pêşîn" is December, "Çileya Paşîn" January: not the plain name
            if let more = free(end), ["pes", "pas", "yekem", "duyem", "ewil"].contains(where: more.hasPrefix) { return nil }
            return (found.number, found.kurdish, end)
        }

        /// «٢٥ی کانوونی یەکەم», «بیست و پێنجی دوازدە», «٢٥ی مانگی ١٢», "25ê Berfanbarê", with or without a year.
        private mutating func readDates() {
            for i in w.indices {
                guard let d = num(i), (1...31).contains(d), i == 0 || !clockMarkers.contains(w[i - 1]) else { continue }
                var j = i + 1
                if has(j, ["ی"]) { j += 1 }
                let named = has(j, ["مانگی", "meha", "mehe"])
                if named { j += 1 }
                var found = month(j)
                if found == nil, named || ordinal.contains(i), let n = num(j) {
                    // without «مانگی», only when nothing else could be counted: «٢٥ی ١٢ سەعات نۆ»
                    let alone = free(j + 1) == nil || clockMarkers.contains(w[j + 1]) || (num(j + 1) ?? 0) >= 2000
                    if named || alone { found = (n, false, j + 1) }
                }
                guard let found else { continue }
                var end = found.end, year: Int?
                if has(end, ["ساڵی", "sala"]) { end += 1 }
                if let y = num(end), y >= 1000 { year = y; end += 1 }
                if has(end, within) { end += 1 }
                var start = i
                if has(start - 1, dayWords) { start -= 1 }
                if has(start - 1, at) { start -= 1 }
                if numberBefore(start) || has(start - 1, after.union(before).union(until)) { unsure = true }
                take(start..<end)
                if day != nil { unsure = true }
                set(day: calendarDay(d, found.number, year, kurdish: found.kurdish), fixed: true)
            }
        }

        /// This year's date, or next year's when it has passed. nil when there is no such day.
        private func calendarDay(_ day: Int, _ month: Int, _ year: Int?, kurdish: Bool) -> Date? {
            var calendar = calendar
            if kurdish {  // same months as the Persian calendar; its year is the Kurdish one less 1321
                calendar = Calendar(identifier: .persian)
                calendar.timeZone = self.calendar.timeZone
            }
            func on(_ year: Int) -> Date? {
                let parts = DateComponents(year: year, month: month, day: day)
                guard (1...12).contains(month), let date = calendar.date(from: parts),
                      calendar.dateComponents([.year, .month, .day], from: date) == parts else { return nil }
                return date
            }
            let today = calendar.startOfDay(for: now), this = calendar.component(.year, from: now)
            if let year { return on(kurdish ? year - 1321 : year).flatMap { $0 >= today && $0 < today.addingTimeInterval(5 * 366 * 86400) ? $0 : nil } }
            guard let date = on(this) else { return nil }
            return date >= today ? date : on(this + 1)
        }

        /// «دوای سێ ڕۆژ», «سێ ڕۆژی تر», «بۆ ماوەی حەوت ڕۆژ», «هەموو دوو ڕۆژ جارێک».
        private mutating func readDayLengths() {
            for i in w.indices {
                guard let unit = free(i).flatMap(dayUnit) else { continue }
                let count = num(i - 1), one = count == nil && isOne(w[i])
                guard count != nil || one else {
                    if has(i - 1, every.union(half).union(["ئەم", "ev", "ve", "کۆتایی", "سەرەتای", "ناوەڕاستی"])) || has(i + 1, next.union(later)) || has(i - 2, after) { unsure = true }
                    continue
                }
                var start = one ? i : i - 1, end = i + 1
                let isLater = has(end, later)
                if ordinal.contains(start) || numberBefore(start) || has(start - 1, half) || has(start - 1, every)
                    || (has(end, and) && (num(end + 1) != nil || has(end + 1, half) || free(end + 1).flatMap(dayUnit) != nil)) {
                    unsure = true
                    if has(start - 1, every) {  // shortcut: "every two days" opens the editor; add interval repeats if people ask
                        if has(end, ["جارێک", "جار", "careke", "care", "car"]) { end += 1 }
                        take(start - 1..<end)
                    }
                } else if has(start - 1, until.union(["ماوەی", "bo", "بۆ"])) {
                    if isLater || days != nil { unsure = true }
                    start -= 1
                    if has(start - 1, ["بۆ", "ji", "بە"]) { start -= 1 }
                    days = (count ?? 1) * unit
                    take(start..<end)
                } else if has(start - 1, after) || (isLater && !one) {
                    if has(start - 1, after) { start -= 1 }
                    if has(start - 1, at) { start -= 1 }
                    if isLater { end += 1 }
                    if has(end, within) { end += 1 }
                    take(start..<end)
                    let from = calendar.startOfDay(for: now)
                    set(day: calendar.date(byAdding: unit == 30 ? .month : .day, value: (count ?? 1) * (unit == 30 ? 1 : unit), to: from), fixed: true)
                } else { unsure = true }
            }
        }

        private mutating func readDays() {
            for i in w.indices {
                guard let offset = free(i).flatMap({ ReminderParser.days[$0] }) else { continue }
                if has(i - 1, after.union(before).union(until).union(["هەموو", "her"])) { unsure = true }  // "her sibe": every morning
                used.insert(i)
                set(day: offset == 1 ? tomorrow : dayAfter(offset))
            }
            if day == nil, weekdayNumber == nil, frequency != .daily { weekdayNumber = titleWeekday }
            if let day, let weekdayNumber, calendar.component(.weekday, from: day) != weekdayNumber { unsure = true }
            if weekdayNumber != nil, frequency == .daily { unsure = true }
        }

        // MARK: Lengths of time

        /// «سەعاتێک و بیست خولەک», «نیو سەعات», «سێ چارەک» from `start`.
        private func length(_ start: Int) -> (seconds: TimeInterval, end: Int)? {
            func piece(_ i: Int) -> (TimeInterval, Int, unit: TimeInterval)? {
                if let n = num(i), let unit = unit(i + 1) { return (Double(n) * unit, i + 2, unit) }
                if has(i, half), let unit = unit(i + 1) { return (unit / 2, i + 2, unit) }
                guard let unit = unit(i), unit == 900 || isOne(w[i]) || (unit == 3600 && has(i + 1, and) && has(i + 2, half)) else { return nil }
                return (unit, i + 1, unit)
            }
            guard var (total, end, unit) = piece(start) else { return nil }
            while true {
                let next = has(end, and) ? end + 1 : end
                if next > end, has(next, half), self.unit(next + 1) == nil { total += unit / 2; end = next + 1; break }
                guard let more = piece(next), more.unit < unit, next > end || num(next) != nil else { break }
                total += more.0
                (end, unit) = (more.1, more.unit)
            }
            return (total, end)
        }

        /// «دوای ١٠ خولەک», «دوو سەعاتی تر», "piştî 10 deqeyan". Returns the lengths without "after" or "more".
        private mutating func readTimeLengths() -> [Range<Int>] {
            var rest: [Range<Int>] = [], i = 0
            while i < w.count {
                guard let (seconds, stop) = length(i) else { i += 1; continue }
                var start = i, end = stop
                i = stop
                let isAfter = has(start - 1, relativePrepositions), isLater = has(end, later)
                guard isAfter || isLater else {
                    rest.append(start..<end)
                    if !numberBefore(start), !has(start - 1, and) { guess = now.addingTimeInterval(seconds) }
                    continue
                }
                if isAfter { start -= 1 }
                if interval != nil || seconds == 0 || numberBefore(start) || has(start - 1, every) { unsure = true }
                if has(start - 1, at) { start -= 1 }
                if isLater { end += 1 }
                if has(end, within) { end += 1 }
                // «دوای دوو سەعات لە نانخواردن»: after the meal, not from now
                if has(end, at), let what = free(end + 1), ["نان", "خواردن", "ژەم", "خەو", "xwarin"].contains(where: what.hasPrefix) { unsure = true }
                if has(end, and), num(end + 1) != nil || has(end + 1, half) { unsure = true }
                interval = seconds
                take(start..<end)
            }
            return rest
        }

        /// A length with no "after": part of the title («سەعات ٥ بیست خولەک پیاسە بکەم») only when the time is clear without it.
        private mutating func checkLengths(_ lengths: [Range<Int>]) {
            for range in lengths where range.allSatisfy({ !used.contains($0) }) {
                let around = after.union(before)
                if clocks.isEmpty || has(range.lowerBound - 1, every) || has(range.upperBound, around.union(["کەم", "kem"])) || has(range.lowerBound - 1, around.union(["بە"])) { unsure = true }
            }
        }

        // MARK: Clock times

        /// The part of the day at `i`; meals and prayers («نانی بەیانی») are not a time.
        private func part(_ i: Int) -> Part? {
            guard let word = free(i), i == 0 || !mealsAndPrayers.contains(w[i - 1]) else { return nil }
            for (phrase, period) in periodPhrases where phrase.indices.allSatisfy({ free(i + $0) == phrase[$0] }) {
                return Part(period: period, start: i, end: i + phrase.count, vague: true)
            }
            if every.contains(word), var found = part(i + 1), !found.today {
                found.start = i
                found.daily = true
                return found
            }
            if let period = dailyPeriods[word] { return Part(period: period, start: i, end: i + 1, daily: true) }
            if let period = todayPeriods[word] { return Part(period: period, start: i, end: i + 1, today: true) }
            if let period = vaguePeriods[word] { return Part(period: period, start: i, end: i + 1, vague: true) }
            return periods[word].map { Part(period: $0, start: i, end: i + 1, morning: word.hasPrefix("بەیانی")) }
        }

        private func part(before i: Int) -> Part? { (max(0, i - 4)..<max(0, i)).compactMap { part($0) }.first { $0.end == i } }

        private mutating func accept(_ part: Part) {
            take(part.start..<part.end)
            if part.daily { frequency = .daily }
            if part.today { set(day: dayAfter(0)) }
        }

        /// "سەعات ٥", "کاتژمێر ٩:٣٠", "سەعات پێنج و نیو", "٥ی ئێوارە", "saet çaryek kêm pênc"; and several of them.
        private mutating func readClocks() {
            var i = 0
            while i < w.count {
                guard free(i) != nil, let (clock, own, doubt) = clock(at: i) else { i += 1; continue }
                var new = clock
                if doubt { unsure = true }
                take(new.start..<new.end)
                if let own { accept(own); new.end = own.end; new.period = own.period }
                else if let before = part(before: has(i - 1, at) ? i - 1 : i),
                        !(clocks.isEmpty && has(before.start - 1, and) && part(before: before.start - 1) != nil) {  // «بەیانیان و ئێواران سەعات ٨» is both
                    accept(before)
                    new.start = before.start
                    new.period = before.period
                    new.before = true
                }
                if has(clock.start - 1, at) { used.insert(clock.start - 1) }
                if has(new.end, within) { used.insert(new.end); new.end += 1 }
                checkAround(new, marked: clockMarkers.contains(w[i]))
                if let last = clocks.last {  // only «و» may stand between two times of one reminder
                    let between = (last.end..<max(last.end, new.start)).filter { free($0) != nil }
                    if between.count > 1 || !between.allSatisfy({ and.contains(w[$0]) }) || (between.isEmpty && (last.period == nil || new.period == nil)) { unsure = true }
                    else { used.formUnion(between) }
                }
                clocks.append(new)
                // «٨ی بەیانی و ئێوارە»: the same hour twice
                while own != nil, has(new.end, and), let more = part(new.end + 1), num(more.end) == nil, !has(more.end, clockMarkers) {
                    used.insert(new.end)
                    accept(more)
                    new.end = more.end
                    new.period = more.period
                    clocks.append(new)
                }
                i = max(new.end, i + 1)
            }
        }

        private func clock(at i: Int) -> (Clock, own: Part?, doubt: Bool)? {
            let marked = clockMarkers.contains(w[i])
            var j = marked ? i + 1 : i, doubt = false
            if marked, has(j, at) { j += 1 }
            let quarterBefore = marked && free(j) != nil && free(j + 1) != nil && quarterTo.contains([w[j], w[j + 1]])
            if quarterBefore { j += 2 }
            guard let token = free(j), let said = ReminderParser.clock(token) else { return nil }
            var (hour, minute) = (said.0, said.1 ?? 0), k = j + 1
            func to(_ minutes: Int) { hour = hour == 1 ? 12 : hour == 0 ? 23 : hour - 1; minute = 60 - minutes }
            if quarterBefore { to(15) }
            else if said.1 == nil, has(k, and) {
                if has(k + 1, half) { minute = 30; k += 2 }
                else if has(k + 1, quarter) { minute = 15; k += 2 }
                else if let n = num(k + 1), n < 60 {
                    let named = unit(k + 2) == 60
                    if !named, n <= 12 { doubt = true }  // «سەعات هەشت و چوار»: 8:04, or 8 and 4?
                    minute = n
                    k += named ? 3 : 2
                } else if free(k + 1) != nil, SpokenTime.maybePart(raw[k + 1]) { doubt = true }  // "şeş û çarik": a quarter past?
            } else if said.1 == nil, let a = free(k), let b = free(k + 1) {
                if quarterTo.contains([a, b]) { to(15); k += 2 }
                else if ["کەم", "kem"].contains(a), let n = num(k + 1), (1..<60).contains(n) {  // «پێنج کەم دە خولەک»
                    let named = unit(k + 2) == 60
                    if !named, n <= 12 { doubt = true }
                    to(n)
                    k += named ? 3 : 2
                }
            }
            if has(k, and), num(k + 1) == nil, unit(k + 2) == 60 { doubt = true }  // minutes were said, but which?
            if has(k, ["ی"]) { k += 1 }
            let own = part(k) ?? (has(k, at) ? part(k + 1) : nil)
            guard marked || token.contains(":") || own != nil else { return nil }
            return (Clock(hour: hour, minute: minute, period: nil, start: i, end: own?.start ?? k), own, doubt)
        }

        /// Words beside a clock time that change it: "before 8", "8 to 10", "5, no, 6", «سەعات دە خولەکی ماوە بۆ هەشت».
        private mutating func checkAround(_ clock: Clock, marked: Bool) {
            let i = clock.end
            if has(clock.start - 1, after.union(before).union(until).union(["ماوەی"])) || (marked && num(clock.start - 1) != nil) { unsure = true }
            if unit(i) != nil && !has(i, clockMarkers) || has(i, half.union(quarter).union(["کەم", "kem", "ماوە", "maye"])) { unsure = true }
            if clock.period == nil || clock.before, let n = num(i), (13..<60).contains(n) { unsure = true }  // «سەعات هەشت بیست»
            if has(i, or.union(until)), num(i + 1) != nil || has(i + 1, clockMarkers) { unsure = true }
        }

        private mutating func readParts() {
            var i = 0
            while i < w.count {
                guard let found = part(i) else { i += 1; continue }
                accept(found)
                parts.append(found)
                i = found.end
            }
        }

        /// Gives the parts of the day that stand apart to the clock times.
        private mutating func matchParts() {
            let joined = parts.count > 1 && zip(parts, parts.dropFirst()).allSatisfy { $1.start == $0.end + 1 && and.contains(w[$0.end]) }
            if joined { for part in parts.dropLast() { used.insert(part.end) } }
            if joined, clocks.isEmpty || (clocks.count == 1 && clocks[0].period == nil) {  // «بەیانی و ئێوارە»
                if clocks.isEmpty, parts.contains(where: \.vague) || interval != nil { unsure = true }
                clocks = parts.map { Clock(hour: clocks.first?.hour ?? Self.usual[$0.period]!, minute: clocks.first?.minute ?? 0, period: $0.period, start: $0.start, end: $0.end) }
                return
            }
            // shortcut: «بەیانی سەعات ٥ی ئێوارە» → tomorrow; otherwise «بەیانی» is the morning. Upgrade if speakers disagree.
            if clocks.count <= 1, parts.count + (clocks.first?.period == nil ? 0 : 1) > 1, let i = parts.firstIndex(where: \.morning) {
                let other = clocks.first?.period ?? parts.first { !$0.morning }?.period
                parts.remove(at: i)
                if day == nil, weekdayNumber == nil { set(day: tomorrow) } else if other != .morning { unsure = true }
            }
            if clocks.isEmpty {  // «ئێوارە بیرم بخەرەوە…»: a usual hour for that part of the day
                guard let part = parts.first else { return }
                if interval != nil || part.vague || parts.contains(where: { $0.period != part.period }) || num(part.end) != nil || num(part.start - 1) != nil { unsure = true }
                clocks = [Clock(hour: Self.usual[part.period]!, minute: 0, period: part.period, start: part.start, end: part.end)]
                return
            }
            if interval != nil { unsure = true }
            if clocks.allSatisfy({ $0.period == nil }), parts.count == 1 {
                for i in clocks.indices { clocks[i].period = parts[0].period }
            } else if clocks.count == 1 {
                if clocks[0].period == nil { clocks[0].period = parts.first?.period }
                if parts.contains(where: { Self.hour24(clocks[0].hour, $0.period) != clocks[0].period.flatMap { Self.hour24(clocks[0].hour, $0) } }) { unsure = true }
            } else {
                if !parts.isEmpty { unsure = true }
                for i in clocks.indices.dropFirst() where clocks[i].period == nil && clocks[i - 1].before {  // «ئێوارە سەعات ٧ و سەعات ٩»
                    clocks[i].period = clocks[i - 1].period
                    clocks[i].before = true
                }
                if clocks.contains(where: { $0.period == nil && (1...12).contains($0.hour) }) { unsure = true }
            }
        }

        static let usual: [Period: Int] = [.morning: 8, .noon: 12, .evening: 18, .night: 21]

        /// The hour of 24; nil when the words disagree («١٧ی بەیانی») or could mean two hours («١٢ی بەیانی»).
        static func hour24(_ hour: Int, _ period: Period) -> Int? {
            switch period {
            case .morning: (0..<12).contains(hour) ? hour : nil
            case .noon: (1...5).contains(hour) ? hour + 12 : (11...16).contains(hour) ? hour : nil
            case .evening: (1..<12).contains(hour) ? hour + 12 : hour > 12 ? hour : nil
            case .night: hour == 12 ? 0 : (6..<12).contains(hour) ? hour + 12 : hour < 5 || hour >= 18 ? hour : nil
            }
        }

        // MARK: The result

        private mutating func resolve() -> [Date] {
            if let interval {
                if day != nil || weekdayNumber != nil || frequency != .once { unsure = true }
                return [now.addingTimeInterval(interval)]
            }
            var dates: [Date] = []
            for clock in clocks {
                guard let date = resolve(clock) else { unsure = true; continue }
                if !dates.contains(date) { dates.append(date) }
            }
            return dates
        }

        private func resolve(_ clock: Clock) -> Date? {
            let hour = clock.hour, hours: [Int]
            if let period = clock.period {
                guard let exact = Self.hour24(hour, period) else { return nil }
                hours = [exact]
            } else if hour == 0 || hour >= 12 { hours = [hour] }  // twelve alone is noon
            // shortcut: no part of the day on a named day means daytime (7–11 morning, 12–6 afternoon)
            else if day != nil || weekdayNumber != nil { hours = [hour >= 7 ? hour : hour + 12] }
            else { hours = [hour, hour + 12] }  // soonest of the two
            let smallHours = clock.period == .night && hours[0] < 5
            if smallHours, fixed || weekdayNumber != nil { return nil }  // «هەینی شەو سەعات ١٢»: which midnight?
            return hours.compactMap { h -> Date? in
                if let day {
                    let day = smallHours ? calendar.date(byAdding: .day, value: 1, to: day)! : day  // «ئەمشەو سەعات ١٢» is after midnight
                    guard let date = date(h, clock.minute, on: day), date > now else { return nil }
                    // A repeat with no end starts at once, so it can't wait for a later day.
                    var fields = DateComponents(hour: h, minute: clock.minute)
                    if frequency == .weekly { fields.weekday = calendar.component(.weekday, from: date) }
                    if frequency != .once, days == nil, calendar.nextDate(after: now, matching: fields, matchingPolicy: .nextTime) != date { return nil }
                    return date
                }
                return calendar.nextDate(after: now, matching: DateComponents(hour: h, minute: clock.minute, weekday: weekdayNumber), matchingPolicy: .nextTime)
            }.min()
        }

        /// Words left for the title that look like a day or a time.
        private mutating func checkLeftovers() {
            for i in w.indices {
                guard let word = free(i) else { continue }
                let placed = has(i - 1, at.union(dayWords).union(["مانگی", "meha", "شەوی"])) || (i + 1 < w.count && clockMarkers.contains(w[i + 1]))
                let loose = loosely(word)
                let monthName = vagueMonths.contains(where: loose.hasPrefix) || monthNames.contains { isName(loose, $0.words[0]) }
                if clockMarkers.contains(word)
                    || (word.contains(":") && word.contains(where: \.isNumber))
                    || (ordinal.contains(i) && num(i) != 1 && word != "دەی")  // «یەکێ»: someone; «دەی»: come on
                    || (monthName && (placed || num(i - 1) != nil || !ordinaryMonths.contains { loose.hasPrefix(loosely($0)) }))
                    || word.hasPrefix("سبە")  // «سبەیەوە»: from tomorrow
                    || ((13...31).contains(num(i) ?? 0) && namedDay == nil && free(i + 1) != nil && i + 2 < w.count && clockMarkers.contains(w[i + 2]))  // "25 of some month at 9"
                    || (placed && feasts.contains(where: word.hasPrefix))
                    || (has(i - 1, dayWords) && (num(i) != nil || namedDay == nil)) { unsure = true }
            }
        }
    }
}
