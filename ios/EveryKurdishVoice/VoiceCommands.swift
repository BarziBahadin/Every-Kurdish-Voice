import Foundation

/// Carries out the fixed spoken commands (spec: .scratch/voice-commands/spec.md). `match` finds the command;
/// this asks «بەڵێ» before contacting someone or deleting, and does everything else at once.
/// Nothing here uses the network: Maps, WhatsApp and the others are only opened.
/// Replies are Sorani, or Kurmanji when the request was in Latin letters.
/// Kurmanji wording not yet checked by a native speaker. shortcut: Badini requests get Sorani replies, as in QuickAnswer.
@MainActor
final class VoiceCommands: ObservableObject {
    /// What the app knows at the moment of the request.
    struct Context {
        var book = FamilyBook()
        /// What the person said before this command, for "copy" and "share".
        var transcript = ""
        var lastDialled: String?
        /// Fresh from `Reminders.refresh()`.
        var reminders: [Reminder] = []
        /// The Settings switch (`Calling.whatsAppKey`).
        var whatsAppAllowed = false
    }

    enum Outcome: Equatable {
        /// Ordinary speech. A non-empty `message` then says that an open question was dropped.
        case notMine
        case handled
        /// Send this sentence through the app's older code.
        case reroute(String)
        case app(AppAction)
        /// Confirmed with «بەڵێ»: speak `message`, then dial through `Calling`.
        case call(Person)
        /// `clear()` or a newer sentence came while this one was still working: say and do nothing.
        case cancelled
    }

    /// Things only the app's screen can do. `message` holds the reply to speak.
    enum AppAction: Equatable {
        case familyPhotos, history, biggerText, smallerText, darkScreen, lightScreen
        case copy(String), share(String)
        case listenAgain, changeDialect, todayReminders, dialPad, findPhone, commandList
    }

    enum CameraUse: String, Identifiable {
        case photo, selfie, magnify
        var id: String { rawValue }
    }

    enum Located { case at(QuickAnswer.Place), denied, failed }
    enum Scheduled { case done, denied, failed, unsupported }
    enum Permission { case location, alarm }

    /// The phone itself. The Mac tests replace it; `live` is in VoiceCommandScreens.swift.
    struct Device {
        /// False when the phone is locked or the app is in the background: nothing can be opened or shown then.
        var unlocked: @MainActor () -> Bool
        /// True when using this would show a permission question.
        var wouldAsk: @MainActor (Permission) -> Bool
        var allowCamera: @MainActor () async -> Bool
        var locate: @MainActor () async -> Located
        var schedule: @MainActor (UUID, Date, _ title: String) async -> Scheduled
        /// Also silences it while it rings.
        var cancelAlarm: @MainActor (UUID) -> Void
        var isRinging: @MainActor (UUID) -> Bool
        /// nil without permission.
        var contacts: @MainActor () async -> [Person]?
        var battery: @MainActor () -> (level: Int, charging: Bool)?
        var online: @MainActor () async -> Bool
        /// Bytes.
        var freeSpace: @MainActor () -> Int64?
    }

    @Published var message = ""
    @Published private(set) var choices: [CommandMatch] = []
    @Published private(set) var people: [Person] = []
    @Published var camera: CameraUse?

    var confirming: Bool { question != nil && inTime }
    var waiting: Bool { asked && inTime }
    private var asked: Bool { question != nil || !choices.isEmpty || !people.isEmpty }
    private var inTime: Bool { (0...60).contains(now().timeIntervalSince(askedAt)) }

    private struct Sending {
        enum What { case text(String), location, video }
        var what: What
        var whatsApp = false
    }
    /// What a «بەڵێ» will do.
    private enum Question {
        case send(Sending, to: Person?)
        case call(Person)
        case share(String)
        case deleteNote(UUID), clearList, saveHome, cancelWake, undo
    }

    private let match: (String) -> CommandResult
    private let now: () -> Date
    private let opener: (URL) async -> Bool
    private let device: Device
    private let store: CommandStore
    private let calendar: Calendar

    @Published private var question: Question?
    /// Waits while `people` is shown.
    private var sending: Sending?
    private var askedAt = Date.distantPast {
        didSet {  // the question ends by itself: tell the screen when
            expiry?.cancel()
            expiry = Task { [weak self] in
                try? await Task.sleep(for: .seconds(60.1))
                if !Task.isCancelled { self?.objectWillChange.send() }
            }
        }
    }
    private var expiry: Task<Void, Never>?
    /// Where the phone was last found, for prayer and sun times. In memory only; Erbil without it.
    private var lastPlace: QuickAnswer.Place?
    /// The sentence the command came from; a chosen command uses the sentence heard before the choice.
    private var heard = ""
    private var latin = false
    /// Changes on `clear()` and with every new sentence. Work that waited for something (place, contacts, permission)
    /// compares it and stops if it changed.
    private var turn = 0

