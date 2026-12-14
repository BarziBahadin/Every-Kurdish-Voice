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

    /// One-off dates that replace an endless repeat when there's an end (at most 30); nil means repeat forever or once.
    func occurrences(calendar: Calendar = .current) -> [Date]? {
        guard let end, frequency != .once else { return nil }
        let step = frequency == .daily ? 1 : 7
        return Array(sequence(first: date) { calendar.date(byAdding: .day, value: step, to: $0) }
            .prefix { $0 < end }.prefix(30))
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

    var summary: String { summary(.sorani) }

    func summary(_ dialect: Dialect, now: Date = .now, calendar: Calendar = .current) -> String {
        let when = trigger.nextTriggerDate().map {
            KurdishTime.when($0, frequency: frequency, dialect: dialect, now: now, calendar: calendar)
        } ?? Phrase.pastTime.text(dialect)
        guard let count = occurrences(calendar: calendar)?.count else { return "«\(title)»، \(when)" }
        let times = KurdishTime.digits("\(count)", dialect)
        return "«\(title)»، \(when)" + ["، \(times) جار", ", \(times) caran", "، \(times) جاران"][dialect.index]
    }
}

@MainActor
final class Reminders: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    override init() {
        super.init()
        center.delegate = self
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
        let pending = await center.pendingNotificationRequests()
        print("EKV_REMINDER_PENDING count=\(pending.count) next=\(pending.compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }.min().map { "\($0)" } ?? "-")")
    }
