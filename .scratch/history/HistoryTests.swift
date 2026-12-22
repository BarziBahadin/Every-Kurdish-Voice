// Mac tests for History.swift. Run: .scratch/history/run-tests.sh
import Foundation
import UserNotifications

@main
struct HistoryTests {
    @MainActor static func main() async {
        var failures = 0, checks = 0
        func check(_ ok: Bool, _ name: String) { checks += 1; if !ok { failures += 1; print("FAIL \(name)") } }
        let file = FileManager.default.temporaryDirectory.appending(path: "ekv-history-\(UUID())/history.json")

        let history = History(file: file)
        check(history.entries.isEmpty, "starts empty")
        history.record(text: "بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم", action: .reminder)
        history.record(text: "  تەلەفۆن بۆ کوڕەکەم بکە ", action: .call)
        history.record(text: "   ")
        history.record(text: "سەعات چەندە", action: .answer)
        check(history.entries.map(\.text) == ["سەعات چەندە", "تەلەفۆن بۆ کوڕەکەم بکە", "بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم"], "newest first, trimmed, blank skipped")
        check(history.entries.map(\.action) == [.answer, .call, .reminder], "actions kept")

        let reloaded = History(file: file)
        check(reloaded.entries == history.entries, "survives restart")
        check((try? file.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup) == true, "excluded from backup")

        reloaded.delete(reloaded.entries[1].id)
        check(reloaded.entries.map(\.action) == [.answer, .reminder], "delete one")
        check(History(file: file).entries.count == 2, "delete one is saved")

        reloaded.deleteAll()
        check(reloaded.entries.isEmpty && History(file: file).entries.isEmpty, "delete all is saved")

        try? "not json".write(to: file, atomically: true, encoding: .utf8)
        check(History(file: file).entries.isEmpty, "damaged file starts empty")
        let folder = file.deletingLastPathComponent().path
        check((try? FileManager.default.contentsOfDirectory(atPath: folder))?.contains { $0.contains("damaged") } == true, "damaged file kept aside")

        let capped = History(file: file, limit: 3)
        for n in 1...5 { capped.record(text: "ژمارە \(n)") }
        check(capped.entries.map(\.text) == ["ژمارە 5", "ژمارە 4", "ژمارە 3"], "keeps the newest up to the limit")
        check(History(file: file).entries.count == 3, "cap is saved")
        check(History(file: file).limit == 500, "default limit 500")

        let corrected = History(file: file.deletingLastPathComponent().appending(path: "corrected.json"))
        corrected.record(text: "سوپاس")
        let misheard = corrected.record(text: "سەعات چەن")
        corrected.record(text: "سەعات چەندە", action: .answer, replacing: misheard)
        check(corrected.entries.map(\.text) == ["سەعات چەندە", "سوپاس"] && corrected.entries[0].action == .answer, "a correction replaces the misheard entry")

        // Not unlocked since the phone started: the file is there but can't be read.
        func mode(_ bits: Int, _ url: URL) { try! FileManager.default.setAttributes([.posixPermissions: bits], ofItemAtPath: url.path) }
        let parent = file.deletingLastPathComponent()
        mode(0, file)
        let locked = History(file: file)
        locked.record(text: "سەعات چەندە")
        check(locked.entries.map(\.text) == ["سەعات چەندە"] && !locked.saveFailed, "locked: kept in mind, no complaint")
        mode(0o600, file)
        check(History(file: file).entries.count == 3, "locked: the file was not overwritten")
        locked.record(text: "سوپاس")
        check(History(file: file).entries.map(\.text) == ["سوپاس", "سەعات چەندە", "ژمارە 5", "ژمارە 4", "ژمارە 3"], "after unlocking everything is there")

        // Full phone (here: a folder that can't be written).
        mode(0o500, parent)
        locked.record(text: "یەک"); let first = locked.takeFailure()
        locked.record(text: "دوو"); let second = locked.takeFailure()
        check(locked.saveFailed && first && !second, "a failed save is told once")
        check(!locked.delete(locked.entries[0].id) && locked.entries.count == 7, "a failed delete puts the entry back")
        check(!locked.deleteAll() && locked.entries.count == 7, "and so does delete all")
        mode(0o700, parent)
        locked.record(text: "سێ")
        check(!locked.saveFailed && History(file: file).entries.count == 8, "space again: all of it is saved")

        await deleteEverything(check)
        try? FileManager.default.removeItem(at: parent)
        print(failures == 0 ? "All \(checks) passed" : "\(failures) of \(checks) failed")
        exit(failures == 0 ? 0 : 1)
    }