    init(match: @escaping (String) -> CommandResult, directory: URL = .applicationSupportDirectory,
         now: @escaping () -> Date = { .now }, timeZone: TimeZone = .autoupdatingCurrent,
         opener: @escaping @MainActor (URL) async -> Bool, device: Device) {
        self.match = match
        self.now = now
        self.opener = opener
        self.device = device
        store = CommandStore(file: directory.appending(path: "commands.json"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    /// What the words mean, without doing anything: for `Routing`.
    func find(_ text: String) -> CommandResult { match(text) }

    /// Drops any open question and stops work in progress. Like `Calling.clear()`, it leaves `message` alone.
    func clear() {
        question = nil
        sending = nil
        choices = []
        people = []
        turn += 1
    }

    private func finished(_ work: () async -> Outcome) async -> Outcome {
        let turn = turn
        let outcome = await work()
        return turn == self.turn ? outcome : .cancelled
    }

    /// False, after saying why, when the phone must be unlocked first.
    private func needsUnlocked() -> Bool {
        if device.unlocked() { return true }
        say("سەرەتا مۆبایلەکە بکەرەوە.", "Pêşî telefonê veke.")
        return false
    }

    // MARK: Conversation

    /// Silence or an empty transcript drops an open question, and so does any sentence that doesn't answer it;
    /// that sentence is then a new request. An answer after 60 s is too late.
    func receive(_ text: String, context: Context) async -> Outcome {
        let found = match(text)
        var clearCommand = false
        if case .run = found { clearCommand = true }
        if !clearCommand, CallMatcher.isHelp(text) {  // never keep a cry for help from Calling
            clear()
            message = ""
            return .notMine
        }
        var dropped = ""
        if asked {
            let late = !inTime
            if CallMatcher.words(text).isEmpty || late {
                clear()
                say("هیچم نەکرد.", "Min tiştek nekir.")
                if !late { return .handled }
            } else if let outcome = await reply(text, found, clearCommand: clearCommand, context: context) {
                return outcome
            } else {
                clear()
                say("تێنەگەیشتم، هیچم نەکرد.", "Min fêm nekir, min tiştek nekir.")
            }
            dropped = message
        }
        clear()
        message = ""
        switch found {
        case .run(let match):
            hear(text)
            return await finished { await run(match, context) }
        case .choose(let matches) where !matches.isEmpty:
            hear(text)
            offer(Array(matches.prefix(3)))
            return .handled
        default:
            message = dropped
            return .notMine
        }
    }

    private func offer(_ matches: [CommandMatch]) {
        choices = matches
        askedAt = now()
        let titles = matches.map(\.spec.title).joined(separator: "، ")
        say("کامیان؟ \(titles)", "Kîjan? \(titles)")
    }

    /// A tap on one of the `choices`.
    @discardableResult
    func pick(_ match: CommandMatch, context: Context) async -> Outcome {
        clear()
        message = ""
        return await finished { await run(match, context) }
    }

    /// A tap on one of the `people`. It still asks «بەڵێ».
    @discardableResult
    func pick(_ person: Person, context: Context) async -> Outcome {
        guard let sending, people.contains(person), inTime else { return .cancelled }
        clear()
        ask(sending, to: person)
        return .handled
    }

    private func hear(_ text: String) {
        heard = text
        latin = Dialect.of(text) == .kurmanji
    }

    /// The answer to an open question, or nil when the sentence is something else.
    private func reply(_ text: String, _ found: CommandResult, clearCommand: Bool, context: Context) async -> Outcome? {
        let no = !clearCommand && CallMatcher.answer(text) == false
        if no {
            clear()
            say("باشە، نایکەم.", "Baş e, ez nakim.")
            return .handled
        }
        if let question {
            guard !clearCommand, isYes(text) else { return nil }
            clear()
            return await finished { await perform(question, context) }
        }
        if !people.isEmpty {
            guard !clearCommand, !CallMatcher.isCall(text) else { return nil }
            let named = CallMatcher.find(text, in: people, book: context.book).filter(people.contains)
            guard let first = named.first else { return nil }
            if named.count == 1 { return await pick(first, context: context) }
            people = named
            askedAt = now()
            say("کامیان؟ ", "Kîjan? ")
            message += named.map(\.name).joined(separator: "، ")
            return .handled
        }
        guard let choice = chosen(text, found) else { return nil }
        return await pick(choice, context: context)
    }

    /// A yes starts with a yes word and is short: «تەلەفۆن بکە» holds «بکە» but is a request.
    private func isYes(_ text: String) -> Bool {
        let words = CallMatcher.words(text)
        return words.count <= 4 && CallMatcher.answer(text) == true && CallMatcher.yesWords.contains(words[0])
    }

    /// Which of the shown commands was said: its place, words from its title only, or the command itself again.
    private func chosen(_ text: String, _ found: CommandResult) -> CommandMatch? {
        func shown(_ other: CommandMatch) -> CommandMatch? {
            choices.first { $0.spec.id == other.spec.id && $0.spec.canonical == other.spec.canonical }
        }
        if case .run(let match) = found { return match.rest.isEmpty ? shown(match) : nil }
        let words = CallMatcher.words(text)
        let places: [Set<String>] = [["یەکەم", "یەک", "yekem", "yek", "1", "١"], ["دووەم", "دووهەم", "دوو", "duyem", "du", "2", "٢"],
                                     ["سێیەم", "سێهەم", "سێ", "sêyem", "sê", "3", "٣"]]
        if words.count <= 2, let place = places.firstIndex(where: { !$0.isDisjoint(with: words) }), place < choices.count {
            return choices[place]
        }
        let titled = choices.filter { Set(words).isSubset(of: CallMatcher.words($0.spec.title)) }
        if titled.count == 1 { return titled[0] }
        if choices.count == 1, isYes(text) { return choices[0] }
        if case .choose(let matches) = found, let best = matches.first { return shown(best) }
        return nil
    }

    private func put(_ question: Question, _ sorani: String, _ kurmanji: String) {
        self.question = question
        askedAt = now()
        say(sorani + " بڵێ بەڵێ.", kurmanji + " Bêje erê.")
    }

    private func perform(_ question: Question, _ context: Context) async -> Outcome {
        switch question {
        case let .send(sending, person):
            guard needsUnlocked() else { break }
            store.forgetChange()
            await send(sending, to: person)
        case .call(let person):
            store.forgetChange()
            say("پەیوەندی دەکەم بە \(person.name).", "Ez telefonî \(person.name) dikim.")
            return .call(person)
        case .share(let text):
            guard needsUnlocked() else { break }
            store.forgetChange()
            say("هەڵبژێرە بۆ کێی دەنێریت.", "Hilbijêre ji kê re dişînî.")
            return .app(.share(text))
        case .deleteNote(let id):
            save({ $0.notes.removeAll { $0.id == id } }, "تێبینییەکەم سڕییەوە.", "Min not jê bir.")
        case .clearList: save({ $0.list = [] }, "لیستەکەم سڕییەوە.", "Min lîste vala kir.")
        case .saveHome:
            guard let place = await locate() else { break }
            save({ $0.home = [place.latitude, place.longitude] }, "ئێرەم وەک ماڵەکەت پاشەکەوت کرد. دواتر بڵێ: بمبە بۆ ماڵەوە.",
                 "Min ev der wek mala te tomar kir.")
        case .cancelWake:
            if let wake = store.timers.wake { device.cancelAlarm(wake.id) }
            if store.change(timers: { $0.wake = nil }) { say("زەنگی هەستانم لابرد.", "Min alarma şiyarbûnê rakir.") } else { failedToSave() }
        case .undo: undone()
        }
        return .handled
    }

    // MARK: Messages and calls

    /// What the message says, in Sorani and Kurmanji.
    private static let messages: [VoiceCommandID: (String, String)] = [
        .sendFine: ("من باشم", "Ez baş im."),
        .sendCallMe: ("تکایە پەیوەندیم پێوە بکە.", "Ji kerema xwe telefonî min bike."),
        .sendOnMyWay: ("وا لە ڕێگام.", "Ez di rê de me."),
        .sendWhereAreYou: ("لە کوێیت؟", "Tu li ku yî?"),
        .sendNeedYou: ("پێویستم پێتە.", "Pêwîstiya min bi te heye."),
        .sendGoodMorning: ("بەیانیت باش.", "Beyanî baş."),
        .sendGoodNight: ("شەوت باش.", "Şev baş."),
        .sendThanks: ("سوپاس.", "Spas."),
        .sendArrived: ("گەیشتم.", "Ez gihîştim."),
        .sendLate: ("دوا دەکەوم.", "Ez ê dereng bimînim."),
        .sendDinner: ("وەرە بۆ نانی ئێوارە.", "Were şîvê."),
        .sendBread: ("تکایە نان بهێنە.", "Ji kerema xwe nan bîne."),
        .sendBringMedicine: ("تکایە دەرمانەکەم بهێنە.", "Ji kerema xwe dermanê min bîne."),
        .sendAtDoctor: ("لای دکتۆرم.", "Ez li cem doktor im."),
        .sendUnwell: ("باش نیم.", "Ez ne baş im."),
    ]

    /// Words around a name that are not a name.
    private nonisolated static let filler: Set = ["بە", "بۆ", "لە", "و", "کە", "با", "تکایە", "پێی", "پێ", "نامە", "نامەیەک", "نامەکە", "بڵێ", "بێژە",
                                      "بنێرە", "بکە", "من", "بەرنامەی", "ڕێگەی", "ji", "bo", "re", "ra", "min", "bi", "ku", "û", "li", "bêje", "bişîne", "peyamek"]

    /// Finds who it is for. Linked family first; Contacts only when someone else was named. Never guesses.
    private func address(_ sending: Sending, rest: String, _ context: Context) async {
        var seen = Set<String>()
        let family = Role.allCases.flatMap { context.book.roles[$0] ?? [] }.filter { seen.insert(Calling.dialable($0.phone)).inserted }
        let named = !CallMatcher.words(rest).filter { word in
            !Self.filler.contains(word) && !CallMatcher.whatsAppWords.contains { word.hasPrefix($0) }
        }.isEmpty
        var found: [Person] = [], problem = ("", "")
        if named {
            if let number = CallMatcher.number(in: rest) { found = [Person(name: number, phone: number)] }
            else { found = CallMatcher.find(rest, in: family, book: context.book) }
            if found.isEmpty {
                let turn = turn
                let contacts = await device.contacts()
                guard turn == self.turn else { return }
                var numbers = Set<String>()  // one person can be listed by name and by nickname
                found = CallMatcher.find(rest, in: contacts ?? [], book: context.book).filter { numbers.insert(Calling.dialable($0.phone)).inserted }
                if contacts == nil {
                    problem = ("ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان. ", "Di Mîhengan de destûrê bide navan. ")
                } else if found.isEmpty {
                    problem = ("ئەو کەسەم نەدۆزییەوە. ", "Min ew kes nedît. ")
                }
            }
        }
        if found.count == 1 { return ask(sending, to: found[0]) }
        let offered = Array((found.isEmpty ? family : found).prefix(6))
        guard offered.isEmpty else {
            self.sending = sending
            people = offered
            askedAt = now()
            let names = offered.map(\.name).joined(separator: "، ")
            if found.isEmpty { say(problem.0 + "بۆ کێ؟ \(names)", problem.1 + "Ji bo kê? \(names)") }
            else { say("کامیان؟ \(names)", "Kîjan? \(names)") }
            return
        }
        if case .video = sending.what {
            say(problem.0 + "ناوی کەسەکە بڵێ، بۆ نموونە: پەیوەندی ڤیدیۆیی بە ئازاد بکە.", problem.1 + "Navê kesî bêje.")
        } else {
            ask(sending, to: nil, problem)
        }
    }

    private func ask(_ sending: Sending, to person: Person?, _ problem: (String, String) = ("", "")) {
        let whatsApp = sending.whatsApp ? (" لە واتساپ", " bi WhatsAppê") : ("", "")
        let to = person.map { (" بۆ \($0.name)", " ji bo \($0.name)") } ?? ("", "")
        let words = switch sending.what {
        case .text(let text): ("نامەی «\(text)»\(to.0)\(whatsApp.0) ئامادە بکەم؟", "Peyama «\(text)»\(to.1)\(whatsApp.1) amade bikim?")
        case .location: ("شوێنەکەت\(to.0)\(whatsApp.0) ئامادە بکەم؟", "Cihê te\(to.1)\(whatsApp.1) amade bikim?")
        case .video: ("پەیوەندی ڤیدیۆیی بە \(person?.name ?? "")\(whatsApp.0) بکەم؟", "Bi vîdyoyê telefonî \(person?.name ?? "")\(whatsApp.1) bikim?")
        }
        put(.send(sending, to: person), problem.0 + words.0, problem.1 + words.1)
    }

    /// After «بەڵێ». Messages and WhatsApp open with the words filled in; the person taps Send.
    private func send(_ sending: Sending, to person: Person?) async {
        let number = person.map { Calling.dialable($0.phone) } ?? ""
        let body: String
        switch sending.what {
        case .video:
            say("پەیوەندی ڤیدیۆیی دەکەمەوە.", "Ez vîdyoyê vedikim.")
            // WhatsApp has no public link that starts a call: its chat opens, and the video button is one tap.
            let link = sending.whatsApp ? "whatsapp://send?phone=\(Calling.international(number))" : "facetime://\(number)"
            await open(link, "پەیوەندی ڤیدیۆیی نەکرایەوە.", "Vîdyo venebû.")
            return
        case .text(let text): body = text
        case .location:
            guard let place = await locate() else { return }
            // This link opens on every phone, also on Android.
            body = (latin ? "Cihê min: " : "شوێنی من: ") + "https://www.google.com/maps/search/?api=1&query=\(place.latitude),\(place.longitude)"
        }
        say("نامەکە ئامادەیە. دوگمەی ناردن دابگرە.", "Peyam amade ye. Bişkoka şandinê bitikîne.")
        if sending.whatsApp {
            let phone = person == nil ? "" : "phone=\(Calling.international(number))&"
            await open("whatsapp://send?\(phone)text=\(Self.encoded(body))", "واتساپ نەکرایەوە، نامەکە نەنێردرا.", "WhatsApp venebû, peyam nehat şandin.")
        } else {
            await open("sms:\(number)&body=\(Self.encoded(body))", "نامەکان نەکرایەوە، هیچ نەنێردرا.", "Peyam venebûn, tiştek nehat şandin.")
        }
    }

    /// The place, or nil after saying why there is none (nothing is said when the request was dropped meanwhile).
    private func locate() async -> QuickAnswer.Place? {
        if device.wouldAsk(.location), !needsUnlocked() { return nil }
        let turn = turn
        let located = await device.locate()
        guard turn == self.turn else { return nil }
        switch located {
        case .at(let place):
            lastPlace = place
            return place
        case .denied: say("ڕێگە بدە بە شوێن لە ڕێکخستنەکان.", "Di Mîhengan de destûrê bide cih.")
        case .failed: say("شوێنەکەت نەدۆزرایەوە. دووبارە هەوڵ بدەوە.", "Cihê te nehat dîtin. Dîsa biceribîne.")
        }
        return nil
    }

    private static func encoded(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=?#"))) ?? ""
    }

    // MARK: Doing it

    /// These open or show something, or read private notes and values aloud: only with the phone unlocked.
    /// The emergency numbers, calling again, timers and "find my phone" must also work on a locked phone.
    private static let needUnlocked: Set<VoiceCommandID> = Set(messages.keys).union([
        .sendLocation, .videoCall, .shareText, .openWhatsApp, .openYouTube, .openFacebook, .openMessenger, .openViber, .openInstagram,
        .openTikTok, .openTelegram, .openSnapchat, .searchGoogle, .searchYouTube, .openCamera, .selfie, .magnify,
        .nearPharmacy, .nearHospital, .nearMosque, .nearShop, .nearPetrol, .nearBakery, .nearBank, .nearDoctor, .nearRestaurant, .nearPark,
        .whereAmI, .goTo, .goHome, .familyPhotos, .showHistory, .dialPad, .changeDialect, .showCommands, .today,
        .showNotes, .showList, .showPressure, .showSugar, .deleteNote,
    ])

    private func run(_ match: CommandMatch, _ context: Context) async -> Outcome {
        guard let id = match.spec.id else {
            return match.spec.canonical.map { .reroute($0) } ?? .notMine
        }
        if Self.needUnlocked.contains(id), !needsUnlocked() { return .handled }
        let whatsApp = context.whatsAppAllowed && CallMatcher.isWhatsApp(heard)
        if let words = Self.messages[id] {
            await address(Sending(what: .text(latin ? words.1 : words.0), whatsApp: whatsApp), rest: match.rest, context)
            return .handled
        }
        switch id {
        case .sendLocation: await address(Sending(what: .location, whatsApp: whatsApp), rest: match.rest, context)
        case .videoCall: await address(Sending(what: .video, whatsApp: whatsApp), rest: match.rest, context)
        case .callAgain:
            guard let number = context.lastDialled, !number.isEmpty else {
                say("نازانم دوایین جار پەیوەندیت بە کێ کردووە. ناوەکەی بڵێ، بۆ نموونە: پەیوەندی بە ئازاد بکە.",
                    "Ez nizanim te cara dawî telefonî kê kiriye. Navê wî bêje.")
                break
            }
            let name = context.book.roles.values.joined().first { Calling.dialable($0.phone) == Calling.dialable(number) }?.name ?? number
            put(.call(Person(name: name, phone: Calling.dialable(number))), "دووبارە پەیوەندی بە \(name) بکەم؟", "Dîsa telefonî \(name) bikim?")

        case .openWhatsApp: await openApp("whatsapp://", "واتساپ", "WhatsApp")
        case .openYouTube: await openApp("youtube://", "یوتیوب", "YouTube")
        case .openFacebook: await openApp("fb://", "فەیسبووک", "Facebook")
        case .openMessenger: await openApp("fb-messenger://", "مەسنجەر", "Messenger")
        case .openViber: await openApp("viber://", "ڤایبەر", "Viber")
        case .openInstagram: await openApp("instagram://", "ئینستاگرام", "Instagram")
        case .openTikTok: await openApp("tiktok://", "تیکتۆک", "TikTok")
        case .openTelegram: await openApp("tg://", "تێلێگرام", "Telegram")
        case .openSnapchat: await openApp("snapchat://", "سناپچات", "Snapchat")

        case .openCamera: await showCamera(.photo)
        case .selfie: await showCamera(.selfie)
        case .magnify: await showCamera(.magnify)
        default: return await runMore(id, match.rest, context)
        }
        return .handled
    }

    private func openApp(_ link: String, _ sorani: String, _ kurmanji: String) async {
        say("\(sorani) دەکەمەوە.", "Ez \(kurmanji) vedikim.")
        await open(link, "\(sorani) نەکرایەوە.", "\(kurmanji) venebû.")
    }

    /// Opens a link; the two sentences are said if it doesn't open.
    private func open(_ link: String, _ sorani: String, _ kurmanji: String) async {
        let turn = turn
        if let url = URL(string: link), await opener(url) { return }
        if turn == self.turn { say(sorani, kurmanji) }
    }

    private func showCamera(_ use: CameraUse) async {
        let turn = turn
        let allowed = await device.allowCamera()
        guard turn == self.turn else { return }
        guard allowed else {
            return say("ڕێگە بدە بە کامێرا لە ڕێکخستنەکان.", "Di Mîhengan de destûrê bide kamerayê.")
        }
        say("کامێرا کرایەوە.", "Kamera vebû.")
        camera = use
    }

    private func say(_ sorani: String, _ kurmanji: String) { message = latin ? kurmanji : sorani }
}

// MARK: - Answers, notes, timers and places

extension VoiceCommands {
    /// Only these read or write the local file; the rest work even when it can't be opened.
    private static let usesFile: Set<VoiceCommandID> = [
        .goHome, .setTimer, .tookMedicine, .didTakeMedicine, .wakeMe, .stopTimer, .timeLeft, .writeNote, .showNotes, .deleteNote,
        .addToList, .showList, .clearList, .writePressure, .showPressure, .writeSugar, .showSugar, .drankWater, .waterToday,
        .age, .stopwatch, .dollars, .undo,
    ]

    private var dialect: Dialect { latin ? .kurmanji : .sorani }
    private func n(_ number: Int) -> String { KurdishTime.digits("\(number)", dialect) }
    private func when(_ date: Date) -> String {
        KurdishTime.when(date, frequency: .once, dialect: dialect, now: now(), calendar: calendar)
    }
    private func fullDate(_ date: Date) -> String { KurdishTime.fullDate(date, dialect: dialect, calendar: calendar) }
    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now()))! }

