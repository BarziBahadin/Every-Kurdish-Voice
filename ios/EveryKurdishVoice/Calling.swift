import Contacts
import Foundation
#if canImport(UIKit)
import UIKit
#endif

struct Person: Equatable, Codable {
    var name: String
    var phone: String
}

/// A family word, in the same order as `CallMatcher.relations`.
enum Role: String, CaseIterable, Codable {
    case mother, father, son, daughter, sister, brother, grandchild, neighbour,
         grandfather, grandmother, uncle, maternalUncle, aunt, wife, husband

    var forms: [String] { CallMatcher.relations[Self.allCases.firstIndex(of: self)!] }
    /// Sorani label for the setup screen.
    var title: String { forms[0] }

    /// A man has a wife, a woman a husband. No gender set: every role.
    static func choices(for gender: Gender?) -> [Role] {
        allCases.filter { $0 != (gender == .male ? .husband : gender == .female ? .wife : nil) }
    }
}

/// The user's gender, set once at first launch or in Settings. Only changes relation words.
enum Gender: String, Codable { case male, female }

/// Who each family word means, linked once by the family member at setup, so "call my son" never
/// guesses. Kept on the phone only (a protected file, not backed up), never sent anywhere.
struct FamilyBook: Codable, Equatable {
    var roles: [Role: [Person]] = [:]
    /// Called after one «بەڵێ» when the user asks for help (یارمەتی، فریام کەون، hawar …).
    var emergency: Person?
    /// The user's own profile, on the phone only, like the rest of the book.
    var gender: Gender?
    var name: String?

