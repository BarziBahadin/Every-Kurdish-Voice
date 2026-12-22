import Foundation

/// One thing a person said, and what the app did with it.
struct HistoryEntry: Identifiable, Codable, Equatable {
    enum Action: String, Codable, CaseIterable { case none, reminder, call, answer }
    var id = UUID()
    var date: Date
    var text: String
    var action: Action
}

/// Saved history of final transcripts. Stored only in a local file on this device:
/// no network, and excluded from iCloud backup so it never leaves the phone.
@MainActor
final class History: ObservableObject {
    /// Newest first.
    @Published private(set) var entries: [HistoryEntry] = []
    /// The last change is not on the phone: it is full.
    @Published private(set) var saveFailed = false
    private let file: PrivateFile
    /// False while the file can't be read yet: what is said meanwhile waits in memory, and the file is not overwritten.
    private var loaded = false
    private var untold = false
    /// Oldest entries drop off past this many.
    let limit: Int

    nonisolated static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "history.json")
    }

    init(file: URL = History.defaultFile, limit: Int = 500) {
        self.file = PrivateFile(url: file)
        self.limit = limit
        load()
    }

    func load() {
        guard !loaded else { return }
        switch file.read([HistoryEntry].self) {
        case .value(let saved): entries += saved
        case .none: break
        case .notYet: return
        }
        loaded = true
    }

    /// `replacing`: the misheard entry that this text corrects.
    @discardableResult
    func record(text: String, action: HistoryEntry.Action = .none, date: Date = .now, replacing old: HistoryEntry.ID? = nil) -> HistoryEntry.ID? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        load()
        let entry = HistoryEntry(date: date, text: text, action: action)
        entries.removeAll { $0.id == old }
        entries.insert(entry, at: 0)
        if entries.count > limit { entries.removeLast(entries.count - limit) }
        save()
        return entry.id
    }

    /// False, with the entry kept, when the change can't be saved.
    @discardableResult
    func delete(_ id: HistoryEntry.ID) -> Bool {
        load()
        let before = entries
        entries.removeAll { $0.id == id }
        if save() { return true }
        entries = before
        return false
    }

    /// Damaged copies too: they hold the same words.
    @discardableResult
    func deleteAll() -> Bool {
        saveFailed = !file.delete()
        if !saveFailed {
            entries = []
            loaded = true
        }
        return !saveFailed
    }

    /// True once each time saving starts to fail, so the app says it once and not after every sentence.
    func takeFailure() -> Bool {
        defer { untold = false }
        return untold
    }

    @discardableResult
    private func save() -> Bool {
        guard loaded else { return false }
        let saved = file.write(entries)
        if !saved, !saveFailed { untold = true }
        saveFailed = !saved
        return saved
    }
}

/// Recordings are deleted once they are text. One can stay behind when the app is closed in the middle.
enum TemporaryRecordings {
    /// False when one is still there. Never while recording.
    @discardableResult
    static func delete(in folder: URL = .temporaryDirectory) -> Bool {
        func recordings() -> [URL] {
            ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "wav" }
        }
        for recording in recordings() { try? FileManager.default.removeItem(at: recording) }
        return recordings().isEmpty
    }
}

/// «هەموو زانیارییەکانم بسڕەوە» in Settings: everything the app keeps about the person. The list is in docs/privacy.md;
/// a new place to store something belongs in both. Speech models and settings such as the language stay.
@MainActor
enum PersonalData {
    /// Does all of it, also when one part fails. False when something is still there.
    static func deleteAll(history: History, calling: Calling, commands: VoiceCommands, reminders: Reminders,
                          recordings: URL = .temporaryDirectory) async -> Bool {
        QuickAnswer.lastReply = nil
        let deleted = [history.deleteAll(), calling.deleteAll(), commands.deleteAll(), TemporaryRecordings.delete(in: recordings)]
        let remindersDeleted = await reminders.deleteAll()
        return remindersDeleted && !deleted.contains(false)
    }
}