    private func runMore(_ id: VoiceCommandID, _ rest: String, _ context: Context) async -> Outcome {
        if Self.usesFile.contains(id), !store.load() {
            say("نەمتوانی نووسراوەکانت بخوێنمەوە. مۆبایلەکە بکەرەوە و دووبارە هەوڵ بدەوە.", "Min nikarî tomarên te bixwînim. Dîsa biceribîne.")
            return .handled
        }
        let records = store.records
        switch id {
        // Notes and shopping
        case .writeNote:
            let text = trimmed(rest, ["کە", "ku", "تکایە"])
            guard !text.isEmpty else {
                say("چی بنووسم؟ بڵێ: تێبینی بنووسە، پاشان قسەکەت.", "Çi binivîsim? Bêje: not binivîse, paşê gotina xwe.")
                break
            }
            save({ $0.notes.append(.init(text: text, date: now())) }, "نووسیم: \(text).", "Min nivîsî: \(text).")
        case .showNotes:
            guard !records.notes.isEmpty else { say("هیچ تێبینییەک نییە.", "Tu not tune ye."); break }
            say("تێبینییەکانت:", "Notên te:")
            message += records.notes.suffix(10).reversed().map { "\n\($0.text) (\(when($0.date)))" }.joined()
        case .deleteNote:
            guard let last = records.notes.last else { say("هیچ تێبینییەک نییە.", "Tu not tune ye."); break }
            put(.deleteNote(last.id), "ئەم تێبینییە بسڕمەوە: \(last.text)؟", "Vê notê jê bibim: \(last.text)?")
        case .addToList:
            let items = KurdishNumbers.parts(trimmed(rest)).map { trimmed($0) }.filter { !$0.isEmpty }
            guard !items.isEmpty else {
                say("چی بخەمە لیستەکە؟ بڵێ: نان بخەرە لیستەکەم.", "Çi têxim lîsteyê? Bêje: nan têxe lîsteya min.")
                break
            }
            let names = items.joined(separator: "، ")
            save({ $0.list += items }, "خستمە لیستەکەت: \(names).", "Min xist lîsteyê: \(names).")
        case .showList:
            guard !records.list.isEmpty else { say("لیستەکەت بەتاڵە.", "Lîsteya te vala ye."); break }
            say("لیستەکەت:\n", "Lîsteya te:\n")
            message += records.list.joined(separator: "\n")
        case .clearList:
            guard !records.list.isEmpty else { say("لیستەکەت بەتاڵە.", "Lîsteya te vala ye."); break }
            put(.clearList, "هەموو لیستەکەت بسڕمەوە؟", "Hemû lîsteyê jê bibim?")

        // Health: written down and read back as said. Never judged: this is not medical advice.
        case .writePressure: write(rest, to: \.pressure, "پەستانی خوێنم بنووسە ١٢٠ لەسەر ٨٠", "tansiyona min binivîse 120 ser 80")
        case .writeSugar: write(rest, to: \.sugar, "شەکرەکەم بنووسە ١١٠", "şekirê min binivîse 110")
        case .showPressure: show(records.pressure, "پەستانی خوێنت", "Tansiyona te")
        case .showSugar: show(records.sugar, "شەکرەکەت", "Şekirê te")
        case .tookMedicine:
            if isAboutSomethingElse(rest) { offer([choice(.tookMedicine, "دەرمانەکەم خوارد"), choice(.didTakeMedicine, "دەرمانم خواردووە؟")]); break }
            save({ $0.medicine.append(now()) }, "نووسیم: \(when(now())) دەرمانت خوارد.", "Min nivîsî: te \(when(now())) derman xwar.")
        case .didTakeMedicine:
            let times = records.medicine.filter { calendar.isDate($0, inSameDayAs: now()) }
                .map { KurdishTime.clock($0, dialect: dialect, calendar: calendar) }
            if times.isEmpty {
                say("ئەمڕۆ هیچم تۆمار نەکردووە. نازانم خواردووتە یان نا.", "Îro min tiştek tomar nekiriye. Ez nizanim te xwariye an na.")
            } else {
                say("ئەمڕۆ پێت گوتم دەرمانت خواردووە: \(times.joined(separator: "، ")).", "Îro te got te derman xwariye: \(times.joined(separator: ", ")).")
            }
        case .drankWater, .waterToday:
            var count = records.water.filter { calendar.isDate($0, inSameDayAs: now()) }.count
            if id == .drankWater, isAboutSomethingElse(rest) {
                offer([choice(.drankWater, "ئاوم خواردەوە"), choice(.waterToday, "چەند ئاوم خواردووەتەوە؟")])
            } else if id == .drankWater {
                count += 1
                save({ $0.water.append(now()) }, "نووسیم. ئەمڕۆ \(n(count)) جار ئاوت خواردووەتەوە.", "Min nivîsî. Îro te \(n(count)) caran av vexwariye.")
            } else if count == 0 {
                say("ئەمڕۆ هیچ ئاوێکم تۆمار نەکردووە.", "Îro min av tomar nekiriye.")
            } else {
                say("ئەمڕۆ \(n(count)) جار ئاوت خواردووەتەوە.", "Îro te \(n(count)) caran av vexwariye.")
            }

        // Reminders
        case .today:
            let items = context.reminders.compactMap { item in occurrence(of: item, on: now()).map { (item.title, $0) } }.sorted { $0.1 < $1.1 }
            if items.isEmpty { say("ئەمڕۆ هیچ بیرخستنەوەیەکت نییە.", "Îro tu bîranîn tune ye.") }
            else {
                say("ئەمڕۆ ئەمانەت هەیە:", "Îro:")
                message += items.map { "\n\($0.0)، \(KurdishTime.clock($0.1, dialect: dialect, calendar: calendar))" }.joined()
            }
            return .app(.todayReminders)
        case .doctorVisit:
            let words = ["دکتۆر", "دکتور", "پزیشک", "نۆژدار", "doktor", "bijîşk"]
            let visits = context.reminders.filter { item in words.contains { KurdishText.letters(item.title.lowercased()).contains($0) } }
                .compactMap { item in next(item).map { (item.title, $0) } }
            if let visit = visits.min(by: { $0.1 < $1.1 }) { say("\(visit.0)، \(when(visit.1)).", "\(visit.0), \(when(visit.1)).") }
            else { say("هیچ بیرخستنەوەیەکی دکتۆر نییە.", "Tu bîranîna doktor tune ye.") }

        // Timers
        case .setTimer: await setAlarm(wake: false)
        case .wakeMe: await setAlarm(wake: true)
        case .stopTimer: stopTimer()
        case .timeLeft:
            if let timer = store.timers.timer, device.isRinging(timer.id) { say("کاتەکە تەواو بوو.", "Dem qediya."); break }
            if let timer = running(store.timers.timer) {
                let left = span(timer.end.timeIntervalSince(now()))
                say("\(left) ماوە.", "\(left) maye.")
            } else if let start = store.timers.stopwatch {
                let passed = span(now().timeIntervalSince(start))
                say("\(passed) تێپەڕیوە.", "\(passed) derbas bû.")
            } else { say("هیچ تایمەرێک نییە.", "Tu tîmer tune ye.") }
        case .stopwatch:
            if let start = store.timers.stopwatch {
                let passed = span(now().timeIntervalSince(start))
                say("هێشتا دەژمێرم: \(passed) تێپەڕیوە.", "Ez hîn dijmêrim: \(passed) derbas bû.")
            } else if store.change(timers: { $0.stopwatch = now() }) {
                say("دەستم کرد بە ژماردنی کات. بۆ وەستان بڵێ: تایمەرەکە بوەستێنە.", "Min dest bi jimartinê kir. Ji bo rawestanê bêje: tîmerê rawestîne.")
            } else { failedToSave() }

        // Prayer and sun
        case .nextPrayer, .untilPrayer: prayer(until: id == .untilPrayer)
        case .sunrise, .sunset: sun(rise: id == .sunrise)
        case .qibla: await qibla()

        // Dates
        case .tomorrow: say("سبەی \(fullDate(day(1))).", "Sibê \(fullDate(day(1))).")
        case .yesterday: say("دوێنێ \(fullDate(day(-1))) بوو.", "Duh \(fullDate(day(-1))) bû.")
        case .untilNewroz:
            let date = next(calendar, DateComponents(month: 3, day: 21))
            let days = days(to: date)
            if days == 0 { say("ئەمڕۆ نەورۆزە! نەورۆزت پیرۆز بێت.", "Îro Newroz e! Newroza te pîroz be.") }
            else { say("\(n(days)) ڕۆژ ماوە بۆ نەورۆز، ٢١ی ئازار.", "\(n(days)) roj mane ji bo Newrozê, 21 Adarê.") }
        case .ramadan:
            if hijri.component(.month, from: now()) == 9 {
                say("ئێستا ڕەمەزانە. ڕەمەزانت پیرۆز بێت.", "Niha Remezan e. Remezana te pîroz be.")
            } else { holy("ڕەمەزان", "Remezan", next(hijri, DateComponents(month: 9, day: 1))) }
        case .eid:
            let fitr = next(hijri, DateComponents(month: 10, day: 1)), adha = next(hijri, DateComponents(month: 12, day: 10))
            if fitr < adha { holy("جەژنی ڕەمەزان", "Cejna Remezanê", fitr) } else { holy("جەژنی قوربان", "Cejna Qurbanê", adha) }
        case .untilFriday:
            let days = days(to: next(calendar, DateComponents(weekday: 6)))
            if days == 0 { say("ئەمڕۆ هەینییە.", "Îro în e.") }
            else { say("\(n(days)) ڕۆژ ماوە بۆ هەینی.", "\(n(days)) roj mane ji bo înê.") }
        case .month:
            let month = n(calendar.component(.month, from: now()))
            say("مانگی \(month). ئەمڕۆ \(fullDate(now())).", "Meha \(month). Îro \(fullDate(now())).")
        case .season:
            // The Kurdish year starts at Newroz, so its months fall exactly into the four seasons.
            var kurdish = Calendar(identifier: .persian)
            kurdish.timeZone = calendar.timeZone
            let season = (kurdish.component(.month, from: now()) - 1) / 3
            say("ئێستا \(["بەهار", "هاوین", "پاییز", "زستان"][season])ە.", "Niha \(["bihar", "havîn", "payîz", "zivistan"][season]) e.")
        case .timeAbroad: timeAbroad()
        case .age:
            let year = calendar.component(.year, from: now())
            if let born = KurdishNumbers.all(in: heard).last(where: { (year - 120...year).contains($0) }) {
                save({ $0.birthYear = born }, "", "")
                guard message.isEmpty else { break }
            }
            guard let born = store.records.birthYear else {
                say("ساڵی لەدایکبوونت نازانم. بۆ نموونە بڵێ: لە ١٩٥٠ لەدایکبووم، تەمەنم چەندە؟", "Ez sala jidayikbûna te nizanim. Mînak bêje: ez di 1950 de ji dayik bûm, ez çend salî me?")
                break
            }
            say("لە \(n(born)) لەدایکبوویت. ئەمساڵ دەبیتە \(n(year - born)) ساڵ.", "Tu di \(n(born)) de ji dayik bûyî. Îsal tu dibî \(n(year - born)) salî.")
        case .dollars: dollars()

        // Places: Apple's documented Maps links; without a source or centre Maps starts from where the phone is.
        case .nearPharmacy: await near("pharmacy", "دەرمانخانە", "dermanxane")
        case .nearHospital: await near("hospital", "نەخۆشخانە", "nexweşxane")
        case .nearMosque: await near("mosque", "مزگەوت", "mizgeft")
        case .nearShop: await near("grocery", "دوکان", "dikan")
        case .nearPetrol: await near("gas station", "بەنزینخانە", "benzînxane")
        case .nearBakery: await near("bakery", "نانەواخانە", "nanpêjxane")
        case .nearBank: await near("bank", "بانک", "bank")
        case .nearDoctor: await near("doctor", "دکتۆر", "doktor")
        case .nearRestaurant: await near("restaurant", "چێشتخانە", "xwaringeh")
        case .nearPark: await near("park", "پارک", "park")
        case .whereAmI:
            say("لە نەخشە پیشانت دەدەم لە کوێیت.", "Ez li ser nexşeyê nîşan didim tu li ku yî.")
            await openMaps("place?place-id=my-location")
        case .goTo:
            let place = trimmed(rest)
            if place.isEmpty { say("بۆ کوێ؟ بۆ نموونە بڵێ: بمبە بۆ هەولێر.", "Ji bo ku? Mînak bêje: min bibe Hewlêrê.") }
            else if ["ماڵەوە", "ماڵ", "ماڵێ", "mal", "malê"].contains(place.lowercased()) { return await runMore(.goHome, "", context) }
            else {
                say("ڕێگای \(place) پیشان دەدەم.", "Ez riya \(place) nîşan didim.")
                await openMaps("directions?destination=\(Self.encoded(place))")
            }
        case .goHome:
            // Maps documents no link to its own "Home", so the app keeps one place itself.
            if let home = records.home, home.count == 2 {
                say("ڕێگای ماڵەوە پیشان دەدەم.", "Ez riya malê nîşan didim.")
                await openMaps("directions?destination=\(home[0]),\(home[1])")
            } else {
                put(.saveHome, "نازانم ماڵەکەت لە کوێیە. ئەگەر ئێستا لە ماڵەوەیت، ئێرە پاشەکەوت بکەم؟",
                    "Ez nizanim mala te li ku ye. Heke tu niha li malê yî, vê derê tomar bikim?")
            }
        case .searchGoogle, .searchYouTube:
            let words = trimmed(rest)
            guard !words.isEmpty else { say("بەدوای چیدا بگەڕێم؟ هەموو ڕستەکە پێکەوە بڵێ.", "Li çi bigerim? Hemû hevokê bi hev re bêje."); break }
            say("دەگەڕێم بەدوای \(words).", "Ez li \(words) digerim.")
            if id == .searchGoogle {
                await open("https://www.google.com/search?q=\(Self.encoded(words))", "گووگڵ نەکرایەوە.", "Google venebû.")
            } else {
                await open("youtube://results?search_query=\(Self.encoded(words))", "یوتیوب نەکرایەوە.", "YouTube venebû.")
            }

        // The phone
        case .isCharging:
            guard let battery = device.battery() else { say("نازانم شەحن دەبێت یان نا.", "Ez nizanim şarj dibe an na."); break }
            if battery.charging { say("بەڵێ، بە شەحنەوەیە. پاتری لە سەدا \(n(battery.level))ە.", "Erê, li ser şarjê ye. Batarya ji sedî \(n(battery.level)) e.") }
            else { say("نەخێر، بە شەحنەوە نییە. پاتری لە سەدا \(n(battery.level))ە.", "Na, ne li ser şarjê ye. Batarya ji sedî \(n(battery.level)) e.") }
        case .isOnline:
            let turn = turn, online = await device.online()
            guard turn == self.turn else { break }
            if online { say("بەڵێ، مۆبایلەکە بە تۆڕەوە بەستراوە.", "Erê, telefon bi torê ve girêdayî ye.") }
            else { say("نەخێر، ئینتەرنێت نییە.", "Na, înternet tune ye.") }
        case .freeSpace:
            guard let bytes = device.freeSpace() else { say("نازانم چەند بۆشایی ماوە.", "Ez nizanim çend cih maye."); break }
            let gigabytes = Int(bytes / 1_000_000_000)
            if gigabytes == 0 { say("کەمتر لە ١ گێگابایت بۆشایی ماوە.", "Kêmtir ji 1 gîgabayt cih maye.") }
            else { say("نزیکەی \(n(gigabytes)) گێگابایت بۆشایی ماوە.", "Nêzîkî \(n(gigabytes)) gîgabayt cih maye.") }
        case .emergencyNumbers:
            say("ژمارەی فریاکەوتن: ١١٢", "Hejmara lezgîn: 112")
            if let person = context.book.emergency { message += "\n\(person.name): \(KurdishTime.digits(Calling.dialable(person.phone), dialect))" }
        case .showCommands:
            return app(.commandList, "ئەمە هەموو فەرمانەکانن. بۆ نموونە بڵێ: نزیکترین دەرمانخانە.", "Ev hemû ferman in. Mînak bêje: WhatsAppê veke.")
        case .undo: undo()

        // The app's own screens
        case .familyPhotos: return app(.familyPhotos, "ئەمە خێزانەکەتە.", "Ev malbata te ye.")
        case .showHistory: return app(.history, "ئەمە مێژووەکەیە.", "Ev dîrok e.")
        case .biggerText: return app(.biggerText, "نووسینەکەم گەورەتر کرد.", "Min nivîs mezintir kir.")
        case .smallerText: return app(.smallerText, "نووسینەکەم بچووکتر کرد.", "Min nivîs biçûktir kir.")
        case .darkScreen: return app(.darkScreen, "شاشەکەم ڕەش کرد.", "Min ekran reş kir.")
        case .lightScreen: return app(.lightScreen, "شاشەکەم سپی کرد.", "Min ekran spî kir.")
        case .listenAgain: return app(.listenAgain, "", "")
        case .changeDialect: return app(.changeDialect, "شێوەزارەکەت هەڵبژێرە.", "Zaravayê xwe hilbijêre.")
        case .dialPad: return app(.dialPad, "ژمارەکە بنووسە.", "Hejmarê binivîse.")
        case .findPhone: return app(.findPhone, "من لێرەم!", "Ez li vir im!")
        case .copyText, .shareText:
            let text = context.transcript
            guard !text.isEmpty else { say("هێشتا هیچ قسەیەک نییە.", "Hîn tu gotin tune ye."); break }
            if id == .copyText { return app(.copy(text), "قسەکەتم کۆپی کرد.", "Min gotina te kopî kir.") }
            put(.share(text), "ئەمە بنێرم: «\(text)»؟", "Vê bişînim: «\(text)»?")
        default: return .notMine  // unreachable: every other command is in `run`, and the tests cover all 100
        }
        return .handled
    }

