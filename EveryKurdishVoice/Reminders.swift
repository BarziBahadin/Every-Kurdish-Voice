import AVFoundation
import SwiftUI
import UserNotifications

struct Reminder: Identifiable, Codable, Equatable {
    enum Frequency: String, Codable, CaseIterable { case once, daily, weekly }
    var id = UUID()
    var title = ""
    var date = Date.now.addingTimeInterval(3600)
    var frequency = Frequency.once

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

    var summary: String {
        let next = trigger.nextTriggerDate()?.formatted(date: .abbreviated, time: .shortened) ?? "Past time"
        return "\(title) · \(frequency.rawValue) · \(next)"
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
    }
    private var followUp: FollowUp?
    var waiting: Bool { followUp != nil }
    var confirming: Bool {
        if case .confirm = followUp { return true }
        return false
    }

    private let morning = ["am", "morning", "بەیانی"]
    private let evening = ["pm", "evening", "ئێوارە", "شەو"]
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
            message = "Choose a different time."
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
            if ["rename", "ناو"].contains(first), parts.count > 1 {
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
            else { message = "Time unclear. Nothing changed." }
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
        else if !parts.isEmpty { message = "Unexpected words. Nothing changed."; return }
        guard !item.title.isEmpty else { draft = item; return }
        if explicit { proposeTime(item, hour: hour, minute: minute, period: period, day: day) }
        else { ask(.period(item, hour, minute, day), "Morning or evening? · بەیانی یان ئێوارە؟") }
    }

    private func select(_ item: Reminder, remove: Bool) {
        if remove { propose(item, remove: true) }
        else {
            ask(.edit(item), "\(item.summary)\nSay “at 9:30 morning”, “daily” or “rename” and a title.\nکاتژمێر نۆ بەیانی · ڕۆژانە · ناو")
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
            message = Date.now.formatted(date: .omitted, time: .shortened)
        case "date", "ئەمڕۆ", "îro", "tomorrow", "سبەی", "sibê":
            let tomorrow = ["tomorrow", "سبەی", "sibê"].contains(request)
            lastDay = Calendar.current.date(byAdding: .day, value: tomorrow ? 1 : 0, to: .now)
            message = lastDay?.formatted(date: .complete, time: .omitted) ?? ""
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
            message = next?.summary ?? "بیرخستنەوەی تر نییە"
        default: return false
        }
        return true
    }

