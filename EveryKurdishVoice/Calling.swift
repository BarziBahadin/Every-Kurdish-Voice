import Contacts
import Foundation
#if canImport(UIKit)
import UIKit
#endif

struct Person: Equatable {
    var name: String
    var phone: String
}

/// Pure Kurdish matching, kept free of Contacts and UIKit so it can be checked on the Mac.
enum CallMatcher {
    /// Words that mean "call" in Sorani, Kurmanji (Latin and Arabic script), Hawrami and Southern Kurdish.
    static let callWords = ["پەیوەندی", "تەلەفۆن", "تەلیفۆن", "زەنگ", "telefon", "têlefon", "zeng", "bigere", "lêxe", "lêde", "گازی", "gazî"]

    /// Family words. The first entry is said back to the user; the rest are other dialect forms and
    /// the names a family member may have saved the contact under.
    static let relations: [[String]] = [
        ["دایک", "دایە", "دێ", "دیا", "دالگ", "dayik", "dayk", "dê", "diya", "daye", "mum", "mom", "mama", "mother"],
        ["باوک", "باب", "بابە", "باوە", "bav", "bab", "babe", "baba", "dad", "father"],
        ["کوڕ", "کور", "kur", "son"],
        ["کچ", "keç", "kiç", "daughter"],
        ["خوشک", "خویشک", "خوەیشک", "xwişk", "xwîşk", "xweh", "sister"],
        ["برا", "bira", "brother"],
        ["نەوە", "nevî", "grandson", "granddaughter"],
        ["دراوسێ", "جیران", "cîran", "neighbour", "neighbor"],
    ]

    /// Endings a family word or name may carry: "دایکم" my mum, "دایکمەوە" in "پەیوەندی بە دایکمەوە بکە", "کوڕەکەم" my son, "bavê" father-of, "برایێ" Badini.
    static let endings = ["", "م", "ت", "ی", "ە", "ەم", "مان", "تان", "یان", "ەکە", "ەکەم", "ەکەت", "ەکەی", "ەکەمان",
                          "ەوە", "مەوە", "تەوە", "یەوە", "ەکەوە", "ەکەمەوە", "مانەوە",
                          "کە", "کەم", "کەت", "کەی", "کەمان", "کەوە", "کەمەوە",  // after a vowel: "براکەم"
                          "ا", "ێ", "یێ", "یا", "a", "ê", "ya", "yê", "m"]

    static func normalize(_ text: String) -> String {
        var text = text.lowercased()
        for (from, to) in ["ي": "ی", "ى": "ی", "ك": "ک", "ه\u{200C}": "ە", "ة": "ە", "\u{200C}": "", "\u{200D}": ""] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        return text
    }

    static func words(_ text: String) -> [String] {
        normalize(text).split { $0.isWhitespace || $0.isPunctuation }.map(String.init)
    }

    /// True when `word` is `root` plus one of the allowed endings, so "برادەر" (the wake word) is not "برا".
    static func word(_ word: String, is root: String) -> Bool {
        word.hasPrefix(root) && endings.contains(String(word.dropFirst(root.count)))
    }

    static func isCall(_ text: String) -> Bool {
        words(text).contains { w in callWords.contains { w.hasPrefix(normalize($0)) } }
    }

    /// The relation spoken in `text`, as its list of forms.
    static func relation(in text: String) -> [String]? {
        let spoken = words(text)
        return relations.first { forms in spoken.contains { w in forms.contains { word(w, is: normalize($0)) } } }
    }

    /// Contacts the sentence asks for: by family word first, then by name.
    static func find(_ text: String, in people: [Person]) -> [Person] {
        if let forms = relation(in: text) {
            let hits = people.filter { p in words(p.name).contains { w in forms.contains { word(w, is: normalize($0)) } } }
            if !hits.isEmpty { return hits }
        }
        let spoken = words(text)
        let named = people.filter { p in
            guard let first = words(p.name).first, first.count > 1 else { return false }
            return spoken.contains { word($0, is: first) }
        }
        // Prefer people whose whole name was said ("ئازاد ئەحمەد" over every "ئازاد").
        let full = named.filter { p in words(p.name).allSatisfy { n in spoken.contains { word($0, is: n) } } }
        return full.isEmpty ? named : full
    }

    static func isYes(_ text: String) -> Bool {
        words(text).contains { ["بەڵێ", "بەڵی", "بەلێ", "ئا", "ئەرێ", "erê", "belê", "ere", "yes", "ها"].contains($0) }
    }

    static func isNo(_ text: String) -> Bool {
        words(text).contains { ["نەخێر", "نا", "نە", "na", "nexêr", "no"].contains($0) }
    }
}

/// "پەیوەندی بە دایکم بکە" → find Mum in Contacts → ask "پەیوەندی بە دایکم بکەم؟" → on "بەڵێ" open tel:.
@MainActor
final class Calling: ObservableObject {
    @Published var message = ""
    @Published private(set) var pending: Person?
    @Published private(set) var choices: [Person] = []
    var waiting: Bool { pending != nil || !choices.isEmpty }
    var confirming: Bool { pending != nil }

    func clear() {
        pending = nil
        choices = []
    }

    /// Returns true when the text was a call request or a reply to one.
    func receive(_ text: String) async -> Bool {
        if let person = pending {
            clear()
            if CallMatcher.isYes(text) {
                message = "پەیوەندی دەکەم بە \(person.name)"
                dial(person)
            } else {
                message = "پەیوەندی نەکرا."
            }
            return true
        }
        if !choices.isEmpty {
            let picked = CallMatcher.find(text, in: choices)
            clear()
            if picked.count == 1 { ask(picked[0]) } else { message = "پەیوەندی نەکرا." }
            return true
        }
        guard CallMatcher.isCall(text) else { return false }
        guard let people = await loadContacts() else {
            message = "ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان."
            return true
        }
        let found = CallMatcher.find(text, in: people)
        switch found.count {
        case 0: message = "ئەو کەسەم نەدۆزییەوە."
        case 1: ask(found[0])
        default:
            choices = Array(found.prefix(5))
            message = "کامیان؟ " + choices.map(\.name).joined(separator: "، ")
        }
        return true
    }

    private func ask(_ person: Person) {
        pending = person
        message = "پەیوەندی بە \(person.name) بکەم؟"
    }

    private func loadContacts() async -> [Person]? {
        let store = CNContactStore()
        guard (try? await store.requestAccess(for: .contacts)) == true else { return nil }
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor]
        return await Task.detached {
            var people: [Person] = []
            try? store.enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
                guard let phone = contact.phoneNumbers.first?.value.stringValue else { return }
                let name = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                // A nickname such as "دایکە" is how setup helpers often label family members.
                for label in [name, contact.nickname] where !label.isEmpty {
                    people.append(Person(name: label, phone: phone))
                }
            }
            return people
        }.value
    }

    private func dial(_ person: Person) {
        let digits = person.phone.filter { $0.isNumber || $0 == "+" }
        #if canImport(UIKit)
        if let url = URL(string: "tel:\(digits)") { UIApplication.shared.open(url) }
        #endif
    }
}