    private func choice(_ id: VoiceCommandID, _ title: String) -> CommandMatch {
        CommandMatch(spec: CommandSpec(id: id, title: title, slots: []), rest: "", score: 0)
    }

    /// «دەرمانەکەی دایکم خوارد», «دوێنێ دەرمانەکەم خوارد»: not the person's own dose now, so it must not be written down.
    private func isAboutSomethingElse(_ rest: String) -> Bool {
        let small: Set = ["ئێستا", "هەر", "ئەمڕۆ", "تازە", "وا", "بەڵێ", "ئا", "خۆم", "برادەر", "پەرداخێک", "پەرداخ", "niha", "îro", "erê", "xwe", "bradar"]
        return CallMatcher.words(rest).contains { !Self.filler.contains($0) && !small.contains($0) }
    }

    private func app(_ action: AppAction, _ sorani: String, _ kurmanji: String) -> Outcome {
        switch action {
        case .biggerText, .smallerText, .darkScreen, .lightScreen, .copy: store.forgetChange()
        default: break
        }
        say(sorani, kurmanji)
        return .app(action)
    }

    /// Without the small words around it: «بۆ هەولێر» → «هەولێر».
    private func trimmed(_ text: String, _ small: Set<String> = filler) -> String {
        var words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        while let first = words.first, small.contains(first.lowercased()) { words.removeFirst() }
        while let last = words.last, small.contains(last.lowercased()) { words.removeLast() }
        return words.joined(separator: " ")
    }

