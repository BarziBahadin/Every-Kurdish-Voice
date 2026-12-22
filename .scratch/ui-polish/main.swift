// Self-check for who the main screen shows as family, and for the Google page. Run from the repo root:
// swiftc ios/EveryKurdishVoice/Calling.swift ios/EveryKurdishVoice/KurdishText.swift ios/EveryKurdishVoice/GoogleSearch.swift .scratch/ui-polish/main.swift -o /tmp/ui-check && /tmp/ui-check
import Foundation

var failures = 0
func check<T: Equatable>(_ name: String, _ got: T, _ want: T) {
    if got != want { failures += 1; print("FAIL \(name): got \(got), want \(want)") } else { print("ok   \(name)") }
}

let mother = Person(name: "نەسرین", phone: "1"), son = Person(name: "ئارام", phone: "2"), other = Person(name: "ڕێبین", phone: "3")

// The app never guesses from Contacts (owner, 2026-12-22): nobody chosen, nobody shown.
check("nobody chosen, nobody shown", FamilyBook().people.map(\.person), [])

// Everyone who was chosen, in family order, whatever order they were chosen in.
var book = FamilyBook()
book.link(son, as: .son)
book.link(mother, as: .mother)
book.link(other, as: .son)
check("family order", book.people.map(\.person), [mother, son, other])

// "Remove all family members" empties the family only.
book.emergency = son
book.name = "شیرین"
book.setGender(.female)
book.removeFamily()
check("reset: the family is empty", book.people.map(\.person), [])
check("reset: the emergency contact stays", book.emergency, son)
check("reset: the person's own name stays", book.name, "شیرین")
check("reset: gender stays", book.gender, .female)

// It is still empty after the app starts again.
let file = FileManager.default.temporaryDirectory.appendingPathComponent("ekv-family-\(UUID())/family.json")
try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
let noDefaults = UserDefaults(suiteName: "ekv-family-\(UUID())")!
check("reset: saved", book.save(to: file), true)
check("reset: still empty after a restart", FamilyBook.load(from: file, old: noDefaults), book)

// The Google page, opened by a tap when the app didn't understand. Kurdish words and signs arrive whole.
func words(_ text: String) -> String? {
    GoogleSearch(text).flatMap { URLComponents(url: $0.url, resolvingAgainstBaseURL: false) }
        .flatMap { $0.host == "www.google.com" && $0.queryItems?.count == 1 ? $0.queryItems?.first { $0.name == "q" }?.value : nil }
}
check("google: Kurdish", words("پایتەختی فەرەنسا کوێیە؟"), "پایتەختی فەرەنسا کوێیە؟")
check("google: signs", words("Kurd & Kurdistan + 50% #1 = ?"), "Kurd & Kurdistan + 50% #1 = ?")
check("google: nothing said, nothing to search", GoogleSearch(" \n ")?.url, nil)

print(failures == 0 ? "all pass" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
