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
    private let file: URL
    /// Oldest entries drop off past this many.
    let limit: Int

    nonisolated static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "history.json")
    }

    init(file: URL = History.defaultFile, limit: Int = 500) {
        self.file = file
        self.limit = limit
        if let data = try? Data(contentsOf: file) {
            do { entries = try JSONDecoder().decode([HistoryEntry].self, from: data) }
            catch {
                // Keep the damaged file aside rather than overwrite it on the next save.
                try? FileManager.default.moveItem(at: file, to: file.appendingPathExtension("damaged-\(Int(Date.now.timeIntervalSince1970))"))
                print("History unreadable, starting empty: \(error)")
            }
        }
    }

    func record(text: String, action: HistoryEntry.Action = .none, date: Date = .now) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        entries.insert(HistoryEntry(date: date, text: text, action: action), at: 0)
        if entries.count > limit { entries.removeLast(entries.count - limit) }
        save()
    }

    func delete(_ id: HistoryEntry.ID) {
        entries.removeAll { $0.id == id }
        save()
    }

    func deleteAll() {
        entries = []
        save()
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            #if os(iOS)
            // Readable after the first unlock, so it still works with the phone locked.
            try JSONEncoder().encode(entries).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try JSONEncoder().encode(entries).write(to: file, options: .atomic)
            #endif
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var url = file
            try url.setResourceValues(values)
        } catch {
            print("History save failed: \(error)")
        }
    }
}