    // MARK: The local file

    private func failedToSave() { say("نەمتوانی پاشەکەوتی بکەم.", "Min nikarî tomar bikim.") }

    @discardableResult
    private func save(_ edit: (inout CommandStore.Records) -> Void, _ sorani: String, _ kurmanji: String) -> Bool {
        let saved = store.load() && store.change(edit)
        if saved { say(sorani, kurmanji) } else { failedToSave() }
        return saved
    }

    // MARK: Undo

    private func nothingToUndo() { say("هیچ گۆڕانکارییەک نییە بۆ گەڕاندنەوە.", "Tu guherîn tune ye.") }

    private func undone() {
        if store.undo() { say("باشە، دوایین گۆڕانکاریم گەڕاندەوە.", "Baş e, min guherîna dawî vegerand.") } else { failedToSave() }
    }

    /// Only the very last change. Putting something back happens at once; taking something away is a deletion, so it asks.
    private func undo() {
        switch store.last {
        case nil: nothingToUndo()
        case .timer:
            if live(store.timers.timer) != nil { stopTimer() } else { nothingToUndo() }
        case .wake:
            guard let wake = live(store.timers.wake) else { return nothingToUndo() }
            askCancelWake(wake)
        case .records(let before):
            guard let (sorani, kurmanji) = added(since: before) else { return undone() }
            guard needsUnlocked() else { return }  // it may read a note aloud
            put(.undo, "ئەمە بسڕمەوە: \(sorani)؟", "Vê jê bibim: \(kurmanji)?")
        }
    }

    /// What undoing would delete, in words.
    private func added(since before: CommandStore.Records) -> (String, String)? {
        let current = store.records
        if current.notes.count > before.notes.count, let note = current.notes.last { return (note.text, note.text) }
        if current.list.count > before.list.count {
            let items = current.list.dropFirst(before.list.count).joined(separator: "، ")
            return (items, items)
        }
        if current.pressure.count > before.pressure.count, let reading = current.pressure.last { return ("پەستانی خوێن \(reading.text)", "tansiyon \(reading.text)") }
        if current.sugar.count > before.sugar.count, let reading = current.sugar.last { return ("شەکر \(reading.text)", "şekir \(reading.text)") }
        if current.medicine.count > before.medicine.count { return ("تۆماری خواردنی دەرمان", "tomara derman") }
        if current.water.count > before.water.count { return ("تۆماری ئاو خواردنەوە", "tomara avê") }
        if current.home != nil, before.home == nil { return ("شوێنی ماڵەوە", "cihê malê") }
        if current.birthYear != nil, before.birthYear == nil { return ("ساڵی لەدایکبوون", "sala jidayikbûnê") }
        if current.dinarsPer100Dollars != nil, before.dinarsPer100Dollars == nil { return ("نرخی دۆلار", "nirxê dolar") }
        return nil
    }

    var knowsHome: Bool { store.load() && store.records.home != nil }

    /// For Settings: home was saved in the wrong place, or the person moved.
    /// False when it couldn't be saved; `message` then says so.
    @discardableResult
    func forgetHome() -> Bool { save({ $0.home = nil }, "ماڵەکەتم لەبیر کرد.", "Min mala te ji bîr kir.") }