    /// A file, not UserDefaults: names and numbers of family stay out of backups (like History).
    nonisolated static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "family.json")
    }

    static func load(from file: URL = defaultFile) -> FamilyBook {
        if let data = try? Data(contentsOf: file), let book = try? JSONDecoder().decode(FamilyBook.self, from: data) {
            return book
        }
        // Builds before 2026-12-14 kept the book in UserDefaults: move it to the file once.
        let old = UserDefaults.standard
        guard file == defaultFile, let data = old.data(forKey: "familyBook"),
              let book = try? JSONDecoder().decode(FamilyBook.self, from: data) else { return FamilyBook() }
        book.save(to: file)
        old.removeObject(forKey: "familyBook")
        return book
    }

    func save(to file: URL = defaultFile) {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            #if os(iOS)
            // Readable after the first unlock, so calling works with the phone locked.
            try JSONEncoder().encode(self).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try JSONEncoder().encode(self).write(to: file, options: .atomic)
            #endif
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var url = file
            try url.setResourceValues(values)
        } catch {
            print("Family book save failed: \(error)")
        }
    }

    /// Two sons are fine: both are linked, and the user is asked "کامیان؟".
    mutating func link(_ person: Person, as role: Role) {
        if !roles[role, default: []].contains(person) { roles[role, default: []].append(person) }
    }

    /// Phones set up before the profile existed get one short «دەربارەی خۆت» sheet; new phones see it at first launch.
    func asksProfile(setupDone: Bool, asked: Bool) -> Bool { setupDone && gender == nil && !asked }

    /// A spouse linked before the gender changed stays the spouse: moved to the role the new gender shows,
    /// so it is never hidden from the Family list or unreachable by «خێزان» / «هاوسەر».
    mutating func setGender(_ new: Gender?) {
        gender = new
        guard let new else { return }
        let (hidden, shown): (Role, Role) = new == .male ? (.husband, .wife) : (.wife, .husband)
        for person in roles[hidden] ?? [] { link(person, as: shown) }
        roles[hidden] = nil
    }

    mutating func unlink(_ person: Person, from role: Role) {
        roles[role]?.removeAll { $0 == person }
        if roles[role]?.isEmpty == true { roles[role] = nil }
    }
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
        // «خێزان», «هاوسەر», hevser mean "spouse": the user's gender picks wife or husband.
        ["ژن", "خێزان", "هاوسەر", "jin", "hevser", "wife"],
        ["مێرد", "خێزان", "هاوسەر", "mêr", "hevser", "husband"],
    ]

    /// "Help": Sorani, Kurmanji, Badini. Prefixes, so «فریام» and «یارمەتیم» count.
    static let helpWords = ["یارمەتی", "فریا", "هاوار", "هەوار", "هاریکاری", "ئالیکاری", "alîkarî", "alikari",
                            "arîkarî", "hawar", "hewar", "imdat", "ئیمدات"]
    static let emergencyNumber = "112"

    /// Words that mean "help" in general; «یارمەتی دایکم بدەم» ("help mum") is not an emergency.
    static let generalHelpWords = ["یارمەتی", "هاریکاری", "ئالیکاری", "alîkarî", "alikari", "arîkarî"]

    /// A reminder sentence belongs to Reminders, even if it mentions phoning or helping someone.
    static let reminderWords = ["بیرم بخەرەوە", "بیرم بێنەرەوە", "بیرم بهێنەرەوە", "ئاگادارم بکەرەوە", "bîne bîra", "bîra min", "بینە بیرا"]

    static func isReminder(_ text: String) -> Bool {
        let said = words(text).joined(separator: " ")
        return reminderWords.contains { said.contains(normalize($0)) }
    }

    static func isHelp(_ text: String) -> Bool {
        guard !isReminder(text) else { return false }
        let help = words(text).filter { w in helpWords.contains { w.hasPrefix(normalize($0)) } }
        guard !help.isEmpty else { return false }
        let strong = help.contains { w in !generalHelpWords.contains { w.hasPrefix(normalize($0)) } }
        return strong || role(in: text) == nil
    }

    /// «١١٢», "112", «یەک یەک دوو» or «سەد و دوازدە» / "sed û diwanzdeh".
    static func says112(_ text: String) -> Bool {
        let said = words(text).joined(separator: " ")
        return digits(in: text) == emergencyNumber
            || ["سەد و دوازدە", "سەد و دوانزە", "sed û diwanzdeh", "sed u diwanzde", "سەد و دوازدەه"].contains { said.contains($0) }
    }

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

    static func normalize(_ text: String) -> String { KurdishText.letters(text.lowercased()) }

    static func words(_ text: String) -> [String] {
        normalize(text).split { $0.isWhitespace || $0.isPunctuation }.map(String.init)
    }

    /// True when `word` is `root` plus one of the allowed endings, so "برادەر" (the wake word) is not "برا".
    static func word(_ word: String, is root: String) -> Bool {
        word.hasPrefix(root) && endings.contains(String(word.dropFirst(root.count)))
    }

    static func isCall(_ text: String) -> Bool {
        guard !isReminder(text) else { return false }
        let said = words(text).filter { w in callWords.contains { w.hasPrefix(normalize($0)) } }
        // «بانگ» is also the call to prayer («بانگی ئێوارە»): it counts only with a person or number.
        if !said.isEmpty, said.allSatisfy({ $0.hasPrefix("بانگ") }) {
            return role(in: text) != nil || number(in: text) != nil
        }
        return !said.isEmpty
    }

    /// The relation spoken in `text`, as its list of forms.
    static func relation(in text: String) -> [String]? {
        role(in: text)?.forms
    }

    static func role(in text: String, gender: Gender? = nil) -> Role? {
        let spoken = words(text)
        return Role.choices(for: gender).first { r in spoken.contains { w in r.forms.contains { word(w, is: normalize($0)) } } }
    }

    /// Contacts the sentence asks for: a role linked at setup, then a family word in contact names, then a name.
    static func find(_ text: String, in people: [Person], book: FamilyBook = FamilyBook()) -> [Person] {
        let spoken = words(text)
        let role = role(in: text, gender: book.gender)
        if let role, let linked = book.roles[role], !linked.isEmpty { return linked }
        if let forms = role?.forms {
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
        let digits = digits(in: text)
        return digits.count >= 7 ? digits : nil
    }

    static func digits(in text: String) -> String {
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
        return digits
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
    /// Settings switch, off by default: WhatsApp goes online, so the owner decides (2026-12-14).
    static let whatsAppKey = "allowWhatsApp"
    /// The setup screen edits this and calls `book.save()`.
    var book = FamilyBook.load()
    /// Last number handed to the phone, for history and the Mac self-check.
    private(set) var lastDialled: String?
    /// Confirmed with «بەڵێ» but not dialled yet: the app speaks its reply first, then calls `placeCall()`.
    private(set) var outgoing: Person?
    /// Opens a tel: or WhatsApp link and reports whether it opened. The Mac self-check replaces it.
    var opener: (URL, @escaping @MainActor (Bool) -> Void) -> Void = { url, done in
        #if canImport(UIKit)
        UIApplication.shared.open(url) { opened in Task { @MainActor in done(opened) } }
        #else
        Task { @MainActor in done(true) }
        #endif
    }
    private var helpOffered = false
    private var deadline = ContinuousClock.now
    var waiting: Bool { pending != nil || !choices.isEmpty }
    var confirming: Bool { pending != nil }

    func clear() {
        pending = nil
        outgoing = nil  // Cancel, Stop or a newer request drops a call not yet dialled
        choices = []
        helpOffered = false
    }

    /// Every contact with a phone number, for the setup screen's role picker. nil without permission.
    func contacts() async -> [Person]? { await loadContacts() }

    /// Returns true when the text was a call request or a reply to one.
    /// Silence or an empty transcript cancels; a reply after 60 s is treated as a new request.
    func receive(_ text: String) async -> Bool {
        if waiting, ContinuousClock.now > deadline { clear() }
        // "Help me call my son" is a call, not an emergency.
        let namedTarget = CallMatcher.isCall(text) && (CallMatcher.role(in: text) != nil || CallMatcher.number(in: text) != nil)
        if CallMatcher.isHelp(text), CallMatcher.answer(text) != true, !namedTarget {
            askForHelp()
            return true
        }
        if helpOffered, CallMatcher.answer(text) != false, CallMatcher.says112(text) {
            clear()
            message = "پەیوەندی دەکەم بە ١١٢"
            dial(Person(name: "١١٢", phone: CallMatcher.emergencyNumber))
            return true
        }
        if let person = pending {
            clear()
            // "Call 0750…" or "call Ahmed" while asked about Mum is a new request, not a yes to Mum
            // («بکە» is a yes word). A yes is short: «بەڵێ»، «بەڵێ پەیوەندی بکە».
            let newRequest = namedTarget || (CallMatcher.isCall(text) && CallMatcher.words(text).count > 3)
            switch newRequest ? nil : CallMatcher.answer(text) {
            case true?:
                message = "پەیوەندی دەکەم بە \(person.name)"
                dial(person)
                return true
            case false?:
                message = "باشە، پەیوەندی ناکەم."
                return true
            case nil:
                // Not yes or no: drop the question and treat the sentence as a new request.
                // The note is said only if nothing else answers it.
                message = "تێنەگەیشتم، پەیوەندی نەکرا."
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
            }
        } else if !choices.isEmpty {
            let picked = CallMatcher.answer(text) == false ? [] : CallMatcher.find(text, in: choices)
            clear()
            if picked.count == 1 { ask(picked[0]); return true }
            message = "پەیوەندی نەکرا."
            // Only a sentence that is neither a name nor yes/no is routed anew.
            let newRequest = picked.isEmpty && CallMatcher.answer(text) == nil
                && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if !newRequest { return true }
        }
        guard CallMatcher.isCall(text) else { return false }
        viaWhatsApp = UserDefaults.standard.bool(forKey: Self.whatsAppKey) && CallMatcher.isWhatsApp(text)
        if CallMatcher.says112(text) {
            ask(Person(name: "١١٢", phone: CallMatcher.emergencyNumber))
            return true
        }
        if let number = CallMatcher.number(in: text) {
            ask(Person(name: number, phone: number))
            return true
        }
        if let role = CallMatcher.role(in: text, gender: book.gender), let linked = book.roles[role], !linked.isEmpty {
            offer(linked)  // linked at setup: no Contacts permission needed, no guessing
            return true
        }
        guard let people = await loadContacts() else {
            message = "ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان."
            return true
        }
        offer(CallMatcher.find(text, in: people, book: book))
        return true
    }

    private func offer(_ found: [Person]) {
        switch found.count {
        case 0: message = "ئەو کەسەم نەدۆزییەوە."
        case 1: ask(found[0])
        default:
            choices = Array(found.prefix(5))
            deadline = .now + .seconds(60)
            message = "کامیان؟ " + choices.map(\.name).joined(separator: "، ")
        }
    }

    /// One «بەڵێ» calls the emergency contact; «١١٢» calls 112 instead. With no emergency contact, «بەڵێ» calls 112.
    /// Saying «یارمەتی» or tapping the red Help tile.
    func askForHelp() {
        clear()
        viaWhatsApp = false
        helpOffered = true
        let person = book.emergency ?? Person(name: "١١٢", phone: CallMatcher.emergencyNumber)
        pending = person
        deadline = .now + .seconds(60)
        message = book.emergency == nil ? "پەیوەندی بە ١١٢ بکەم؟"
                                         : "پەیوەندی بە \(person.name) بکەم؟ یان بڵێ ١١٢."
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
        outgoing = person
    }

    /// A call already confirmed with «بەڵێ» elsewhere («دووبارە پەیوەندی بکەرەوە»). `placeCall` dials it after the reply.
    func confirmed(_ person: Person) {
        clear()
        viaWhatsApp = false
        message = "پەیوەندی دەکەم بە \(person.name)"
        dial(person)
    }

    /// Western digits and a leading +, without spaces or dashes.
    static func dialable(_ phone: String) -> String {
        String(phone.compactMap { $0 == "+" ? "+" : $0.wholeNumberValue.map { Character(String($0)) } })
    }

    /// With the country code and no +, as WhatsApp links want it.
    /// shortcut: a number starting with one 0 is taken as Iraqi (+964); other countries need + or 00 in Contacts.
    static func international(_ digits: String) -> String {
        if digits.hasPrefix("+") { return String(digits.dropFirst()) }
        if digits.hasPrefix("00") { return String(digits.dropFirst(2)) }
        return digits.hasPrefix("0") ? "964" + digits.dropFirst() : digits
    }

    /// Dials the confirmed call. Called after the reply was spoken, so the call doesn't cut it off.
    /// `failed` gets a reply to say aloud when WhatsApp won't open.
    func placeCall(failed: @escaping @MainActor (String) -> Void = { _ in }) {
        guard let person = outgoing else { return }
        outgoing = nil
        let digits = Self.dialable(person.phone)
        // WhatsApp has no public "start a call" link: open the chat, where the call button is one tap.
        if viaWhatsApp, let chat = URL(string: "whatsapp://send?phone=\(Self.international(digits))") {
            // The user agreed to WhatsApp, not to a phone call: if it won't open, say so and stop.
            opener(chat) { [weak self] opened in
                guard !opened, let self else { return }
                message = "واتساپ نەکرایەوە، پەیوەندی نەکرا."
                failed(message)
            }
        } else if let phone = URL(string: "tel:\(digits)") {
            lastDialled = digits
            opener(phone) { _ in }
        }
    }
}