    /// "Delete all my data", with every store full, damaged copies, a stray recording and an old UserDefaults copy.
    @MainActor static func deleteEverything(_ check: (Bool, String) -> Void) async {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ekv-all-\(UUID())"), recordings = folder.appending(path: "tmp")
        try! FileManager.default.createDirectory(at: recordings, withIntermediateDirectories: true)
        let suite = "ekv-delete-all", old = UserDefaults(suiteName: suite)!
        defer { try? FileManager.default.removeItem(at: folder); old.removePersistentDomain(forName: suite) }
        old.set("kmr", forKey: "interfaceLanguage")
        old.set(Data("{}".utf8), forKey: "familyBook")
        var notifications = [UNNotificationRequest(identifier: "a", content: UNMutableNotificationContent(), trigger: nil)], shown = 1, alarms = 1, alarmsStick = true
        let history = History(file: folder.appending(path: "history.json"))
        history.record(text: "پەیوەندی بە دایکم بکە", action: .call)
        let calling = Calling(file: folder.appending(path: "family.json"), old: old)
        var book = FamilyBook(); book.name = "گوڵاڵە"; book.emergency = Person(name: "ئارام", phone: "0750111")
        check(calling.save(book), "family saved")
        let commands = VoiceCommands(match: { _ in .run(CommandMatch(spec: CommandSpec(id: .writeNote, title: "", slots: []), rest: "کلیل", score: 1)) },
                                     directory: folder, opener: { _ in false },
                                     device: .init(unlocked: { true }, wouldAsk: { _ in false }, allowCamera: { false }, locate: { .failed }, schedule: { _, _, _ in .failed },
                                                   cancelAlarm: { _ in }, cancelAllAlarms: { if !alarmsStick { alarms = 0 }; return !alarmsStick }, isRinging: { _ in false },
                                                   contacts: { nil }, battery: { nil }, online: { false }, freeSpace: { nil }))
        _ = await commands.receive("تێبینی", context: .init())
        let reminders = Reminders(notifications: .init(allow: { true }, pending: { notifications }, add: { notifications.append($0) },
                                                       remove: { ids in notifications.removeAll { ids.contains($0.identifier) } }, removeShown: { shown = 0 }), unlocked: { true })
        for name in ["history", "family", "commands"] { try! Data("x".utf8).write(to: folder.appending(path: "\(name).json.damaged-1")) }
        for name in ["a.wav", "a.dialect.wav", "model.bin"] { try! Data("x".utf8).write(to: recordings.appending(path: name)) }
        func left() -> [String] { try! FileManager.default.subpathsOfDirectory(atPath: folder.path).sorted() }
        check(left().count == 10, "everything is there first: \(left())")
        QuickAnswer.lastReply = "تێبینییەکانت: کلیل"

        func deleteAll() async -> Bool {
            await PersonalData.deleteAll(history: history, calling: calling, commands: commands, reminders: reminders, recordings: recordings)
        }
        let first = await deleteAll()
        check(!first && alarms == 1, "an alarm that stays is reported")
        check(left() == ["tmp", "tmp/model.bin"] && notifications.isEmpty && shown == 0, "the rest is deleted all the same: \(left())")
        alarmsStick = false
        let second = await deleteAll()
        check(second && alarms == 0, "trying again finishes it")
        check(history.entries.isEmpty && calling.book == FamilyBook() && QuickAnswer.lastReply == nil && commands.message.isEmpty, "nothing stays in mind")
        check(old.data(forKey: "familyBook") == nil && old.string(forKey: "interfaceLanguage") == "kmr", "the old family copy goes, the language stays")
        let empty = await deleteAll()
        check(empty, "with nothing there it is no failure")
    }
}
