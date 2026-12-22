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
    /// The first Latin form is the Kurmanji word.
    func title(kurmanji: Bool) -> String {
        kurmanji ? forms.first { KurdishText.isKurmanji($0) == true }?.capitalized ?? title : title
    }

    /// A man has a wife, a woman a husband. No gender set: every role.
    static func choices(for gender: Gender?) -> [Role] {
        allCases.filter { $0 != (gender == .male ? .husband : gender == .female ? .wife : nil) }
    }
}

/// The user's gender, set once at first launch or in Settings. Only changes relation words.
enum Gender: String, Codable { case male, female }

/// One JSON file about the person: only on this phone, not backed up, readable after the first unlock so the app works
/// with the phone locked. A damaged file is kept beside it as "<name>.damaged-<time>", never overwritten.
struct PrivateFile {
    let url: URL
    /// `notYet`: the file is there but can't be read (phone not unlocked since it started, or a damaged file that wouldn't move).
    enum Content<Value> { case value(Value), none, notYet }

    func read<Value: Decodable>(_ type: Value.Type) -> Content<Value> {
        guard FileManager.default.fileExists(atPath: url.path) else { return .none }
        guard let data = try? Data(contentsOf: url) else { return .notYet }
        do { return .value(try JSONDecoder().decode(type, from: data)) } catch {
            print("\(url.lastPathComponent) is damaged, kept aside: \(error)")
            let aside = url.appendingPathExtension("damaged-\(Int(Date.now.timeIntervalSince1970))")
            return (try? FileManager.default.moveItem(at: url, to: aside)) == nil ? .notYet : .none
        }
    }

