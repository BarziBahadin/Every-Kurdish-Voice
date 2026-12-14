// Self-check for the family photo grid before setup links any roles. Run from the repo root:
// swiftc ios/EveryKurdishVoice/Calling.swift ios/EveryKurdishVoice/KurdishText.swift ios/EveryKurdishVoice/FamilyPicker.swift .scratch/ui-polish/main.swift -o /tmp/ui-check && /tmp/ui-check
import Foundation

var failures = 0
func check(_ name: String, _ got: [Person], _ want: [String]) {
    let names = got.map(\.name)
    if names != want { failures += 1; print("FAIL \(name): got \(names), want \(want)") } else { print("ok   \(name)") }
}
func pick(_ people: [Person]) -> [Person] { FamilyPicker.pick(people) { $0.name } }

let azad = Person(name: "ئازاد ئەحمەد", phone: "3")

// Contacts saved with a family word, in family order: mother before father before son.
check("family order", pick([azad, Person(name: "کوڕەکەم", phone: "4"), Person(name: "باوکم", phone: "2"),
                            Person(name: "دایکم", phone: "1")]), ["دایکم", "باوکم", "کوڕەکەم"])

// Never strangers: a contact with a photo but no family word is not shown.
check("no family, nobody", pick([azad]), [])

// Kurmanji family words count too.
check("Kurmanji", pick([azad, Person(name: "Diya min", phone: "5")]), ["Diya min"])

// At most six big photos.
let many = ["دایکم", "باوکم", "کوڕەکەم", "کچەکەم", "خوشکم", "براکەم", "نەوەکەم"].enumerated().map { Person(name: $1, phone: "\($0)") }
check("six at most", pick(many), Array(many.prefix(6).map(\.name)))

print(failures == 0 ? "all pass" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