    private func write(_ rest: String, to log: WritableKeyPath<CommandStore.Records, [CommandStore.Note]>, _ sorani: String, _ kurmanji: String) {
        let text = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !KurdishNumbers.all(in: text).isEmpty else { return say("ژمارەکە بڵێ، بۆ نموونە: \(sorani).", "Hejmarê bêje, mînak: \(kurmanji).") }
        save({ $0[keyPath: log].append(.init(text: text, date: now())) }, "نووسیم: \(text).", "Min nivîsî: \(text).")
    }

    private func show(_ log: [CommandStore.Note], _ sorani: String, _ kurmanji: String) {
        guard !log.isEmpty else { return say("هیچ نووسراوێک نییە بۆ \(sorani).", "Ji bo \(kurmanji) tiştek nehatiye nivîsîn.") }
        say("\(sorani):", "\(kurmanji):")
        message += log.suffix(5).reversed().map { "\n\($0.text) (\(when($0.date)))" }.joined()
    }

    // MARK: Timers and the wake-up alarm

    private func running(_ alarm: CommandStore.Alarm?) -> CommandStore.Alarm? { alarm.flatMap { $0.end > now() ? $0 : nil } }
    /// Still to come, or ringing now.
    private func live(_ alarm: CommandStore.Alarm?) -> CommandStore.Alarm? { running(alarm) ?? alarm.flatMap { device.isRinging($0.id) ? $0 : nil } }

    /// One timer and one wake-up alarm at a time: a new one replaces the old one, after it is safely set.
    private func setAlarm(wake: Bool) async {
        let length = wake ? nil : KurdishNumbers.seconds(in: heard)
        guard let end = length.map({ now().addingTimeInterval($0) }) ?? (wake ? wakeTime() : clockTime()) else {
            return wake ? say("سەعات چەند هەڵتبستێنم؟ بڵێ: سەعات ٧ هەڵمبستێنە.", "Saet çendan te şiyar bikim? Bêje: saet 7 min şiyar bike.")
                        : say("بۆ چەند خولەک؟ بڵێ: تایمەر بۆ ١٠ خولەک دابنێ.", "Ji bo çend deqeyan? Bêje: tîmerê ji bo 10 deqeyan deyne.")
        }
        let id = UUID()
        let title = wake ? (latin ? "Dema şiyarbûnê ye" : "کاتی هەستانە") : (latin ? "Dem qediya" : "کاتەکە تەواو بوو")
        if device.wouldAsk(.alarm), !needsUnlocked() { return }
        let turn = turn
        let scheduled = await device.schedule(id, end, title)
        guard turn == self.turn else { return device.cancelAlarm(id) }
        switch scheduled {
        case .unsupported: return say("ئەمە وەشانێکی نوێتری iPhone ی دەوێت. لە ڕێکخستنەکان نوێی بکەرەوە.", "Ji bo vê guhertoyeke nûtir a iPhone lazim e.")
        case .denied: return say("ڕێگە بدە بە زەنگەکان لە ڕێکخستنەکان.", "Di Mîhengan de destûrê bide alarman.")
        case .failed: return say("زەنگەکە دانەنرا. دووبارە هەوڵ بدەوە.", "Alarm nehat danîn. Dîsa biceribîne.")
        case .done: break
        }
        let old = live(wake ? store.timers.wake : store.timers.timer)
        guard store.change(as: wake ? .wake : .timer, timers: { if wake { $0.wake = .init(id: id, end: end) } else { $0.timer = .init(id: id, end: end) } }) else {
            device.cancelAlarm(id)  // an alarm nobody could stop by voice is worse than none
            return failedToSave()
        }
        if let old { device.cancelAlarm(old.id) }
        if wake { say("\(when(end)) هەڵتدەستێنم، تەنها یەک جار.", "Ez ê te \(when(end)) şiyar bikim, tenê carekê.") }
        else if let length { say("تایمەرم دانا بۆ \(span(length)).", "Min tîmer danî: \(span(length)).") }
        else { say("تایمەرم دانا بۆ \(when(end)).", "Min tîmer danî: \(when(end)).") }
        if old != nil { message += latin ? " Yê berê hat rakirin." : " ئەوەی پێشووم لابرد." }
    }

    private func clockTime() -> Date? {
        ReminderParser.parse("بیرخەرەوە " + KurdishNumbers.tokens(heard).joined(separator: " "), now: now(), calendar: calendar)?.date
    }

    /// Like a reminder's time, but a bare "at 7" means the morning: nobody asks to be woken at 7 in the evening without saying so.
    private func wakeTime() -> Date? {
        let words = ReminderParser.words(heard).keys
        let relative = ["دوای", "پاش", "لەدوای", "لەپاش", "تر", "دیکە", "pisti"].contains(where: words.contains)
        if relative, let length = KurdishNumbers.seconds(in: heard) { return now().addingTimeInterval(length) }
        guard let date = clockTime() else { return nil }
        let parts = ["بەیانی", "سپێدە", "سپێدێ", "نیوەڕۆ", "ئێوار", "ئێڤار", "شەو", "شەڤ", "ئەمشەو", "ئێمشەڤ", "عەسر", "sibeh", "evar", "sev", "isev", "nivro"]
        let saysPart = words.contains { word in parts.contains(where: word.hasPrefix) }
        let says24 = words.contains { (13...23).contains(Int(KurdishTime.digits($0, .kurmanji).split(separator: ":").first ?? "") ?? ReminderParser.number($0) ?? 0) }
        guard !saysPart, !says24, calendar.component(.hour, from: date) >= 16 else { return date }
        let morning = date.addingTimeInterval(-12 * 3600)
        return morning > now() ? morning : calendar.date(byAdding: .day, value: 1, to: morning)
    }

    private func stopTimer() {
        let ringing = [store.timers.timer, store.timers.wake].compactMap { $0 }.filter { device.isRinging($0.id) }
        if !ringing.isEmpty {  // silence it first; the file only helps us remember
            ringing.forEach { device.cancelAlarm($0.id) }
            let ids = ringing.map(\.id)
            _ = store.change(timers: {
                if let timer = $0.timer, ids.contains(timer.id) { $0.timer = nil }
                if let wake = $0.wake, ids.contains(wake.id) { $0.wake = nil }
            })
            say("زەنگەکەم وەستاند.", "Min zengil rawestand.")
        } else if let timer = running(store.timers.timer) {
            guard store.change(timers: { $0.timer = nil }) else { return failedToSave() }
            device.cancelAlarm(timer.id)
            say("تایمەرەکەم وەستاند.", "Min tîmer rawestand.")
        } else if let start = store.timers.stopwatch {
            guard store.change(timers: { $0.stopwatch = nil }) else { return failedToSave() }
            let passed = span(now().timeIntervalSince(start))
            say("وەستا: \(passed).", "Rawestiya: \(passed).")
        } else if let wake = running(store.timers.wake) {
            askCancelWake(wake)
        } else { say("هیچ تایمەرێک نییە.", "Tu tîmer tune ye.") }
    }

    private func askCancelWake(_ wake: CommandStore.Alarm) {
        put(.cancelWake, "زەنگی هەستان لابەم، \(when(wake.end))؟", "Alarma şiyarbûnê rakim, \(when(wake.end))?")
    }

    /// «٣ خولەک و ٢٠ چرکە»; from one hour up, whole minutes.
    private func span(_ interval: TimeInterval) -> String {
        var seconds = max(0, Int(interval.rounded()))
        if seconds >= 3600 { seconds = Int((Double(seconds) / 60).rounded()) * 60 }
        let parts = [(seconds / 3600, "کاتژمێر", "saet"), (seconds / 60 % 60, "خولەک", "deqe"), (seconds % 60, "چرکە", "saniye")]
            .filter { $0.0 > 0 }.map { "\(n($0.0)) \(latin ? $0.2 : $0.1)" }
        return parts.isEmpty ? (latin ? "0 saniye" : "٠ چرکە") : parts.joined(separator: latin ? " û " : " و ")
    }

    // MARK: Reminders

    private func occurrence(of item: Reminder, on date: Date) -> Date? {
        if item.frequency == .once { return calendar.isDate(item.date, inSameDayAs: date) ? item.date : nil }
        if item.frequency == .weekly, calendar.component(.weekday, from: item.date) != calendar.component(.weekday, from: date) { return nil }
        let clock = calendar.dateComponents([.hour, .minute], from: item.date)
        guard let time = calendar.date(bySettingHour: clock.hour!, minute: clock.minute!, second: 0, of: date),
              time >= calendar.startOfDay(for: item.date), item.end.map({ time < $0 }) ?? true else { return nil }
        return time
    }

    private func next(_ item: Reminder) -> Date? {
        if item.frequency == .once { return item.date > now() ? item.date : nil }
        let from = item.date > now() ? item.date : now()
        return (0...7).compactMap { calendar.date(byAdding: .day, value: $0, to: from) }
            .compactMap { occurrence(of: item, on: $0) }.first { $0 > now() }
    }

    // MARK: Prayer, sun, qibla

    /// Today's five prayers (or another day's), to the minute. Empty where the formula has no answer (far north).
    private func prayers(_ offset: Int) -> [Date] {
        let start = day(offset)
        let hours = QuickAnswer.prayerTimes(on: start, at: lastPlace ?? QuickAnswer.erbil, calendar: calendar)
        guard hours.allSatisfy(\.isFinite) else { return [] }
        return hours.map { start.addingTimeInterval(($0 * 60).rounded() * 60) }
    }

