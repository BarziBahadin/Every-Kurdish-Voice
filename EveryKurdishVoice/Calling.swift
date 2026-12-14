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
    static let callWords = ["پەیوەندی", "تەلەفۆن", "تەلیفۆن", "زەنگ", "بانگ", "telefon", "têlefon", "zeng", "bigere", "lêxe", "lêde", "گازی", "gazî"] + whatsAppWords
    static let whatsAppWords = ["واتساپ", "واتسئاپ", "وەتساپ", "واتس", "whatsapp", "watsap", "wetsap", "wats"]

    /// Family words. The first entry is said back to the user; the rest are other dialect forms and
    /// the names a family member may have saved the contact under.
    static let relations: [[String]] = [
        ["دایک", "دایە", "دێ", "دیا", "دالگ", "dayik", "dayk", "dê", "diya", "daye", "mum", "mom", "mama", "mother"],
        ["باوک", "باب", "بابە", "باوە", "bav", "bab", "babe", "baba", "dad", "father"],
        ["کوڕ", "کور", "kur", "son"],
        ["کچ", "keç", "kiç", "daughter"],
        ["خوشک", "خویشک", "خوەیشک", "دادە", "xwişk", "xwîşk", "xweh", "dade", "sister"],
        ["برا", "کاک", "bira", "kak", "brother"],
        ["نەوە", "nevî", "grandson", "granddaughter"],
        ["دراوسێ", "جیران", "cîran", "neighbour", "neighbor"],
        ["باپیر", "bapîr", "grandpa", "grandfather"],
        ["داپیر", "نەنە", "dapîr", "nene", "grandma", "grandmother"],
        ["مام", "ئاپ", "apo", "uncle"],
        ["خاڵ", "خاڵۆ", "خال", "xal", "xalo"],
        ["پوور", "پور", "مەت", "met", "metê", "aunt"],
        ["ژن", "خێزان", "jin", "wife"],
        ["مێرد", "mêr", "husband"],
    ]

    /// Spoken digits: Sorani, Kurmanji (both scripts). Index is the digit.
    static let digitWords: [[String]] = [
        ["سفر", "صفر", "sifir", "sifr"], ["یەک", "yek"], ["دوو", "دو", "du", "dû"], ["سێ", "sê"],
        ["چوار", "چار", "çar"], ["پێنج", "pênc"], ["شەش", "şeş"], ["حەوت", "حەفت", "heft"],
        ["هەشت", "heşt"], ["نۆ", "نەه", "neh"],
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
        let spoken = words(text)
        if let forms = relation(in: text) {
            func saved(as forms: [String]) -> [Person] {
                people.filter { p in words(p.name).contains { w in forms.contains { word(w, is: normalize($0)) } } }
            }
            // "کاکەم" prefers the contact saved as «کاکە شێرزاد» over one saved as «برا».
            let said = forms.filter { f in spoken.contains { word($0, is: normalize(f)) } }
            for hits in [saved(as: said), saved(as: forms)] where !hits.isEmpty { return hits }
        }
        let named = people.filter { p in
            words(p.name).contains { n in n.count > 2 && relation(in: n) == nil && spoken.contains { word($0, is: n) } }
        }
        // Prefer people whose whole name was said ("ئازاد ئەحمەد" over every "ئازاد").
        let full = named.filter { p in words(p.name).allSatisfy { n in spoken.contains { word($0, is: n) } } }
        return full.isEmpty ? named : full
    }

    static func isWhatsApp(_ text: String) -> Bool {
        words(text).contains { w in whatsAppWords.contains { w.hasPrefix($0) } }
    }

    /// A phone number said in the sentence, as written digits (٠٧٥٠، 0750) or digit words ("سفر حەوت پێنج…").
    /// shortcut: digit by digit only, not "حەوت سەد و پەنجا"; add tens and hundreds if testers say numbers that way.
    static func number(in text: String) -> String? {
        var digits = ""
        for w in words(text) {
            if w.allSatisfy({ $0.wholeNumberValue != nil }) {
                digits += w.compactMap(\.wholeNumberValue).map(String.init).joined()
            } else if let d = digitWords.firstIndex(where: { $0.contains(w) }) {
                digits += String(d)
            } else if w == "+" || w == "plus" || w == "پلەس" {
                digits += "+"
            }
        }
        return digits.count >= 7 ? digits : nil
    }

    static let yesWords = ["بەڵێ", "بەڵی", "بەلێ", "بەلی", "ئا", "ئەرێ", "ئەڕێ", "ها", "هە", "ئێ", "باشە", "تەواو", "تەمام", "بکە",
                           "erê", "ere", "belê", "beli", "e", "ê", "temam", "baş", "yes", "ok", "okay"]
    static let noWords = ["نەخێر", "نەخیر", "نا", "نە", "نەء", "نەع", "نابێ", "نابێت", "مەکە", "مەکەرە", "بەسە", "واز",
                          "پاشگەزبوومەوە", "هەڵیوەشێنەوە", "بیوەستێنە", "na", "nexêr", "nexer", "ne", "neke", "betal",
                          "no", "cancel", "stop"]

    /// true for yes, false for no or cancel, nil when unclear or silent. Both at once counts as no: never dial on a doubt.
    static func answer(_ text: String) -> Bool? {
        let said = words(text)
        if said.contains(where: noWords.contains) { return false }
        return said.contains(where: yesWords.contains) ? true : nil
    }
}