    func refresh() async {
        let requests = await center.pendingNotificationRequests()
        items = requests.compactMap { request in
            guard let data = request.content.userInfo["reminder"] as? Data,
                  let item = try? JSONDecoder().decode(Reminder.self, from: data),
                  item.id.uuidString == request.identifier else { return nil }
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
            center.removePendingNotificationRequests(withIdentifiers: [key])
            message = "Reminder cancelled."
        } else {
            do {
                guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                    message = "Allow notifications in Settings to schedule reminders."
                    return
                }
                guard !Task.isCancelled else { return }
                let trigger = item.trigger
                guard trigger.nextTriggerDate() != nil else {
                    message = "Choose a future time."
                    return
                }
                let content = UNMutableNotificationContent()
                content.title = "Every Kurdish Voice"
                content.body = item.title
                content.sound = .default
                content.userInfo = ["reminder": try JSONEncoder().encode(item)]
                try await center.add(UNNotificationRequest(identifier: key, content: content, trigger: trigger))
                message = "Scheduled · \(item.summary)"
            } catch {
                message = error.localizedDescription
            }
        }
        await refresh()
    }

    func propose(_ item: Reminder, remove: Bool = false) {
        let action = remove ? "Cancel" : items.contains(where: { $0.id == item.id }) ? "Update" : "Save"
        ask(.confirm(item, remove: remove), "\(action) \(item.summary)?")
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
            message = "Request expired. Nothing changed."
        }
    }

    func receive(_ text: String) async {
        stopSpeaking()
        let words = text.lowercased().split { $0.isWhitespace || ($0.isPunctuation && $0 != ":") }.map(String.init)
        if let step = followUp {
            clear()
            message = "Nothing changed."
            guard ContinuousClock.now < deadline, let first = words.first,
                  !["no", "نەخێر", "نا", "cancel"].contains(first) else { return }
            switch step {
            case let .period(item, hour, minute, day):
                guard words.count == 1, morning.contains(first) || evening.contains(first) else { return }
                proposeTime(item, hour: hour, minute: minute, period: first, day: day)
                return
            case let .choose(matches, remove):
                guard words.count == 1, let index = number(first), (1...matches.count).contains(index) else { return }
                select(matches[index - 1], remove: remove)
                return
            case let .edit(item):
                schedule(words, editing: item)
                return
            case let .confirm(item, cancel):
                guard words.count == 1, ["yes", "بەڵێ", "بەڵی", "erê", "ئەرێ"].contains(first) else { return }
                message = ""
                await commit(item, cancel: cancel)
                return
            }
        }
        message = ""
        if let request = ReminderParser.parse(text) {
            var item = Reminder(title: request.title, frequency: request.frequency)
            guard let date = request.date else { draft = item; return }
            item.date = date
            propose(item)
            return
        }
        if lastReminder != nil, ["next", "دواتر"].contains(words.joined(separator: " ")) {
            _ = await answer(words.joined(separator: " "))
            return
        }
        if let lastDay, ["day after", "ڕۆژی دواتر"].contains(words.joined(separator: " ")) {
            self.lastDay = Calendar.current.date(byAdding: .day, value: 1, to: lastDay)
            message = self.lastDay?.formatted(date: .complete, time: .omitted) ?? ""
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
                message = "No matching reminder."
            } else if matches.count == 1 {
                select(matches[0], remove: remove)
            } else {
                let choices = matches.enumerated().map { "\($0.offset + 1). \($0.element.summary)" }
                ask(.choose(matches, remove: remove), "Which number? · کام ژمارە؟\n" + choices.joined(separator: "\n"))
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
                    if reminders.items.isEmpty { Text("No reminders scheduled").foregroundStyle(.secondary) }
                    ForEach(reminders.items) { item in
                        VStack(alignment: .leading) {
                            Text(item.summary)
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

// MARK: - Kurdish reminder sentences

/// What a spoken reminder sentence asks for. `date` is nil when no usable time was heard.
struct ReminderRequest: Equatable {
    var title: String
    var date: Date?
    var frequency: Reminder.Frequency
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
    ]
    private static let wakeWords: Set = ["ئۆڤانیا", "ovanya", "برادەر", "bradar"]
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
    ]
    private static let periodPhrases: [([String], Period)] = [
        (["دوای", "نیوەڕۆ"], .evening), (["پاش", "نیوەڕۆ"], .evening), (["pisti", "nivro"], .evening),
        (["sibe", "zu"], .morning),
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
    ]
    private static let clockMarkers: Set = [
        "سەعات", "سەعاتی", "کاتژمێر", "کاتژمێری", "سەعەت", "ساعەت", "ساعەتا", "سەعەتا",
        "saet", "saeta", "seet", "seeta", "demjimer", "demjimera",
    ]
    private static let relativePrepositions: Set = ["دوای", "پاش", "لەدوای", "لەپاش", "pisti", "pas", "di"]
    private static let connectors: Set = ["کە", "بۆ", "لە", "و", "تا", "ku", "ji", "bo", "u", "de", "دا"]
    private static let numberWords: [String: Int] = [
        "سفر": 0, "یەک": 1, "دوو": 2, "دو": 2, "سێ": 3, "چوار": 4, "چار": 4, "پێنج": 5, "شەش": 6, "حەوت": 7, "حەفت": 7,
        "هەشت": 8, "نۆ": 9, "نەه": 9, "دە": 10, "دەه": 10, "یازدە": 11, "دوازدە": 12, "سیازدە": 13, "چواردە": 14,
        "پازدە": 15, "شازدە": 16, "حەڤدە": 17, "هەژدە": 18, "نۆزدە": 19, "بیست": 20, "سی": 30, "چل": 40, "پەنجا": 50,
        "yek": 1, "du": 2, "se": 3, "car": 4, "penc": 5, "ses": 6, "heft": 7, "hest": 8, "neh": 9, "deh": 10,
        "yazdeh": 11, "diwanzdeh": 12, "dwanzdeh": 12, "sezdeh": 13, "cardeh": 14, "panzdeh": 15, "sanzdeh": 16,
        "hivdeh": 17, "hejdeh": 18, "nozdeh": 19, "bist": 20, "si": 30, "cil": 40, "penci": 50,
    ]

    /// Normalised words: Arabic letter forms mapped to Kurdish, Latin folded to plain letters (ê → e, ş → s).
    static func words(_ text: String) -> (raw: [String], keys: [String]) {
        var text = text.lowercased()
        for (from, to) in ["ي": "ی", "ى": "ی", "ك": "ک", "ة": "ە", "\u{200C}": "", "\u{0640}": "", "٫": ":"] {
            text = text.replacingOccurrences(of: from, with: to)
        }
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
        used.formUnion(w.indices.filter { wakeWords.contains(w[$0]) })

        var frequency = Reminder.Frequency.once
        if take(daily) { frequency = .daily } else if take(weekly) { frequency = .weekly }

        var period: Period?
        for (phrase, value) in periodPhrases where take([phrase]) { period = value }
        for i in w.indices where free(i) != nil {
            if let value = dailyPeriods[w[i]] { period = value; frequency = .daily; used.insert(i) }
            else if let value = periods[w[i]] { period = value; used.insert(i) }
        }

        var dayOffset: Int?
        if let i = w.indices.first(where: { free($0).flatMap { days[$0] } != nil }) { dayOffset = days[w[i]]; used.insert(i) }
        var weekdayNumber: Int?
        if let i = w.indices.first(where: { free($0).flatMap(weekday) != nil }) {
            weekdayNumber = weekday(w[i])
            used.insert(i)
            if let before = free(i - 1), ["هەموو", "هەر", "her"].contains(before) { used.insert(i - 1); frequency = .weekly }
        }

        // "سەعات ٥", "کاتژمێر ٩:٣٠", "سەعات پێنج و نیو", "٥ی ئێوارە"
        var hour: Int?, minute = 0
        for i in w.indices where free(i) != nil {
            let marker = clockMarkers.contains(w[i])
            let j = marker ? i + 1 : i
            guard let token = free(j), let (h, m) = clock(token) else { continue }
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
                else if ["چارەک", "caryek"].contains(next) { minute = 15; used.formUnion(k...k + 1); k += 2 }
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
            else if w[i].hasSuffix("ێک") { amount = 1 }
            else { continue }
            let preposition = free(start - 1).map(relativePrepositions.contains) == true
            let later = free(i + 1).map(["تر", "دیکە", "تریش"].contains) == true
            guard preposition || later || unit == 60 else { continue }
            if preposition { start -= 1; if free(start - 1) == "لە" { start -= 1 } }
            if later { end += 1 }
            if let after = free(end + 1), ["دا", "de"].contains(after) { end += 1 }
            interval = amount * unit
            used.formUnion(start...end)
            break
        }

        var words = w.indices.filter { !used.contains($0) }.map { raw[$0] }
        while let first = words.first, connectors.contains(first) { words.removeFirst() }
        while let last = words.last, connectors.contains(last) { words.removeLast() }
        let title = words.isEmpty ? "بیرخستنەوە" : words.joined(separator: " ")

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
            case nil where hour == 0 || hour > 12: hours = [hour]
            case nil where dayOffset != nil || weekdayNumber != nil:
                // shortcut: no part of the day on a named day means daytime (7–11 morning, 12–6 afternoon)
                hours = [(7...12).contains(hour) ? hour : hour + 12]
            case nil: hours = [hour % 12, hour % 12 + 12]  // soonest of the two
            }
            date = hours.compactMap { h -> Date? in
                if let dayOffset {
                    let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now))!
                    return calendar.date(bySettingHour: h, minute: minute, second: 0, of: day).flatMap { $0 > now ? $0 : nil }
                }
                var fields = DateComponents(hour: h, minute: minute)
                fields.weekday = weekdayNumber
                return calendar.nextDate(after: now, matching: fields, matchingPolicy: .nextTime)
            }.min()
        }
        return ReminderRequest(title: title, date: date, frequency: frequency)
    }
}