    private func prayer(until: Bool) {
        let names = latin ? ["Sibê", "Nîvro", "Esr", "Êvar", "Şev"] : ["بەیانی", "نیوەڕۆ", "عەسر", "ئێوارە", "خەوتنان"]
        let all = Array(zip(names, prayers(0))) + Array(zip(names, prayers(1)))
        guard let (name, time) = all.first(where: { $0.1 > now() }) else { return noSun() }
        let at = lastPlace == nil ? (latin ? " (ji bo Hewlêrê)" : " (بۆ هەولێر)") : ""
        if until {
            let left = span((time.timeIntervalSince(now()) / 60).rounded(.up) * 60)
            say("\(left) ماوە بۆ بانگی \(name)\(at).", "\(left) maye ji bo nimêja \(name)\(at).")
        } else {
            say("بانگی داهاتوو: \(name)، \(when(time))\(at).", "Nimêja din: \(name), \(when(time))\(at).")
        }
    }

    private func sun(rise: Bool) {
        let time = [0, 1].compactMap { offset -> Date? in
            let start = day(offset)
            let hours = QuickAnswer.prayerTimes(on: start, at: lastPlace ?? QuickAnswer.erbil, calendar: calendar)
            // The noon and sunset prayers are solar noon and sunset; sunrise is as long before noon as sunset is after.
            let hour = rise ? 2 * hours[1] - hours[3] : hours[3]
            return hour.isFinite ? start.addingTimeInterval((hour * 60).rounded() * 60) : nil
        }.first { $0 > now() }
        guard let time else { return noSun() }
        let at = lastPlace == nil ? (latin ? " (ji bo Hewlêrê)" : " (بۆ هەولێر)") : ""
        if rise { say("خۆر هەڵدێت: \(when(time))\(at).", "Roj hildê: \(when(time))\(at).") }
        else { say("خۆر ئاوا دەبێت: \(when(time))\(at).", "Roj diçe ava: \(when(time))\(at).") }
    }

    private func noSun() { say("ببورە، ناتوانم کاتەکە بۆ ئەو شوێنە حیساب بکەم.", "Bibore, ez nikarim demê ji bo wî cihî hesab bikim.") }

    private func qibla() async {
        guard let here = await locate() else { return }
        let rad = Double.pi / 180, mecca = (latitude: 21.4225 * rad, longitude: 39.8262 * rad)
        let latitude = here.latitude * rad, turn = mecca.longitude - here.longitude * rad
        let angle = atan2(sin(turn) * cos(mecca.latitude),
                          cos(latitude) * sin(mecca.latitude) - sin(latitude) * cos(mecca.latitude) * cos(turn)) / rad
        let degrees = (angle + 360).truncatingRemainder(dividingBy: 360)
        let names = latin ? ["bakur", "rojhilat", "başûr", "rojava"] : ["باکوور", "ڕۆژهەڵات", "باشوور", "ڕۆژئاوا"]
        let nearest = Int((degrees / 90).rounded()), off = degrees - Double(nearest) * 90
        let main = names[nearest % 4], side = names[(nearest + (off > 0 ? 1 : 3)) % 4]
        let sorani = abs(off) < 5 ? main : abs(off) <= 30 ? "\(main)، کەمێک بەرەو \(side)" : "نێوان \(main) و \(side)"
        let kurmanji = abs(off) < 5 ? main : abs(off) <= 30 ? "\(main), hinekî ber bi \(side)" : "navbera \(main) û \(side)"
        let shown = n(Int(degrees.rounded()) % 360)
        say("قیبلە: \(sorani). لەسەر قیبلەنما \(shown) پلە.", "Qible: \(kurmanji). Li ser pûsûlayê \(shown) pile.")
    }

    // MARK: Dates

    private var hijri: Calendar {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = calendar.timeZone
        return hijri
    }

    /// The next such day, today included.
    private func next(_ calendar: Calendar, _ fields: DateComponents) -> Date {
        calendar.nextDate(after: day(0).addingTimeInterval(-1), matching: fields, matchingPolicy: .nextTime)!
    }

    private func days(to date: Date) -> Int { calendar.dateComponents([.day], from: day(0), to: date).day! }

    /// Ramadan and Eid depend on seeing the moon, so the date can move.
    private func holy(_ sorani: String, _ kurmanji: String, _ date: Date) {
        let days = days(to: date)
        if days == 0 { return say("بەپێی ڕۆژژمێر، ئەمڕۆ \(sorani)ە. لەوانەیە ڕۆژێک جیاواز بێت.", "Li gor salnameyê îro \(kurmanji) e. Dibe ku rojekê cuda be.") }
        say("\(sorani): \(fullDate(date))، \(n(days)) ڕۆژی ماوە. لەوانەیە ڕۆژێک جیاواز بێت.",
            "\(kurmanji): \(fullDate(date)), \(n(days)) roj mane. Dibe ku rojekê cuda be.")
    }

    /// Sorani and Kurmanji name, other names, time zone. Where a country has several, its largest Kurdish or main city.
    private static let countries: [([String], String, String)] = [
        (["ئەڵمانیا", "almanya", "elmanya"], "Almanya", "Europe/Berlin"), (["سوید", "siwêd", "swêd"], "Swêd", "Europe/Stockholm"),
        (["بەریتانیا", "ئینگلتەرا", "ئینگلیز", "لەندەن", "brîtanya", "îngilîstan", "london"], "Brîtanya", "Europe/London"),
        (["هۆڵەندا", "holenda", "holland"], "Holenda", "Europe/Amsterdam"), (["نەرویج", "نۆرویج", "norwêc"], "Norwêc", "Europe/Oslo"),
        (["دانیمارک", "danîmarka"], "Danîmarka", "Europe/Copenhagen"), (["فینلەندا", "فینلاند", "fînlanda"], "Fînlanda", "Europe/Helsinki"),
        (["فەڕەنسا", "fransa", "ferensa"], "Fransa", "Europe/Paris"), (["نەمسا", "awistirya", "nemsa"], "Awistirya", "Europe/Vienna"),
        (["سویسرا", "swîsre"], "Swîsre", "Europe/Zurich"), (["بەلجیکا", "بەلژیکا", "belçîka"], "Belçîka", "Europe/Brussels"),
        (["ئیتاڵیا", "îtalya"], "Îtalya", "Europe/Rome"), (["یۆنان", "yewnanistan", "yûnan"], "Yewnanistan", "Europe/Athens"),
        (["تورکیا", "tirkiye", "turkiye"], "Tirkiye", "Europe/Istanbul"), (["ئێران", "îran"], "Îran", "Asia/Tehran"),
        (["سوریا", "sûriye"], "Sûriye", "Asia/Damascus"), (["سعودیە", "سعودیا", "siûdî"], "Siûdî", "Asia/Riyadh"),
        (["ئیمارات", "دوبەی", "dubai", "îmarat"], "Îmarat", "Asia/Dubai"), (["ڕووسیا", "rûsya"], "Rûsya (Mosko)", "Europe/Moscow"),
        (["نیویۆرک", "ئەمریکا", "ئەمەریکا", "amerîka", "emrîka"], "Amerîka (New York)", "America/New_York"),
        (["کەنەدا", "kanada"], "Kanada (Toronto)", "America/Toronto"), (["ئوسترالیا", "australya", "awistralya"], "Awistralya (Sydney)", "Australia/Sydney"),
    ]
    private static let cities = ["America/New_York": "ئەمریکا (نیویۆرک)", "America/Toronto": "کەنەدا (تۆرۆنتۆ)",
                                 "Australia/Sydney": "ئوسترالیا (سیدنی)", "Europe/Moscow": "ڕووسیا (مۆسکۆ)"]

    private func timeAbroad() {
        // One spelling for letters the models mix up: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی.
        func plain(_ text: String) -> String {
            let same: [Character: Character] = ["ڵ": "ل", "ڕ": "ر", "ۆ": "و", "ێ": "ی"]
            return String(KurdishText.letters(text.lowercased()).folding(options: .diacriticInsensitive, locale: nil).map { same[$0] ?? $0 })
        }
        let words = CallMatcher.words(heard).map(plain)
        guard let (names, kurmanji, zone) = Self.countries.first(where: { names, _, _ in names.contains { name in words.contains { $0.hasPrefix(plain(name)) } } }),
              let timeZone = TimeZone(identifier: zone) else {
            return say("کام وڵات؟ بۆ نموونە بڵێ: لە ئەڵمانیا سەعات چەندە؟", "Kîjan welat? Mînak bêje: li Almanya saet çend e?")
        }
        var there = calendar
        there.timeZone = timeZone
        let clock = KurdishTime.clock(now(), dialect: dialect, calendar: there)
        say("ئێستا لە \(Self.cities[zone] ?? names[0]): \(clock).", "Niha li \(kurmanji): \(clock).")
    }

    // MARK: Dollars

    /// "The dollar is 150,000" saves a rate; "20 dollars to dinars" uses it. The app never looks a rate up.
    private func dollars() {
        let numbers = KurdishNumbers.all(in: heard)
        let words = ReminderParser.words(heard).keys
        if words.contains(where: { word in ["نرخ", "بەهای", "nirx", "biha"].contains(where: word.hasPrefix) }) {
            // People quote the rate for 100 dollars (150,000, or just 150) or for one (1,500).
            let per100: Int? = switch numbers.max() ?? 0 {
            case 100..<1000: numbers.max()! * 1000
            case 1000..<10_000: numbers.max()! * 100
            case 10_000..<1_000_000: numbers.max()!
            default: nil
            }
            if let per100 {
                save({ $0.dinarsPer100Dollars = per100 }, "باشە، ١٠٠ دۆلار بە \(amount(per100)) دینار.", "Baş e, 100 dolar \(amount(per100)) dînar e.")
                return
            }
        } else if let rate = store.records.dinarsPer100Dollars {
            let dollars = numbers.max() ?? 100
            guard dollars <= 1_000_000_000 else { return say("ئەو ژمارەیە زۆر گەورەیە.", "Ew hejmar pir mezin e.") }
            let dinars = amount(dollars * rate / 100)
            return say("\(amount(dollars)) دۆلار دەکاتە \(dinars) دینار، بە نرخی پاشەکەوتکراو: ١٠٠ دۆلار بە \(amount(rate)).",
                       "\(amount(dollars)) dolar dike \(dinars) dînar, bi nirxê tomarkirî: 100 dolar \(amount(rate)).")
        }
        say("نرخی دۆلارم پێ بڵێ، بۆ نموونە: نرخی سەد دۆلار ١٥٠ هەزار دینارە.", "Nirxê dolar bêje, mînak: nirxê sed dolar 150 hezar dînar e.")
    }