    /// False when it isn't on the phone, for example because the phone is full.
    func write(_ value: some Encodable) -> Bool {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            #if os(iOS)
            try JSONEncoder().encode(value).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try JSONEncoder().encode(value).write(to: url, options: .atomic)
            #endif
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var url = url
            try url.setResourceValues(values)
            return true
        } catch {
            print("\(url.lastPathComponent) not saved: \(error)")
            return false
        }
    }

    var damagedCopies: [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: url.deletingLastPathComponent(), includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.lastPathComponent.hasPrefix(url.lastPathComponent + ".damaged-") }
    }

    /// False when a copy is still there.
    func deleteDamagedCopies() -> Bool {
        for copy in damagedCopies { try? FileManager.default.removeItem(at: copy) }
        return damagedCopies.isEmpty
    }

    /// The file and its damaged copies. False when something is still there.
    func delete() -> Bool {
        try? FileManager.default.removeItem(at: url)
        return deleteDamagedCopies() && !FileManager.default.fileExists(atPath: url.path)
    }
}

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

    /// nil when there is a book that can't be read yet: then nothing may overwrite it.
    static func load(from file: URL = defaultFile, old: UserDefaults = .standard) -> FamilyBook? {
        switch PrivateFile(url: file).read(FamilyBook.self) {
        case .value(let book): return book
        case .notYet: return nil
        case .none: break
        }
        // Builds before 2026-12-14 kept the book in UserDefaults: move it to the file once.
        guard let data = old.data(forKey: oldKey), let book = try? JSONDecoder().decode(FamilyBook.self, from: data) else { return FamilyBook() }
        if book.save(to: file) { old.removeObject(forKey: oldKey) }
        return book
    }
    static let oldKey = "familyBook"

    @discardableResult
    func save(to file: URL = defaultFile) -> Bool { PrivateFile(url: file).write(self) }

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

    /// Everyone linked, in family order. Only people someone chose: the app never guesses from Contacts.
    var people: [(role: Role, person: Person)] {
        Role.allCases.flatMap { role in (roles[role] ?? []).map { (role, $0) } }
    }

    /// "Remove all family members": the emergency contact and the person's own profile stay.
    mutating func removeFamily() { roles = [:] }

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
        ["دایک", "دایە", "دەیک", "دێ", "دیا", "دالگ", "dayik", "dayk", "dê", "diya", "daye", "mum", "mom", "mama", "mother"],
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

    static let emergencyNumber = "112"

    /// A reminder sentence belongs to Reminders, even if it mentions phoning or helping someone.
    static let reminderWords = ["بیرم بخەرەوە", "بیرم بێنەرەوە", "بیرم بهێنەرەوە", "ئاگادارم بکەرەوە", "bîne bîra", "bîra min", "بینە بیرا"]

    static func isReminder(_ text: String) -> Bool {
        let said = words(text).joined(separator: " ")
        return reminderWords.contains { said.contains(normalize($0)) }
    }

    // MARK: Help. When in doubt it asks: a wrong question costs a «نەخێر», a missed cry can cost a life.
    // The word lists are written as `loose` leaves them: ر for ڕ, ل for ڵ, one و, Latin e i u without a hat.

    /// Help nouns, as prefixes: Sorani, Kurmanji, Badini.
    private static let helpNouns = ["یارمەتی", "هاوکاری", "هاریکاری", "ئالیکاری", "کۆمەک", "یارمتی", "یامەتی", "یارمەتێ", "ئاریکاری", "alikar", "arikari"]
    private static let cryNouns = ["فریا", "هاوار", "هەوار", "hawar", "hewar", "imdat", "ئیمدات"]
    private static let ambulanceNouns = ["ئیسعاف", "ئەمبولانس", "ambulans"]
    /// "I fell": Sorani, Kurmanji, Badini, Southern Kurdish.
    private static let iFell: Set = ["کەوتوم", "کەوتومە", "کەوتومەتە", "کەوتم", "کەوتمە", "کەفتم", "کەفتوم", "کەفتیم", "کەفتیمە", "کەفتمە",
                                     "کەتم", "کەتیم", "کەتیمە", "کەتمە", "ketim", "ketime"]
    /// "has fallen": counts only for a family member.
    private static let hasFallen: Set = ["کەوتوە", "کەوتوەتە", "کەفتوە", "کەفتیە", "کەتیە", "ketiye"]
    private static let fell: Set = ["کەوت", "کەفت", "کەت", "ket"]
    /// The word before "fell" that makes it something else: late, asleep, on the way, agreed, succeeded, failed an exam.
    private static let notFellBefore: Set = ["دوا", "وەدوا", "پاش", "پیش", "پێش", "رێک", "رێ", "دەر", "سەر", "وەسەر", "لێ", "کار", "بیر", "چاو", "بەر", "درەنگ", "دور", "خۆی",
                                             "re", "der", "ser", "pas", "paş", "pes", "dereng", "lihev", "hev", "xewe"]
    private static let notFellAfter: Set = ["رێ", "خەو", "خەوێ", "بیر", "دوای", "re", "xewe", "xew", "evine", "esqa", "eşqa", "pey", "bira", "hundir"]
    /// "do it", said to someone: always a cry for help after a help noun.
    private static let doIt: Set = ["بدە", "بدەن", "بکە", "بکەن", "کەون", "کەوە", "کەون", "بکەون", "بکەوە", "بکەڤن", "بنێرە", "بنێرن", "بخوازە", "بخوازن", "بینە", "بینن",
                                    "bike", "bikin", "bide", "bidin", "bisine", "bişine", "bişinin", "were", "werin"]
    private static let need: Set = ["پێویستم", "پێویستمان", "پێویستە", "دەوێت", "دەوێ", "ئەوێ", "دەمەوێت", "دەمەوێ", "لازم", "لازمە", "دڤێت", "دخوازم", "دخازم",
                                    "lazim", "pewist", "hewce", "hewceyi", "dixwazim", "dive", "پێدڤی", "پێدڤیە", "pedivi", "hewcedariya", "pewistiya", "pewisti"]
    private static let refuse: Set = ["مەدە", "مەدەن", "نەدە", "مەکە", "مەکەن", "نەکە", "نەکەن", "مەکەون", "مەکەوە", "نییە", "نیە", "ناوێت", "ناوێ", "نەڤێت", "ناڤێت",
                                      "ناخوازم", "ناخازم", "نادات", "نادەن", "ناکات", "ناکەن", "ناکەت", "نەدا", "نەکرد", "نەکر", "neda", "nekir", "neke", "nekin", "nede", "nedin", "naxwazim", "nine", "nake", "nakin", "nave"]
    /// Someone helps, helped or shouted: a story, not a cry.
    private static let told: Set = ["دا", "دام", "داین", "دایان", "داوە", "دەدات", "دەدا", "دەدەن", "دەدەم", "ئەدەم", "بدەم", "بدەین", "دەدەین",
                                    "کرد", "کردم", "کردین", "کردیان", "کردوە", "دەکات", "دەکا", "دەکەن", "دەکەم", "دەکرد", "بکەم",
                                    "کر", "کرن", "دکەت", "دکەن", "دکەم", "kir", "kirin", "dike", "dikin", "dikim", "bikim", "da", "dan",
                                    "کەوتم", "کەوتین", "ناکەوم", "ناکەوین", "نەکەوتم", "نەکەوتین", "دەکەوم", "دەکەوین", "بکەوم", "بکەوین",
                                    "هات", "هاتن", "بینی", "بینیم", "رۆیشت", "رۆی", "کار", "بو", "bu", "hat", "hatin", "dit", "cu", "çu", "kar", "dixebite"]
    /// Only these end a story about helping someone the app doesn't know: «یارمەتی پیاوەکەم دا».
    private static let gave: Set = ["دا", "دەدات", "دەدەن", "دەکات", "دەکەن", "dike", "dikin", "داوە", "دەدەم", "بدەم", "ئەدەم", "کر", "دکەم", "بکەم", "kir", "dikim", "bikim",
                                    "کەوتم", "کەوتین", "نەکەوتم", "نەکەوتین", "ناکەوم", "بکەوم", "دەکەوم"]
    private static let longAgo: Set = ["دوێنێ", "دوێکە", "دوهی", "پێرێ", "پار", "پێرار", "کاتێک", "رابردو", "پێشو", "جارێک", "رۆژەی",
                                       "duh", "duhi", "do", "per", "par", "gava", "dema", "care", "carek"]
    private static let thanks: Set = ["سوپاس", "سوپاست", "دەستخۆش", "سپاس", "spas"]
    private static let you: Set = ["تۆ", "تە", "هەوە", "ئێوە", "te", "we"]
    private static let linking: Set = ["من", "مە", "خۆ", "بۆ", "زۆر", "زو", "min", "me", "xwe", "ji", "re", "bo", "zu"]

    // MARK: When in doubt, ask (owner, 2026-12-22): a needless question costs one tap, a missed cry can cost a life.
    // `judge` finds the cry. Only `clearlyOther` may take it back, and only with proof of another meaning.

    /// Danger, pain, illness, a failing body, being alone or trapped. One such word and Help always asks.
    private static let danger = [
        "ئاگر", "سوتا", "سوتێ", "دەسوت", "دسۆژ", "دزێ", "دزەک", "دزەکە", "هێرش", "لافاو", "روخا", "غاز", "کارەبا", "مار", "گیر", "داخرا", "ون",
        "هەناس", "بێهن", "خنکا", "دەخنک", "خەندق", "دخەندق", "مردن", "مرم", "مرین", "دەمر", "دمر", "بمر", "نەمر", "کوشت", "دەترس", "ترسا",
        "ئازارم", "ئازاری", "ئازار", "ژان", "دێش", "ئێش", "دئێش", "نەخۆش", "نەساخ", "خوێن", "خوین", "برین", "شکا", "شکەست", "جەلتە", "سەکتە", "هۆش", "بێهۆش", "فشار", "شەکر",
        "دلم", "دلی", "دلێ", "سنگ", "سینگ", "سەرم", "سەری", "پشتم", "سکم", "قاچم", "پێم", "چاوم", "دەستم", "سر", "گێژ", "کەوت", "کەفت", "کەتم", "کەتی", "راکشا", "ناجول", "بجول",
        "ناتوان", "نەشێم", "نەشیم", "نکارم", "نیکارم", "لێرە", "ڤێرە", "تەنیا", "نەوەش", "گنۆ", "خراو",
        "agir", "sewit", "şewit", "dişewit", "bişewit", "dizek", "erisi", "êriş", "eris", "lehi", "gaz", "mar", "asi", "ase", "girti",
        "nefes", "behn", "xeniq", "fetis", "bifetis", "dimir", "bimir", "mir", "kust", "kuşt", "ditirs", "tirs",
        "es", "eş", "dies", "dieş", "nexwes", "nexweş", "xwin", "birin", "sikest", "şikest", "kriz", "qriz", "hise", "hişe", "bihus",
        "dil", "sing", "sere", "piste", "pişte", "linge", "deste", "geji", "gej", "ket", "bikev", "erde", "nikar", "nikan", "vir", "bitene", "tene", "tune",
    ]
    /// Help was given or sent, in more words than `gave`: only proof next to a named giver.
    private static let given = gave.union(["بدەین", "بکەین", "کرد", "کردوە", "نارد", "هنارت", "dide", "didin", "da", "daye", "kiriye", "şand"])
    /// The person speaks of themselves or their own: then it is not talk about others.
    private static let mine: Set = ["من", "مە", "ئەز", "خۆم", "min", "me", "ez", "xwe"]

    private static func inDanger(_ said: [String]) -> Bool {
        said.contains { w in !w.hasPrefix("خوێند") && w != "ئازاردا" && danger.contains { $0.count > 2 ? w.hasPrefix($0) : w == $0 } }  // studying, "in March"
    }

    /// Only housework or lessons: "help me with the cooking". Not a place: «لە چێشتخانە» and "at work" can be where someone needs help.
    private static let chores = ["چێشت", "لێنان", "وانە", "دەرس", "نوسین", "خوێندن", "پاککردن", "پاقژکرن", "ders", "cekirin", "çekirin", "paqijkirin"]
    private static let aroundChores: Set = ["لە", "د", "دا", "di", "de", "تکایە", "ژ", "کەرەما", "kerema", "dikari", "tu", "دەتوانیت", "دەتوانی", "ماڵ", "مال", "مالێ", "مالەوە", "مالدا", "male"]

    /// Nothing in the sentence but the request and a chore: "di karê malê de alîkariya min bike".
    private static func helpWithChores(_ said: [String]) -> Bool {
        func chore(_ i: Int) -> Bool {
            chores.contains(where: said[i].hasPrefix) && !said[i].hasPrefix("چێشتخان")
                || ["کاری", "کارێ", "کارەکانی", "kare", "karen"].contains(said[i]) && i + 1 < said.count && ["مال", "male"].contains(where: said[i + 1].hasPrefix)
        }
        return said.indices.contains(where: chore) && said.indices.allSatisfy { i in
            chore(i) || aroundChores.contains(said[i]) || linking.contains(said[i]) || doIt.contains(said[i]) || helpNouns.contains(where: said[i].hasPrefix)
        }
    }

    /// Proof that the help word at `i` means something else: a chore, an idiom, a helper, or help given to someone else.
    private static func clearlyOther(_ said: [String], _ raw: [String], at i: Int) -> Bool {
        if helpWithChores(said) { return true }
        if said[..<i].last == "deste", said[(i + 1)...].first == "direji" { return true }  // "she lent me a helping hand"
        guard !inDanger(said.enumerated().filter { $0.offset != i }.map(\.element)) else { return false }
        let word = said[i], before = said[..<i], after = said[(i + 1)...]
        if fell.contains(word) || hasFallen.contains(word) || iFell.contains(word) {
            let worried = after.prefix(3).contains { w in ["fikar", "xem", "guman", "فکر", "خەم", "گومان"].contains(where: w.hasPrefix) }
            let pity = before.last == "ber" || before.suffix(2).elementsEqual(["ber", "te"])  // "ez li ber te ketim"
            return worried || pity || ["reya", "رێیا", "رێکا"].contains(after.first ?? "")
                || before.last == "دەست" && !iFell.contains(word)  // «دەستی کەوتووە»: got something
        }
        let own = said.indices.contains { mine.contains(said[$0]) || role(in: raw[$0]) != nil }
        // "We will help the villagers", "we should help the poor", "they had asked for help".
        if before.count > 1, ["em", "ez", "ئەم", "ئەز"].contains(said[i - 2]), ["e", "دێ"].contains(said[i - 1]), after.count > 1 { return true }
        if !own, before.contains("پێویستە"), after.count > 1, ["بدەین", "بکەین"].contains(said.last ?? "") { return true }
        if before.last == "داوای", after.contains(where: { $0.hasPrefix("کردبو") }) { return true }
        let helping = helpNouns.contains(where: word.hasPrefix)
        guard helping || cryNouns.contains(where: word.hasPrefix), said.count > 2,
              !said.contains(where: { need.contains($0) || doIt.contains($0) || misheardDo($0) || $0.hasPrefix("پێویستی") }),
              !word.hasSuffix("م"), !word.hasSuffix("مان") else { return false }
        let isTalk = ["e", "ye", "in", "ne", "bu", "bun", "بو", "بون", "باشە", "باشترە"].contains(said.last ?? "")
        // Other words made from it: a helper, helping people, an assistant.
        if word.contains("یەکان") { return true }
        if ["یارمەتیدەر", "یارمەتیدان"].contains(where: word.hasPrefix), !own { return true }
        if helping, ["alikar", "alikare", "alikaren"].contains(word), isTalk, !own { return true }
        // Help that someone gave: the giver is named before it, the verb ends the sentence.
        let polite: Set = ["تکایە", "برادەر", "خێرا", "زو", "ئای", "ئەی", "تۆ", "خوا", "lawo", "zu", "ox", "ji", "kerema", "کەرەما", "ژ"]
        let giver = before.contains { !polite.contains($0) }
        if helping, giver, !own, after.dropFirst().prefix(4).contains(where: given.contains) || said.last.map(given.contains) == true { return true }
        // "Helping the villagers is good": in Kurmanji and Badini the next word says whose help.
        if helping, word.hasSuffix("iya") || word.hasSuffix("ریا"), isTalk, after.count > 2, !after.contains(where: mine.contains) { return true }
        // One word in long speech about others.
        let first = own || said.contains { w in w.count > 3 && w.hasSuffix("م") && !["بەلام", "سێیەم", "سیستەم", "بەرهەم", "سەردەم"].contains(w) }
        return !first && i > 1 && said.count > 14
    }

    static func loose(_ word: String) -> String {
        [("ڕ", "ر"), ("ڵ", "ل"), ("وو", "و"), ("ê", "e"), ("î", "i"), ("û", "u")]
            .reduce(word) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    private enum Help: Comparable { case none, likely, clear }

    static func isHelp(_ text: String) -> Bool { help(in: text) != .none }

    /// While the Help question is open, anything that may be another cry keeps it open: also a word of danger alone.
    static func isCry(_ text: String) -> Bool {
        guard !isReminder(text) else { return false }
        let raw = words(text), said = raw.map(loose)
        return inDanger(said) || said.indices.contains { judge(said, raw, at: $0) != .none }
    }

    /// Help that opens the Help question. "Help me call my son" is a call to the son instead.
    static func asksForHelp(_ text: String) -> Bool { isHelp(text) && !helpToCall(text) }

    /// Said again while the Help question is open, it calls: so only words that can't be ordinary talk.
    static func isClearHelp(_ text: String) -> Bool {
        let said = words(text).map(loose)
        let reported = reported.union(["وتم", "گوتم"])
        return help(in: text) == .clear && !said.contains { refuse.contains($0) || reported.contains($0) } && !words(text).contains(where: noWords.contains)
    }

    private static func help(in text: String) -> Help {
        guard !isReminder(text) else { return .none }
        let raw = words(text), said = raw.map(loose)
        return said.indices.map { i in
            let found = judge(said, raw, at: i)
            return found != .none && clearlyOther(said, raw, at: i) ? .none : found
        }.max() ?? .none
    }

    /// What the word at `i` says about help, judged by the words around it.
    private static func judge(_ said: [String], _ raw: [String], at i: Int) -> Help {
        let word = said[i], before = said[..<i], after = said[(i + 1)...]
        func starts(_ nouns: [String]) -> Bool { nouns.contains(where: word.hasPrefix) }
        func family(_ range: Range<Int>) -> Bool { range.contains { role(in: raw[$0]) != nil } }
        let past = before.contains(where: longAgo.contains)
            || (before.contains { ["پێش", "beri", "بەری"].contains($0) }
                && before.contains { w in ["رۆژ", "هەفتە", "مانگ", "سال", "roj", "hefte", "meh", "sal"].contains(where: w.hasPrefix) })

        // Fallen, or can't get up or breathe.
        if iFell.contains(word) || hasFallen.contains(word) || fell.contains(word) {
            let exam = before.last.map { $0.hasPrefix("تاقیکردنەو") || $0.hasPrefix("ئیمتیحان") || $0.hasPrefix("imtihan") } ?? false
            let caught = before.contains { ["فریا", "فریای"].contains($0) } && before.allSatisfy { !doIt.contains($0) }  // "I caught the bus"
            if past || exam || caught || before.last.map(notFellBefore.contains) == true || after.first.map(notFellAfter.contains) == true
                || after.prefix(2).contains(where: { $0.hasPrefix("دوای") }) { return .none }
            if iFell.contains(word) {  // "ez ketim malê" is also "I went into the house"
                let down = after.first.map { w in ["erd", "ئەرد", "خوار", "زەوی"].contains(where: w.hasPrefix) } ?? true
                return down && said.count <= 4 ? .clear : .likely
            }
            let ill = before.last.map { $0.hasPrefix("نەخۆش") || $0.hasPrefix("nexwes") || $0.hasPrefix("nexweş") } ?? false
            let seen = before.contains { $0.hasPrefix("چاو") }  // "I saw Mum"
            return !ill && !seen && family(0..<i) && (hasFallen.contains(word) || after.isEmpty) ? .likely : .none
        }
        if ["ناتوانم", "ناتانم", "نەشێم", "نەشیم", "نکارم", "نیکارم", "nikarim", "nikanim"].contains(word) {
            let early = said.contains { ["زو", "zu"].contains($0) || $0.hasPrefix("بەیانی") || $0.hasPrefix("سبە") || $0.hasPrefix("sibe") }
            let body = after.prefix(3).contains { w in ["هەستم", "هەلسم", "رابم", "rabim", "هەناس", "بێهن", "nefes", "behn"].contains(where: w.hasPrefix) }
            return body && !early ? .clear : .none
        }

        // «ڕزگارم بکەن», "min xilas bikin", «بە هانامەوە وەرن».
        if starts(["رزگار", "خەلاس", "rizgar", "xilas"]) {
            let me: Set = ["من", "مە", "min", "me"]
            let us = word.hasSuffix("م") || word.hasSuffix("مان") || before.last.map(me.contains) == true || after.first.map(me.contains) == true
            let work = before.contains { $0.hasPrefix("kar") || $0.hasPrefix("کار") }  // "finish my work"
            return us && !work && after.prefix(2).contains(where: { doIt.contains($0) || misheardDo($0) || ["کە", "کەن", "ke", "kin"].contains($0) }) ? .clear : .none
        }
        if word.hasPrefix("هانا") { return after.prefix(2).contains { w in ["وەر", "بێن", "were"].contains(where: w.hasPrefix) } ? .clear : .none }

        let ambulance = starts(ambulanceNouns), helping = starts(helpNouns)
        guard ambulance || helping || starts(cryNouns) else { return .none }
        // "Show the emergency numbers" is a command.
        if before.last.map({ w in ["ژمار", "نمرە", "hejmar", "nimre"].contains(where: w.hasPrefix) }) == true { return .none }
        let rest = after.indices.filter { j in
            !linking.contains(said[j]) && !family(j..<(j + 1)) && !(ambulance && callWords.contains { raw[j].hasPrefix(normalize($0)) })
        }.map { said[$0] }
        let verb = rest.first ?? ""
        let needed = said.contains(where: need.contains)
        let toMe = word.hasSuffix("م") || word.hasSuffix("مان") || after.first.map { ["من", "مە", "min", "me"].contains($0) } == true
        if doIt.contains(verb) {
            let shouting = !helping && !ambulance && !word.hasPrefix("فریا")  // «هاوار بکە» also means "shout"
            return !shouting && (toMe || ambulance || after.first == verb) ? .clear : .likely
        }
        if ["داوای", "daxwaza"].contains(before.last), ["دەکەم", "ئەکەم", "دکەم", "dikim"].contains(verb) { return .likely }
        // «یارمەتی پیاوەکەم دا» is a story, «یارمەتی باوکم سەکتەی دا» is not.
        if refuse.contains(verb) || told.contains(verb) || (rest.count == 2 && gave.contains(rest[1]) && !inDanger([verb])) { return .none }
        if verb == "ne", rest.count > 1, need.contains(rest[1]) { return .none }
        if need.contains(verb) || verb == "پێویست", rest.count > 1, refuse.contains(rest[1]) { return .none }
        // "I don't want your help", "no need to help me", "ne hewce ye".
        if before.contains(where: { ["نامەوێت", "نامەوێ", "ناخوازم", "ناخازم", "ناکات", "naxwazim"].contains($0) }) { return .none }
        if before.indices.dropLast().contains(where: { said[$0] == "ne" && need.contains(said[$0 + 1]) }) { return .none }
        // Your help: only when it is needed.
        let yours = helping && (word.hasSuffix("یت") || word.hasSuffix("یتان") || after.first.map(you.contains) == true)
        if yours, !needed || ["دەوێت", "دەوێ", "ئەوێ"].contains(verb) { return .none }
        if said.contains(where: thanks.contains) || (past && !rest.isEmpty) { return .none }
        if ["بدات", "بکات", "بکەت"].contains(verb), said.contains(where: { ["خوا", "خودا", "خودێ", "xwede"].contains($0) }) { return .none }
        // «ئیسعافەکە لەوێ وەستاوە»: talk about one.
        if ambulance, !needed, rest.last.map(told.contains) == true { return .none }
        if ambulance, !needed, word.contains("ەکە") || word.contains("ێک"), !rest.isEmpty { return .none }
        let mine = toMe || said.contains { ["پێویستم", "دەمەوێت", "دەمەوێ", "لازم", "لازمە", "دخوازم", "دخازم", "lazim", "dixwazim", "من", "min"].contains($0) }
        return (rest.isEmpty && said.count <= 3 && !family(0..<said.count)) || (needed && mine && said.count <= 5) ? .clear : .likely
    }

    /// A call to someone named in a cry: «یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم». «دایکم کەوتووە زەنگ بۆ ئیسعاف بدە» names no one to call.
    private static func helpToCall(_ text: String) -> Bool {
        let raw = words(text)
        if isCall(text), callsHawar(raw) { return true }
        guard isCall(text), !raw.contains(where: { w in ambulanceNouns.contains(where: loose(w).hasPrefix) }) else { return false }
        if number(in: text) != nil || says112(text) { return true }
        func calls(_ i: Int) -> Bool { i >= 0 && callWords.contains { raw[i].hasPrefix(normalize($0)) } }
        return raw.indices.contains { i in
            guard i > 0, role(in: raw[i]) != nil else { return false }
            return calls(i - 1) || ["بە", "بۆ", "ب", "bi", "bo"].contains(raw[i - 1]) || calls(i - 2)
        }
    }

    /// «پەیوەندی بە هاوار بکە»: Hawar is also a name. Only a plain "call Hawar" and nothing else; `Calling` asks about Help when
    /// the phone knows no Hawar.
    private static func callsHawar(_ raw: [String]) -> Bool {
        let to: Set = ["بە", "بۆ", "ب", "bi", "bo", "کاک", "kak"]
        guard let i = raw.firstIndex(where: { ["هاوار", "hawar"].contains(loose($0)) }), i > 0 else { return false }
        func calls(_ w: String) -> Bool { callWords.contains { w.hasPrefix(normalize($0)) } }
        return (to.contains(raw[i - 1]) || calls(raw[i - 1]))
            && raw.indices.allSatisfy { $0 == i || to.contains(raw[$0]) || calls(raw[$0]) || doIt.contains(loose(raw[$0])) }
    }

    /// «١١٢», "112", «یەک یەک دوو» or «سەد و دوازدە» / "sed û diwanzdeh".
    static func says112(_ text: String) -> Bool {
        let said = words(text).joined(separator: " ")
        return digits(in: text) == emergencyNumber
            || ["سەد و دوازدە", "سەد و دوانزە", "sed û diwanzdeh", "sed u diwanzde", "سەد و دوازدەه"].contains { said.contains($0) }
    }

    /// Nothing but 112, alone or with a yes: "one bread, one yoghurt, two milk" holds the same digits.
    static func isOnly112(_ text: String) -> Bool {
        let parts: Set = ["و", "û", "u", "سەد", "دوازدە", "دوازدەه", "دوانزە", "sed", "diwanzdeh", "diwanzde"]
        return says112(text) && words(text).allSatisfy { w in
            parts.contains(w) || !digits(in: w).isEmpty || yesWords.contains(w) || withYes.contains(w) || callWords.contains { w.hasPrefix(normalize($0)) }
        }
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

    // MARK: A call needs a call word and a request: a verb said to the app, or a person who is addressed («بە دایکم»).
    // The lists are written as `loose` leaves them.

    private static let callNow: Set = ["بکە", "بکەن", "بدە", "بدەن", "لێبدە", "لێبدەن", "لێدە", "لێدەن", "bike", "bikin", "bide", "lexe", "lexin", "lebide", "lede", "bigere", "vexe"]
    /// «پەیوەندی بکەرەوە» is "call back", «واتساپ بکەرەوە» is "open".
    private static let openOrCallBack: Set = ["بکەرەوە", "بکەوە", "بکەنەوە", "ڤەکە", "veke", "vekin"]
    private static let iCall: Set = ["بکەم", "بکەین", "لێبدەم", "bikim", "lexim"]
    private static let youCall: Set = ["بکەیت", "بکەی", "لێبدەیت", "biki", "lexi"]
    private static let want: Set = ["دەمەوێت", "دەمەوێ", "ئەمەوێ", "ئەمەوێت", "پێویستە", "دەبێت", "دخوازم", "دخازم", "دڤێت", "dixwazim", "dive"]
    private static let can = ["دەتوانی", "ئەتوانی", "دەکرێ", "دشێی", "dikari", "dikare"]
    private static let toWhom: Set = ["بە", "بۆ", "بو", "لە", "ب", "ل", "ژ", "bi", "bo", "li", "ji"]
    private static let reported: Set = ["وتی", "گوتی", "گۆتی", "گۆت", "وتیان", "دەلێت", "دەلێ", "got", "gotin", "dibeje", "دبێژیت"]
    private static let being: Set = ["هەیە", "نیە", "نییە", "باشە", "heye", "nine", "tune"]

    static func isCall(_ text: String) -> Bool {
        guard !isReminder(text) else { return false }
        let raw = words(text), said = raw.map(loose), numbered = number(in: text) != nil || says112(text)
        return raw.indices.contains { calls(raw, said, at: $0, numbered: numbered) }
    }

    /// «پکە», "bke", "bika": «بکە» with a wrong letter. Not «مەکە» or "dike".
    private static func misheardDo(_ word: String) -> Bool {
        (2...4).contains(word.count) && ["ب", "پ", "b"].contains(where: word.hasPrefix) && word.dropFirst().prefix(2).contains { $0 == "ک" || $0 == "k" }
            && !told.contains(word) && !iCall.contains(word) && !youCall.contains(word)
    }

    /// Whether the call word at `i` asks for a call.
    private static func calls(_ raw: [String], _ said: [String], at i: Int, numbered: Bool) -> Bool {
        let word = said[i], before = said[..<i], after = said[(i + 1)...]
        guard callWords.contains(where: { raw[i].hasPrefix(normalize($0)) }), !before.contains(where: reported.contains) else { return false }
        let app = whatsAppWords.contains(where: raw[i].hasPrefix), relation = word.hasPrefix("پەیوەندی")
        // The phone or the bell as a thing, "relations", "related", "rich", "zip".
        if !app, word.contains("ەکە") || word.contains("کان") || word.contains("دار") || word.hasPrefix("zengi") && word != "zengi" || word.hasPrefix("zengil") { return false }
        if ["telefona", "تەلەفۆنا"].contains(word), after.first.map({ ["min", "me", "xwe", "te", "من", "مە", "خۆ", "تە"].contains($0) }) == true { return false }
        if said.contains(where: { w in ["شەحن", "شارژ", "şarj"].contains(where: w.hasPrefix) }) { return false }

        let person = numbered || raw.indices.contains { j in
            j != i && j > 0 && role(in: raw[j]) != nil && (toWhom.contains(said[j - 1]) || j == i + 1 && !relation && !app)
        }
        // Hit, search and walk are also "ring"; «بانگ» is also the call to prayer.
        if ["bigere", "lexe", "lede"].contains(where: word.hasPrefix) { return person }
        if word.hasPrefix("بانگ"), !person { return false }

        // The verb belongs to the call word: close behind it.
        let near = numbered ? after : after.prefix(6)
        let asks = near.indices.contains { k in
            let verb = said[k]
            if callNow.contains(verb) || misheardDo(verb) { return !["پیشان", "پیشانم", "نیشان", "نیشانم", "nişan", "nisan"].contains(said[k - 1]) }
            if openOrCallBack.contains(verb) { return !app && (person || !word.hasPrefix("تەلەف") && !word.hasPrefix("telef")) }
            if iCall.contains(verb) { return person || said.contains(where: want.contains) }
            return youCall.contains(verb) && said.contains { w in can.contains(where: w.hasPrefix) }
        }
        if app {
            let someone = raw.indices.dropLast(2).contains { j in ["بۆ", "بو", "بە", "bo"].contains(said[j]) && !linking.contains(said[j + 1]) && callNow.contains(said[j + 2]) }
            return asks && (person || someone)
        }
        if asks { return true }
        // The verb was misheard or not said: only a short "call word, to someone", and nothing that tells a story.
        guard numbered || said.count <= 10, !before.contains(where: longAgo.contains),
              !(before + after.prefix(4)).contains(where: { told.contains($0) || refuse.contains($0) || being.contains($0) }) else { return false }
        if person { return !near.contains(where: openOrCallBack.contains) }
        return i <= 1 && (2...3).contains(after.count) && after.first.map { ["بە", "بۆ", "ب", "bo"].contains($0) } == true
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

    static let yesWords = ["بەڵێ", "بەڵی", "بەلێ", "بەلی", "ئا", "ئەرێ", "ئەڕێ", "ها", "هە", "ئێ", "باشە", "تەواو", "تەمام",
                           "erê", "ere", "belê", "beli", "ê", "temam", "baş", "yes", "ok", "okay"]
    static let noWords = ["نەخێر", "نەخیر", "نا", "نەء", "نەع", "نابێ", "نابێت", "مەکە", "مەکەرە", "بەسە", "واز", "نامەوێت", "نامەوێ",
                          "پاشگەزبوومەوە", "هەڵیوەشێنەوە", "بیوەستێنە", "na", "nexêr", "nexer", "neke", "betal", "naxwazim",
                          "no", "cancel", "stop"]
    /// The two answer buttons, in words `answer` understands.
    static func yesNo(kurmanji: Bool) -> [String] { kurmanji ? ["Erê", "Na"] : ["بەڵێ", "نەخێر"] }
    /// What may follow a yes. Anything else is talk that happens to start with «باشە» or «ئەرێ».
    private static let withYes: Set = ["بکە", "بیکە", "بکەن", "بیکەن", "bike", "bikin", "e", "ە", "بە", "بۆ", "بۆی", "ب", "پێوە", "پێی", "لێ", "لێبدە", "لێدە", "بدە",
                                       "lê", "jê", "re", "wî", "wê", "bi", "bide", "تکایە", "kerema", "ji", "xwe", "زوو", "خێرا", "zû", "ئێستا", "نوکە", "niha", "دەی", "de",
                                       "دایبنێ", "دابنێ", "دانێ", "بیسڕەوە", "بسڕەوە", "بینێرە", "بنێرە", "deyne", "bişîne", "ڕاستە", "وایە", "rast", "دەمەوێت", "dixwazim", "دخوازم"]

    /// true for yes, false for no or cancel, nil when unclear or silent. Both at once counts as no: never dial on a doubt.
    /// A yes is short, starts with a yes word and holds nothing that isn't part of saying yes.
    static func answer(_ text: String) -> Bool? {
        let said = words(text)
        guard let first = said.first else { return nil }
        // «نە» / "ne" is a no only by itself: "ne baş im" is "I am not well".
        if said.allSatisfy({ ["نە", "ne"].contains($0) }) || noWords.contains(first) { return false }
        guard said.count <= 4 else { return nil }
        if said.contains(where: noWords.contains) { return false }
        let laughing = said.count > 1 && said.allSatisfy { ["ها", "هە"].contains($0) }
        let agrees = said.allSatisfy { w in yesWords.contains(w) || withYes.contains(w) || callWords.contains { w.hasPrefix(normalize($0)) } }
        return yesWords.contains(first) && agrees && !laughing ? true : nil
    }

    /// Like `answer`, but the name of the person asked about may be said too: «بەڵێ دایکم».
    static func answer(_ text: String, naming person: Person) -> Bool? {
        let name = words(person.name)
        return answer(words(text).filter { !name.contains($0) }.joined(separator: " "))
    }
}

/// Runs work that can overlap. nil when newer work was started meanwhile, so an old result never replaces a new one.
@MainActor
final class Newest {
    private var latest = 0
    func run<T>(_ work: () async -> T) async -> T? {
        latest += 1
        let mine = latest
        let result = await work()
        return mine == latest ? result : nil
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
    /// nil without permission. The Mac tests replace it.
    var loadContacts: () async -> [Person]? = { await Calling.phoneContacts() }
    var contactsNeverAsked: () -> Bool = { CNContactStore.authorizationStatus(for: .contacts) == .notDetermined }
    private let file: URL
    private let old: UserDefaults
    private var loadedBook: FamilyBook?
    /// Empty while the file can't be read yet; every use tries again. Change it with `save(_:)`.
    var book: FamilyBook {
        get {
            if loadedBook == nil { loadedBook = FamilyBook.load(from: file, old: old) }
            return loadedBook ?? FamilyBook()
        }
        set { loadedBook = newValue }
    }
    /// The damaged family file that was kept aside: the setup screen tells the family.
    var hasDamagedBook: Bool { !PrivateFile(url: file).damagedCopies.isEmpty }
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
    /// Same check as `VoiceCommands.Device.unlocked`: iOS opens no call from a locked phone. The Mac self-check replaces it.
    var unlocked: () -> Bool = {
        #if canImport(UIKit)
        UIApplication.shared.applicationState == .active
        #else
        true
        #endif
    }
    var now: () -> ContinuousClock.Instant = { .now }
    var interfaceIsKurmanji: () -> Bool = { KurdishText.interfaceIsKurmanji }
    /// Texts are Kurmanji for a Kurmanji sentence or interface. Not yet checked by a native speaker.
    private var kurmanji = false
    private func say(_ sorani: String, _ kurmanji: String) -> String { self.kurmanji ? kurmanji : sorani }
    /// The yes and no buttons.
    var answers: [String] { CallMatcher.yesNo(kurmanji: kurmanji) }
    private var ambulance: Person { Person(name: say("١١٢", "112"), phone: CallMatcher.emergencyNumber) }
    private var helpOffered = false
    /// A Help sentence was heard for the open Help question, and the recording it came from.
    private var helpHeard = false
    private var helpRecording: String?
    private var question = ""
    private var deadline = ContinuousClock.now
    var waiting: Bool { pending != nil || !choices.isEmpty }
    var confirming: Bool { pending != nil }
    /// The question still takes a yes: `receive` drops it after 60 s.
    var awaitingYes: Bool { confirming && now() <= deadline }
    var askingHelp: Bool { helpOffered }
    /// A question nobody answered in its 60 s makes room for a tapped reminder.
    func dropExpired() {
        guard waiting, now() > deadline else { return }
        clear()
        message = ""
    }

    init(file: URL = FamilyBook.defaultFile, old: UserDefaults = .standard) {
        self.file = file
        self.old = old
    }

    /// False, with the old book kept, when it can't be saved.
    func save(_ new: FamilyBook) -> Bool {
        _ = book  // a book that can't be read yet must not be overwritten
        guard loadedBook != nil, new.save(to: file) else { return false }
        objectWillChange.send()
        loadedBook = new
        return true
    }

    func deleteDamagedBook() -> Bool {
        objectWillChange.send()
        return PrivateFile(url: file).deleteDamagedCopies()
    }

    /// Family, emergency contact, profile, damaged copies and the last number called. False when a file is still there.
    func deleteAll() -> Bool {
        objectWillChange.send()
        clear()
        message = ""
        lastDialled = nil
        loadedBook = FamilyBook()
        old.removeObject(forKey: FamilyBook.oldKey)
        return PrivateFile(url: file).delete()
    }

    func clear() {
        pending = nil
        outgoing = nil  // Cancel, Stop or a newer request drops a call not yet dialled
        choices = []
        helpOffered = false
        helpHeard = false
    }

    /// Every contact with a phone number, for the setup screen's role picker. nil without permission.
    func contacts() async -> [Person]? { await loadContacts() }

    /// Returns true when the text was a call request or a reply to one. Final text only, never a draft.
    /// Silence or an empty transcript cancels; a reply after 60 s is treated as a new request.
    /// `recording` names the audio the text came from: one recording heard twice is not Help said twice.
    func receive(_ text: String, recording: String? = nil) async -> Bool {
        outgoing = nil  // a newer sentence drops a confirmed call that wasn't dialled yet
        if interfaceIsKurmanji() { kurmanji = true } else if let latin = KurdishText.isKurmanji(text) { kurmanji = latin }
        if waiting, now() > deadline {
            clear()
            message = notCalled
        }
        if CallMatcher.asksForHelp(text) {
            // Help again while the Help question is open is a yes (owner, 2026-12-22).
            let again = helpOffered && helpHeard && (recording == nil || recording != helpRecording)
            if again, let person = pending, CallMatcher.isClearHelp(text) {
                agree(to: person)
            } else {
                askForHelp()
            }
            helpHeard = waiting
            helpRecording = recording
            return true
        }
        if helpOffered, CallMatcher.isOnly112(text) {
            agree(to: ambulance)
            return true
        }
        // «دڵم زۆر دێشێت» is no answer: ask again, never close the Help question on a cry.
        if askingHelp, CallMatcher.isCry(text), pending.map({ CallMatcher.answer(text, naming: $0) }) == .some(nil), !CallMatcher.isCall(text) {
            askForHelp()
            helpHeard = waiting
            helpRecording = recording
            return true
        }
        if let person = pending {
            // "Call 0750…" or "call Ahmed" while asked about Mum is a new request, not a yes to Mum.
            let isCall = CallMatcher.isCall(text)
            let newRequest = isCall && (CallMatcher.role(in: text) != nil || CallMatcher.number(in: text) != nil || CallMatcher.words(text).count > 3)
            switch newRequest ? nil : CallMatcher.answer(text, naming: person) {
            case true?:
                agree(to: person)
                return true
            case false?:
                clear()
                message = say("باشە، پەیوەندی ناکەم.", "Baş e, ez telefon nakim.")
                return true
            case nil:
                // Not yes or no: drop the question and treat the sentence as a new request.
                // The note is said only if nothing else answers it.
                clear()
                message = say("تێنەگەیشتم، پەیوەندی نەکرا.", "Min fêm nekir, telefon nehat kirin.")
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
            }
        } else if !choices.isEmpty {
            let picked = CallMatcher.answer(text) == false ? [] : CallMatcher.find(text, in: choices)
            clear()
            if picked.count == 1 { ask(picked[0]); return true }
            message = notCalled
            // Only a sentence that is neither a name nor yes/no is routed anew.
            let newRequest = picked.isEmpty && CallMatcher.answer(text) == nil
                && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if !newRequest { return true }
        }
        guard CallMatcher.isCall(text) else { return false }
        viaWhatsApp = UserDefaults.standard.bool(forKey: Self.whatsAppKey) && CallMatcher.isWhatsApp(text)
        if CallMatcher.says112(text) {
            ask(ambulance)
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
        if !unlocked(), contactsNeverAsked() {  // nobody can see iOS's question
            message = unlockFirst.trimmingCharacters(in: .whitespaces)
            return true
        }
        let loaded = await loadContacts()
        // «هاوار» was taken for a name, but the phone knows no Hawar: then it is a cry for help.
        if !waiting, !Task.isCancelled, CallMatcher.isHelp(text), CallMatcher.find(text, in: loaded ?? [], book: book).isEmpty {
            askForHelp()
            return true
        }
        guard let people = loaded else {
            message = say("ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان.", "Di Mîhengan de destûrê bide navan.")
            return true
        }
        // Contacts took a moment: a Help tap or Cancel meanwhile is newer than this request.
        if waiting || Task.isCancelled { return true }
        offer(CallMatcher.find(text, in: people, book: book))
        return true
    }

    private func offer(_ found: [Person]) {
        switch found.count {
        case 0: message = say("ئەو کەسەم نەدۆزییەوە.", "Min ew kes nedît.")
        case 1: ask(found[0])
        default:
            choices = Array(found.prefix(5))
            deadline = now() + .seconds(60)
            message = say("کامیان؟ ", "Kîjan? ") + choices.map(\.name).joined(separator: "، ")
        }
    }

    /// One «بەڵێ» calls the emergency contact; «١١٢» calls 112 instead. With no emergency contact, «بەڵێ» calls 112.
    func askForHelp() {
        clear()
        viaWhatsApp = false
        helpOffered = true
        ask(book.emergency ?? ambulance, more: book.emergency == nil ? "" : say(" یان بڵێ ١١٢.", " An bêje 112."))
    }

    /// The red Help tile: a tap has no words, so the interface decides the language.
    func tappedHelp() {
        kurmanji = interfaceIsKurmanji()
        askForHelp()
    }

    /// The buttons for `choices`: the name, and the number when two people have the same name.
    var choiceTitles: [String] {
        choices.map { person in choices.filter { $0.name == person.name }.count > 1 ? "\(person.name) \(person.phone)" : person.name }
    }

    /// A tap on one of the `choiceTitles`. Not `receive`: «هاوار» is also a name.
    func pick(_ name: String) {
        guard let i = choiceTitles.firstIndex(of: name) else { return }
        let person = choices[i]
        clear()
        ask(person)
    }

    /// A tap on a family photo: ask «بەڵێ» first, as for a spoken request.
    func confirm(_ person: Person) {
        clear()
        kurmanji = interfaceIsKurmanji()
        viaWhatsApp = false
        ask(person)
    }

    private func ask(_ person: Person, more: String = "") {
        pending = person
        deadline = now() + .seconds(60)
        question = say("پەیوەندی بە \(person.name) بکەم\(viaWhatsApp ? " لە واتساپ" : "")؟", "Telefonî \(person.name) bikim\(viaWhatsApp ? " bi WhatsAppê" : "")?") + more
        message = unlocked() ? question : unlockFirst + question
    }

    private var unlockFirst: String { say("سەرەتا مۆبایلەکە بکەرەوە. ", "Pêşî telefonê veke. ") }
    private var notCalled: String { say("پەیوەندی نەکرا.", "Telefon nehat kirin.") }

    /// Yes to `person`. On a locked phone the question stays open, within its 60 s, so a yes after unlocking calls.
    private func agree(to person: Person) {
        guard unlocked() else {
            if pending != person {  // «١١٢» instead of the emergency contact
                pending = person
                question = say("پەیوەندی بە \(person.name) بکەم؟", "Telefonî \(person.name) bikim?")
            }
            message = unlockFirst + question
            return
        }
        clear()
        message = say("پەیوەندی دەکەم بە \(person.name)", "Ez telefonî \(person.name) dikim")
        outgoing = person
    }

    private static func phoneContacts() async -> [Person]? {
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

    /// A call already confirmed with «بەڵێ» elsewhere («دووبارە پەیوەندی بکەرەوە»). `placeCall` dials it after the reply.
    func confirmed(_ person: Person) {
        clear()
        viaWhatsApp = false
        if unlocked() { agree(to: person) } else { ask(person) }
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
    /// `failed` gets a reply to say aloud when the phone or WhatsApp won't open.
    func placeCall(failed: @escaping @MainActor (String) -> Void = { _ in }) {
        guard let person = outgoing else { return }
        outgoing = nil
        let digits = Self.dialable(person.phone)
        // WhatsApp has no public "start a call" link: open the chat, where the call button is one tap.
        // The user agreed to WhatsApp, not to a phone call: if it won't open, say so and stop.
        let link = viaWhatsApp ? "whatsapp://send?phone=\(Self.international(digits))" : "tel:\(digits)"
        let refused = viaWhatsApp ? say("واتساپ نەکرایەوە، پەیوەندی نەکرا.", "WhatsApp venebû, telefon nehat kirin.") : notCalled
        guard !digits.isEmpty, let url = URL(string: link) else {
            message = refused
            failed(refused)
            return
        }
        if !viaWhatsApp { lastDialled = digits }
        opener(url) { [weak self] opened in
            guard !opened, let self else { return }
            message = refused
            failed(refused)
        }
    }
}