#endif

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    private enum FollowUp {
        case period(Reminder, Int, Int, Date?)
        case choose([Reminder], remove: Bool)
        case edit(Reminder)
        case confirm(Reminder, remove: Bool)
        case cancelAll([Reminder])
    }
    private var followUp: FollowUp?
    private static let yes: Set = ["yes", "بەڵێ", "بەڵی", "erê", "ere", "ئەرێ", "ئا", "a", "باشە", "belê", "bele"]
    var waiting: Bool { followUp != nil }
    var confirming: Bool {
        switch followUp {
        case .confirm, .cancelAll: return true
        default: return false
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

    private func schedule(_ words: [String], editing: Reminder? = nil) {
        var item = editing ?? Reminder()
        var parts = words
        if editing != nil, let first = parts.first {
            if ["rename", "ناو", "nav", "ناڤ"].contains(first), parts.count > 1 {
                item.title = parts.dropFirst().joined(separator: " ")
                propose(item)
                return
            }
            if parts.count == 1, let frequency = frequencies[first] {
                if let next = item.trigger.nextTriggerDate() { item.date = next }
                item.frequency = frequency
                propose(item)
                return
            }
        }
        let period = parts.last ?? ""
        let explicit = morning.contains(period) || evening.contains(period)
        if explicit { parts.removeLast() }
        let time = (parts.popLast() ?? "").components(separatedBy: ":")
        let minute = time.count == 1 ? 0 : number(time[1])
        guard time.count <= 2, let hour = number(time[0]), (1...12).contains(hour),
              let minute, (0...59).contains(minute),
              let marker = parts.popLast(), ["at", "کاتژمێر", "سەعات"].contains(marker) else {
            if editing == nil { draft = Reminder(title: words.joined(separator: " ")) }
            else { message = Phrase.timeUnclear.text(dialect) }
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
        if editing == nil { item.title = parts.joined(separator: " ") }
        else if !parts.isEmpty { message = Phrase.timeUnclear.text(dialect); return }
        guard !item.title.isEmpty else { draft = item; return }
        if explicit { proposeTime(item, hour: hour, minute: minute, period: period, day: day) }
        else { ask(.period(item, hour, minute, day), Phrase.morningOrEvening.text(dialect)) }
    }

    private func select(_ item: Reminder, remove: Bool) {
        if remove { propose(item, remove: true) }
        else {
            ask(.edit(item), item.summary(dialect) + "\n" + Phrase.editHelp.text(dialect))
        }
    }

    @Published var showingList = false
    @Published var draft: Reminder?
    @Published var message = ""
    @Published private(set) var items: [Reminder] = []
    private var expiry: Task<Void, Never>?
    private var deadline = ContinuousClock.now
    private let center = UNUserNotificationCenter.current()
    private let speaker = AVSpeechSynthesizer()
    private var lastReminder: UUID?
    private var lastDay: Date?
    @Published private(set) var voiceUnavailable = false
    /// Replies follow the dialect of the last sentence that showed one; a lone "بەڵێ" keeps it.
    private(set) var dialect = Dialect.sorani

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
        let requests = await center.pendingNotificationRequests()
        var seen = Set<UUID>()
        items = requests.compactMap { request in
            guard let data = request.content.userInfo["reminder"] as? Data,
                  let item = try? JSONDecoder().decode(Reminder.self, from: data),
                  request.identifier.hasPrefix(item.id.uuidString), seen.insert(item.id).inserted else { return nil }
            return item
        }.sorted { ($0.trigger.nextTriggerDate() ?? .distantFuture) < ($1.trigger.nextTriggerDate() ?? .distantFuture) }
    }

    func clear() {
        stopSpeaking()
        expiry?.cancel()
        followUp = nil
        draft = nil
        message = ""
        showingList = false
    }

    private func commit(_ item: Reminder, cancel: Bool) async {
        assert(followUp == nil, "Consume the confirmation before changing a reminder")
        let key = item.id.uuidString
        if cancel {
            await removeScheduled([item.id])
            message = Phrase.cancelled.text(dialect)
        } else {
            do {
                guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                    message = Phrase.allowNotifications.text(dialect)
                    return
                }
                guard !Task.isCancelled else { return }
                // "for N days" becomes N one-off notifications ("<id>#<n>"), so the repeat ends by itself
                let dates = item.occurrences()?.filter { $0 > .now }
                let triggers = dates.map { $0.map { UNCalendarNotificationTrigger(
                    dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: $0), repeats: false) } }
                    ?? [item.trigger]
                guard triggers.contains(where: { $0.nextTriggerDate() != nil }) else {
                    message = Phrase.futureTime.text(dialect)
                    return
                }
                let content = UNMutableNotificationContent()
                content.title = Phrase.notificationTitle.text(dialect)
                content.body = item.title
                content.sound = .default
                content.userInfo = ["reminder": try JSONEncoder().encode(item)]
                await removeScheduled([item.id])  // an update replaces every old copy
                for (n, trigger) in triggers.enumerated() {
                    let id = dates == nil ? key : "\(key)#\(n)"
                    try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                }
                message = Phrase.scheduled.text(dialect) + " " + item.summary(dialect)
            } catch {
                message = Phrase.failed.text(dialect)
                print("Reminder scheduling failed: \(error)")
            }
        }
        await refresh()
    }

    private func removeScheduled(_ ids: [UUID]) async {
        let keys = ids.map(\.uuidString)
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { id in keys.contains { id.hasPrefix($0) } })
    }

    func propose(_ item: Reminder, remove: Bool = false) {
        let action: Phrase = remove ? .confirmCancel : items.contains(where: { $0.id == item.id }) ? .confirmUpdate : .confirmSave
        ask(.confirm(item, remove: remove), action.text(dialect).replacingOccurrences(of: "%@", with: item.summary(dialect)))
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

    func receive(_ text: String) async {
        stopSpeaking()
        if let spoken = Dialect.of(text) { dialect = spoken }
        let words = text.lowercased().split { $0.isWhitespace || ($0.isPunctuation && $0 != ":") }.map(String.init)
        if let step = followUp {
            clear()
            message = Phrase.nothingChanged.text(dialect)
            guard ContinuousClock.now < deadline, let first = words.first,
                  !["no", "نەخێر", "نا", "cancel"].contains(first) else { return }
            switch step {
            case let .period(item, hour, minute, day):
                if words.count == 1, morning.contains(first) || evening.contains(first) {
                    proposeTime(item, hour: hour, minute: minute, period: first, day: day)
                    return
                }
            case let .choose(matches, remove):
                if words.count == 1, let index = ReminderParser.number(first), (1...matches.count).contains(index) {
                    select(matches[index - 1], remove: remove)
                    return
                }
            case let .edit(item):
                if let request = ReminderParser.parse("بیرخستنەوە " + text), let date = request.date {
                    var updated = item
                    updated.date = date
                    if request.frequency != .once { updated.frequency = request.frequency }
                    propose(updated)
                    return
                }
                schedule(words, editing: item)
                return
            case let .confirm(item, cancel):
                if words.count <= 2, Self.yes.contains(first) {
                    message = ""
                    await commit(item, cancel: cancel)
                    return
                }
            case let .cancelAll(all):
                if words.count <= 2, Self.yes.contains(first) {
                    await removeScheduled(all.map(\.id))
                    message = Phrase.cancelledAll.text(dialect)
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
                message = items.isEmpty ? Phrase.noReminders.text(dialect)
                    : ([Phrase.yourReminders.text(dialect)] + items.enumerated().map {
                        KurdishTime.digits("\($0.offset + 1)", dialect) + ". " + $0.element.summary(dialect)
                    }).joined(separator: "\n")
            case .cancelAll:
                if items.isEmpty { message = Phrase.noReminders.text(dialect); return }
                ask(.cancelAll(items), Phrase.confirmCancelAll.text(dialect)
                    .replacingOccurrences(of: "%@", with: KurdishTime.digits("\(items.count)", dialect)))
            case let .cancel(query):
                let matches = ReminderCommand.matches(query, in: items)
                if matches.isEmpty { message = Phrase.noMatch.text(dialect) }
                else if matches.count == 1 { propose(matches[0], remove: true) }
                else {
                    let choices = matches.enumerated().map { "\(KurdishTime.digits(String($0.offset + 1), dialect)). \($0.element.summary(dialect))" }
                    ask(.choose(matches, remove: true), Phrase.whichNumber.text(dialect) + "\n" + choices.joined(separator: "\n"))
                }
            }
            return
        }
        if let request = ReminderParser.parse(text) {
            var item = Reminder(title: request.title, frequency: request.frequency, end: request.end)
            guard let date = request.date else { draft = item; return }
            item.date = date
            await refresh()
            if items.contains(where: { $0.isSame(as: item) }) { message = Phrase.duplicate.text(dialect); return }
            propose(item)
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
                let choices = matches.enumerated().map { "\(KurdishTime.digits(String($0.offset + 1), dialect)). \($0.element.summary(dialect))" }
                ask(.choose(matches, remove: remove), Phrase.whichNumber.text(dialect) + "\n" + choices.joined(separator: "\n"))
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
            List {
                if !reminders.message.isEmpty { Text(reminders.message) }
                Section("Upcoming") {
                    if reminders.items.isEmpty { Text("No reminders scheduled").secondaryText() }
                    ForEach(reminders.items) { item in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top, spacing: 14) {
                                CalmIcon(systemName: "bell.fill", tint: .kurdishGold)
                                Text(item.summary).kurdish(.title3)
                            }
                            HStack {
                                Button("Edit") { reminders.draft = item }
                                Spacer()
                                Button("Cancel reminder", role: .destructive) { reminders.propose(item, remove: true) }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    Button("New reminder") { reminders.draft = Reminder() }
                }
                Section("Voice commands after Stop") {
                    Text("Say “Every Kurdish Voice” followed by reminders, remind, edit or cancel and the title.")
                    Text("ئۆڤانیا بیرخستنەوە دەرمان")
                    Text("ئۆڤانیا بیرخستنەوەکان")
                    Text("ئۆڤانیا دەستکاری دەرمان")
                    Text("ئۆڤانیا هەڵوەشاندنەوە دەرمان")
                    Text("Every Kurdish Voice remind medicine daily at nine")
                    Text("Every Kurdish Voice remind appointment tomorrow at 9:30 morning")
                    Text("Ask for “next reminder”, then say “next”. Ask for “date”, then say “day after”.")
                    Text("ئۆڤانیا بیرخستنەوەی داهاتوو · دواتر")
                    Text("ئۆڤانیا ئەمڕۆ · ڕۆژی دواتر")
                    Text("ئۆڤانیا بیرخستنەوە دەرمان ڕۆژانە کاتژمێر نۆ")
                    Text("After edit, record “at 9:30 evening”, “weekly” or “rename medicine”. For duplicate titles, record the number shown. Each reply expires after 60 seconds.")
                    Text("Record morning or evening if asked. Weekly starts at the next occurrence of the time. For other times, use the editor. Confirm changes by recording a spoken yes.")
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.calmBackground)
            .navigationTitle("Reminders")
            .toolbar { Button("Done") { dismiss() } }
            .task { await reminders.refresh() }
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
            Form {
                TextField("Reminder title", text: $item.title)
                Picker("Repeat", selection: $item.frequency) {
                    ForEach(Reminder.Frequency.allCases, id: \.self) { frequency in
                        Text(frequency.rawValue.capitalized).tag(frequency)
                    }
                }
                DatePicker("When", selection: $item.date, displayedComponents: item.frequency == .daily ? [.hourAndMinute] : [.date, .hourAndMinute])
                Text(item.summary)
                Button("Review for voice confirmation") {
                    item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    reminders.propose(item)
                }
                .disabled(item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || item.trigger.nextTriggerDate() == nil)
            }
            .navigationTitle("Reminder")
            .toolbar { Button("Back") { dismiss() } }
        }
    }
}

// MARK: - Kurdish replies

enum Dialect {
    case sorani, kurmanji, badini  // kurmanji: Latin letters; badini: Kurmanji in Arabic script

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

    static func digits(_ text: String, _ dialect: Dialect) -> String {
        guard dialect != .kurmanji else { return text }
        return String(text.map { $0.wholeNumberValue.map { Character(UnicodeScalar(0x0660 + $0)!) } ?? $0 })
    }

    static func clock(_ date: Date, dialect: Dialect, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date), minute = calendar.component(.minute, from: date)
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let time = digits(minute == 0 ? "\(h12)" : String(format: "%d:%02d", h12, minute), dialect)
        let part = switch hour {
        case 5..<12: ["بەیانی", "sibehê", "سپێدێ"]
        case 12..<15: ["نیوەڕۆ", "nîvro", "نیڤرۆ"]
        case 15..<20: ["ئێوارە", "êvarê", "ئێڤارێ"]
        default: ["شەو", "şevê", "شەڤێ"]
        }
        switch dialect {
        case .sorani: return "سەعات \(time)ی \(part[0])"
        case .kurmanji: return "saet \(time) \(part[1])"
        case .badini: return "سەعەت \(time) \(part[2])"
        }
    }

    static func fullDate(_ date: Date, dialect: Dialect, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.weekday, .day, .month, .year], from: date)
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
    case list, cancelAll, cancel(String)

    private static let nouns = ["بیرخستنەوە", "biranin", "بیرئینان", "ئاگادارکردنەوە"]
    private static let questions: Set = ["چین", "چییە", "چیە", "چی", "چ", "کامانەن", "کامەن", "بخوێنەوە", "بڵێ", "پیشان",
                                         "پیشانم", "هەیە", "هەن", "ci", "kijan", "bixwine", "bibeje", "hene", "چنە", "چنن", "بخوینە", "بێژە", "هەنە"]
    private static let cancelWords: Set = ["هەڵبوەشێنەوە", "هەڵیبوەشێنەوە", "هەڵیانبوەشێنەوە", "بسڕەوە", "بیسڕەوە", "بیانسڕەوە", "لابە",
                                           "لایبە", "لایانبە", "هەڵوەشاندنەوە", "ڕەتکەرەوە", "betal", "rake", "jebibe", "ڕاکە", "بەتال", "ژێببە"]
    private static let cancelPhrases: [[String]] = [["بەتاڵ", "بکەرەوە"], ["بەتاڵی", "بکەرەوە"], ["je", "bibe"], ["ژێ", "ببە"]]
    private static let all: Set = ["هەموو", "هەمووی", "هەموویان", "گشت", "گشتی", "تەواوی", "hemu", "gis", "هەمی", "هەمییان"]
    private static let filler: Set = ["ی", "بۆ", "کە", "من", "min", "ya", "yen", "یا", "یێ", "ئەو", "ew", "وێ", "تکایە", "bike", "بکە", "بکەرەوە", "bibe", "ببە", "ئۆڤانیا", "برادەر", "ovanya", "bradar"]

    static func parse(_ text: String) -> ReminderCommand? {
        let (raw, w) = ReminderParser.words(text)
        guard let noun = w.firstIndex(where: { word in nouns.contains { word.hasPrefix($0) } }) else { return nil }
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
    private static let dailyPeriodPhrases: [([String], Period)] = [
        (["her", "sibeh"], .morning), (["her", "sibehe"], .morning), (["her", "evar"], .evening),
        (["her", "evare"], .evening), (["her", "sev"], .night), (["her", "seve"], .night),
        (["هەر", "بەیانی"], .morning), (["هەر", "ئێوارە"], .evening), (["هەر", "شەو"], .night),
    ]
    /// "Tonight" and "this evening" name both the day and the part of it.
    private static let todayPeriods: [String: Period] = ["ئەمشەو": .night, "isev": .night, "iseve": .night, "ئێمشەڤ": .night, "ئەمئێوارە": .evening]
    /// «نانی بەیانی» is breakfast and «نوێژی ئێوارە» a prayer: part of the title, not a time.
    private static let mealsAndPrayers: Set = ["نانی", "نوێژی", "ژەمی", "خواردنی", "نڤێژا", "nimeja", "xwarina", "taste"]
    private static let periodPhrases: [([String], Period)] = [
        (["دوای", "نیوەڕۆ"], .evening), (["پاش", "نیوەڕۆ"], .evening), (["pisti", "nivro"], .evening),
        (["sibe", "zu"], .morning), (["بەیانی", "زوو"], .morning),
    ]
    private static let periods: [String: Period] = [
        "بەیانی": .morning, "بەیانیی": .morning, "سپێدێ": .morning, "sibehe": .morning, "sibeh": .morning,
        "نیوەڕۆ": .noon, "نیوەڕۆی": .noon, "nivro": .noon,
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
    private static let clockMarkers: Set = [
        "سەعات", "سەعاتی", "کاتژمێر", "کاتژمێری", "سەعەت", "ساعەت", "ساعەتا", "سەعەتا",
        "saet", "saeta", "seet", "seeta", "demjimer", "demjimera",
    ]
    private static let relativePrepositions: Set = ["دوای", "پاش", "لەدوای", "لەپاش", "pisti", "pas", "di"]
    private static let connectors: Set = ["کە", "بۆ", "لە", "و", "تا", "با", "ku", "ji", "bo", "u", "de", "دا", "bila"]
    private static let quarterTo: [[String]] = [["کەم", "چارەک"], ["کەم", "چارەکێک"], ["چارەک", "کەم"], ["چارەکێک", "کەم"], ["kem", "caryek"], ["caryek", "kem"]]
    private static let numberWords: [String: Int] = [
        "سفر": 0, "یەک": 1, "دوو": 2, "دو": 2, "سێ": 3, "چوار": 4, "چار": 4, "پێنج": 5, "شەش": 6, "حەوت": 7, "حەفت": 7,
        "هەشت": 8, "نۆ": 9, "نەه": 9, "دە": 10, "دەه": 10, "یازدە": 11, "دوازدە": 12, "سیازدە": 13, "چواردە": 14,
        "پازدە": 15, "شازدە": 16, "حەڤدە": 17, "هەژدە": 18, "نۆزدە": 19, "یانزە": 11, "دوانزە": 12, "سیانزە": 13, "بیست": 20, "سی": 30, "چل": 40, "پەنجا": 50,
        "yek": 1, "du": 2, "se": 3, "car": 4, "penc": 5, "ses": 6, "heft": 7, "hest": 8, "neh": 9, "deh": 10,
        "yazdeh": 11, "diwanzdeh": 12, "dwanzdeh": 12, "sezdeh": 13, "cardeh": 14, "panzdeh": 15, "sanzdeh": 16,
        "hivdeh": 17, "hejdeh": 18, "nozdeh": 19, "bist": 20, "si": 30, "cil": 40, "penci": 50,
    ]

    /// Normalised words: Arabic letter forms mapped to Kurdish, Latin folded to plain letters (ê → e, ş → s).
    static func words(_ text: String) -> (raw: [String], keys: [String]) {
        var text = KurdishText.letters(text.lowercased()).replacingOccurrences(of: "٫", with: ":")
        text = text.replacing(#/(\d)[.،](\d)/#) { "\($0.1):\($0.2)" }  // «١٠.٣٠» → «١٠:٣٠»
        var raw = text.split { $0.isWhitespace || ($0.isPunctuation && $0 != ":") }.map(String.init)
        // "یەک شەممە" → "یەکشەممە"
        var i = 0
        while i + 1 < raw.count {
            if raw[i + 1].hasPrefix("شەممە"), ["یەک", "دوو", "سێ", "چوار", "پێنج"].contains(raw[i]) {
                raw[i] += raw.remove(at: i + 1)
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
            guard word.count > 1, let last = word.last, "یێەea".contains(last) else { return nil }
            word.removeLast()
        }
        return nil
    }

    private static func weekday(_ word: String) -> Int? {
        weekdays.first { name, _ in
            word == name || (word.hasPrefix(name) && ["یەک", "ێک", "ی", "ان", "e", "an"].contains(String(word.dropFirst(name.count))))
        }?.1
    }

    private static func unitSeconds(_ word: String) -> TimeInterval? {
        if ["خولەک", "دەقیقە", "دەقە", "deq"].contains(where: word.hasPrefix) { return 60 }
        if ["سەعات", "کاتژمێر", "سەعەت", "ساعەت", "saet", "seet", "demjimer"].contains(where: word.hasPrefix) { return 3600 }
        if ["چارەک", "caryek"].contains(where: word.hasPrefix) { return 900 }
        return nil
    }

    private static func dayUnit(_ word: String) -> Int? {
        if ["ڕۆژ", "roj"].contains(where: word.hasPrefix) { return 1 }
        if ["هەفتە", "hefte"].contains(where: word.hasPrefix) { return 7 }
        if ["مانگ", "meh", "heyv"].contains(where: word.hasPrefix) { return 30 }
        return nil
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
        let (raw, w) = words(text)
        var used = Set<Int>()
        func free(_ i: Int) -> String? { w.indices.contains(i) && !used.contains(i) ? w[i] : nil }
        func take(_ phrases: [[String]]) -> Bool {
            for phrase in phrases where phrase.count <= w.count {
                for i in 0...(w.count - phrase.count) where (i..<i + phrase.count).allSatisfy({ free($0) != nil })
                    && Array(w[i..<i + phrase.count]) == phrase {
                    used.formUnion(i..<i + phrase.count)
                    return true
                }
            }
            return false
        }
        guard take(triggers) else { return nil }
        while take(triggers) {}
        while take(politePhrases) {}
        used.formUnion(w.indices.filter { wakeWords.contains(w[$0]) })

        var frequency = Reminder.Frequency.once
        if take(daily) { frequency = .daily } else if take(weekly) { frequency = .weekly }

        var period: Period?
        for (phrase, value) in dailyPeriodPhrases where take([phrase]) { period = value; frequency = .daily }
        for (phrase, value) in periodPhrases where take([phrase]) { period = value }
        var dayOffset: Int?
        var looseMorning = false  // «بەیانی» not right after the hour: "morning" or "tomorrow"
        for i in w.indices where free(i) != nil && !(i > 0 && mealsAndPrayers.contains(w[i - 1])) {
            if let value = dailyPeriods[w[i]] {
                period = value
                frequency = .daily
                used.insert(i)
                if let before = free(i - 1), ["هەموو", "هەر"].contains(before) { used.insert(i - 1) }
            } else if let value = todayPeriods[w[i]] {
                period = value
                dayOffset = 0
                used.insert(i)
            } else if let value = periods[w[i]] {
                used.insert(i)
                let afterHour = i > 0 && clock(w[i - 1]) != nil
                if value == .morning, w[i].hasPrefix("بەیانی"), !afterHour { looseMorning = true } else { period = value }
            }
        }

        if dayOffset == nil, let i = w.indices.first(where: { free($0).flatMap { days[$0] } != nil }) { dayOffset = days[w[i]]; used.insert(i) }
        // shortcut: «بەیانی سەعات ٥ی ئێوارە» → tomorrow; otherwise «بەیانی» is the morning. Upgrade if speakers disagree.
        if looseMorning {
            if period != nil, dayOffset == nil { dayOffset = 1 } else if period == nil { period = .morning }
        }
        var weekdayNumber: Int?
        if let i = w.indices.first(where: { free($0).flatMap(weekday) != nil }) {
            weekdayNumber = weekday(w[i])
            used.insert(i)
            if let before = free(i - 1), ["هەموو", "هەر", "her"].contains(before) { used.insert(i - 1); frequency = .weekly }
            if let after = free(i + 1), ["داهاتوو", "داهاتی", "تر", "be", "دی"].contains(after) { used.insert(i + 1) }
        }

        // "سەعات ٥", "کاتژمێر ٩:٣٠", "سەعات پێنج و نیو", "٥ی ئێوارە"
        var hour: Int?, minute = 0
        for i in w.indices where free(i) != nil {
            let marker = clockMarkers.contains(w[i])
            let before = marker && i + 2 < w.count && quarterTo.contains([w[i + 1], w[i + 2]])  // "saet çaryek kêm pênc"
            let j = marker ? (before ? i + 3 : i + 1) : i
            guard let token = free(j), var (h, m) = clock(token) else { continue }
            if before { (h, m) = (h == 1 ? 12 : h - 1, 45) }
            if !marker {
                let next = w.indices.contains(j + 1) ? w[j + 1] : ""
                guard token.contains(":") || periods[next] != nil || dailyPeriods[next] != nil else { continue }
            }
            hour = h
            minute = m ?? 0
            used.formUnion(i...j)
            if marker, let before = free(i - 1), ["لە", "di"].contains(before) { used.insert(i - 1) }
            var k = j + 1
            if m == nil, let and = free(k), ["و", "u"].contains(and), let next = free(k + 1) {
                if ["نیو", "niv", "نیڤ"].contains(next) { minute = 30; used.formUnion(k...k + 1); k += 2 }
                else if ["چارەک", "چارەکێک", "caryek"].contains(next) { minute = 15; used.formUnion(k...k + 1); k += 2 }
                else if var n = number(next), n < 60 {
                    var end = k + 1
                    if n % 10 == 0, let and2 = free(k + 2), ["و", "u"].contains(and2), let units = free(k + 3).flatMap(number), units < 10 {
                        n += units
                        end = k + 3
                    }
                    if let unit = free(end + 1), unitSeconds(unit) == 60 { end += 1 }
                    minute = n
                    used.formUnion(k...end)
                    k = end + 1
                }
            } else if m == nil, let a = free(k), let b = free(k + 1) {
                if quarterTo.contains([a, b]) {
                    (hour, minute) = (h == 1 ? 12 : h - 1, 45)
                    used.formUnion(k...k + 1)
                    k += 2
                } else if ["کەم", "kem"].contains(a), let n = number(b), (1..<60).contains(n) {  // «پێنج کەم دە خولەک»
                    (hour, minute) = (h == 1 ? 12 : h - 1, 60 - n)
                    var end = k + 1
                    if let unit = free(end + 1), unitSeconds(unit) == 60 { end += 1 }
                    used.formUnion(k...end)
                    k = end + 1
                }
            }
            if let after = free(k), ["دا", "de"].contains(after) { used.insert(k) }
            break
        }

        // "دوای ١٠ خولەک", "دوو سەعاتی تر", "نیو سەعاتی تر", "piştî 10 deqeyan"
        var interval: TimeInterval?
        for i in w.indices where hour == nil && free(i) != nil {
            guard let unit = unitSeconds(w[i]) else { continue }
            var start = i, end = i, amount: Double
            if let before = free(i - 1), let n = number(before) { amount = Double(n); start -= 1 }
            else if let before = free(i - 1), ["نیو", "niv"].contains(before) { amount = 0.5; start -= 1 }
            else if w[i].hasSuffix("ێک") || unit == 900 { amount = 1 }
            else { continue }
            let preposition = free(start - 1).map(relativePrepositions.contains) == true
            if free(end + 1).map(["و", "u"].contains) == true, let half = free(end + 2),
               ["نیو", "نیوی", "نیوێکی", "niv", "nive"].contains(half) {  // «سەعاتێک و نیو»
                amount += 0.5
                end += 2
            }
            let later = free(end + 1).map(["تر", "دیکە", "تریش"].contains) == true
            guard preposition || later || unit == 60 else { continue }
            if preposition { start -= 1; if free(start - 1) == "لە" { start -= 1 } }
            if later { end += 1 }
            if let after = free(end + 1), ["دا", "de"].contains(after) { end += 1 }
            interval = amount * unit
            used.formUnion(start...end)
            break
        }

        // «بۆ ماوەی حەوت ڕۆژ», «بۆ ماوەی هەفتەیەک», «heta 5 rojan»; «هەموو دوو ڕۆژ جارێک» can't be a calendar repeat
        var days: Int?, everyFew = false
        for i in w.indices where free(i) != nil {
            guard let unit = dayUnit(w[i]) else { continue }
            var start = i, count = 1
            if let before = free(i - 1), let n = number(before) { count = n; start -= 1 }
            else if !["یەک", "ێک", "eke", "ek"].contains(where: w[i].hasSuffix) { continue }
            if let every = free(start - 1), ["هەموو", "هەر", "her"].contains(every) {
                everyFew = true
                var end = i
                if let times = free(i + 1), ["جارێک", "جار", "careke", "care", "car"].contains(times) { end += 1 }
                used.formUnion(start - 1...end)
                break
            }
            guard let preposition = free(start - 1), ["ماوەی", "تا", "هەتا", "حەتا", "heta", "ta", "bo", "بۆ"].contains(preposition) else { continue }
            start -= 1
            if let before = free(start - 1), ["بۆ", "ji", "بە"].contains(before) { start -= 1 }
            days = count * unit
            used.formUnion(start...i)
            break
        }
        if days != nil, frequency == .once { frequency = .daily }

        var words = w.indices.filter { !used.contains($0) }.map { raw[$0] }
        while let first = words.first, connectors.contains(first) || polite.contains(first) { words.removeFirst() }
        while let last = words.last, connectors.contains(last) || polite.contains(last) { words.removeLast() }
        let title = words.isEmpty ? "بیرخستنەوە" : words.joined(separator: " ")

        if hour == nil, interval == nil, let period {  // «ئێوارە بیرم بخەرەوە…»: a usual hour for that part of the day
            hour = [.morning: 8, .noon: 12, .evening: 18, .night: 21][period]
        }
        var date: Date?
        if let interval {
            date = now.addingTimeInterval(interval)
        } else if let hour {
            let hours: [Int]
            switch period {
            case .morning: hours = [hour == 12 ? 0 : hour]
            case .noon: hours = [hour < 12 ? hour + 12 : hour]
            case .evening: hours = [hour < 12 ? hour + 12 : hour]
            case .night: hours = [hour == 12 ? 0 : (6..<12).contains(hour) ? hour + 12 : hour]
            case nil where hour == 0 || hour >= 12: hours = [hour]  // twelve alone is noon
            case nil where dayOffset != nil || weekdayNumber != nil:
                // shortcut: no part of the day on a named day means daytime (7–11 morning, 12–6 afternoon)
                hours = [(7...12).contains(hour) ? hour : hour + 12]
            case nil: hours = [hour % 12, hour % 12 + 12]  // soonest of the two
            }
            date = hours.compactMap { h -> Date? in
                if var dayOffset {
                    if dayOffset == 1, calendar.component(.hour, from: now) < 4 { dayOffset = 0 }  // «سبەی» before sleeping
                    if period == .night, h < 5 { dayOffset += 1 }  // «ئەمشەو سەعات ١٢» is after midnight
                    let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now))!
                    return calendar.date(bySettingHour: h, minute: minute, second: 0, of: day).flatMap { $0 > now ? $0 : nil }
                }
                var fields = DateComponents(hour: h, minute: minute)
                fields.weekday = weekdayNumber
                return calendar.nextDate(after: now, matching: fields, matchingPolicy: .nextTime)
            }.min()
        }
        if everyFew { date = nil }  // shortcut: "every two days" opens the editor; add interval repeats if people ask
        let end = days.flatMap { days in date.flatMap { calendar.date(byAdding: .day, value: days, to: $0) } }
        return ReminderRequest(title: title, date: date, frequency: frequency, end: end)
    }
}
