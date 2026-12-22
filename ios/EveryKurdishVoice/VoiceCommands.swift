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
        case normalText, settings, keepScreenOn, letScreenSleep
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
        /// Also alarms this app no longer has on file. False when one is still set.
        var cancelAllAlarms: @MainActor () -> Bool
        var isRinging: @MainActor (UUID) -> Bool
        /// nil without permission.
        var contacts: @MainActor () async -> [Person]?
        var battery: @MainActor () -> (level: Int, charging: Bool)?
        var online: @MainActor () async -> Bool
        /// Bytes.
        var freeSpace: @MainActor () -> Int64?
        /// Per cent. No app may change it.
        var volume: @MainActor () -> Int? = { nil }
    }

    @Published var message = ""
    @Published private(set) var choices: [CommandMatch] = []
    @Published private(set) var people: [Person] = []
    @Published var camera: CameraUse?

    var confirming: Bool { question != nil && inTime }
    var waiting: Bool { asked && inTime }
    var expired: Bool { asked && !inTime }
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
        case deleteNote(UUID), clearNotes, clearList, removeItem(String), saveHome, cancelWake, undo
        case logDose(Date), delete(HealthRecord)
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
    /// Replies and buttons are Kurmanji.
    private(set) var latin = false
    /// The yes and no buttons.
    var answers: [String] { CallMatcher.yesNo(kurmanji: latin) }
    /// The command was chosen from the shown ones, so the sentence itself needn't be clear.
    private var picked = false
    /// The health note just read out, and until when a bare «بیسڕەوە» means it.
    private var shown: (kind: HealthRecord.Kind, until: Date)?
    /// Which proverb, riddle and story came last, and the riddle's answer. In memory only.
    private var told: (proverb: Int?, riddle: Int?, story: Int?, answer: String?) = (nil, nil, nil, nil)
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

    /// What the words mean, without doing anything: for `Routing`. Off the main actor, because matching can take a while.
    func find(_ text: String) async -> CommandResult {
        if let deletion = deletion(text) { return deletion }
        let match = match
        return await Task.detached(priority: .userInitiated) { match(text) }.value
    }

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
    /// that sentence is then a new request. An answer after 60 s is too late. `found` is what `find` said, if already asked.
    func receive(_ text: String, found: CommandResult? = nil, context: Context) async -> Outcome {
        let found = found ?? deletion(text) ?? match(text)
        shown = nil
        picked = false
        var clearCommand = false
        if case .run = found { clearCommand = true }
        if CallMatcher.asksForHelp(text) {  // never keep a cry for help from Calling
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
        let titles = matches.map { $0.spec.title(kurmanji: latin) }.joined(separator: "، ")
        say("کامیان؟ \(titles)", "Kîjan? \(titles)")
    }

    /// A tap on one of the `choices`.
    @discardableResult
    func pick(_ match: CommandMatch, context: Context) async -> Outcome {
        clear()
        picked = true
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
        latin = KurdishText.isKurmanji(text) == true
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
            guard !clearCommand, CallMatcher.answer(text) == true else { return nil }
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
        let titled = choices.filter { Set(words).isSubset(of: CallMatcher.words($0.spec.title + " " + ($0.spec.kurmanji ?? ""))) }
        if titled.count == 1 { return titled[0] }
        if choices.count == 1, CallMatcher.answer(text) == true { return choices[0] }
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
        case .clearNotes: save({ $0.notes = [] }, "هەموو تێبینییەکانم سڕییەوە.", "Min hemû not jê birin.")
        case .removeItem(let item): save({ records in records.list.firstIndex(of: item).map { _ = records.list.remove(at: $0) } }, "«\(item)»م لە لیستەکە لابرد.", "Min «\(item)» ji lîsteyê derxist.")
        case .clearList: save({ $0.list = [] }, "لیستەکەم سڕییەوە.", "Min lîste vala kir.")
        case .saveHome:
            guard let place = await locate() else { break }
            save({ $0.home = [place.latitude, place.longitude] }, "ئێرەم وەک ماڵەکەت پاشەکەوت کرد. دواتر بڵێ: بمبە بۆ ماڵەوە.",
                 "Min ev der wek mala te tomar kir.")
        case .cancelWake:
            if let wake = store.timers.wake { device.cancelAlarm(wake.id) }
            if store.change(timers: { $0.wake = nil }) { say("زەنگی هەستانم لابرد.", "Min alarma şiyarbûnê rakir.") } else { failedToSave() }
        case .undo: undone()
        case .logDose(let date): logDose(date)
        case .delete(let record):
            if delete(record) { say("سڕییەوە.", "Min jê bir.") } else { failedToSave() }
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
        .sendHowAreYou: ("چۆنی؟", "Tu çawa yî?"),
        .sendWhenComing: ("کەی دێیت؟", "Tu kengî têyî?"),
        .sendComeHere: ("تکایە وەرە بۆ لام.", "Ji kerema xwe were cem min."),
        .sendMissYou: ("بیرت دەکەم.", "Min bêriya te kiriye."),
        .sendHappyEid: ("جەژنت پیرۆز بێت.", "Cejna te pîroz be."),
        .sendHappyNewroz: ("نەورۆزت پیرۆز بێت.", "Newroza te pîroz be."),
        .sendHappyBirthday: ("ڕۆژی لەدایکبوونت پیرۆز بێت.", "Rojbûna te pîroz be."),
        .sendCondolence: ("سەرەخۆشیت لێ دەکەم.", "Serê te sax be."),
        .sendGetWell: ("هیوادارم زوو چاک ببیتەوە.", "Derbasbûyî be."),
        .sendAtHome: ("لە ماڵەوەم.", "Ez li malê me."),
        .sendCantTalk: ("ئێستا ناتوانم قسە بکەم.", "Ez niha nikarim biaxivim."),
        .sendCallLater: ("دواتر تەلەفۆنت بۆ دەکەم.", "Ez ê paşê telefonî te bikim."),
        .sendPickMeUp: ("تکایە وەرە بەدوامدا.", "Ji kerema xwe were min bibe."),
        .sendWater: ("تکایە ئاو بهێنە.", "Ji kerema xwe av bîne."),
    ]

    /// What opens, and its name in Sorani and Kurmanji. The iPhone's own apps have no documented links for this, except Messages:
    /// if one stops working, the reply says that it didn't open.
    private static let apps: [VoiceCommandID: (String, String, String)] = [
        .openWhatsApp: ("whatsapp://", "واتساپ", "WhatsApp"), .openYouTube: ("youtube://", "یوتیوب", "YouTube"),
        .openFacebook: ("fb://", "فەیسبووک", "Facebook"), .openMessenger: ("fb-messenger://", "مەسنجەر", "Messenger"),
        .openViber: ("viber://", "ڤایبەر", "Viber"), .openInstagram: ("instagram://", "ئینستاگرام", "Instagram"),
        .openTikTok: ("tiktok://", "تیکتۆک", "TikTok"), .openTelegram: ("tg://", "تێلێگرام", "Telegram"),
        .openSnapchat: ("snapchat://", "سناپچات", "Snapchat"), .openCalendar: ("calshow:", "ڕۆژژمێر", "salnameyê"),
        .openPhotos: ("photos-redirect://", "ئەلبوومی وێنەکان", "albûma wêneyan"), .openMusic: ("music://", "بەرنامەی گۆرانی", "muzîkê"),
        .openMessages: ("sms:", "نامەکان", "peyaman"), .openEmail: ("message://", "ئیمەیڵ", "emailê"),
        .openGoogleMaps: ("comgooglemaps://", "گووگڵ ماپ", "Google Maps"), .openTranslate: ("googletranslate://", "وەرگێڕی گووگڵ", "wergêra Google"),
        .openBrowser: ("https://www.google.com", "ئینتەرنێت", "înternetê"),
    ]

    /// What Maps searches for, and its name in Sorani and Kurmanji.
    private static let places: [VoiceCommandID: (String, String, String)] = [
        .nearPharmacy: ("pharmacy", "دەرمانخانە", "dermanxane"), .nearHospital: ("hospital", "نەخۆشخانە", "nexweşxane"),
        .nearMosque: ("mosque", "مزگەوت", "mizgeft"), .nearShop: ("grocery", "دوکان", "dikan"), .nearPetrol: ("gas station", "بەنزینخانە", "benzînxane"),
        .nearBakery: ("bakery", "نانەواخانە", "nanpêjxane"), .nearBank: ("bank", "بانک", "bank"), .nearDoctor: ("doctor", "دکتۆر", "doktor"),
        .nearRestaurant: ("restaurant", "چێشتخانە", "xwaringeh"), .nearPark: ("park", "پارک", "park"),
        .nearDentist: ("dentist", "پزیشکی ددان", "doktorê diranan"), .nearOptician: ("optician", "چاویلکەفرۆش", "berçavkfiroş"),
        .nearPolice: ("police station", "بنکەی پۆلیس", "polîsxane"), .nearCafe: ("cafe", "چایخانە", "çayxane"), .nearHotel: ("hotel", "هوتێل", "otêl"),
        .nearToilet: ("public toilet", "تەوالێت", "tuwalet"), .nearBusStation: ("bus station", "گەراج", "otogar"), .nearButcher: ("butcher", "قەسابخانە", "qesab"),
        .nearGreengrocer: ("greengrocer", "سەوزەفرۆش", "fêkîfiroş"), .nearMechanic: ("car repair", "فیتەر", "mekanîk"),
        .nearBarber: ("barber", "سەرتاشخانە", "berber"), .nearExchange: ("currency exchange", "سەڕاف", "sarraf"),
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
    private static let needUnlocked: Set<VoiceCommandID> = Set(messages.keys).union(apps.keys).union(places.keys).union(showing.keys).union([
        .sendLocation, .videoCall, .shareText, .openWeather, .searchGoogle, .searchYouTube, .openCamera, .selfie, .magnify,
        .findCar, .saveHome, .openSettings, .birthdays, .healthSummary, .shareHealth, .shareList, .removeFromList, .readLastNote, .findNote, .shareNote,
        .clearNotes, .whereThing, .deleteDebt, .showSpending, .deleteSpending, .showMyNumber, .showAddress, .familyNames, .familyNumber, .whereAmI, .goTo, .goHome, .familyPhotos, .showHistory, .dialPad, .changeDialect, .showCommands, .today,
        .showNotes, .showList, .deleteNote, .didTakeMedicine, .doctorVisit,
    ])

    private func run(_ match: CommandMatch, _ context: Context) async -> Outcome {
        if match.spec.title == Self.deletionTitle, let kind = HealthRecord.Kind(rawValue: match.rest) {
            askToDelete(kind)
            return .handled
        }
        guard var id = match.spec.id else {
            return match.spec.canonical.map { .reroute(latin ? match.spec.kurmanji ?? $0 : $0) } ?? .notMine
        }
        // «ئێستا دەرمانم خوارد» looks like «ئایا دەرمانم خوارد» to the matcher.
        if id == .didTakeMedicine, !picked, saysNow, !isQuestion(heard), !["خواردو", "xwariye", "خواریە"].contains(where: heard.contains) { id = .tookMedicine }
        if Self.needUnlocked.contains(id), !needsUnlocked() { return .handled }
        let whatsApp = context.whatsAppAllowed && CallMatcher.isWhatsApp(heard)
        if let words = Self.messages[id] {
            await address(Sending(what: .text(latin ? words.1 : words.0), whatsApp: whatsApp), rest: match.rest, context)
            return .handled
        }
        if let (link, sorani, kurmanji) = Self.apps[id] {
            say("\(sorani) دەکەمەوە.", "Ez \(kurmanji) vedikim.")
            await open(link, "\(sorani) نەکرایەوە.", "\(kurmanji) venebû.")
            return .handled
        }
        if let (query, sorani, kurmanji) = Self.places[id] {
            say("بەدوای نزیکترین \(sorani) دەگەڕێم لە نەخشە.", "Ez li nexşeyê li \(kurmanji) ya herî nêzîk digerim.")
            await openMaps("search?query=\(Self.encoded(query))")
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

        case .openCamera: await showCamera(.photo)
        case .selfie: await showCamera(.selfie)
        case .magnify: await showCamera(.magnify)
        default: return await runMore(id, match.rest, context)
        }
        return .handled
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
    private static let usesFile: Set<VoiceCommandID> = Set(writing.keys).union(showing.keys).union([
        .goHome, .setTimer, .tookMedicine, .didTakeMedicine, .wakeMe, .stopTimer, .timeLeft, .writeNote, .showNotes, .deleteNote,
        .addToList, .showList, .clearList, .drankWater, .waterToday,
        .age, .stopwatch, .dollars, .undo, .saveCar, .findCar,
        .saveBirthday, .birthdays, .extendTimer, .showWake, .cancelWake, .euros,
        .healthSummary, .shareHealth, .shareList, .removeFromList, .readLastNote, .findNote, .shareNote, .clearNotes, .rememberThing, .whereThing,
        .deleteDebt, .showSpending, .deleteSpending, .saveMyNumber, .showMyNumber,
    ])

    private var dialect: Dialect { latin ? .kurmanji : .sorani }
    private func n(_ number: Int) -> String { KurdishTime.digits("\(number)", dialect) }
    private func when(_ date: Date) -> String {
        KurdishTime.when(date, frequency: .once, dialect: dialect, now: now(), calendar: calendar)
    }
    private func fullDate(_ date: Date) -> String { KurdishTime.fullDate(date, dialect: dialect, calendar: calendar) }
    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now()))! }

    private func runMore(_ id: VoiceCommandID, _ rest: String, _ context: Context) async -> Outcome {
        if Self.usesFile.contains(id), !store.load() {
            cannotRead()
            return .handled
        }
        let records = store.records
        if let (sorani, kurmanji, month, day) = Self.holyDays[id] {
            holy(sorani, kurmanji, next(hijri, DateComponents(month: month, day: day)))
            return .handled
        }
        if let (kind, sorani, kurmanji) = Self.writing[id] {
            write(rest, kind, sorani, kurmanji)
            return .handled
        }
        if let (kind, sorani, kurmanji) = Self.showing[id] {
            show(kind, sorani, kurmanji)
            return .handled
        }
        if let change = Self.conversions[id] {
            convert(change)
            return .handled
        }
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
        case .shareList:
            guard !records.list.isEmpty else { say("لیستەکەت بەتاڵە.", "Lîsteya te vala ye."); break }
            put(.share(records.list.joined(separator: "\n")), "لیستەکەت بنێرم؟", "Lîsteya te bişînim?")
        case .removeFromList: removeFromList(rest)
        case .readLastNote:
            guard let last = records.notes.last else { say("هیچ تێبینییەک نییە.", "Tu not tune ye."); break }
            say("\(last.text) (\(when(last.date)))", "\(last.text) (\(when(last.date)))")
        case .findNote:
            guard !records.notes.isEmpty else { say("هیچ تێبینییەک نییە.", "Tu not tune ye."); break }
            let about = topics(rest)
            guard !about.isEmpty else { say("تێبینی دەربارەی چی؟ بۆ نموونە بڵێ: تێبینی کلیل بدۆزەرەوە.", "Not li ser çi? Mînak bêje: nîşeya kilîtê bibîne."); break }
            let found = records.notes.filter { !topics($0.text).isDisjoint(with: about) }.suffix(5)
            if found.isEmpty { say("هیچ تێبینییەکم نەدۆزییەوە دەربارەی \(trimmed(rest)).", "Min not li ser \(trimmed(rest)) nedît.") }
            else { say("دۆزیمەوە:", "Min dît:"); message += found.reversed().map { "\n\($0.text) (\(when($0.date)))" }.joined() }
        case .shareNote:
            guard let last = records.notes.last else { say("هیچ تێبینییەک نییە.", "Tu not tune ye."); break }
            put(.share(last.text), "ئەم تێبینییە بنێرم: \(last.text)؟", "Vê notê bişînim: \(last.text)?")
        case .clearNotes:
            guard !records.notes.isEmpty else { say("هیچ تێبینییەک نییە.", "Tu not tune ye."); break }
            put(.clearNotes, "هەموو تێبینییەکانت بسڕمەوە؟ \(n(records.notes.count)) تێبینین.", "Hemû notên te jê bibim? \(n(records.notes.count)) not in.")
        case .rememberThing:
            let text = trimmed(rest, ["کە", "ku", "تکایە"])
            guard !text.isEmpty else { say("چیم لەبیر بێت؟ بۆ نموونە بڵێ: لەبیرت بێت کلیلەکە لەسەر مێزەکەیە.", "Çi li bîra min be? Mînak bêje: bila li bîra te be kilît li ser maseyê ye."); break }
            save({ $0.keep(.thing, .init(text: text, date: now())) }, "لەبیرم دەبێت: \(text).", "Ew ê li bîra min be: \(text).")
        case .whereThing:
            let about = topics(rest.isEmpty ? heard : rest)
            guard let thing = records.log(.thing).last(where: { !topics($0.text).isDisjoint(with: about) }) else {
                say("نازانم، پێت نەگوتووم. جاری داهاتوو بڵێ: لەبیرت بێت کلیلەکە لەسەر مێزەکەیە.", "Ez nizanim, te ji min re negotiye. Cara din bêje: bila li bîra te be kilît li ser maseyê ye.")
                break
            }
            say("پێت گوتم: \(thing.text) (\(when(thing.date))).", "Te ji min re got: \(thing.text) (\(when(thing.date))).")
        case .deleteDebt: askToDelete(.debt)
        case .deleteSpending: askToDelete(.spending)
        case .showSpending:
            let month = records.log(.spending).filter { calendar.isDate($0.date, equalTo: now(), toGranularity: .month) }
            guard !month.isEmpty else { say("ئەم مانگە هیچ خەرجییەکی نووسراو نییە.", "Vê mehê tu xerc nehatiye nivîsîn."); break }
            let sum = number(month.reduce(0) { $0 + (KurdishNumbers.quantities(in: $1.text).map(\.value).max() ?? 0) })
            say("ئەم مانگە بەپێی نووسینەکانت \(sum) خەرجت کردووە:", "Li gor nivîsên te, te vê mehê \(sum) xerc kiriye:")
            message += month.suffix(5).reversed().map { "\n\($0.text)" }.joined()

        // The person and the family
        case .saveMyNumber:
            guard let number = CallMatcher.number(in: rest) else { say("ژمارەکە بڵێ، بۆ نموونە: ژمارەی خۆم بنووسە ٠٧٥٠ ١٢٣ ٤٥ ٦٧.", "Hejmarê bêje, mînak: hejmara min a xwe binivîse 0750 123 45 67."); break }
            save({ $0.keep(.number, .init(text: Calling.dialable(number), date: now())) }, "نووسیم: \(phone(number)).", "Min nivîsî: \(phone(number)).")
        case .showMyNumber:
            guard let number = records.log(.number).last else { say("ژمارەکەت نازانم. بڵێ: ژمارەی خۆم بنووسە، پاشان ژمارەکە.", "Ez hejmara te nizanim. Bêje: hejmara min a xwe binivîse, paşê hejmarê."); break }
            shown = (.number, now() + 60)
            say("ژمارەی خۆت: \(phone(number.text)).", "Hejmara te: \(phone(number.text)).")
        case .showAddress:
            guard let address = records.log(.address).last else { say("ناونیشانەکەت نازانم. بڵێ: ناونیشانم بنووسە، پاشان ناونیشانەکە.", "Ez navnîşana te nizanim. Bêje: navnîşana min binivîse, paşê navnîşanê."); break }
            shown = (.address, now() + 60)
            say("ناونیشانەکەت: \(address.text).", "Navnîşana te: \(address.text).")
        case .familyNames, .familyNumber:
            let family = Role.allCases.flatMap { role in (context.book.roles[role] ?? []).map { (role, $0) } }
            guard !family.isEmpty else { say("هێشتا کەس دیاری نەکراوە. لە ڕێکخستنەکان خێزانەکەت زیاد بکە.", "Hîn kes nehatiye hilbijartin. Di Mîhengan de malbata xwe zêde bike."); break }
            if id == .familyNames {
                say("خێزانەکەت:", "Malbata te:")
                message += family.map { "\n\($0.0.title(kurmanji: latin)): \($0.1.name)" }.joined()
                break
            }
            var seen = Set<String>()
            let named = CallMatcher.find(rest, in: family.map(\.1), book: context.book).filter { seen.insert(Calling.dialable($0.phone)).inserted }
            if named.isEmpty { say("ژمارەی ئەو کەسەم لە خێزانەکەتدا نەدۆزییەوە.", "Min hejmara wî kesî di malbata te de nedît.") }
            else { message = named.map { "\($0.name): \(phone($0.phone))" }.joined(separator: "\n") }

        // Small pleasant things
        case .proverb: message = another(latin ? Self.proverbsKurmanji : Self.proverbs, &told.proverb)
        case .riddle:
            let riddle = another(latin ? Self.riddlesKurmanji : Self.riddles, &told.riddle)
            told.answer = riddle.1
            say(riddle.0 + " ئەگەر نەتزانی، بڵێ: وەڵامی مەتەڵەکە چییە؟", riddle.0 + " Heke tu nizanibî, bêje: bersiva mamikê çi ye?")
        case .riddleAnswer:
            if let answer = told.answer { say("وەڵامەکە: \(answer).", "Bersiv: \(answer).") }
            else { say("هێشتا مەتەڵم نەگوتووە. بڵێ: مەتەڵێکم بۆ بڵێ.", "Min hîn mamik negotiye. Bêje: mamikekê bêje.") }
        case .story: message = another(latin ? Self.storiesKurmanji : Self.stories, &told.story)
        case .dice: let side = n(Int.random(in: 1...6)); say("زارەکە: \(side).", "Zar: \(side).")
        case .coin: Bool.random() ? say("شێر.", "Şêr.") : say("خەت.", "Xet.")
        case .clearList:
            guard !records.list.isEmpty else { say("لیستەکەت بەتاڵە.", "Lîsteya te vala ye."); break }
            // «نان لە لیستەکەم بسڕەوە»: one thing, not everything.
            if !topics(rest).isDisjoint(with: records.list.map(Self.stem)) { removeFromList(rest); break }
            put(.clearList, "هەموو لیستەکەت بسڕمەوە؟", "Hemû lîsteyê jê bibim?")

        // Health: written down and read back as said. Never judged: this is not medical advice.
        case .healthSummary:
            let newest = HealthRecord.Kind.health.compactMap { kind in healthRecords.first { $0.kind == kind } }
            guard !newest.isEmpty else { say("هیچ تۆمارێکی تەندروستی نییە.", "Tu tomara tenduristiyê tune ye."); break }
            say("تۆمارەکانی تەندروستیت:", "Tomarên tenduristiya te:")
            message += newest.map { "\n" + describe($0) }.joined()
        case .shareHealth:
            let all = healthRecords.filter { HealthRecord.Kind.health.contains($0.kind) }
            guard !all.isEmpty else { say("هیچ تۆمارێکی تەندروستی نییە.", "Tu tomara tenduristiyê tune ye."); break }
            let text = HealthRecord.Kind.health.flatMap { kind in all.filter { $0.kind == kind }.prefix(10) }.map(describe).joined(separator: "\n")
            put(.share(text), "تۆمارەکانی تەندروستیت بنێرم؟", "Tomarên tenduristiya te bişînim?")
        case .tookMedicine:
            if picked { logDose(now()); break }
            if isAboutSomethingElse(rest) { offer([choice(.tookMedicine, "دەرمانەکەم خوارد", "Min dermanê xwe xwar"), choice(.didTakeMedicine, "دەرمانم خواردووە؟", "Ma min dermanê xwe xwariye?")]); break }
            if isQuestion(heard) { return await run(choice(.didTakeMedicine, "", ""), context) }
            // Without a question mark "I took it" and "did I take it?" are the same words: a wrong dose on file is dangerous.
            if !saysNow {
                put(.logDose(now()), "دەرمانەکەت ئێستا خوارد؟ بینووسم؟", "Te dermanê xwe niha xwar? Binivîsim?")
                break
            }
            logDose(now())
        case .didTakeMedicine:
            let times = records.medicine.filter { calendar.isDate($0, inSameDayAs: now()) }
                .map { KurdishTime.clock($0, dialect: dialect, calendar: calendar) }
            if !times.isEmpty { shown = (.medicine, now() + 60) }
            if times.isEmpty {
                say("ئەمڕۆ هیچم تۆمار نەکردووە. نازانم خواردووتە یان نا.", "Îro min tiştek tomar nekiriye. Ez nizanim te xwariye an na.")
            } else {
                say("ئەمڕۆ پێت گوتم دەرمانت خواردووە: \(times.joined(separator: "، ")).", "Îro te got te derman xwariye: \(times.joined(separator: ", ")).")
            }
        case .drankWater where !picked && isQuestion(heard) && !isAboutSomethingElse(rest):
            return await run(choice(.waterToday, "", ""), context)
        case .drankWater, .waterToday:
            var count = records.water.filter { calendar.isDate($0, inSameDayAs: now()) }.count
            if id == .waterToday, count > 0 { shown = (.water, now() + 60) }
            if id == .drankWater, !picked, isAboutSomethingElse(rest) {
                offer([choice(.drankWater, "ئاوم خواردەوە", "Min av vexwar"), choice(.waterToday, "چەند ئاوم خواردووەتەوە؟", "Min çiqas av vexwar?")])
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
        case .setTimer:
            // SpokenTime adds «دابنێ» to every timer with a length of time, also to "five more minutes".
            if ["زیاد", "زیات", "درێژ", "زێدە", "zêde", "dirêj"].contains(where: heard.lowercased().contains), running(store.timers.timer) != nil { await extendTimer() }
            else { await setAlarm(wake: false) }
        case .extendTimer: await extendTimer()
        case .showWake:
            if let wake = live(store.timers.wake) { say("زەنگی هەستانت: \(when(wake.end)).", "Alarma te: \(when(wake.end)).") }
            else { say("هیچ زەنگێکی هەستان نییە.", "Tu alarma şiyarbûnê tune ye.") }
        case .cancelWake:
            if let wake = live(store.timers.wake) { askCancelWake(wake) } else { say("هیچ زەنگێکی هەستان نییە.", "Tu alarma şiyarbûnê tune ye.") }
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
        case .dayAfterTomorrow: say("دووسبەی \(fullDate(day(2))).", "Dusibe \(fullDate(day(2))).")
        case .weekdayOf:
            guard let (date, _) = spokenDay(heard) else { say("چ ڕۆژێک؟ بۆ نموونە بڵێ: ١٥ی ئازار چ ڕۆژێکە؟", "Kîjan roj? Mînak bêje: 15ê Adarê çi roj e?"); break }
            say("\(fullDate(date)).", "\(fullDate(date)).")
        case .dayOrNight:
            guard let sun = sunHours(0) else { noSun(); break }
            let clock = KurdishTime.clock(now(), dialect: dialect, calendar: calendar)
            if (sun.rise..<sun.set).contains(now()) { say("ئێستا ڕۆژە، \(clock).", "Niha roj e, \(clock).") } else { say("ئێستا شەوە، \(clock).", "Niha şev e, \(clock).") }
        case .untilNewYear:
            let days = days(to: next(calendar, DateComponents(month: 1, day: 1)))
            if days == 0 { say("ئەمڕۆ سەری ساڵە! ساڵی نوێت پیرۆز بێت.", "Îro serê salê ye! Sala te ya nû pîroz be.") }
            else { say("\(n(days)) ڕۆژ ماوە بۆ سەری ساڵ.", "\(n(days)) roj mane ji bo serê salê.") }
        case .saveBirthday:
            guard let (date, others) = spokenDay(rest) else {
                say("ناو و ڕۆژەکەی بڵێ، بۆ نموونە: لەدایکبوونی کچەکەم بنووسە ١٥ی ئازار.", "Nav û rojê bêje, mînak: rojbûna keça min binivîse 15ê Adarê.")
                break
            }
            let name = trimmed(others, Self.filler.union(["ڕۆژی", "ڕۆژ", "roja", "de", "di"]))
            guard !name.isEmpty else { say("لەدایکبوونی کێ؟ هەموو ڕستەکە پێکەوە بڵێ.", "Rojbûna kê? Hemû hevokê bi hev re bêje."); break }
            save({ $0.keep(.birthday, .init(text: name, date: date)) }, "نووسیم: لەدایکبوونی \(name)، \(dayAndMonth(date)).", "Min nivîsî: rojbûna \(name), \(dayAndMonth(date)).")
        case .birthdays:
            let all = records.log(.birthday).map { note in (note.text, next(calendar, calendar.dateComponents([.month, .day], from: note.date))) }.sorted { $0.1 < $1.1 }
            guard !all.isEmpty else { say("هیچ لەدایکبوونێک نییە. بۆ نموونە بڵێ: لەدایکبوونی کچەکەم بنووسە ١٥ی ئازار.", "Tu rojbûn tune ye. Mînak bêje: rojbûna keça min binivîse 15ê Adarê."); break }
            say("لەدایکبوونەکان:", "Rojbûn:")
            message += all.prefix(8).map { name, date in
                let days = days(to: date)
                return "\n\(name): \(dayAndMonth(date))، " + (days == 0 ? (latin ? "îro ye" : "ئەمڕۆیە") : latin ? "\(n(days)) roj mane" : "\(n(days)) ڕۆژ ماوە")
            }.joined()
        case .iftar, .suhoor:
            let iftar = id == .iftar  // Fajr ends the meal, sunset ends the fast: the times the app already gives for prayer
            guard let time = (prayers(0) + prayers(1)).enumerated().first(where: { $0.offset % 5 == (iftar ? 3 : 0) && $0.element > now() })?.element else { noSun(); break }
            if iftar { say("بەربانگ لەگەڵ بانگی ئێوارەیە: \(when(time))\(hereOrErbil).", "Fitar bi ezana êvarê re ye: \(when(time))\(hereOrErbil).") }
            else { say("پارشێو تا بانگی بەیانییە: \(when(time))\(hereOrErbil).", "Paşîv heta ezana sibê ye: \(when(time))\(hereOrErbil).") }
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
            shown = (.birthYear, now() + 60)
            say("لە \(n(born)) لەدایکبوویت. ئەمساڵ دەبیتە \(n(year - born)) ساڵ.", "Tu di \(n(born)) de ji dayik bûyî. Îsal tu dibî \(n(year - born)) salî.")
        case .dollars: money(\.dinarsPer100Dollars, "دۆلار", "dolar", ["دۆلار", "dolar"])
        case .euros: money(\.dinarsPer100Euros, "یۆرۆ", "euro", ["یۆرۆ", "ئیرۆ", "euro", "ewro"])
        case .percent: percent(off: false)
        case .discount: percent(off: true)
        case .split: split()
        case .zakat: zakat()

        // Places: Apple's documented Maps links; without a source or centre Maps starts from where the phone is.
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
        case .saveHome: put(.saveHome, "ئێرە وەک ماڵەکەت پاشەکەوت بکەم؟", "Vê derê wek mala te tomar bikim?")
        case .saveCar:
            guard let place = await locate() else { break }
            save({ $0.car = [place.latitude, place.longitude] }, "شوێنی ئۆتۆمبێلەکەتم پاشەکەوت کرد. دواتر بپرسە: ئۆتۆمبێلەکەم لە کوێیە؟",
                 "Min cihê erebeya te tomar kir. Paşê bipirse: erebeya min li ku ye?")
        case .findCar:
            guard let car = records.car, car.count == 2 else {
                say("نازانم ئۆتۆمبێلەکەت لە کوێیە. کە داتنا، بڵێ: ئۆتۆمبێلەکەم لێرە دانا.", "Ez nizanim erebeya te li ku ye. Dema te danî, bêje: min erebeya xwe li vir danî.")
                break
            }
            say("ڕێگای ئۆتۆمبێلەکەت پیشان دەدەم.", "Ez riya erebeya te nîşan didim.")
            await openMaps("directions?destination=\(car[0]),\(car[1])&mode=walking")
        case .openWeather:
            say("من بێ ئینتەرنێتم و کەشوهەوا نازانم. بەرنامەی کەشوهەوا دەکەمەوە.", "Ez bê înternet im û rewşa hewayê nizanim. Ez bernameya hewayê vedikim.")
            await open("weather://", "بەرنامەی کەشوهەوا نەکرایەوە.", "Bernameya hewayê venebû.")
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
        case .normalText: return app(.normalText, "نووسینەکەم وەک خۆی لێ کردەوە.", "Min nivîs wek berê kir.")
        case .openSettings: return app(.settings, "ئەمە ڕێکخستنەکانن.", "Ev mîheng in.")
        case .keepScreenOn: return app(.keepScreenOn, "شاشەکە هەڵکراو دەمێنێتەوە تا بەرنامەکە کراوەیە. پاتری زووتر تەواو دەبێت.", "Heta ku bername vekirî be, ekran jî vekirî dimîne. Batarya zûtir diqede.")
        case .letScreenSleep: return app(.letScreenSleep, "باشە، شاشەکە خۆی دەکوژێتەوە.", "Baş e, ekran bi xwe vedimire.")
        case .volume:
            let now = device.volume().map { ("دەنگەکە لە سەدا \(n($0))ە. ", "Deng ji sedî \(n($0)) e. ") } ?? ("", "")
            say(now.0 + "من ناتوانم بیگۆڕم. دوگمەی لای مۆبایلەکە دابگرە.", now.1 + "Ez nikarim wî biguherînim. Bişkoka li kêleka telefonê bitikîne.")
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
        default: return .notMine  // unreachable: every other command is in `run`, and the tests cover them all
        }
        return .handled
    }

    private func phone(_ number: String) -> String { KurdishTime.digits(Calling.dialable(number), dialect) }

    private func removeFromList(_ rest: String) {
        let list = store.records.list, about = topics(rest)
        guard !list.isEmpty else { return say("لیستەکەت بەتاڵە.", "Lîsteya te vala ye.") }
        guard !about.isEmpty else { return say("چی لابەم؟ بۆ نموونە بڵێ: نان لە لیستەکەم لابە.", "Çi derxim? Mînak bêje: nan ji lîsteyê derxe.") }
        guard let item = list.first(where: { !topics($0).isDisjoint(with: about) }) else {
            return say("\(trimmed(rest)) لە لیستەکەتدا نییە.", "\(trimmed(rest)) di lîsteya te de tune ye.")
        }
        put(.removeItem(item), "«\(item)» لە لیستەکەت لابەم؟", "«\(item)» ji lîsteyê derxim?")
    }

    /// The next one of a list, starting anywhere, so nobody hears the same one twice in a row.
    private func another<T>(_ all: [T], _ last: inout Int?) -> T {
        let next = last.map { $0 + 1 } ?? Int.random(in: all.indices)
        last = next
        return all[next % all.count]
    }

    private func choice(_ id: VoiceCommandID, _ title: String, _ kurmanji: String) -> CommandMatch {
        CommandMatch(spec: CommandSpec(id: id, title: title, slots: [], kurmanji: kurmanji), rest: "", score: 0)
    }

    /// «دەرمانەکەی دایکم خوارد», «دوێنێ دەرمانەکەم خوارد»: not the person's own dose now, so it must not be written down.
    private func isAboutSomethingElse(_ rest: String) -> Bool {
        let small: Set = ["ئێستا", "هەر", "ئەمڕۆ", "تازە", "وا", "بەڵێ", "ئا", "خۆم", "برادەر", "پەرداخێک", "پەرداخ", "niha", "îro", "erê", "xwe", "bradar",
                          "ئایا", "ئەرێ", "یان", "نا", "نەء", "gelo", "ma", "an", "na"]
        return CallMatcher.words(rest).contains { !Self.filler.contains($0) && !small.contains($0) }
    }

    /// «ئایا دەرمانم خوارد», «… یان نا»; the recogniser writes no question mark.
    private func isQuestion(_ text: String) -> Bool {
        let words = CallMatcher.words(text)
        return text.contains { "؟?".contains($0) } || words.contains { ["ئایا", "gelo"].contains($0) } || ["ئەرێ", "ma"].contains(words.first)
            || ["یان نا", "an na"].contains { words.joined(separator: " ").hasSuffix($0) }
    }

    private var saysNow: Bool { ["ئێستا", "تازە"].contains(where: CallMatcher.words(heard).contains) }

    /// On a locked phone it says only that it was saved.
    private func logDose(_ date: Date) {
        let locked = !device.unlocked()
        save({ $0.medicine.append(date) }, locked ? "نووسیم." : "نووسیم: \(when(date)) دەرمانت خوارد.",
             locked ? "Min nivîsî." : "Min nivîsî: te \(when(date)) derman xwar.")
    }

    private func app(_ action: AppAction, _ sorani: String, _ kurmanji: String) -> Outcome {
        switch action {
        case .biggerText, .smallerText, .normalText, .darkScreen, .lightScreen, .keepScreenOn, .letScreenSleep, .copy: store.forgetChange()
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

    private func cannotRead() {
        say("نەمتوانی نووسراوەکانت بخوێنمەوە. مۆبایلەکە بکەرەوە و دووبارە هەوڵ بدەوە.", "Min nikarî tomarên te bixwînim. Dîsa biceribîne.")
    }
    private func failedToSave() { say("نەمتوانی پاشەکەوتی بکەم.", "Min nikarî tomar bikim.") }

    @discardableResult
    private func save(_ edit: (inout CommandStore.Records) -> Void, _ sorani: String, _ kurmanji: String) -> Bool {
        let saved = store.load() && store.change(edit)
        if saved { say(sorani, kurmanji) } else { failedToSave() }
        return saved
    }

    // MARK: Deleting health notes

    /// Health notes and the birth year, newest first: for Settings and «بیسڕەوە».
    var healthRecords: [HealthRecord] {
        guard store.load() else { return [] }
        let records = store.records
        func notes(_ kind: HealthRecord.Kind, _ log: [CommandStore.Note]) -> [HealthRecord] {
            log.reversed().map { .init(kind: kind, text: $0.text, date: $0.date, note: $0.id) }
        }
        let dated = HealthRecord.Kind.health.flatMap { notes($0, records.log($0)) }
            + records.medicine.map { .init(kind: .medicine, date: $0) } + records.water.map { .init(kind: .water, date: $0) }
        return (records.birthYear.map { [.init(kind: .birthYear, text: n($0))] } ?? [])
            + dated.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }

    private func newest(_ kind: HealthRecord.Kind) -> HealthRecord? {
        healthRecords.first { $0.kind == kind } ?? store.records.log(kind).last.map { .init(kind: kind, text: $0.text, date: $0.date, note: $0.id) }
    }

    /// What a record is, in words: «پەستانی خوێن ١٢٠ لەسەر ٨٠، ئەمڕۆ سەعات ١١ی بەیانی».
    func describe(_ record: HealthRecord) -> String {
        let words = record.kind.words, name = latin ? words.kurmanji : words.sorani
        if record.kind == .birthday { return (latin ? "rojbûna \(record.text)" : "لەدایکبوونی \(record.text)") }  // its date is the birthday
        return ([record.text.isEmpty ? name : "\(name) \(record.text)"] + (record.date.map { [when($0)] } ?? [])).joined(separator: latin ? ", " : "، ")
    }

    /// After a yes. False when it can't be saved; it is then still there.
    func delete(_ record: HealthRecord) -> Bool {
        store.load() && store.change {
            switch record.kind {
            case .pressure: $0.pressure.removeAll { $0.id == record.note }
            case .sugar: $0.sugar.removeAll { $0.id == record.note }
            case .medicine: if let i = $0.medicine.lastIndex(where: { $0 == record.date }) { $0.medicine.remove(at: i) }
            case .water: if let i = $0.water.lastIndex(where: { $0 == record.date }) { $0.water.remove(at: i) }
            case .birthYear: $0.birthYear = nil
            default: $0.drop(record.kind, record.note)
            }
        }
    }

    private static let deletionTitle = "سڕینەوەی تۆمار"

    /// «شەکرەکەم بسڕەوە», or only «بیسڕەوە» right after hearing the readings. Not one of the fixed commands, so it is found here.
    private func deletion(_ text: String) -> CommandResult? {
        // Letters the models mix up count as one: ڕ/ر, ۆ/و, ێ/ی.
        let words = CallMatcher.words(text).map { String($0.map { ["ڕ": "ر", "ۆ": "و", "ێ": "ی"][$0] ?? $0 }) }
        let phrase = " " + words.joined(separator: " ") + " "
        let verbs = [" بسرەوە ", " بیسرەوە ", " سرینەوە ", " سرینەوەی ", " jê bibe ", " ژی ببە "]
        guard words.count <= 6, let verb = verbs.first(where: phrase.contains) else { return nil }
        let rest = phrase.replacingOccurrences(of: verb, with: " ").split(separator: " ").map(String.init)
        // The list, the notes and reminders have their own commands.
        guard !rest.contains(where: { w in ["لیست", "lîste", "تیبینی", "not", "بیرخستنەوە", "بیرئینان", "bîranîn", "تایمەر", "زەنگ"].contains(where: w.hasPrefix) }) else { return nil }
        let small: Set = ["ئەوە", "ئەمە", "تومارەکە", "ئەو", "ئەم", "تومارە", "وی", "wê", "ev", "vê", "tomarê", "تکایە", "دوایین", "ya", "dawî"]
        var named = HealthRecord.Kind.allCases.first { kind in rest.contains { w in kind.words.roots.contains(where: w.hasPrefix) } }
        // «لەدایکبوونی کچەکەم», not «ساڵی لەدایکبوونم».
        if named == .birthYear, !rest.contains(where: { w in ["سال", "ساڵ", "تەمەن", "sal", "temen"].contains(where: w.hasPrefix) }), store.load(), !store.records.log(.birthday).isEmpty { named = .birthday }
        let last = shown.flatMap { now() <= $0.until && rest.allSatisfy(small.contains) ? $0.kind : nil }
        guard let kind = named ?? last else { return nil }
        return .run(CommandMatch(spec: CommandSpec(id: nil, title: Self.deletionTitle, slots: [], careful: true), rest: kind.rawValue, score: 1))
    }

    /// Asks about the newest one; the others can be deleted in Settings.
    private func askToDelete(_ kind: HealthRecord.Kind) {
        guard needsUnlocked() else { return }  // it reads the value aloud
        guard store.load() else { return cannotRead() }
        guard let record = newest(kind) else { return say("هیچ تۆمارێک نییە بۆ سڕینەوە.", "Tu tomar tune ye.") }
        put(.delete(record), "ئەمە بسڕمەوە: \(describe(record))؟", "Vê jê bibim: \(describe(record))?")
    }

    /// Everything this class keeps: notes, lists, health notes, birth year, home, timers and alarms. False when something is still there.
    func deleteAll() -> Bool {
        clear()
        message = ""
        (heard, shown, lastPlace, camera, told) = ("", nil, nil, nil, (nil, nil, nil, nil))
        let silenced = device.cancelAllAlarms()
        return store.deleteAll() && silenced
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
        if current.medicine.count > before.medicine.count { return ("تۆماری خواردنی دەرمان", "tomara derman") }
        if current.water.count > before.water.count { return ("تۆماری ئاو خواردنەوە", "tomara avê") }
        if current.home != nil, before.home == nil { return ("شوێنی ماڵەوە", "cihê malê") }
        if current.car != nil, before.car == nil { return ("شوێنی ئۆتۆمبێلەکە", "cihê erebeyê") }
        if current.birthYear != nil, before.birthYear == nil { return ("ساڵی لەدایکبوون", "sala jidayikbûnê") }
        if current.dinarsPer100Dollars != nil, before.dinarsPer100Dollars == nil { return ("نرخی دۆلار", "nirxê dolar") }
        if current.dinarsPer100Euros != nil, before.dinarsPer100Euros == nil { return ("نرخی یۆرۆ", "nirxê euro") }
        for kind in HealthRecord.Kind.allCases where current.log(kind).count > before.log(kind).count {
            let words = describe(.init(kind: kind, text: current.log(kind).last!.text))
            return (words, words)
        }
        return nil
    }

    var knowsHome: Bool { store.load() && store.records.home != nil }

    /// For a tap in Settings: there is no sentence to follow.
    func useInterfaceLanguage() { latin = KurdishText.interfaceIsKurmanji }

    /// For Settings: home was saved in the wrong place, or the person moved.
    /// False when it couldn't be saved; `message` then says so.
    @discardableResult
    func forgetHome() -> Bool {
        useInterfaceLanguage()
        return save({ $0.home = nil }, "ماڵەکەتم لەبیر کرد.", "Min mala te ji bîr kir.")
    }

    /// What each command writes down, and an example of saying it. Those with a number in the example need one.
    private static let writing: [VoiceCommandID: (HealthRecord.Kind, String, String)] = [
        .writePressure: (.pressure, "پەستانی خوێنم بنووسە ١٢٠ لەسەر ٨٠", "tansiyona min binivîse 120 ser 80"),
        .writeSugar: (.sugar, "شەکرەکەم بنووسە ١١٠", "şekirê min binivîse 110"),
        .writeWeight: (.weight, "کێشم بنووسە ٧٠ کیلۆ", "kêşa min binivîse 70 kîlo"),
        .writeTemperature: (.temperature, "پلەی گەرمیم بنووسە ٣٧", "germahiya min binivîse 37"),
        .writePain: (.pain, "ئازارەکەم بنووسە ئەژنۆم", "êşa min binivîse çoka min"),
        .writeSleep: (.sleep, "خەوم بنووسە ٦ سەعات", "xewa min binivîse 6 saet"),
        .writeSteps: (.steps, "هەنگاوەکانم بنووسە ٣ هەزار", "gavên min binivîse 3 hezar"),
        .writePulse: (.pulse, "لێدانی دڵم بنووسە ٧٢", "lêdana dilê min binivîse 72"),
        .writeDoctorQuestion: (.question, "پرسیارێک بۆ دکتۆر بنووسە چەند بڕۆم", "pirsekê ji bo doktor binivîse çiqas bimeşim"),
        .writeBloodGroup: (.blood, "گرووپی خوێنم بنووسە ئۆ پۆزەتیڤ", "koma xwîna min binivîse O pozîtîv"),
        .writeDebt: (.debt, "قەرز بنووسە ئازاد ٥٠ هەزار", "deyn binivîse Azad 50 hezar"),
        .writeSpending: (.spending, "خەرجی بنووسە ١٠ هەزار بۆ نان", "xercê binivîse 10 hezar ji bo nan"),
        .saveAddress: (.address, "ناونیشانم بنووسە هەولێر گەڕەکی ئازادی", "navnîşana min binivîse Hewlêr taxa Azadî"),
    ]

    /// What each command reads back, and what to call it.
    private static let showing: [VoiceCommandID: (HealthRecord.Kind, String, String)] = [
        .showPressure: (.pressure, "پەستانی خوێنت", "Tansiyona te"), .showSugar: (.sugar, "شەکرەکەت", "Şekirê te"), .showWeight: (.weight, "کێشت", "Kêşa te"),
        .showTemperature: (.temperature, "پلەی گەرمیت", "Germahiya te"), .showPain: (.pain, "ئازارەکانت", "Êşên te"), .showSleep: (.sleep, "خەوت", "Xewa te"),
        .showSteps: (.steps, "هەنگاوەکانت", "Gavên te"), .showPulse: (.pulse, "لێدانی دڵت", "Lêdana dilê te"),
        .showDoctorQuestions: (.question, "پرسیارەکانت بۆ دکتۆر", "Pirsên te ji bo doktor"), .showBloodGroup: (.blood, "گرووپی خوێنت", "Koma xwîna te"),
        .showDebts: (.debt, "قەرزەکان", "Deyn"),
    ]

    private func write(_ rest: String, _ kind: HealthRecord.Kind, _ sorani: String, _ kurmanji: String) {
        let text = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        if !KurdishNumbers.all(in: sorani).isEmpty, KurdishNumbers.all(in: text).isEmpty { return say("ژمارەکە بڵێ، بۆ نموونە: \(sorani).", "Hejmarê bêje, mînak: \(kurmanji).") }
        guard !trimmed(text).isEmpty else { return say("هەموو ڕستەکە پێکەوە بڵێ، بۆ نموونە: \(sorani).", "Hemû hevokê bi hev re bêje, mînak: \(kurmanji).") }
        save({ $0.keep(kind, .init(text: text, date: now())) }, "نووسیم: \(text).", "Min nivîsî: \(text).")
    }

    private func show(_ kind: HealthRecord.Kind, _ sorani: String, _ kurmanji: String) {
        let log = store.records.log(kind)
        guard !log.isEmpty else { return say("هیچ نووسراوێک نییە بۆ \(sorani).", "Ji bo \(kurmanji) tiştek nehatiye nivîsîn.") }
        shown = (kind, now() + 60)
        say("\(sorani):", "\(kurmanji):")
        message += log.suffix(5).reversed().map { "\n\($0.text) (\(when($0.date)))" }.joined()
    }

    /// The word without "my", "the" and "a": «کلیلەکەم» and «کلیلێک» are both «کلیل».
    private static func stem(_ word: String) -> String {
        let word = plain(word)
        for ending in ["ەکانم", "ەکەم", "ەکان", "ەکە", "یەکە", "یک", "ەکەی"] where word.hasSuffix(ending) && word.count >= ending.count + 2 { return String(word.dropLast(ending.count)) }
        return word.count > 3 && "مە".contains(word.last!) ? String(word.dropLast()) : word
    }

    /// The words that say what a sentence is about.
    private func topics(_ text: String) -> Set<String> {
        let small: Set = ["دەربارەی", "لەسەر", "کوێ", "کوێیە", "کوێم", "دانا", "داناوە", "دامنا", "هەڵمگرت", "ku", "danî", "derbarê", "ye", "min", "کیرێ", "کیرێیە", "li"]
        return Set(CallMatcher.words(text).filter { !small.contains($0) && !Self.filler.contains($0) }.map(Self.stem))
    }

    // MARK: Timers and the wake-up alarm

    private func running(_ alarm: CommandStore.Alarm?) -> CommandStore.Alarm? { alarm.flatMap { $0.end > now() ? $0 : nil } }
    /// Still to come, or ringing now.
    private func live(_ alarm: CommandStore.Alarm?) -> CommandStore.Alarm? { running(alarm) ?? alarm.flatMap { device.isRinging($0.id) ? $0 : nil } }

    /// One timer and one wake-up alarm at a time: a new one replaces the old one, after it is safely set.
    private func setAlarm(wake: Bool, until later: Date? = nil) async {
        let length = wake ? nil : KurdishNumbers.seconds(in: heard)
        guard let end = later ?? length.map({ now().addingTimeInterval($0) }) ?? (wake ? wakeTime() : clockTime()) else {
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
        if later != nil {
            store.forgetChange()  // undoing a longer timer must not stop it
            let left = span(end.timeIntervalSince(now()))
            return say("زیادم کرد. \(left) ماوە.", "Min lê zêde kir. \(left) maye.")
        }
        if wake { say("\(when(end)) هەڵتدەستێنم، تەنها یەک جار.", "Ez ê te \(when(end)) şiyar bikim, tenê carekê.") }
        else if let length { say("تایمەرم دانا بۆ \(span(length)).", "Min tîmer danî: \(span(length)).") }
        else { say("تایمەرم دانا بۆ \(when(end)).", "Min tîmer danî: \(when(end)).") }
        if old != nil { message += latin ? " Yê berê hat rakirin." : " ئەوەی پێشووم لابرد." }
    }

    private func extendTimer() async {
        guard let timer = running(store.timers.timer) else { return say("هیچ تایمەرێک نییە.", "Tu tîmer tune ye.") }
        guard let more = KurdishNumbers.seconds(in: heard) else {
            return say("چەند زیاد بکەم؟ بڵێ: ٥ خولەک زیاد بکە بۆ تایمەرەکە.", "Çiqas lê zêde bikim? Bêje: 5 deqeyan li tîmerê zêde bike.")
        }
        await setAlarm(wake: false, until: timer.end + more)
    }

    private func clockTime() -> Date? {
        let request = ReminderParser.parse("بیرخەرەوە " + KurdishNumbers.tokens(heard).joined(separator: " "), now: now(), calendar: calendar)
        return request?.others.isEmpty == true ? request?.date : nil  // two times: ask which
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
        let at = hereOrErbil
        if until {
            let left = span((time.timeIntervalSince(now()) / 60).rounded(.up) * 60)
            say("\(left) ماوە بۆ بانگی \(name)\(at).", "\(left) maye ji bo nimêja \(name)\(at).")
        } else {
            say("بانگی داهاتوو: \(name)، \(when(time))\(at).", "Nimêja din: \(name), \(when(time))\(at).")
        }
    }

    /// Prayer and sun times are for Erbil until the place is known.
    private var hereOrErbil: String { lastPlace == nil ? (latin ? " (ji bo Hewlêrê)" : " (بۆ هەولێر)") : "" }

    private func sunHours(_ offset: Int) -> (rise: Date, set: Date)? {
        let start = day(offset)
        let hours = QuickAnswer.prayerTimes(on: start, at: lastPlace ?? QuickAnswer.erbil, calendar: calendar)
        guard hours[1].isFinite, hours[3].isFinite else { return nil }
        // The noon and sunset prayers are solar noon and sunset; sunrise is as long before noon as sunset is after.
        func date(_ hour: Double) -> Date { start.addingTimeInterval((hour * 60).rounded() * 60) }
        return (date(2 * hours[1] - hours[3]), date(hours[3]))
    }

    private func sun(rise: Bool) {
        guard let time = [0, 1].compactMap({ sunHours($0) }).map({ rise ? $0.rise : $0.set }).first(where: { $0 > now() }) else { return noSun() }
        if rise { say("خۆر هەڵدێت: \(when(time))\(hereOrErbil).", "Roj hildê: \(when(time))\(hereOrErbil).") }
        else { say("خۆر ئاوا دەبێت: \(when(time))\(hereOrErbil).", "Roj diçe ava: \(when(time))\(hereOrErbil).") }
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

    /// Names, month and day in the Islamic calendar.
    private static let holyDays: [VoiceCommandID: (String, String, Int, Int)] = [
        .eidFitr: ("جەژنی ڕەمەزان", "Cejna Remezanê", 10, 1), .eidAdha: ("جەژنی قوربان", "Cejna Qurbanê", 12, 10), .mawlid: ("مەولوود", "Mewlûd", 3, 12),
        .ashura: ("عاشورا", "Aşûra", 1, 10), .arafah: ("ڕۆژی عەرەفە", "Roja Erefê", 12, 9), .hijriNewYear: ("سەری ساڵی کۆچی", "Serê sala hicrî", 1, 1),
    ]

    /// «١٥ی ئازار», "15ê Adarê": the next such day, and the other words of the sentence.
    private func spokenDay(_ text: String) -> (date: Date, others: String)? {
        var words = KurdishNumbers.words(text)
        let plain = words.map(Self.plain)
        for (m, names) in KurdishTime.monthNames.joined().enumerated().map({ ($0.offset % 12 + 1, Self.plain($0.element).split(separator: " ").map(String.init)) }) {
            guard let i = plain.indices.first(where: { i in names.indices.allSatisfy { k in
                i + k < plain.count && (plain[i + k].hasPrefix(names[k]) || k == 1 && plain[i + k] == (names[k].hasPrefix("یەک") ? "1" : "2"))
            } }) else { continue }
            let ending: Set = ["ی", "ێ", "ê", "î", "e"]
            var d = i - 1
            while d >= 0, ending.contains(words[d]) { d -= 1 }
            if d < 0 || Int(words[d]) == nil { d = i + names.count }  // «ئازاری ١٥»
            guard d < words.count, let day = Int(words[d]),
                  let date = calendar.nextDate(after: self.day(0).addingTimeInterval(-1), matching: DateComponents(month: m, day: day), matchingPolicy: .strict) else { return nil }
            words.removeSubrange(min(d, i)..<max(d + 1, i + names.count))
            return (date, words.filter { !ending.contains($0) }.joined(separator: " "))
        }
        return nil
    }

    /// «١٥ی ئازار», without the weekday and the year.
    private func dayAndMonth(_ date: Date) -> String {
        let full = fullDate(date)  // «دووشەممە، ١٥ی ئازاری ٢٠٢٧»
        let short = full.split(separator: latin ? "," : "،").last.map { $0.split(separator: " ").dropLast().joined(separator: " ") } ?? full
        return !latin && short.hasSuffix("ی") ? String(short.dropLast()) : short
    }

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

    /// One spelling for letters the models mix up: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی.
    private static func plain(_ text: String) -> String {
        let same: [Character: Character] = ["ڵ": "ل", "ڕ": "ر", "ۆ": "و", "ێ": "ی"]
        return String(KurdishText.letters(text.lowercased()).folding(options: .diacriticInsensitive, locale: nil).map { same[$0] ?? $0 }).replacingOccurrences(of: "وو", with: "و")
    }

    private func timeAbroad() {
        let words = CallMatcher.words(heard).map(Self.plain)
        guard let (names, kurmanji, zone) = Self.countries.first(where: { names, _, _ in names.contains { name in words.contains { $0.hasPrefix(Self.plain(name)) } } }),
              let timeZone = TimeZone(identifier: zone) else {
            return say("کام وڵات؟ بۆ نموونە بڵێ: لە ئەڵمانیا سەعات چەندە؟", "Kîjan welat? Mînak bêje: li Almanya saet çend e?")
        }
        var there = calendar
        there.timeZone = timeZone
        let clock = KurdishTime.clock(now(), dialect: dialect, calendar: there)
        say("ئێستا لە \(Self.cities[zone] ?? names[0]): \(clock).", "Niha li \(kurmanji): \(clock).")
    }

    // MARK: Sums, units and money

    private struct Conversion {
        /// How the units begin when said, their names, and the way from one to the other.
        var from: [String], to: [String]
        var names: (String, String), namesKurmanji: (String, String)
        var there: (Double) -> Double, back: (Double) -> Double
        var note = ("", "")
        init(_ from: [String], _ to: [String], _ names: (String, String), _ namesKurmanji: (String, String), times factor: Double, note: (String, String) = ("", "")) {
            self.init(from, to, names, namesKurmanji, there: { $0 * factor }, back: { $0 / factor }, note: note)
        }
        init(_ from: [String], _ to: [String], _ names: (String, String), _ namesKurmanji: (String, String),
             there: @escaping (Double) -> Double, back: @escaping (Double) -> Double, note: (String, String) = ("", "")) {
            (self.from, self.to, self.names, self.namesKurmanji, self.there, self.back, self.note) = (from, to, names, namesKurmanji, there, back, note)
        }
    }

    private static let conversions: [VoiceCommandID: Conversion] = [
        .miles: .init(["میل", "mîl"], ["کیلۆم", "کیلۆ", "کیلومی", "kîlom", "km"], ("میل", "کیلۆمەتر"), ("mîl", "kîlometre"), times: 1.609344),
        .pounds: .init(["پاوند", "پاوەند", "ڕەتڵ", "pawnd", "pound"], ["کیلۆ", "kîlo", "kg"], ("پاوند", "کیلۆ"), ("pawnd", "kîlo"), times: 0.45359237),
        .fahrenheit: .init(["فەهر", "فارن", "fahr", "fehr"], ["سیلیز", "سەنتی", "سانتی", "cels", "santîg"], ("پلەی فەهرەنهایت", "پلەی سیلیزی"), ("pileyên Fahrenheit", "pileyên Celsius"),
                           there: { ($0 - 32) / 1.8 }, back: { $0 * 1.8 + 32 }),
        .mithqal: .init(["مسقاڵ", "مثقاڵ", "misqal"], ["گرام", "گەرەم", "gram"], ("مسقاڵ", "گرام"), ("misqal", "gram"), times: 5,
                        note: (" بە مسقاڵی عێراق، کە ٥ گرامە.", " Bi misqalê Iraqê, ku 5 gram e.")),
        .donum: .init(["دۆنم", "donim"], ["مەتر", "میتر", "metre"], ("دۆنم", "مەتری چوارگۆشە"), ("donim", "metreçargoşe"), times: 2500,
                      note: (" بە دۆنمی عێراق، کە ٢٥٠٠ مەترە.", " Bi donimê Iraqê, ku 2500 metre ye.")),
    ]

    /// The unit that follows the number is the one to change: «٥ میل چەند کیلۆمەترە», «١٠ کیلۆمەتر چەند میلە».
    private func convert(_ change: Conversion) {
        let said = KurdishNumbers.quantities(in: heard).first
        let backwards = said.map { quantity in isUnit(quantity.after, change.to, before: change.from) } ?? false
        let value = said?.value ?? 1
        let result = number(backwards ? change.back(value) : change.there(value)), names = latin ? change.namesKurmanji : change.names
        let (from, to) = backwards ? (names.1, names.0) : names
        say("\(number(value)) \(from) دەکاتە \(result) \(to)." + change.note.0, "\(number(value)) \(from) dike \(result) \(to)." + change.note.1)
    }

    /// True when a word that begins like `these` comes before one that begins like `others`.
    private func isUnit(_ words: [String], _ these: [String], before others: [String]) -> Bool {
        for word in words.map(Self.plain) {
            if others.contains(where: { word.hasPrefix(Self.plain($0)) }) { return false }
            if these.contains(where: { word.hasPrefix(Self.plain($0)) }) { return true }
        }
        return false
    }

    /// The share said after «سەدا» (or before «٪»), and the other number.
    private func share() -> (percent: Double, of: Double)? {
        let all = KurdishNumbers.quantities(in: heard)
        guard all.count == 2, let i = all.firstIndex(where: { $0.before.hasPrefix("سەد") || $0.before.hasPrefix("sed") || $0.after.first == KurdishNumbers.percent }) else { return nil }
        return (all[i].value, all[1 - i].value)
    }

    private func percent(off: Bool) {
        guard let (percent, whole) = share(), !off || percent <= 100 else {
            return off ? say("هەردوو ژمارەکە بڵێ، بۆ نموونە: لە سەدا ٢٠ داشکاندن لە ٥٠ هەزار چەندە؟", "Herdu hejmaran bêje, mînak: ji sedî 20 daxistin ji 50 hezarî çend e?")
                       : say("هەردوو ژمارەکە بڵێ، بۆ نموونە: لە سەدا ١٠ی ٢٠٠ دەکاتە چەند؟", "Herdu hejmaran bêje, mînak: ji sedî 10 ê 200 dike çend?")
        }
        let part = whole * percent / 100
        if off { say("\(number(whole - part)) دەدەیت. \(number(part)) کەمترە.", "Tu \(number(whole - part)) didî. \(number(part)) kêmtir e.") }
        else { say("لە سەدا \(number(percent))ی \(number(whole)) دەکاتە \(number(part)).", "Ji sedî \(number(percent)) ê \(number(whole)) dike \(number(part)).") }
    }

    private func split() {
        let all = KurdishNumbers.quantities(in: heard), people = ["کەس", "نەفەر", "منداڵ", "برا", "بەش", "kes", "zarok"].map(Self.plain)
        let counted = all.firstIndex { quantity in people.contains { Self.plain(quantity.after.first ?? "").hasPrefix($0) } }
        guard all.count == 2, let i = counted ?? [0, 1].min(by: { all[$0].value < all[$1].value }), all[i].value >= 1, all[i].value == all[i].value.rounded() else {
            return say("پارەکە و ژمارەی کەسەکان بڵێ، بۆ نموونە: ١٠٠ هەزار بەسەر ٤ کەس دابەش بکە.", "Pere û hejmara kesan bêje, mînak: 100 hezarî li 4 kesan parve bike.")
        }
        let each = number(all[1 - i].value / all[i].value)
        say("بەش هەر کەسێک \(each).", "Para her kesî \(each).")
    }

    private func zakat() {
        guard let money = KurdishNumbers.quantities(in: heard).map(\.value).max(), money > 0 else {
            return say("زەکاتی چەند؟ بۆ نموونە بڵێ: زەکاتی ١٠ ملیۆن چەندە؟", "Zekata çiqasî? Mînak bêje: zekata 10 mîlyonî çend e?")
        }
        say("لە سەدا ٢.٥ی \(number(money)) دەکاتە \(number(money / 40)). بۆ مەرجەکانی زەکات لە مامۆستای ئایینی بپرسە.",
            "Ji sedî 2.5 ê \(number(money)) dike \(number(money / 40)). Ji bo mercên zekatê ji mele bipirse.")
    }

    /// "The dollar is 150,000" saves a rate; "20 dollars to dinars" uses it, "300,000 dinars to dollars" too. The app never looks a rate up.
    private func money(_ rate: WritableKeyPath<CommandStore.Records, Int?>, _ name: String, _ kurmanji: String, _ units: [String]) {
        let numbers = KurdishNumbers.quantities(in: heard)
        let words = ReminderParser.words(heard).keys
        if words.contains(where: { word in ["نرخ", "بەهای", "nirx", "biha"].contains(where: word.hasPrefix) }) {
            // People quote the rate for 100 dollars (150,000, or just 150) or for one (1,500).
            let said = Int(numbers.map(\.value).max() ?? 0)
            let per100: Int? = switch said {
            case 100..<1000: said * 1000
            case 1000..<10_000: said * 100
            case 10_000..<1_000_000: said
            default: nil
            }
            if let per100 {
                save({ $0[keyPath: rate] = per100 }, "باشە، ١٠٠ \(name) بە \(amount(per100)) دینار.", "Baş e, 100 \(kurmanji) \(amount(per100)) dînar e.")
                return
            }
        } else if let per100 = store.records[keyPath: rate] {
            let value = numbers.map(\.value).max() ?? 100
            guard value <= 1_000_000_000_000 else { return say("ئەو ژمارەیە زۆر گەورەیە.", "Ew hejmar pir mezin e.") }
            let backwards = numbers.first.map { isUnit($0.after, ["دینار", "dînar"], before: units) } ?? false
            let result = number(backwards ? value * 100 / Double(per100) : value * Double(per100) / 100)
            let (from, to) = backwards ? ("دینار", name) : (name, "دینار"), (fromK, toK) = backwards ? ("dînar", kurmanji) : (kurmanji, "dînar")
            return say("\(number(value)) \(from) دەکاتە \(result) \(to)، بە نرخی پاشەکەوتکراو: ١٠٠ \(name) بە \(amount(per100)).",
                       "\(number(value)) \(fromK) dike \(result) \(toK), bi nirxê tomarkirî: 100 \(kurmanji) \(amount(per100)).")
        }
        say("نرخی \(name)م پێ بڵێ، بۆ نموونە: نرخی سەد \(name) ١٥٠ هەزار دینارە.", "Nirxê \(kurmanji) bêje, mînak: nirxê sed \(kurmanji) 150 hezar dînar e.")
    }

    /// At most two decimals: «٣٣.٣٣», «٢ هەزار و ٥٠٠».
    private func number(_ value: Double) -> String {
        let cents = (value * 100).rounded()
        guard abs(cents) < 1e17 else { return n(0) }
        let whole = Int(abs(cents)) / 100, part = Int(abs(cents)) % 100
        let decimals = part == 0 ? "" : "." + n(part < 10 ? 0 : part / 10) + (part % 10 == 0 ? "" : n(part % 10))
        return (cents < 0 ? "-" : "") + (whole < 1000 ? n(whole) : amount(whole)) + (whole >= 1000 && whole % 1000 == 0 && part > 0 ? (latin ? " û 0" : " و ٠") : "") + decimals
    }

    /// «١٥٠ هەزار», easier to hear and read than ١٥٠٠٠٠.
    private func amount(_ number: Int) -> String {
        let parts = [(number / 1_000_000, " ملیۆن", " mîlyon"), (number / 1000 % 1000, " هەزار", " hezar"), (number % 1000, "", "")]
            .filter { $0.0 > 0 }.map { n($0.0) + (latin ? $0.2 : $0.1) }
        return parts.isEmpty ? n(0) : parts.joined(separator: latin ? " û " : " و ")
    }

    // MARK: Maps

    private func openMaps(_ path: String) async {
        await open("https://maps.apple.com/" + path, "نەخشە نەکرایەوە.", "Nexşe venebû.")
    }
}

// MARK: - Proverbs, riddles and stories

/// Kept in the app, so nothing is looked up. The proverbs and riddles are traditional; the stories were written for this app.
/// A draft: not yet read by a native speaker.
extension VoiceCommands {
    private static let proverbs = ["بەرد لە جێی خۆی سەنگینە.", "کەس بە دۆی خۆی ناڵێت ترشە.", "دوو شووتی بە دەستێک هەڵناگیرێت.", "شێر شێرە، چ ژنە چ مێرە."]
    private static let proverbsKurmanji = ["Şêr şêr e, çi jin e çi mêr e.", "Zimanê şîrîn mar ji qulê derdixe.", "Dilop dilop gol çêdibe.", "Dar li ser koka xwe şîn dibe."]

    private static let riddles = [
        ("ئەو چییە: هەرچەند لێی دەربهێنیت، گەورەتر دەبێت؟", "چاڵ"), ("ئەو چییە: ددانی هەیە و ناخوات؟", "شانە"),
        ("ئەو چییە: هەمیشە دەڕوات و پێی نییە؟", "ڕووبار"), ("ئەو چییە: هی خۆتە، بەڵام خەڵک زیاتر بەکاری دەهێنن؟", "ناوەکەت"),
        ("ئەو چییە: خەڵک وشک دەکاتەوە و خۆی تەڕ دەبێت؟", "خاولی"),
    ]
    private static let riddlesKurmanji = [
        ("Ew çi ye: çiqas jê derxî, ewqas mezin dibe?", "çal"), ("Ew çi ye: diranên wî hene û naxwe?", "şeh"), ("Ew çi ye: her tim diçe û lingên wî tune ne?", "çem"),
        ("Ew çi ye: ya te ye, lê xelk bêtir bi kar tîne?", "navê te"), ("Ew çi ye: xelkê zuwa dike û xwe şil dike?", "pêjgîr"),
    ]

    private static let stories = [
        "پیاوێکی پیر دار گوێزێکی دەچاند. منداڵێک پێی گوت: باپیرە، تۆ بەری ئەم دارە نابینیت. پیرەکە پێکەنی و گوتی: من گوێزی ئەو دارانەم خواردووە کە خەڵکی پێش من چاندوویانە. ئەمەش بۆ تۆیە.",
        "دوو هاوسێ لەسەر ئاوی جۆگەیەک تووڕە بوون. هاوینێک جۆگەکە وشک بوو. هەردووکیان پێکەوە چوون و کانییەکەیان پاک کردەوە. لەو ڕۆژەوە ئاو بەشی هەردووکیانی دەکرد.",
        "کچێک چرایەکی بچووکی هەبوو. هاوڕێکانی گوتیان: ئەم چرایە زۆر بچووکە. شەوێک ڕێگا تاریک بوو و کەس چرای نەبوو. کچەکە چراکەی هەڵکرد و هەموویان گەیشتنە ماڵەوە.",
    ]
    private static let storiesKurmanji = [
        "Kalekî dara gûzê diçand. Zarokekî jê re got: Bapîro, tu fêkiyê vê darê nabînî. Kal keniya û got: Min gûzên wan daran xwarine ku xelkê berî min çandine. Ev jî ji bo te ye.",
        "Du cîran li ser ava coyekê xeyidîn. Havînekê co zuwa bû. Herdu bi hev re çûn û kanî paqij kirin. Ji wê rojê ve av têra herduyan kir.",
        "Çirayeke piçûk a keçekê hebû. Hevalên wê gotin: Ev çira pir piçûk e. Şevekê rê tarî bû û çiraya kesî tune bû. Keçikê çiraya xwe vêxist û hemû gihîştin malê.",
    ]
}

// MARK: - Spoken numbers

/// Numbers as people say them: «سەد و بیست», «هەزار و نۆسەد و پەنجا», «بیست و پێنج خولەک», 120.
enum KurdishNumbers {
    private static let big: [String: Int] = [
        "شەست": 60, "حەفتا": 70, "هەفتا": 70, "هەشتا": 80, "هەشتێ": 80, "نەوەد": 90, "نۆت": 90, "سەد": 100, "هەزار": 1000,
        "sest": 60, "hefte": 70, "heste": 80, "not": 90, "nod": 90, "sed": 100, "hezar": 1000,
    ]

    static func value(_ word: String) -> Int? {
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

    /// Digits and the ending after them apart, «١٥ی» → «١٥ ی»; spoken numbers in digits.
    static func words(_ text: String) -> [String] {
        let digits = "0-9٠-٩۰-۹"
        return tokens(text.replacingOccurrences(of: "([\(digits)])[,٬،](?=[\(digits)]{3}(?![\(digits)]))", with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "([\(digits)])[.٫,](?=[\(digits)])", with: "$1 پۆینت ", options: .regularExpression)
            .replacingOccurrences(of: "[%٪]", with: " \(percent) ", options: .regularExpression)
            .replacingOccurrences(of: "([\(digits)])(?=[^\\s\(digits):])", with: "$1 ", options: .regularExpression))
    }
    static let percent = "پێرسێنت"

    /// Every amount said, with halves, decimals and millions: «٣ و نیو», 2.5, «دوو ملیۆن و پێنج سەد هەزار».
    /// `before` is the word in front of it, `after` the words up to the next number.
    static func quantities(in text: String) -> [(value: Double, before: String, after: [String])] {
        let words = words(text)
        func at(_ i: Int) -> String { words.indices.contains(i) ? words[i] : "" }
        func isHalf(_ i: Int) -> Bool { ["نیو", "نیڤ", "نیوی", "nîv", "nîvek"].contains(at(i)) }
        func isMillion(_ i: Int) -> Bool { ["ملیۆن", "ملیون", "mîlyon", "milyon"].contains(where: at(i).lowercased().hasPrefix) }
        let and: Set = ["و", "û"], points: Set = ["پۆینت", "فاریزە", "خاڵ", "nuqte"]
        var found: [(value: Double, before: String, after: [String])] = [], i = 0
        while i < words.count {
            let start = i
            var value: Double
            if let number = Int(words[i]) { value = Double(number); i += 1 }
            else if isHalf(i) { value = 0.5; i += 1 }
            else if isMillion(i) { value = 1 }
            else {
                if !found.isEmpty { found[found.count - 1].after.append(words[i]) }
                i += 1
                continue
            }
            if points.contains(at(i)), let decimals = Int(at(i + 1)) { value += Double(decimals) / pow(10, Double(at(i + 1).count)); i += 2 }
            if isMillion(i) {
                value *= 1_000_000
                i += 1
                if and.contains(at(i)), isHalf(i + 1) { value += 500_000; i += 2 }
                else if and.contains(at(i)), let more = Int(at(i + 1)), more < 1_000_000 { value += Double(more); i += 2 }
            } else if and.contains(at(i)), isHalf(i + 1) { value += 0.5; i += 2 }
            let small: Set = ["ی", "ê", "ێ", "î", "yê"]
            while small.contains(at(i)) { i += 1 }  // «١٠ی ٢٠٠»
            found.append((value, at(start - 1), []))
        }
        return found
    }

    /// «نان و شیر» → two things.
    static func parts(_ text: String) -> [String] {
        text.replacingOccurrences(of: "،", with: " و ").replacingOccurrences(of: ",", with: " و ")
            .split(whereSeparator: \.isWhitespace).split { $0 == "و" || $0 == "û" }.map { $0.joined(separator: " ") }
    }

    /// The length of time said, in seconds: «١ کاتژمێر و ٣٠ خولەک», «سەعاتێک و نیو». nil for a clock time («سەعات ٥») or none.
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
            else if total > 0, i > 1, ["و", "u"].contains(keys[i - 2]) { return nil }  // «یەک سەعات و ؟ خولەک»: ask, not one hour
            else { continue }
            if ["و", "u"].contains(after), i + 2 < keys.count, halves.contains(keys[i + 2]),
               !(i + 3 < keys.count && units.contains { $0.0.contains(where: keys[i + 3].hasPrefix) }) { amount += 0.5 }
            total += amount * unit
        }
        return total > 0 ? total : nil
    }
}

// MARK: - The local file

/// One health note or the birth year, to delete it on its own.
struct HealthRecord: Equatable, Hashable {
    enum Kind: String, CaseIterable {
        case pressure, sugar, medicine, water, weight, temperature, pain, sleep, steps, pulse, question, blood, birthYear
        case birthday, thing, debt, spending, number, address
        static let health: [Kind] = [.pressure, .sugar, .weight, .temperature, .pain, .sleep, .steps, .pulse, .question, .blood]
        /// A new one replaces the old one.
        var single: Bool { [.blood, .number, .address].contains(self) }
        /// Its name, and how the words begin that mean it, with ڕ ۆ ێ written ر و ی.
        var words: (sorani: String, kurmanji: String, roots: [String]) {
            switch self {
            case .pressure: ("پەستانی خوێن", "tansiyon", ["پەستان", "زەخت", "فشار", "tansiyon"])
            case .sugar: ("شەکر", "şekir", ["شەکر", "şekir"])
            case .medicine: ("تۆماری خواردنی دەرمان", "tomara derman", ["دەرمان", "حەب", "derman"])
            case .water: ("تۆماری ئاو خواردنەوە", "tomara avê", ["ئاو", "ئاڤ", "avê"])
            case .birthYear: ("ساڵی لەدایکبوون", "sala jidayikbûnê", ["لەدایک", "تەمەن", "jidayik", "temen"])
            case .birthday: ("لەدایکبوون", "rojbûn", ["rojbûn", "ژدایک"])
            case .weight: ("کێش", "kêş", ["کیش", "وەزن", "kêş", "giran"])
            case .temperature: ("پلەی گەرمی", "germahî", ["گەرم", "germ"])
            case .pain: ("ئازار", "êş", ["ئازار", "ئیش", "ژان", "êş"])
            case .sleep: ("خەو", "xew", ["خەو", "xew"])
            case .steps: ("هەنگاو", "gav", ["هەنگاو", "پینگاڤ", "gav"])
            case .pulse: ("لێدانی دڵ", "lêdana dil", ["لیدان", "نەبز", "lêdan"])
            case .question: ("پرسیار بۆ دکتۆر", "pirs ji bo doktor", ["پرسیار", "پسیار", "pirs"])
            case .blood: ("گرووپی خوێن", "koma xwînê", ["گروپ", "گرووپ", "koma", "grûp"])
            case .thing: ("لەبیرم بێت", "bîranîn", ["شت", "tişt"])
            case .debt: ("قەرز", "deyn", ["قەرز", "دەین", "deyn"])
            case .spending: ("خەرجی", "xerc", ["خەرج", "مەسرەف", "xerc"])
            case .number: ("ژمارەی خۆت", "hejmara te", ["ژمار", "hejmar"])
            case .address: ("ناونیشان", "navnîşan", ["ناونیشان", "ناڤونیشان", "navnîşan"])
            }
        }
    }
    var kind: Kind
    /// As said. Empty for a dose or a glass of water.
    var text = ""
    var date: Date?
    fileprivate var note: UUID?
}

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
        var birthYear: Int?, dinarsPer100Dollars: Int?, dinarsPer100Euros: Int?
        /// Everything else that is written down, by `HealthRecord.Kind`.
        private var logs: [String: [Note]]?
        func log(_ kind: HealthRecord.Kind) -> [Note] { kind == .pressure ? pressure : kind == .sugar ? sugar : logs?[kind.rawValue] ?? [] }
        mutating func keep(_ kind: HealthRecord.Kind, _ note: Note) {
            switch kind {  // these two had a place of their own first
            case .pressure: pressure.append(note)
            case .sugar: sugar.append(note)
            default:
                if kind.single { drop(kind, nil) }
                logs = logs ?? [:]
                logs![kind.rawValue, default: []].append(note)
            }
        }
        mutating func drop(_ kind: HealthRecord.Kind, _ id: UUID?) { logs?[kind.rawValue]?.removeAll { id == nil || $0.id == id } }
        /// Latitude and longitude.
        var home: [Double]?
        /// Where the car was parked.
        var car: [Double]?
    }
    /// Apart from `Records`, so "undo" never loses track of an alarm that will still ring.
    struct Timers: Codable, Equatable {
        var timer: Alarm?, wake: Alarm?, stopwatch: Date?
    }
    private struct Saved: Codable {
        var records = Records()
        var timers = Timers()
    }

    private let file: PrivateFile
    private var saved: Saved?
    /// The last change the person made, for "undo". Anything that changes something later replaces or forgets it.
    enum Change { case records(before: Records), timer, wake }
    private(set) var last: Change?
    var records: Records { saved?.records ?? Records() }
    var timers: Timers { saved?.timers ?? Timers() }

    init(file: URL) { self.file = PrivateFile(url: file) }

    /// False when there is a file that can't be read now (phone not unlocked since it started): then nothing may overwrite it.
    func load() -> Bool {
        if saved != nil { return true }
        switch file.read(Saved.self) {
        case .value(let value): saved = value
        case .none: saved = Saved()
        case .notYet: return false
        }
        return true
    }

    func change(_ edit: (inout Records) -> Void) -> Bool {
        guard var next = saved else { return false }
        edit(&next.records)
        guard file.write(next) else { return false }
        last = .records(before: records)
        saved = next
        return true
    }

    func change(as change: Change? = nil, timers edit: (inout Timers) -> Void) -> Bool {
        guard var next = saved else { return false }
        edit(&next.timers)
        guard file.write(next) else { return false }
        saved = next
        last = change
        return true
    }

    func forgetChange() { last = nil }

    /// Takes back the last change to the records; timers are stopped by `VoiceCommands`, which can silence them.
    func undo() -> Bool {
        guard case .records(let before) = last, var next = saved else { return false }
        next.records = before
        guard file.write(next) else { return false }
        saved = next
        last = nil
        return true
    }

    /// Damaged copies too. False when a file is still there.
    func deleteAll() -> Bool {
        saved = nil
        last = nil
        return file.delete()
    }
}

extension VoiceCommands {
    /// Home, Cancel and Help drop every open question, so a later «بەڵێ» does nothing.
    static func cancelQuestions(_ calling: Calling?, _ reminders: Reminders?, _ commands: VoiceCommands?) {
        reminders?.clear()
        calling?.clear()  // also a confirmed call that isn't dialled yet
        calling?.message = ""
        commands?.clear()  // also stops a message still being prepared
    }
}
