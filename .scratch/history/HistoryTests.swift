// Mac tests for History.swift. Run: .scratch/history/run-tests.sh
import Foundation

@main
struct HistoryTests {
    @MainActor static func main() {
        var failures = 0
        func check(_ ok: Bool, _ name: String) { if !ok { failures += 1; print("FAIL \(name)") } }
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

        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
        print(failures == 0 ? "13/13 passed" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
