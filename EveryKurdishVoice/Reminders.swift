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
    }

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
        speaker.usesApplicationAudioSession = false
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