/// "پەیوەندی بە دایکم بکە" → find Mum in Contacts → ask "پەیوەندی بە دایکم بکەم؟" → on "بەڵێ" open tel:.
@MainActor
final class Calling: ObservableObject {
    @Published var message = ""
    @Published private(set) var pending: Person?
    @Published private(set) var choices: [Person] = []
    private(set) var viaWhatsApp = false
    private var deadline = ContinuousClock.now
    var waiting: Bool { pending != nil || !choices.isEmpty }
    var confirming: Bool { pending != nil }

    func clear() {
        pending = nil
        choices = []
    }

    /// Returns true when the text was a call request or a reply to one.
    /// Silence or an empty transcript cancels; a reply after 60 s is treated as a new request.
    func receive(_ text: String) async -> Bool {
        if waiting, ContinuousClock.now > deadline { clear() }
        if let person = pending {
            clear()
            switch CallMatcher.answer(text) {
            case true?:
                message = "پەیوەندی دەکەم بە \(person.name)"
                dial(person)
            case false?: message = "باشە، پەیوەندی ناکەم."
            case nil: message = "تێنەگەیشتم، پەیوەندی نەکرا."
            }
            return true
        }
        if !choices.isEmpty {
            let picked = CallMatcher.answer(text) == false ? [] : CallMatcher.find(text, in: choices)
            clear()
            if picked.count == 1 { ask(picked[0]) } else { message = "پەیوەندی نەکرا." }
            return true
        }
        guard CallMatcher.isCall(text) else { return false }
        viaWhatsApp = CallMatcher.isWhatsApp(text)
        if let number = CallMatcher.number(in: text) {
            ask(Person(name: number, phone: number))
            return true
        }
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
            deadline = .now + .seconds(60)
            message = "کامیان؟ " + choices.map(\.name).joined(separator: "، ")
        }
        return true
    }

    /// A tap on a family photo: ask «بەڵێ» first, as for a spoken request.
    func confirm(_ person: Person) {
        clear()
        viaWhatsApp = false
        ask(person)
    }

    private func ask(_ person: Person) {
        pending = person
        deadline = .now + .seconds(60)
        message = "پەیوەندی بە \(person.name) بکەم\(viaWhatsApp ? " لە واتساپ" : "")؟"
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
        let digits = String(person.phone.compactMap { $0 == "+" ? "+" : $0.wholeNumberValue.map { Character(String($0)) } })
        #if canImport(UIKit)
        let phone = URL(string: "tel:\(digits)")
        // WhatsApp has no public "start a call" link: open the chat, where the call button is one tap.
        // shortcut: a number starting with 0 is taken as Iraqi (+964); other countries need the + in Contacts.
        let international = digits.hasPrefix("+") ? String(digits.dropFirst()) : digits.hasPrefix("0") ? "964" + digits.dropFirst() : digits
        if viaWhatsApp, let chat = URL(string: "whatsapp://send?phone=\(international)") {
            UIApplication.shared.open(chat) { opened in if !opened, let phone { UIApplication.shared.open(phone) } }
        } else if let phone {
            UIApplication.shared.open(phone)
        }
        #endif
    }
}