    /// «١٥٠ هەزار», easier to hear and read than ١٥٠٠٠٠.
    private func amount(_ number: Int) -> String {
        let parts = [(number / 1_000_000, " ملیۆن", " mîlyon"), (number / 1000 % 1000, " هەزار", " hezar"), (number % 1000, "", "")]
            .filter { $0.0 > 0 }.map { n($0.0) + (latin ? $0.2 : $0.1) }
        return parts.isEmpty ? n(0) : parts.joined(separator: latin ? " û " : " و ")
    }

    // MARK: Maps

    private func near(_ query: String, _ sorani: String, _ kurmanji: String) async {
        say("بەدوای نزیکترین \(sorani) دەگەڕێم لە نەخشە.", "Ez li nexşeyê li \(kurmanji) ya herî nêzîk digerim.")
        await openMaps("search?query=\(Self.encoded(query))")
    }

    private func openMaps(_ path: String) async {
        await open("https://maps.apple.com/" + path, "نەخشە نەکرایەوە.", "Nexşe venebû.")
    }
}

// MARK: - Spoken numbers

/// Numbers as people say them: «سەد و بیست», «هەزار و نۆسەد و پەنجا», «بیست و پێنج خولەک», 120.
enum KurdishNumbers {
    private static let big: [String: Int] = [
        "شەست": 60, "حەفتا": 70, "هەفتا": 70, "هەشتا": 80, "هەشتێ": 80, "نەوەد": 90, "نۆت": 90, "سەد": 100, "هەزار": 1000,
        "sest": 60, "hefte": 70, "heste": 80, "not": 90, "nod": 90, "sed": 100, "hezar": 1000,
    ]

    private static func value(_ word: String) -> Int? {
        if !word.isEmpty, word.allSatisfy({ $0.wholeNumberValue != nil }) { return Int(KurdishTime.digits(word, .kurmanji).map { String($0.wholeNumberValue!) }.joined()) }
        for word in [word, word.count > 3 && "ەیe".contains(word.last!) ? String(word.dropLast()) : word] {  // «هەزارە»: it is a thousand
            if let value = big[word] { return value }
            for hundred in ["سەد", "sed"] where word.hasSuffix(hundred) {
                if let n = ReminderParser.number(String(word.dropLast(hundred.count))), (2...9).contains(n) { return n * 100 }
            }
        }
        return ReminderParser.number(word)
    }

    /// The words of a sentence with every spoken number written in digits.
    static func tokens(_ text: String) -> [String] {
        let (raw, keys) = ReminderParser.words(text)
        var out: [String] = []
        var total: Int?, grain = 1, and = false  // `grain`: only smaller numbers can still be added
        func flush() {
            if let total { out.append("\(total)") }
            if and { out.append("و") }
            total = nil
            and = false
        }
        for (word, key) in zip(raw, keys) {
            guard let v = value(key) else {
                if total != nil, !and, ["و", "u"].contains(key) { and = true } else { flush(); out.append(word) }
                continue
            }
            let size = v % 1000 == 0 ? 1000 : v % 100 == 0 ? 100 : v >= 20 && v % 10 == 0 ? 10 : 1
            let digits = key.first!.isNumber
            if let sum = total {
                if !and, v == 1000 && sum < 1000 || v == 100 && sum < 10 { total = sum * v; grain = v; continue }
                if and, !digits, v > 0, v < grain { total = sum + v; grain = min(grain, size); and = false; continue }
                flush()
            }
            total = v
            grain = digits || v == 0 ? 1 : size
        }
        flush()
        return out
    }

    static func all(in text: String) -> [Int] { tokens(text).compactMap { Int($0) } }

    /// «نان و شیر» → two things.
    static func parts(_ text: String) -> [String] {
        text.replacingOccurrences(of: "،", with: " و ").replacingOccurrences(of: ",", with: " و ")
            .split(whereSeparator: \.isWhitespace).split { $0 == "و" || $0 == "û" }.map { $0.joined(separator: " ") }
    }

    /// The length of time said, in seconds: «١ کاتژمێر و ٣٠ خولەک», «سەعاتێک و نیو». nil for a clock time («سەعات ٥») or none.
    /// ReminderParser reads only one unit and hears «بیست و پێنج خولەک» as 5 minutes, so it isn't used here.
    static func seconds(in text: String) -> TimeInterval? {
        let keys = ReminderParser.words(tokens(text).joined(separator: " ")).keys
        let units: [([String], Double)] = [(["چرکە", "سانیە", "saniye", "cirke"], 1), (["خولەک", "دەقیقە", "دەقە", "deq", "xulek"], 60),
                                           (["چارەک", "caryek"], 900), (["سەعات", "کاتژمێر", "سەعەت", "ساعەت", "saet", "seet", "demjimer"], 3600)]
        let halves: Set = ["نیو", "نیڤ", "niv"]
        var total = 0.0
        for (i, key) in keys.enumerated() {
            guard let unit = units.first(where: { $0.0.contains(where: key.hasPrefix) })?.1 else { continue }
            let before = i > 0 ? keys[i - 1] : "", after = i + 1 < keys.count ? keys[i + 1] : ""
            var amount: Double
            if let n = Double(before) { amount = n }
            else if halves.contains(before) { amount = 0.5 }
            else if key.hasSuffix("ێک") || key.hasSuffix("ek") && unit != 900 || unit == 900 { amount = 1 }
            else if unit == 3600, Int(after) != nil || after.contains(":") { return nil }
            else { continue }
            if ["و", "u"].contains(after), i + 2 < keys.count, halves.contains(keys[i + 2]),
               !(i + 3 < keys.count && units.contains { $0.0.contains(where: keys[i + 3].hasPrefix) }) { amount += 0.5 }
            total += amount * unit
        }
        return total > 0 ? total : nil
    }
}

// MARK: - The local file

/// What the person asked to keep, in one small JSON file on this phone: not backed up, never sent.
/// A field added later must be optional, or older files would count as damaged.
final class CommandStore {
    struct Note: Codable, Equatable {
        var id = UUID()
        var text: String
        var date: Date
    }
    struct Alarm: Codable, Equatable {
        var id: UUID
        var end: Date
    }
    struct Records: Codable, Equatable {
        var notes: [Note] = [], list: [String] = []
        var pressure: [Note] = [], sugar: [Note] = []
        var water: [Date] = [], medicine: [Date] = []
        var birthYear: Int?, dinarsPer100Dollars: Int?
        /// Latitude and longitude.
        var home: [Double]?
    }
    /// Apart from `Records`, so "undo" never loses track of an alarm that will still ring.
    struct Timers: Codable, Equatable {
        var timer: Alarm?, wake: Alarm?, stopwatch: Date?
    }
    private struct Saved: Codable {
        var records = Records()
        var timers = Timers()
    }

    private let file: URL
    private var saved: Saved?
    /// The last change the person made, for "undo". Anything that changes something later replaces or forgets it.
    enum Change { case records(before: Records), timer, wake }
    private(set) var last: Change?
    var records: Records { saved?.records ?? Records() }
    var timers: Timers { saved?.timers ?? Timers() }

    init(file: URL) { self.file = file }

    /// False when there is a file that can't be read now (phone not unlocked since it started): then nothing may overwrite it.
    func load() -> Bool {
        if saved != nil { return true }
        guard FileManager.default.fileExists(atPath: file.path) else { saved = Saved(); return true }
        guard let data = try? Data(contentsOf: file) else { return false }
        do { saved = try JSONDecoder().decode(Saved.self, from: data) }
        catch {
            let aside = file.appendingPathExtension("damaged-\(Int(Date.now.timeIntervalSince1970))")
            guard (try? FileManager.default.moveItem(at: file, to: aside)) != nil else { return false }
            print("Voice command file unreadable, kept aside: \(error)")
            saved = Saved()
        }
        return true
    }

    func change(_ edit: (inout Records) -> Void) -> Bool {
        guard var next = saved else { return false }
        edit(&next.records)
        guard write(next) else { return false }
        last = .records(before: records)
        saved = next
        return true
    }

    func change(as change: Change? = nil, timers edit: (inout Timers) -> Void) -> Bool {
        guard var next = saved else { return false }
        edit(&next.timers)
        guard write(next) else { return false }
        saved = next
        last = change
        return true
    }

    func forgetChange() { last = nil }

    /// Takes back the last change to the records; timers are stopped by `VoiceCommands`, which can silence them.
    func undo() -> Bool {
        guard case .records(let before) = last, var next = saved else { return false }
        next.records = before
        guard write(next) else { return false }
        saved = next
        last = nil
        return true
    }

    private func write(_ saved: Saved) -> Bool {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            #if os(iOS)
            // Readable after the first unlock, like History.
            try JSONEncoder().encode(saved).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try JSONEncoder().encode(saved).write(to: file, options: .atomic)
            #endif
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var url = file
            try url.setResourceValues(values)
            return true
        } catch {
            print("Voice command file not saved: \(error)")
            return false
        }
    }
}
