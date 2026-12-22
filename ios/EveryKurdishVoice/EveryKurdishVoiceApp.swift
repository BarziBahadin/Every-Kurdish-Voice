import ActivityKit
import AVFoundation
import SwiftUI
import UIKit
#if DEBUG
import CryptoKit
#endif

@main
struct EveryKurdishVoiceApp: App {
    @AppStorage("interfaceLanguage") private var language = "ckb"
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage("highContrast") private var highContrast = false

    init() {
        TemporaryRecordings.delete()  // left behind if the app was closed in the middle of one
        _ = AppObjects.reminders  // before launch ends, or iOS drops the tap on a reminder that opened the app
        // Set at launch, not in a view: the Action Button can start the app in the background, locked.
        Listening.shared.start = { try await AppObjects.dictation.startWakeListening() }
        Listening.shared.microphoneAllowed = { await DictationSession.microphoneAllowed() }
        Listening.shared.stop = { AppObjects.dictation.stopWakeListening() }
#if DEBUG
        LatencyBenchRunner.startIfAsked()  // --latency-bench [--one-thread]
#endif
        // Re-index «گوێ بگرە» for Shortcuts and the Action Button after every install.
        if #available(iOS 18.0, *) { ListeningShortcuts.updateAppShortcutParameters() }
        // Phones set up before the five-variety picker: keep the interface language they already chose.
        var settings = LanguageSettings()
        if settings.needsFirstChoice, let code = UserDefaults.standard.string(forKey: "interfaceLanguage"),
           let variety = KurdishVariety.allCases.first(where: { $0.code == code }) {
            settings.choose(variety)
        }
        Self.applyInterfaceLanguage(UserDefaults.standard.string(forKey: "interfaceLanguage") ?? "ckb")
    }

    /// SwiftUI follows the environment below, but system parts (navigation bars, alerts, menus, swipe actions,
    /// text fields) follow UIKit, which follows the iPhone's language. Point both at the person's choice.
    private static func applyInterfaceLanguage(_ code: String) {
        // Strings looked up outside views, and UIKit's own language from the next launch.
        UserDefaults.standard.set(InterfaceLanguage.preferredLanguages(code), forKey: "AppleLanguages")
        let direction: UISemanticContentAttribute = InterfaceLanguage.isRightToLeft(code) ? .forceRightToLeft : .forceLeftToRight
        UIView.appearance().semanticContentAttribute = direction
        UINavigationBar.appearance().semanticContentAttribute = direction
        UISearchBar.appearance().semanticContentAttribute = direction
        // The name of a sheet, readable without glasses; the bar has room for no more than 28 pt.
        UINavigationBar.appearance().titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .title3).scaledFont(for: .systemFont(ofSize: 22, weight: .bold), maximumPointSize: 28)]
    }

    var body: some Scene {
        WindowGroup {
            DictationView()
                // Xcode stores Kurmanji strings as ku.lproj; the app's own code for it is kmr.
                .environment(\.locale, Locale(identifier: InterfaceLanguage.bundleCode(language)))
                .environment(\.layoutDirection, InterfaceLanguage.isRightToLeft(language) ? .rightToLeft : .leftToRight)
                // New sheets and alerts follow at once; the main navigation bar after the next launch.
                .onChange(of: language) { _, code in Self.applyInterfaceLanguage(code) }
                .preferredColorScheme(appearance.scheme)
                .highContrast(highContrast)
                .modifier(TextSizeStep())
                .modifier(ButtonSizeStep())
        }
    }
}

// Each name is written in its own variety, so it reads correctly whatever the interface language.
/// The five Kurdish varieties (Sorani first, the default), plus English in Debug builds. nil is English.
private let interfaceLanguages: [KurdishVariety?] = {
    var list: [KurdishVariety?] = KurdishVariety.allCases
#if DEBUG
    list.append(nil)
#endif
    return list
}()

private extension SpeechModel {
    var displayName: LocalizedStringKey {
        switch self {
        case .automatic: return "Kurdish · dialect not certain"
        case .hawrami: return "Hawrami"
        case .omniASR: return "Sorani"
        case .kurmanji: return "Kurmanji"
        case .southern: return "Southern Kurdish"
        case .soraniLive: return "Sorani · live text"
        }
    }
}

private enum AfterSettings {
    case calibrate
    case sample(String)
}

/// One set of app objects, shared by the screen and by intents that run with no screen.
@MainActor
private enum AppObjects {
    static let reminders = Reminders()
    static let calling = Calling()
    static let history = History()
    static let commands: VoiceCommands = {
        let matcher = CommandMatcher(specs: VoiceCommandCatalog.all)
        return VoiceCommands(match: { matcher.match($0) }, contacts: { await calling.contacts() })
    }()
    static let dictation: DictationSession = {
        let session = DictationSession()
        session.reminders = reminders
        session.calling = calling
        session.history = history
        session.commands = commands
        return session
    }()
}

private struct DictationView: View {
    @StateObject private var dictation = AppObjects.dictation
    @StateObject private var reminders = AppObjects.reminders
    @StateObject private var calling = AppObjects.calling
    @StateObject private var history = AppObjects.history
    @StateObject private var commands = AppObjects.commands
    @StateObject private var family = FamilyPhotos()
    @State private var showHistory = false
    @State private var showPhotos = false
    @State private var showDialPad = false
    @State private var showCommands = false
    @State private var sharing: SharedText?
    @State private var searching: GoogleSearch?
    @State private var findingPhone = false
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage(TextSizeStep.key) private var textStep = 0
    @State private var showFamily = false
    @Environment(\.openURL) private var openURL
    @AppStorage("continueRecordingInBackground") private var continueRecording = false
    @AppStorage("setupDone") private var setupDone = false
    @AppStorage("profileAsked") private var profileAsked = false
    @AppStorage("interfaceLanguage") private var language = "ckb"
    @State private var showSetup = false
    @State private var showSettings = false
    @State private var afterSettings: AfterSettings?

    /// The person opened the text behind a reply.
    @State private var showsText = false
    /// Kept here, so a correction survives while its reply covers the text.
    @State private var review = Review()
    /// The sheet for a correction. It belongs here and not to the text, which a wake command can take off the screen.
    @State private var editing: Edit?
    @State private var submitted: Edit?
    /// Since when the tapped reminder is on the screen.
    @State private var reminderShown: ContinuousClock.Instant?
    @State private var gate = TapGate()
    private var showFirstLaunch: Binding<Bool> {
        Binding(get: {
#if DEBUG
            // Command-line phone tests run without the setup screen on top.
            if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--") }) { return false }
#endif
            return !setupDone
        }, set: { setupDone = !$0 })
    }

    /// Phones set up before the profile existed: ask once. Swiping it away counts as asked.
    private var showProfile: Binding<Bool> {
        Binding(get: {
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--") }) { return false }
#endif
            return calling.book.asksProfile(setupDone: setupDone, asked: profileAsked)
        }, set: { if !$0 { profileAsked = true } })
    }

    var body: some View {
        ScreenFrame(isHome: screen == .home, help: askForHelp, corner: gated(home)) {
            middle
#if DEBUG
                .background { if let event = dictation.replayEvent { ReplayFrame(event: event) } }
#endif
        } bottom: {
            bottom
        }
            // Help isn't gated: it is never delayed.
            .onChange(of: ScreenKey(screen: screen, busy: dictation.isBusy, confirms: dictation.offersConfirm(text), question: shownMessage)) { gate.screenChanged() }
            .onChange(of: dictation.transcript) { showsText = false; review.follow(dictation.transcript) }
            .onChange(of: message) {
                showsText = false  // a new reply is never hidden
                if screen == .reminder, !message.isEmpty { leaveReminder() }
            }
            .onChange(of: screen, initial: true) { old, new in
                if new == .reminder { reminderShown = .now } else if old == .reminder { leaveReminder() }
            }
            .onChange(of: editing != nil || reminders.tapped != nil, initial: true) { _, holds in dictation.holdsSwitch = holds }
            .onChange(of: reminders.tapped, initial: true) {
                guard reminders.tapped != nil else { return }
                reminderShown = .now  // a second one restarts the time
                closeSheets()
            }
            .task(id: reminders.tapped != nil) {
                while reminders.tapped != nil, !Task.isCancelled {
                    dictation.makeRoom()
                    try? await Task.sleep(for: .seconds(2))
                }
            }
            .onChange(of: language) { Task { await family.load(book: calling.book) } }  // the family words follow it
            .task(id: calling.book) { if family.loadedBook != calling.book { await family.load(book: calling.book) } }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                Task { await family.load(book: calling.book) }  // contacts or photos may have changed meanwhile
            }
            .sheet(isPresented: $reminders.showingList) { ReminderList(reminders: reminders) }
            .sheet(item: Binding(get: { reminders.showingList ? nil : reminders.draft },
                                 set: { reminders.draft = $0 })) { item in
                ReminderEditor(reminders: reminders, item: item)
            }
            // After the sheet is gone: the request may open a screen of its own.
            .sheet(item: $editing, onDismiss: {
                guard let edit = submitted else { return }
                submitted = nil
                review.follow(edit.original)
                review.correct(edit.draft)
                review.showOriginal = false
                confirm(edit.draft, from: edit.before)
            }) { edit in
                EditScreen(edit: edit, tapped: reminders.tapped, busy: dictation.isBusy) { submitted = $0; editing = nil }
            }
            .sheet(isPresented: $showHistory) { HistoryList(history: history, goHome: goHome) }
            .sheet(isPresented: $showPhotos) {
                FamilyScreen(family: faces, calling: calling, goHome: goHome, call: call)
            }
            .sheet(isPresented: $showDialPad) { DialPadScreen() }
            .sheet(isPresented: $showCommands) { CommandListScreen(goHome: goHome) }
            .sheet(item: $sharing) { ShareScreen(text: $0.text) }
            .sheet(item: $searching) { WebPage(url: $0.url).ignoresSafeArea() }
            .fullScreenCover(item: $commands.camera) { CommandCamera(use: $0) }
            .alert("Your phone is here", isPresented: $findingPhone) {
                Button("Stop") { FindPhoneSound.stop() }
            }
            // A command can ask for a screen while its words are still being written down: wait for that to end.
            .onChange(of: dictation.isBusy ? nil : dictation.appAction) { _, action in
                if let action { dictation.appAction = nil; perform(action) }
            }
            .sheet(isPresented: $showFamily) {
                NavigationStack { FamilySetupView(calling: calling).toolbar { HomeToolbar(goHome: goHome) } }
            }
            .sheet(isPresented: $showSettings, onDismiss: runAfterSettings) {
                SetupView(dictation: dictation, reminders: reminders, firstLaunch: false, afterSettings: $afterSettings)
            }
            .sheet(isPresented: showProfile) {
                NavigationStack {
                    CalmForm { ProfileSection() }
                        .calmList()
                        .toolbar { ToolbarItem(placement: .primaryAction) { CloseButton("Done") { profileAsked = true } } }
                }
                .presentationDetents([.medium])
            }
            .fullScreenCover(isPresented: showFirstLaunch) {
                SetupView(dictation: dictation, reminders: reminders, firstLaunch: true, afterSettings: $afterSettings)
            }
        .alert("Optional voice level setup", isPresented: $showSetup) {
            Button("Start 5-second setup") {
                dictation.cancelQuestions()
                Chime.start { dictation.startRecording(calibrate: true) }
            }
            Button("Skip", role: .cancel) {}
        } message: {
            Text("Pause briefly, then speak naturally. This adjusts draft and pause sensitivity. Only a loudness threshold stays on this iPhone until you delete it. No audio or voiceprint is saved.")
        }
        .task(id: dictation.model) { await dictation.preloadModels() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            dictation.freeMemory()
        }
        .sensoryFeedback(trigger: dictation.isRecording) { _, recording in recording ? .start : .stop }
        .onChange(of: dictation.isRecording) { _, recording in if !recording { Chime.stop() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            dictation.resumeWakeListening()
            Task { await checkReminders() }
        }
        .task { await checkReminders() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            if (!continueRecording || dictation.calibrating) && dictation.isRecording {
                dictation.interruptRecording()
                dictation.cancelQuestions()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { event in
            if let type = event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
               type == AVAudioSession.InterruptionType.began.rawValue {
                // A pending «بەڵێ» question survives Siri or a phone call; only a cut-off recording drops it.
                if dictation.isRecording {
                    dictation.cancelQuestions()
                }
                dictation.interruptRecording()
            }
        }
#if DEBUG
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            // These name no model and expect the one that was the default before the live model.
            if !Set(arguments).isDisjoint(with: ["--week-two-recovery", "--transcribe-sample", "--transcribe-comparison-sample"]) {
                dictation.model = OmniASRTranscriber.installed ? .automatic : .hawrami
            }
            if arguments.contains("--check-missing-model") || arguments.contains("--check-clean-install") {
                Task { await dictation.checkCleanInstall() }
            } else if arguments.contains("--preview-sample") {
                Task { await dictation.checkPacedReplay(reviewed: false, drafts: true) }
            } else if arguments.contains("--preview-reviewed-audio") {
                Task { await dictation.checkPacedReplay(reviewed: true, drafts: true) }
            } else if arguments.contains("--live-replay") {
                Task { await dictation.checkLiveReplay() }
            } else if arguments.contains("--replay-public-audio") || arguments.contains("--replay-reviewed-audio") {
                Task { await dictation.checkPacedReplay(reviewed: arguments.contains("--replay-reviewed-audio")) }
            } else if arguments.contains("--week-two-recovery") {
                if arguments.contains("--meta") { dictation.model = .omniASR }
                Task { await dictation.checkRecovery() }
            } else if arguments.contains("--transcribe-regions") {
                Task { await dictation.transcribeFixtures(batchFolder: "regional-dev") }
            } else if arguments.contains("--transcribe-kurmanji") {
                dictation.model = arguments.contains("--meta") ? .omniASR : .kurmanji
                Task { await dictation.transcribeFixtures(batchFolder: "kurmanji-dev") }
            } else if arguments.contains("--transcribe-automatic") {
                // Public FLEURS ckb test clips (Documents/latency-bench) through Automatic mode; logs each text.
                dictation.history = nil  // test clips are not things the owner said
                dictation.model = .automatic
                Task { await dictation.transcribeFixtures(batchFolder: "latency-bench") }
            } else if arguments.contains("--transcribe-sorani-fixture") {
                dictation.model = .omniASR
                Task { await dictation.transcribeFixtures(batchFolder: arguments.contains("--batch") ? "sorani-dev" : nil) }
            } else if arguments.contains("--transcribe-omniasr-sample") {
                dictation.model = .omniASR
                dictation.transcribeSample("hawrami-comparison")
            } else if arguments.contains("--transcribe-comparison-sample") {
                dictation.transcribeSample("hawrami-comparison")
            } else if arguments.contains("--transcribe-sample") {
                dictation.transcribeSample("hawrami-sample")
            }
            if arguments.contains("--route-test") { Task { await dictation.checkRouting() } }
            if arguments.contains("--command-test") { Task { await dictation.checkCommands() } }
            if arguments.contains("--stop-check"), #available(iOS 18.0, *) { Task { await dictation.checkStop() } }
            if arguments.contains("--speak-test") { Task { await Speaker.phoneTest() } }
            if arguments.contains("--show-history") { showHistory = true }
            if arguments.contains("--show-settings") { showSettings = true }
            if arguments.contains("--show-family") { showFamily = true }
            if arguments.contains("--check-interface-strings") {
                for code in ["ckb", "ku", "sdh", "hac", "en"] {
                    let speak = String(localized: LocalizedStringResource("Speak", locale: Locale(identifier: code)))
                    print("EKV_UI_STRING locale=\(code) speak=\(speak) setupDone=\(setupDone)")
                }
            }
        }
#endif
    }

    private func runAfterSettings() {
        switch afterSettings {
        case .calibrate: showSetup = true
        case .sample(let name): dictation.transcribeSample(name)
        case nil: break
        }
        afterSettings = nil
    }

    /// What only the screen can do for a spoken command.
    private func perform(_ action: VoiceCommands.AppAction) {
        switch action {
        case .familyPhotos: showPhotos = true
        case .history: showHistory = true
        case .biggerText: textStep = min(textStep + 1, 8)
        case .smallerText: textStep = max(textStep - 1, -4)
        case .normalText: textStep = 0
        case .keepScreenOn: UIApplication.shared.isIdleTimerDisabled = true
        case .letScreenSleep: UIApplication.shared.isIdleTimerDisabled = false
        case .darkScreen: appearance = .dark
        case .lightScreen: appearance = .light
        case .copy(let text): UIPasteboard.general.string = text
        case .share(let text): sharing = SharedText(text: text)
        case .listenAgain:
            guard !dictation.isRecording else { return }
            Chime.start { dictation.startRecording() }
        case .changeDialect, .settings: showSettings = true
        case .todayReminders: reminders.clear(); reminders.showingList = true
        case .dialPad: showDialPad = true
        case .commandList: showCommands = true
        case .findPhone:
            dictation.stopWakeListening()
            FindPhoneSound.play()
            findingPhone = true
        }
    }

    /// Not over a transcript, an answer or an error.
    private func checkReminders() async {
        await reminders.checkDelivery(show: screen == .home || dictation.transcript.isEmpty && reminders.needsSettings)
    }

    // MARK: What the screen shows

    private struct ScreenKey: Equatable { var screen: MainScreen, busy, confirms: Bool, question: String }

    private var screen: MainScreen {
        MainScreen.pick(.init(
            recording: dictation.isRecording, busy: dictation.isBusy, hasText: !dictation.transcript.isEmpty, showsText: showsText,
            callMessage: calling.message, callConfirming: calling.confirming, callChoosing: !calling.choices.isEmpty,
            reminderMessage: reminders.message, reminderConfirming: reminders.confirming, reminderWaiting: reminders.waiting, reminderDone: done != nil,
            answer: dictation.answer, answerConfirming: commands.confirming || dictation.switchAnswers != nil, answerChoosing: commands.waiting,
            hinting: dictation.hinting, error: dictation.errorMessage))
    }

    private var done: DoneText? {
        DoneText(reminders.message, headings: [Phrase.scheduled, .cancelled, .cancelledAll].map { $0.text(reminders.dialect) },
                 notes: [Phrase.allowNotifications, .quiet, .late].map { $0.text(reminders.dialect) })
    }

    private var message: String {
        !calling.message.isEmpty ? calling.message : !reminders.message.isEmpty ? reminders.message : dictation.answer
    }

    /// What was heard, or the person's correction of it.
    private var text: String { review.displayed(dictation.transcript) }

    private func confirm(_ text: String, from before: DictationSession.Edited? = nil) {
        showsText = false
        dictation.confirm(text, from: before)
    }

    private func edit() {
        editing = Edit(before: dictation.edited(), original: dictation.transcript, model: dictation.resultModel, draft: text)
    }

    private var shownMessage: String { screen == .reminder ? reminders.tapped ?? "" : message }

    private func leaveReminder() {
        if let reminderShown { reminders.leftTapped(shownFor: .now - reminderShown) }
    }

    /// A tapped reminder must not wait behind a sheet. The two that hold unsaved typing stay, and show it themselves.
    private func closeSheets() {
        if reminders.draft == nil { reminders.showingList = false }
        showHistory = false
        showPhotos = false
        showDialPad = false
        showCommands = false
        showFamily = false
        showSettings = false
        sharing = nil
        searching = nil
        commands.camera = nil
    }

    /// What the app did before, or that the reminder from before the correction still rings.
    private var note: String {
        [dictation.note, reminders.stillThere(dictation.firstReminders) ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private var removeFirst: (() -> Void)? {
        let first = reminders.remaining(dictation.firstReminders)
        return first.isEmpty ? nil : gated { reminders.propose(first, remove: true); dictation.speak(reminders.message) }
    }

    /// Ignores a tap that was meant for the button that stood here a moment ago.
    /// It also stops a recording that hasn't started yet: the newer tap wins.
    private func gated(_ action: @escaping () -> Void) -> () -> Void {
        { if gate.allows() { Chime.cancel(); action() } }
    }

    private var faces: [FamilyFace] {
        family.members.map { .init(id: $0.id, name: $0.person.name, photo: $0.photo.map(Image.init(uiImage:))) }
    }

    private func call(_ face: FamilyFace) {
        guard let member = family.members.first(where: { $0.id == face.id }) else { return }
        dictation.cancelQuestions()
        calling.confirm(member.person)
    }

    private func home() {
        if screen == .home { showSettings = true; return }
        if screen == .reminder { reminders.tapped = nil }  // Home on a sheet doesn't: the person hasn't seen it
        goHome()
    }

    private func goHome() {
        dictation.dropHeldCommand()
        showsText = false
        if dictation.isRecording { dictation.discardRecording() } else { dictation.goHome() }
    }

    /// The speaker button: only with a voice for this message, and never while a confirmed call waits for its own reply.
    private var listen: (() -> Void)? {
        guard !dictation.isBusy, calling.outgoing == nil, dictation.canSpeak(shownMessage) else { return nil }
        return gated { if calling.outgoing == nil { dictation.speak(shownMessage) } }
    }

    private var said: SaidCard? {
        guard !dictation.transcript.isEmpty, !dictation.isBusy else { return nil }
        return SaidCard(text: text, action: gated { showsText = true })
    }

    @ViewBuilder private var middle: some View {
        switch screen {
        case .home:
            TimelineView(.everyMinute) { _ in  // a reminder that has rung leaves the line, and «سبەی» becomes «ئەمڕۆ»
                HomeScreen(next: nextReminder, family: faces, canAskForFamily: calling.book.people.isEmpty,
                           stopListening: dictation.isWakeListening ? gated { dictation.stopWakeListening() } : nil,
                           call: { face in gated { call(face) }() },
                           askForFamily: gated { showFamily = true },
                           openFamily: gated { showPhotos = true },
                           openReminders: gated { dictation.cancelQuestions(); reminders.showingList = true },
                           openHistory: gated { showHistory = true })
            }
        case .listening:
            WordsScreen(level: { dictation.recorder?.level ?? 0 }, words: dictation.preview,
                        hint: dictation.calibrating ? "Pause briefly, then speak naturally."
                            : dictation.previewFailed ? "Text will appear when you finish." : nil)
        case .working:
            WordsScreen(level: nil, words: dictation.transcript.isEmpty ? dictation.preview : text)
        case .question:
            QuestionScreen(message: message, face: asked, listen: listen, note: note)
        case .choice:
            MessageScreen(message: message, listen: listen, note: note) { if !dictation.isBusy { choices } }
        case .done:
            if let done { DoneScreen(done: done, listen: listen, note: note, removeFirst: removeFirst, said: said) }
        case .message:
            MessageScreen(message: message, listen: listen, note: note, removeFirst: removeFirst, said: said) { EmptyView() }
        case .notUnderstood:
            MessageScreen(message: message, listen: listen, note: note, removeFirst: removeFirst, said: said) { suggestions }
        case .error:
            MessageScreen(message: dictation.errorMessage, isKey: true, listen: nil, note: dictation.note) {
                if dictation.microphoneDenied {
                    OptionRow(icon: "mic.slash.fill", title: Text("Open Settings").big(27),
                              action: gated { openURL(URL(string: UIApplication.openSettingsURLString)!) })
                }
            }
        case .text:
            TranscriptReview(original: dictation.transcript, model: dictation.resultModel, state: $review, note: note,
                             listen: !dictation.isBusy && dictation.canSpeak(text) ? gated { dictation.speak(text) } : nil,
                             gated: gated, edit: edit)
            .id(dictation.transcript)
        case .reminder:
            // An older reply stays readable under it.
            MessageScreen(message: reminders.tapped ?? "", listen: listen, note: message) { EmptyView() }
        }
    }

    private var nextReminder: (title: String, when: String)? {
        guard let (item, date) = Reminder.next(in: reminders.items) else { return nil }
        // Today needs no day: «سەعات ٥ی ئێوارە».
        let today = item.frequency == .once && Calendar.current.isDateInToday(date)
        return (item.title, today ? KurdishTime.clock(date, dialect: .interface)
                                  : KurdishTime.when(date, frequency: item.frequency, dialect: .interface))
    }

    /// The person in the call question, with their photo when they are family.
    private var asked: FamilyFace? {
        guard calling.confirming, let person = calling.pending else { return nil }
        let photo = family.members.first { $0.person.phone == person.phone }?.photo
        return FamilyFace(id: person.phone, name: person.name, photo: photo.map(Image.init(uiImage:)))
    }

    /// Everything that can be tapped instead of said: names, times of day, or the closest commands.
    @ViewBuilder private var choices: some View {
        if calling.waiting {
            ForEach(calling.choiceTitles, id: \.self) { name in
                option(name) { calling.pick(name); dictation.speakThenDial() }
            }
        } else if reminders.waiting {
            ForEach(reminders.answers, id: \.self) { word in option(word) { answer(word) } }
        } else {
            ForEach(commands.choices.indices, id: \.self) { i in
                let choice = commands.choices[i]
                option(choice.spec.title(kurmanji: commands.latin)) { dictation.pickCommand(choice) }
            }
            ForEach(commands.people, id: \.phone) { person in
                option(person.name) { dictation.pickPerson(person) }
            }
        }
    }

    private func option(_ title: String, _ action: @escaping () -> Void) -> some View {
        OptionRow(title: Text.big(title, 27), action: gated(action))
    }

    /// Three things that always work, after a sentence nothing understood.
    @ViewBuilder private var suggestions: some View {
        // Only after a tap: the words leave the phone here, and nowhere else by themselves.
        if let search = GoogleSearch(text) {
            OptionRow(icon: "magnifyingglass", title: Text("Search Google").big(27), action: gated { searching = search })
        }
        OptionRow(icon: "phone.fill", title: Text("Call").big(27), action: gated {
            goHome()
            if family.members.isEmpty { showDialPad = true } else { showPhotos = true }
        })
        OptionRow(icon: "bell.fill", title: Text("New reminder").big(27), action: gated {
            goHome()
            reminders.draft = Reminder()
        })
    }

    /// Yes, no, or another tapped answer to the open question: the same as saying it.
    private func answer(_ word: String) {
        if calling.confirming {
            Task { _ = await calling.receive(word); dictation.speakThenDial() }
        } else if reminders.waiting {
            Task { await reminders.receive(word); dictation.speak(reminders.message) }
        } else if commands.confirming {
            dictation.answerCommand(word)
        } else {
            dictation.answerSwitch(word)
        }
    }

    private var yesNo: [String] {
        calling.confirming ? calling.answers : reminders.confirming ? reminders.answers : dictation.switchAnswers ?? commands.answers
    }

    @ViewBuilder private var bottom: some View {
        let speak = { if gate.allows() { Chime.start { dictation.startRecording() } } }  // not `gated`: a double tap starts once
        if dictation.isRecording {
            MainButton(kind: .stop, title: "Stop", action: gated { dictation.stopRecording() })
            SecondHint(title: dictation.stopOnPause ? "It stops by itself when you finish." : "Tap again when you finish.")
        } else if dictation.isBusy {
            MainButton(kind: .busy, title: dictation.isTranscribing ? "Writing it down…" : "Checking microphone access…")
            SecondHint(title: "").accessibilityHidden(true)  // keeps the place
        } else if screen == .question {
            YesNoButtons(answers: yesNo, calls: calling.confirming) { word in gated { answer(word) }() }
            // The answer can be said too: this is Speak while yes and no have its place.
            SecondButton(title: Text("Say yes or no"), icon: "mic.fill", action: speak)
        } else if screen == .text, dictation.offersConfirm(text) {
            MainButton(kind: .confirm, title: "This is correct", action: gated { confirm(text) })
            SecondButton(title: Text("Speak again"), icon: "mic.fill", boxed: true, action: speak)
        } else {
            MainButton(kind: .speak, title: [.home, .choice, .done, .message, .reminder].contains(screen) ? "Speak" : "Speak again", action: speak)
            if screen == .choice {
                SecondHint(title: "Say your reply")
            } else if reminders.needsSettings, calling.message.isEmpty, screen == .done || screen == .message {
                // Before Undo, and never scrolled away: without it the reminder may not be seen or heard.
                SecondButton(title: Text("Open Settings"), icon: "gearshape.fill", boxed: true,
                             action: gated { openURL(URL(string: UIApplication.openNotificationSettingsURLString)!) })
            } else if screen == .done, case let added = reminders.remaining(reminders.added), !added.isEmpty,
                      let undo = VoiceCommandCatalog.all.first(where: { $0.id == .undo }) {
                // Deleting asks first, like everywhere else.
                SecondButton(title: Text(verbatim: undo.title(kurmanji: KurdishText.interfaceIsKurmanji)), icon: "arrow.uturn.backward", boxed: true,
                             action: gated { reminders.propose(added, remove: true); dictation.speak(reminders.message) })
            } else {
                WhatCanISayButton(action: gated { showCommands = true })
            }
        }
    }

    /// The Help button: works on the home and result screens, also while recording or writing down. Asks «بەڵێ» first.
    private func askForHelp() {
        dictation.dropHeldCommand()
        if dictation.isRecording {
            dictation.discardRecording()
        } else {
            dictation.cancelQuestions()
            if dictation.isBusy { dictation.reset() }
        }
        calling.tappedHelp()
    }
}

/// Home on a sheet: closes it and clears the screen behind it.
struct HomeToolbar: ToolbarContent {
    let goHome: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button { dismiss(); goHome() } label: {
                // One text: iOS 26 shows only the house of a label or a stack.
                Text("\(Image(systemName: "house.fill")) \(Text("Home"))").barText()
                    .accessibilityLabel(Text("Home"))
            }
        }
    }
}

/// Everyone in the family, large. A tap asks first, then calls.
private struct FamilyScreen: View {
    let family: [FamilyFace]
    let calling: Calling
    let goHome: () -> Void
    let call: (FamilyFace) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if family.isEmpty { Text("No family member is chosen yet.").big(27).fixedSize(horizontal: false, vertical: true) }
                    FamilyGrid(family: family) { face in dismiss(); call(face) }
                    NavigationLink { FamilySetupView(calling: calling) } label: {
                        OptionLabel(icon: "person.2.fill", title: Text("Family and emergency contact").big(25))
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
            }
            .background(Color.calmBackground)
            .navigationTitle("Family")
            .toolbar { HomeToolbar(goHome: goHome) }
        }
    }
}

extension View {
    /// Inset grouped cards on the calm page colour.
    func calmList() -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.calmBackground)
    }
}

/// «نەمتوانی پاشەکەوتی بکەم»: shown where it happened, and said by `DictationSession.sayNotSaved`.
private struct NotSaved: View {
    var body: some View {
        Label { Text.big(Phrase.notSaved.text(LanguageSettings().current.replyDialect), 22) }
            icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.bars) }
    }
}

/// A row that deletes one thing the app keeps, after asking.
private struct DeleteRow: View {
    let title: LocalizedStringKey
    let delete: () -> Void
    @State private var asking = false

    var body: some View {
        Button { asking = true } label: { Text(title).foregroundStyle(Color.deleteRed) }
            .alert("Delete this?", isPresented: $asking) {
                Button("Remove", role: .destructive, action: delete)
                Button("No", role: .cancel) {}
            } message: { Text(title) }
    }
}

/// What was said, newest first, with what the app did. Kept only on this iPhone.
private struct HistoryList: View {
    @ObservedObject var history: History
    let goHome: () -> Void
    @State private var confirmDeleteAll = false
    @State private var deleting: HistoryEntry?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            CalmList {
                if history.saveFailed { NotSaved() }
                ForEach(history.entries) { entry in
                    HStack(alignment: .top, spacing: 14) {
                        if !typeSize.isAccessibilitySize {  // the words need the room
                            CalmIcon(systemName: Self.icon(entry.action), tint: Self.tint(entry.action)).padding(.top, 4)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text.big(entry.text, 22)
                            Text(entry.date, format: .dateTime.day().month().hour().minute())
                                .big(20, .regular)
                                .secondaryText()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        TrashButton { deleting = entry }
                    }
                }
            }
            .alert("Delete this?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { entry in
                Button("Remove", role: .destructive) { history.delete(entry.id) }
                Button("No", role: .cancel) {}
            } message: { Text(verbatim: $0.text) }
            .calmList()
            .overlay(alignment: .top) {
                if history.entries.isEmpty {
                    EmptyNote(icon: "clock", title: "No history yet", detail: "What you say is saved here, only on this iPhone.")
                }
            }
            .onAppear { history.load() }
            .onChange(of: history.saveFailed) { _, failed in
                guard failed else { return }
                AppObjects.dictation.sayNotSaved()
                _ = history.takeFailure()  // said now
            }
            .navigationTitle("History")
            .toolbar {
                HomeToolbar(goHome: goHome)
                if !history.entries.isEmpty {
                    ToolbarItem(placement: .bottomBar) {
                        Button { confirmDeleteAll = true } label: {
                            Text("Delete All").barText().foregroundStyle(Color.deleteRed)
                        }
                        .confirmationDialog("Delete all history?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
                            Button("Delete All", role: .destructive) { history.deleteAll() }
                            Button("No", role: .cancel) {}
                        }
                    }
                }
            }
        }
    }

    private static func icon(_ action: HistoryEntry.Action) -> String {
        switch action {
        case .none: return "text.quote"
        case .reminder: return "bell.fill"
        case .call: return "phone.fill"
        case .answer: return "bubble.left.fill"
        }
    }

    private static func tint(_ action: HistoryEntry.Action) -> Color {
        switch action {
        case .none: return .ink2
        case .reminder, .answer: return .brand
        case .call: return .callIcon
        }
    }
}

/// Set up by a family member: who «دایک», «کوڕ»… means, and who «یارمەتی» calls. Kept only on this iPhone.
/// iOS has no public link to Settings → Action Button, so this shows the shortest path: the app's
/// control (iOS 18 ControlWidget), picked straight from "Controls". No Shortcuts app step.
private struct ActionButtonGuide: View {
    private let steps: [(icon: String, text: LocalizedStringKey)] = [
        ("gear", "Open the Settings app, then Action Button."),
        ("hand.draw", "Swipe to Controls."),
        ("magnifyingglass", "Tap Choose a Control, search Every Kurdish Voice, then choose «گوێ بگرە»."),
        ("ear", "Press the Action Button. «گوێ دەگرم» shows on the Lock Screen. Say «برادەر» and your request."),
    ]

    var body: some View {
        CalmList {
            ForEach(Array(steps.enumerated()), id: \.offset) { number, step in
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 8) {
                        Text(verbatim: KurdishTime.digits("\(number + 1)", .interface)).big(30, .bold).foregroundStyle(Color.brand)
                        CalmIcon(systemName: step.icon, tint: .brand)
                    }
                    Text(step.text).big(22)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 8)
            }
        }
        .calmList()
        .navigationTitle("Action Button")
    }
}

private struct FamilySetupView: View {
    @ObservedObject var calling: Calling
    @State private var book = FamilyBook()
    @State private var picking: Pick?
    @State private var removing: Pick?
    @State private var notSaved = false
    @State private var confirmRemoveAll = false

    enum Pick: Identifiable {
        case role(Role), emergency
        var id: String {
            switch self {
            case .role(let role): return role.rawValue
            case .emergency: return "emergency"
            }
        }
    }

    var body: some View {
        CalmList {
            if notSaved { NotSaved() }
            if calling.hasDamagedBook {
                Section {
                    Text("The family list was damaged. Please link everyone again. The damaged copy is kept on this iPhone.").big(22)
                    DeleteRow(title: "Delete the damaged copy") { _ = calling.deleteDamagedBook() }
                }
            }
            Section {
                row(.emergency, Text("Emergency contact"), names: book.emergency.map { [$0.name] } ?? [])
            } footer: {
                GroupNote("Saying «یارمەتی» asks once, then calls this person. With no one chosen, it calls 112.")
            }
            Section {
                ForEach(Role.choices(for: book.gender), id: \.self) { role in
                    row(.role(role), Text(verbatim: role.title(kurmanji: KurdishText.interfaceIsKurmanji)), names: (book.roles[role] ?? []).map(\.name))
                }
            } header: {
                GroupTitle("Family")
            } footer: {
                GroupNote("Tap a family word, then choose the contact.")
            }
            Section {
                NavigationLink {
                    ActionButtonGuide()
                } label: {
                    Text("Set up the Action Button").big(22)
                }
            } footer: {
                GroupNote("One press on the side button, even when the phone is locked, and the app listens for «برادەر».")
            }
            Section {
                Button { confirmRemoveAll = true } label: { Text("Remove all family members").foregroundStyle(Color.deleteRed) }
                    .disabled(book.people.isEmpty)
                    .opacity(book.people.isEmpty ? 0.4 : 1)
                    .confirmationDialog("Remove all family members?", isPresented: $confirmRemoveAll, titleVisibility: .visible) {
                        Button("Remove", role: .destructive) { book.removeFamily() }
                        Button("No", role: .cancel) {}
                    } message: {
                        Text("Your emergency contact and your phone's contacts stay.")
                    }
            }
        }
        .calmList()
        .navigationTitle("Family")
        .onAppear { book = calling.book }
        .onChange(of: book) {
            guard book != calling.book else { return }
            notSaved = !calling.save(book)
            if notSaved {
                book = calling.book
                AppObjects.dictation.sayNotSaved()
            }
        }
        .alert("Delete this?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), presenting: removing) { pick in
            Button("Remove", role: .destructive) { remove(pick) }
            Button("No", role: .cancel) {}
        } message: { Text(verbatim: names($0)) }
        .sheet(item: $picking) { pick in
            ContactPicker(calling: calling) { person in
                switch pick {
                case .role(let role): book.link(person, as: role)
                case .emergency: book.emergency = person
                }
            }
        }
    }

    /// Tap to choose someone. The bin takes everyone out of this row, after asking.
    private func row(_ pick: Pick, _ title: Text, names: [String]) -> some View {
        HStack(spacing: 8) {
            Button { picking = pick } label: {
                VStack(alignment: .leading, spacing: 2) {
                    title.big(22)
                    if !names.isEmpty { Text.big(names.joined(separator: "، "), 20, .regular).secondaryText() }
                }
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if !names.isEmpty { TrashButton { removing = pick } }
        }
        .tightRow()
    }

    private func names(_ pick: Pick) -> String {
        switch pick {
        case .role(let role): (book.roles[role] ?? []).map(\.name).joined(separator: "، ")
        case .emergency: book.emergency?.name ?? ""
        }
    }

    private func remove(_ pick: Pick) {
        switch pick {
        case .role(let role): for person in book.roles[role] ?? [] { book.unlink(person, from: role) }
        case .emergency: book.emergency = nil
        }
    }
}

/// Contacts with a phone number, searchable. Uses the app's own Contacts read, only on this iPhone.
private struct ContactPicker: View {
    let calling: Calling
    let pick: (Person) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var people: [Person]?
    @State private var denied = false
    @State private var query = ""

    private var shown: [Person] {
        let all = people ?? []
        return query.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            CalmList { ForEach(Array(shown.enumerated()), id: \.offset) { _, person in
                Button { pick(person); dismiss() } label: {
                    HStack(spacing: 14) {
                        CalmPhoto(name: person.name, photo: nil, size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text.big(person.name, 22)
                            Text(verbatim: person.phone).big(20, .regular, arabic: false).secondaryText()
                                .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                    .frame(minHeight: 60)
                }
                .foregroundStyle(.primary)
            } }
            .calmList()
            .searchable(text: $query, prompt: Text("Search"))
            .overlay(alignment: denied ? .top : .center) {
                if denied {
                    VStack(spacing: 0) {
                        EmptyNote(icon: "person.crop.circle.badge.exclamationmark", title: "Allow Contacts in Settings")
                        OptionRow(icon: "gearshape.fill", title: Text("Open Settings").big(25)) { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                            .padding(.horizontal, 20)
                    }
                } else if people == nil {
                    ProgressView()
                }
            }
            .navigationTitle("Choose a contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton("Cancel") { dismiss() } }
            }
            .task {
                let found = await calling.contacts()
                denied = found == nil
                people = (found ?? []).sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
            }
        }
    }
}

/// Family setup: shown full screen on first launch, and later from Settings with more options.
private struct SetupView: View {
    @ObservedObject var dictation: DictationSession
    @ObservedObject var reminders: Reminders
    let firstLaunch: Bool
    @Binding var afterSettings: AfterSettings?
    @AppStorage("interfaceLanguage") private var language = "ckb"
    @AppStorage("followSpeakerDialect") private var followSpeaker = true
    @AppStorage("continueRecordingInBackground") private var continueRecording = false
    @AppStorage("setupDone") private var setupDone = false
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage("highContrast") private var highContrast = false
    @AppStorage(Calling.whatsAppKey) private var allowWhatsApp = false
    @State private var confirmDeleteAll = false
    /// nil until "Delete all my data" ran; then whether everything is gone.
    @State private var deletedAll: Bool?
    @State private var deletions = 0
    @ObservedObject private var calling = AppObjects.calling
    @State private var homeNote = ""  // the result of «شوێنی ماڵەوە لەبیر بکە»
    @AppStorage("profileAsked") private var profileAsked = false
    /// Sorani until the family member picks another variety here.
    @State private var variety = LanguageSettings().current
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            // What the family sets up first is on top; what is rarely needed is at the bottom.
            CalmForm {
                Section {
                    ForEach(interfaceLanguages, id: \.self) { item in
                        let selected = item.map { language != "en" && variety == $0 } ?? (language == "en")
                        Button {
                            if let item {
                                var settings = LanguageSettings()
                                settings.choose(item)
                                variety = item
                                AppObjects.dictation.languageChosen()
                            }
                            language = item?.code ?? "en"
                        } label: {
                            HStack {
                                Text.big(item?.name ?? "English · debug", 24)
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark").font(.system(size: 24, weight: .bold)).foregroundStyle(Color.brand)
                                }
                            }
                            .frame(minHeight: 60)
                            .contentShape(Rectangle())
                        }
                        .foregroundStyle(Color.ink)
                        .tightRow()
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                    Toggle("Switch to the speaker’s dialect", isOn: $followSpeaker)
                } header: {
                    GroupTitle("Interface language")
                } footer: {
                    if firstLaunch { GroupNote("You can change this later in Settings.") }
                }

                ProfileSection()
                    .id(deletions)  // empty again after "Delete all my data"

                Section {
                    if calling.hasDamagedBook {
                        Text("The family list was damaged. Please link everyone again. The damaged copy is kept on this iPhone.").big(22)
                    }
                    NavigationLink {
                        FamilySetupView(calling: calling)
                    } label: {
                        Text("Family and emergency contact").big(22)
                    }
                } footer: {
                    GroupNote("Link each family word to a contact, so «call my son» never guesses.")
                }

                if !firstLaunch {
                    Section {
                        Picker("Speech model", selection: Binding(get: { dictation.model }, set: { dictation.pick($0) })) {
                            Text("Detect automatically").tag(SpeechModel.automatic)
                            Text(SpeechModel.soraniLive.displayName).tag(SpeechModel.soraniLive)
                            Text(SpeechModel.omniASR.displayName).tag(SpeechModel.omniASR)
                            Text(SpeechModel.kurmanji.displayName).tag(SpeechModel.kurmanji)
                            Text(SpeechModel.southern.displayName).tag(SpeechModel.southern)
                            Text(SpeechModel.hawrami.displayName).tag(SpeechModel.hawrami)
                        }
                        .pickerStyle(.inline)  // a menu's words are small, and it cut the longest one off
                        .labelsHidden()
                    } header: { GroupTitle("Dialect to listen for") } footer: {
                        GroupNote("Automatic detection is experimental. Choose one dialect if the speaker always uses it.")
                    }

                    Section {
                        Picker("Appearance", selection: $appearance) {
                            Text("Same as iPhone").tag(Appearance.system)
                            Text("Light").tag(Appearance.light)
                            Text("Dark").tag(Appearance.dark)
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                        Toggle("High contrast", isOn: $highContrast)
                        TextSizeSetting()
                        ButtonSizeSetting()
                    } header: { GroupTitle("Display") } footer: {
                        GroupNote("Bold text and darker colours. The iPhone’s Increase Contrast and Bold Text settings also work.")
                    }

                    Section {
                        Toggle("Stop by itself when the speaker is quiet", isOn: $dictation.stopOnPause)
                        Toggle("Keep listening when locked or in another app", isOn: $continueRecording)
                        if !reminders.waiting {
                            Button("Voice level setup") { afterSettings = .calibrate; dismiss() }
                        }
                        if dictation.threshold != nil {
                            DeleteRow(title: "Delete voice level") { dictation.threshold = nil }
                        }
                    } header: { GroupTitle("Listening") }

                    Section {
                        Toggle("WhatsApp calls", isOn: $allowWhatsApp)
                    } footer: {
                        GroupNote("WhatsApp uses the internet. When it's off, «call on WhatsApp» makes a normal phone call.")
                    }

                    Section {
                        NavigationLink {
                            HealthNotes(commands: AppObjects.commands)
                        } label: {
                            Text("Health notes").big(22)
                        }
                        Button("New conversation") { reminders.newConversation(); dictation.reset(); dismiss() }
                        if !homeNote.isEmpty { Text.big(homeNote, 22) }
                        if AppObjects.commands.knowsHome {
                            DeleteRow(title: "Forget where home is") {
                                if !AppObjects.commands.forgetHome() { AppObjects.dictation.sayNotSaved() }
                                homeNote = AppObjects.commands.message
                            }
                        }
                        Button { confirmDeleteAll = true } label: { Text("Delete all my data").foregroundStyle(Color.deleteRed) }
                            .alert("Delete all your data?", isPresented: $confirmDeleteAll) {
                                Button("Delete All", role: .destructive) { Task { await deleteAll() } }
                                Button("No", role: .cancel) {}
                            } message: {
                                Text("This deletes your history, family and emergency contact, name and birth year, notes, lists, health notes, home, reminders, timers, alarms and damaged copies. It can’t be undone. Speech models and settings such as the language stay.")
                            }
                        if let deletedAll {
                            Text(deletedAll ? "Everything was deleted." : "Not everything could be deleted. Try again.").big(22)
                        }
                    } header: { GroupTitle("Your data") } footer: { GroupNote("Processed on this iPhone") }
#if DEBUG
                    Section("Debug · Hawrami samples") {
                        Button("Transcribe sample") { afterSettings = .sample("hawrami-sample"); dismiss() }
                        Button("Transcribe comparison sample") { afterSettings = .sample("hawrami-comparison"); dismiss() }
                        if dictation.threshold != nil {
                            Label("Voice level saved", systemImage: "waveform.badge.checkmark")
                        }
                    }
#endif
                }
            }
            .calmList()
            .navigationTitle(firstLaunch ? "Welcome" : "Settings")
            .safeAreaInset(edge: .bottom) {
                if firstLaunch {
                    // The first-launch screen already asked «دەربارەی خۆت»: no second sheet after Start.
                    MainButton(kind: .confirm, title: "Start") { profileAsked = true; setupDone = true }
                    .environment(\.mainHeight, 84)
                    .padding(.horizontal, 20).padding(.vertical, 8)
                    .background(Color.calmBackground)
                }
            }
            .toolbar {
                if !firstLaunch {
                    ToolbarItem(placement: .primaryAction) {
                        CloseButton("Done") { dismiss() }
                    }
                }
            }
        }
        .disabled(dictation.isBusy || dictation.isRecording)
    }

    private func deleteAll() async {
        dictation.forget()
        let deleted = await PersonalData.deleteAll(history: AppObjects.history, calling: AppObjects.calling, commands: AppObjects.commands, reminders: reminders)
        homeNote = ""
        deletedAll = deleted
        deletions += 1
    }
}

/// Every health note and the birth year: each can be deleted on its own.
private struct HealthNotes: View {
    let commands: VoiceCommands
    @State private var records: [HealthRecord] = []
    @State private var deleting: HealthRecord?
    @State private var notSaved = false

    var body: some View {
        CalmList {
            if notSaved { NotSaved() }
            ForEach(records, id: \.self) { record in
                HStack {
                    Text.big(commands.describe(record), 22).frame(maxWidth: .infinity, alignment: .leading)
                    TrashButton { deleting = record }
                }
            }
        }
        .calmList()
        .overlay(alignment: .top) { if records.isEmpty { EmptyNote(icon: "heart.text.square", title: "No health notes") } }
        .navigationTitle("Health notes")
        .onAppear { commands.useInterfaceLanguage(); records = commands.healthRecords }
        .alert("Delete this?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { record in
            Button("Remove", role: .destructive) {
                notSaved = !commands.delete(record)
                if notSaved { AppObjects.dictation.sayNotSaved() }
                records = commands.healthRecords
            }
            Button("No", role: .cancel) {}
        } message: { Text(verbatim: commands.describe($0)) }
    }
}

/// «دەربارەی خۆت»: gender and an optional name. Lives in the family book: on the phone only, never backed up or sent.
private struct ProfileSection: View {
    @State private var gender = AppObjects.calling.book.gender
    @State private var name = AppObjects.calling.book.name ?? ""
    @State private var notSaved = false

    var body: some View {
        Section {
            if notSaved { NotSaved() }
            HStack(spacing: 12) {
                genderButton(.male, "Man")
                genderButton(.female, "Woman")
            }
            .padding(.vertical, 6)
            TextField("Name (optional)", text: $name, prompt: Text("Name (optional)").foregroundStyle(Color.ink2))
                .frame(minHeight: 60)
        } header: {
            GroupTitle("About you")
        } footer: {
            GroupNote("Stays on this iPhone only.")
        }
        .onChange(of: gender) { saveProfile() }
        .onChange(of: name) { saveProfile() }
    }

    private func genderButton(_ value: Gender, _ label: LocalizedStringKey) -> some View {
        let selected = gender == value
        return Button { gender = value } label: {
            Text(label).big(24)
                .frame(maxWidth: .infinity, minHeight: 64)
                .foregroundStyle(selected ? Color.onMain : Color.ink)
                .background(selected ? Color.mainFill : Color.calmBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func saveProfile() {
        var book = AppObjects.calling.book
        book.setGender(gender)
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        book.name = trimmed.isEmpty ? nil : trimmed
        let told = notSaved
        notSaved = !AppObjects.calling.save(book)
        if notSaved, !told { AppObjects.dictation.sayNotSaved() }  // once, not for every letter of the name
    }
}

private struct Spelling {
    static let dictionaries: [String: Set<String>] = {
        guard let url = Bundle.main.url(forResource: "Spelling", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let lists = try? JSONDecoder().decode([String: Set<String>].self, from: data) else {
            assertionFailure("Missing spelling dictionaries")
            return [:]
        }
        return lists
    }()

    static func estimate(_ text: String) -> SpeechModel {
        let tokens = Set(text.lowercased().split { !$0.isLetter }.map(String.init))
        let scores = [SpeechModel.omniASR, .southern, .hawrami, .kurmanji].map { model in
            (model, Spelling(model).words.intersection(tokens).count)
        }.sorted { $0.1 > $1.1 }
        return scores[0].1 >= scores[1].1 + 2 ? scores[0].0 : .automatic
    }

    let words: Set<String>
    let pairs: Set<String>
    let code: String
    let latin: Bool

    init(_ model: SpeechModel) {
        latin = model.latin
        code = model.language
        words = Self.dictionaries[code] ?? []
        pairs = Self.dictionaries[code + "_pairs"] ?? []
    }

    // Keep addresses, URLs, identifiers and mixed alphanumeric tokens intact.
    private static let token = try! NSRegularExpression(pattern: #"(?<![^\s«“(\[،؛])\p{L}{1,24}(?=$|[\s»”)\]،؛؟!?]|[.,:;](?:\s|$))"#)

    private func ranges(_ text: String) -> [Range<String.Index>] {
        Self.token.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap { Range($0.range, in: text) }
    }

    func normalize(_ text: String) -> String {
        guard !latin else { return text }
        var result = ""
        var start = text.startIndex
        for range in ranges(text) {
            let raw = String(text[range])
            guard raw.contains("ي") || raw.contains("ك"),
                  raw.contains(where: { "ەێۆڕڵڤۊ".contains($0) }) else { continue }
            let normalized = raw.replacingOccurrences(of: "ي", with: "ی").replacingOccurrences(of: "ك", with: "ک")
            guard words.contains(normalized) else { continue }
            result += text[start..<range.lowerBound] + normalized
            start = range.upperBound
        }
        return result + text[start...]
    }

    struct Suggestion {
        let range: Range<String.Index>
        let options: [String]
        let label: String
    }

    private func agreement(_ subject: String, _ verb: String) -> String? {
        let subjects: [String]
        let forms: [[String]]
        switch code {
        case "kmr":
            subjects = ["ez", "tu", "em", "hûn"]
            forms = [["dikim", "dikî", "dikin", "dikin", "dike"],
                     ["dixwazim", "dixwazî", "dixwazin", "dixwazin", "dixwaze"],
                     ["dikarim", "dikarî", "dikarin", "dikarin", "dikare"]]
        case "ckb":
            subjects = ["من", "تۆ", "ئێمە", "ئێوە", "ئەوان"]
            forms = [["دەکەم", "دەکەیت", "دەکەین", "دەکەن", "دەکەن", "دەکات"],
                     ["دەچم", "دەچیت", "دەچین", "دەچن", "دەچن", "دەچێت"]]
        default: return nil
        }
        guard let index = subjects.firstIndex(of: subject.lowercased()),
              let group = forms.first(where: { $0.contains(verb) }),
              group[index] != verb else { return nil }
        return group[index]
    }

    func next(in text: String, after offset: Int) -> Suggestion? {
        guard !words.isEmpty else { return nil }
        let start = text.index(text.startIndex, offsetBy: offset)
        let alphabet = latin ? "abcçdeêfghiîjklmnopqrsştuûvwxyz" : "ئابپتجچحخدرڕزژسشعغفڤقکگلڵمنهوۆەیێۊ"
        let tokens = ranges(text)
        for (index, range) in tokens.enumerated() where range.lowerBound >= start {
            let word = String(text[range])
            let previous = index > 0 ? tokens[index - 1] : nil
            let following = index + 1 < tokens.count ? tokens[index + 1] : nil
            let left = previous.flatMap { text[$0.upperBound..<range.lowerBound] == " " ? String(text[$0]).lowercased() : nil }
            let right = following.flatMap { text[range.upperBound..<$0.lowerBound] == " " ? String(text[$0]) : nil }
            if let left, let correction = agreement(left, word) {
                return Suggestion(range: range, options: [correction], label: "Check verb agreement")
            }
            guard word.allSatisfy({ alphabet.contains($0) }) else { continue }
            if let following, let right, words.contains(word), word == right, !pairs.contains(word + " " + right) {
                return Suggestion(range: range.lowerBound..<following.upperBound, options: [word], label: "Repeated word")
            }
            if let right, pairs.contains(word + " " + right) { continue }
            if let left, pairs.contains(left + " " + word) { continue }
            if let following, let right, !words.contains(word), !words.contains(right), words.contains(word + right) {
                return Suggestion(range: range.lowerBound..<following.upperBound, options: [word + right], label: "Join words?")
            }
            guard word.count >= 4, !words.contains(word) else { continue }
            let splits = word.indices.dropFirst().compactMap { index -> String? in
                let phrase = word[..<index] + " " + word[index...]
                return pairs.contains(String(phrase)) ? String(phrase) : nil
            }
            if !splits.isEmpty {
                return Suggestion(range: range, options: splits, label: "Check word spacing")
            }
            var options = Set<String>()
            for index in word.indices {
                let prefix = String(word[..<index])
                let suffix = String(word[word.index(after: index)...])
                if words.contains(prefix + suffix) { options.insert(prefix + suffix) }
                if let next = suffix.first {
                    let swapped = prefix + String(next) + String(word[index]) + suffix.dropFirst()
                    if words.contains(swapped) { options.insert(swapped) }
                }
                for letter in alphabet {
                    let candidate = prefix + String(letter)
                    if words.contains(candidate + suffix) { options.insert(candidate + suffix) }
                    let longer = candidate + word[index...]
                    if words.contains(longer) { options.insert(longer) }
                }
            }
            for letter in alphabet where words.contains(word + String(letter)) {
                options.insert(word + String(letter))
            }
            if !options.isEmpty {
                let preferred = options.filter { candidate in
                    left.map { pairs.contains($0 + " " + candidate) } == true ||
                    right.map { pairs.contains(candidate + " " + $0) } == true
                }
                let ranked = preferred.sorted() + options.subtracting(preferred).sorted()
                return Suggestion(range: range, options: ranked,
                                  label: preferred.isEmpty ? "Check spelling" : "Suggested from nearby words")
            }
        }
        return nil
    }
}

/// A correction being typed.
private struct Edit: Identifiable {
    let id = UUID()
    let before: DictationSession.Edited
    let original: String
    let model: SpeechModel
    var draft: String
}

private struct TranscriptReview: View {
    let original: String
    let model: SpeechModel
    @Binding var state: Review
    let note: String
    let listen: (() -> Void)?
    let gated: (@escaping () -> Void) -> () -> Void
    let edit: () -> Void
    /// With the text it was made for: its range is only valid there.
    @State private var suggested: (text: String, next: Spelling.Suggestion?)?
    private var suggestion: Spelling.Suggestion? { suggested?.text == state.revision ? suggested?.next : nil }
    @State private var copied = false
    @State private var showMore = false

    private func review(_ text: String, from offset: Int = 0) {
        state.correct(text, checked: offset)
        suggested = (text, Spelling(model).next(in: text, after: offset))
    }

    private func highlighted(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        if showMore, !state.showOriginal, let suggestion, let range = Range(suggestion.range, in: result) {
            result[range].underlineStyle = .single
            result[range].backgroundColor = Color.yellow.opacity(0.3)
        }
        return result
    }

    private var displayed: String { state.displayed(original) }
    static func direction(_ text: String, _ model: SpeechModel) -> LayoutDirection {
        if model == .automatic {
            return text.range(of: #"\p{Arabic}"#, options: .regularExpression) == nil ? .leftToRight : .rightToLeft
        }
        return model.latin ? .leftToRight : .rightToLeft
    }

    static func clean(_ text: String) -> String {
        let result = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"[ \t]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #" +([،؛؟,;!?\.])"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"([،؛؟,;!?])(?=\p{L})"#, with: "$1 ", options: .regularExpression)
        assert(result.filter { !$0.isWhitespace } == text.filter { !$0.isWhitespace })
        return result
    }

    var body: some View {
        TextScreen(text: highlighted(displayed), length: displayed.count, direction: Self.direction(displayed, model), listen: listen, note: note,
                   edit: gated(edit), showMore: $showMore) {
            if !state.showOriginal, let suggestion, let revision = state.revision {
                let word = String(revision[suggestion.range])
                let start = revision.distance(from: revision.startIndex, to: suggestion.range.lowerBound)
                (Text(LocalizedStringKey(suggestion.label)) + Text(verbatim: " · \(word)")).big(22).secondaryText()
                ForEach(suggestion.options, id: \.self) { option in
                    OptionRow(icon: "arrow.triangle.2.circlepath", title: Text.big(option, 25)) {
                        review(revision.replacingCharacters(in: suggestion.range, with: option), from: start + option.count)
                    }
                    .accessibilityLabel(Text("Replace \(word) with \(option)"))
                }
                OptionRow(icon: "checkmark", title: Text("Keep").big(25)) { review(revision, from: start + word.count) }
            }
            OptionRow(icon: copied ? "checkmark" : "doc.on.doc", title: Text(copied ? "Copied" : "Copy").big(25)) {
                UIPasteboard.general.string = displayed
                copied = true
            }
            .task(id: copied) {
                guard copied else { return }
                try? await Task.sleep(for: .seconds(2))
                copied = false
            }
            ShareLink(item: displayed) { OptionLabel(icon: "square.and.arrow.up", title: Text("Share").big(25)) }
                .buttonStyle(.plain)
            if let revision = state.revision, revision != original {
                OptionRow(icon: "doc.text", title: Text(state.showOriginal ? "Corrected" : "Original").big(25)) { state.showOriginal.toggle() }
            }
            Text(model.displayName).big(20, .medium).secondaryText()
#if DEBUG
            Text(verbatim: model.rawValue).big(20, .medium).secondaryText()
#endif
        }
        .task(id: state.revision) {
            state.follow(original)
            if let revision = state.revision {  // edited, or back from a reply
                if suggested?.text != revision { review(revision, from: state.checked) }
                return
            }
            let cleaned = Self.clean(original)
            if !cleaned.isEmpty { review(Spelling(model).normalize(cleaned)) }
        }
        .task(id: displayed) { copied = false }
    }
}

private struct EditScreen: View {
    @State var edit: Edit
    /// A reminder tapped meanwhile: the draft stays, so it is shown here.
    let tapped: String?
    let busy: Bool
    let submit: (Edit) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading) {
                if let tapped { Text.big(tapped, 24).fixedSize(horizontal: false, vertical: true) }
                TextEditor(text: $edit.draft)
                    .font(.title)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .card(24)
                    .environment(\.layoutDirection, TranscriptReview.direction(edit.original, edit.model))
                    .autocorrectionDisabled()
                    .accessibilityLabel(Text("Text"))
                if edit.model != .kurmanji && (edit.draft.contains("ي") || edit.draft.contains("ك")) {
                    Button("Use Kurdish letters (ي → ی, ك → ک)") {
                        edit.draft = KurdishText.letters(edit.draft)
                    }
                    .font(.title3)
                    .frame(minHeight: 60)
                }
            }
            .padding()
            .background(Color.calmBackground)
            .safeAreaInset(edge: .bottom) {
                // While a wake command is carried out the app can't take the correction yet.
                let wait = busy || edit.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                MainButton(kind: .confirm, title: "OK, do it") {
                    edit.draft = TranscriptReview.clean(edit.draft)
                    submit(edit)
                }
                .environment(\.mainHeight, 84)  // the keyboard is open too
                .disabled(wait)
                .opacity(wait ? 0.4 : 1)
                .padding()
            }
            .navigationTitle("Edit text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseButton("Cancel") { dismiss() }
                }
            }
        }
    }
}

private enum SpeechModel: String, CaseIterable {
    /// The model for the person's dialect, or the one picked by hand (`KurdishVariety.model`).
    static func chosen(_ settings: LanguageSettings) -> SpeechModel {
        let name = settings.current.model(picked: settings.pickedModel, installed: Set(allCases.filter(\.installed).map(\.name)))
        return allCases.first { $0.name == name } ?? .soraniLive
    }

    /// The case name, as `LanguageSettings` knows it.
    var name: String { String(describing: self) }

    var installed: Bool {
        switch self {
        case .automatic, .omniASR: return OmniASRTranscriber.installed
        case .soraniLive:
            let folder = StreamingTranscriber.folder
            return (try? LiveModel.load(from: folder).missingFiles(in: folder).isEmpty) ?? false
        case .hawrami: return (try? HawramiTranscriber.file(.hawrami)) != nil
        case .kurmanji: return (try? HawramiTranscriber.file(.kurmanji)) != nil
        case .southern: return (try? HawramiTranscriber.file(.southern)) != nil
        }
    }

    var language: String {
        switch self {
        case .automatic: return ""
        case .hawrami: return "hac"
        case .omniASR: return "ckb"
        case .kurmanji: return "kmr"
        case .southern: return "sdh"
        case .soraniLive: return "ckb"
        }
    }

    var latin: Bool { self == .kurmanji }

    case automatic = "Automatic · variety uncertain"
    case hawrami = "Hawrami · Whisper"
    case omniASR = "Sorani · Meta CTC"
    case kurmanji = "Kurmanji · Whisper"
    case southern = "Southern Kurdish · Whisper"
    case soraniLive = "Sorani · live"
}

@MainActor
private final class DictationSession: NSObject, ObservableObject {
    /// The model that listens now. Settings changes it with `pick`, a dialect with `useChosenModel`.
    @Published var model = SpeechModel.chosen(LanguageSettings())
    @Published private(set) var resultModel = SpeechModel.hawrami
    @Published private(set) var preview = ""
    @Published private(set) var previewFailed = false
    // On by default so one tap is enough: the recording ends after a pause.
    @Published var stopOnPause = UserDefaults.standard.object(forKey: "stopOnPause") as? Bool ?? true {
        didSet { UserDefaults.standard.set(stopOnPause, forKey: "stopOnPause") }
    }
    @Published private(set) var calibrating = false
    @Published var threshold = UserDefaults.standard.object(forKey: "voiceLevel") as? Double {
        didSet { UserDefaults.standard.set(threshold, forKey: "voiceLevel") }
    }
    private var previewTask: Task<Void, Never>?
    private var liveTask: Task<String, Error>?
    @Published private(set) var transcript = ""
    @Published private(set) var errorMessage = ""
    @Published private(set) var isTranscribing = false { didSet { runPendingWake() } }
    @Published private(set) var isRecording = false { didSet { runPendingWake() } }
    /// A wake command heard while recording or transcribing runs once the app is free.
    private var pendingWake = PendingWake()
    private var languageSettings = LanguageSettings()
    private let dialectCheck = DialectCheck()
    private var detection: Task<Void, Never>?
    static let limit = 29
    @Published private(set) var microphoneDenied = false
    @Published private var isRequestingPermission = false { didSet { runPendingWake() } }
    private(set) var recorder: Microphone?
    private var transcriptionTask: Task<Void, Never>?
    weak var reminders: Reminders?
    weak var calling: Calling?
    weak var history: History?
    weak var commands: VoiceCommands?
    /// A spoken command only the screen can carry out (`DictationView.perform`).
    @Published var appAction: VoiceCommands.AppAction?
    /// The last sentence that was plain dictation: what «کۆپی بکە» and «بینێرە» are about.
    private var lastDictation = ""
    /// A fixed Kurdish answer (time, date, battery) to the last request.
    @Published private(set) var answer = ""
    /// `answer` is the hint for a request nothing understood: it gets the "What can I say?" button.
    @Published private(set) var hinting = false
    /// Under the reply: the recording stopped at `limit`, not at the end of the sentence; or what the app did before a correction.
    @Published private(set) var note = ""
    @Published private var reviewed = ReviewedText()
    /// The History entry of the text on the screen: a correction replaces it.
    private var entry: HistoryEntry.ID?
    /// Saved before the person corrected the sentence. They still ring, so the screen says so (`Reminders.stillThere`).
    @Published private(set) var firstReminders: [Reminder] = []
    /// Someone types, or a tapped reminder waits: no «switch language?» now. A later sentence asks.
    var holdsSwitch = false
    /// Said before the next reply, in one go.
    private var sayFirst = ""
    private let recognizer = LocalRecognizer()
    private let wakeMicrophone = WakeMicrophone()
    private var wakeTask: Task<Void, Never>?
    @Published private(set) var isWakeListening = false
    /// Set while a start waits for the model; Stop clears it, so that start never opens the microphone.
    private var pendingWakeStart: UUID?
    private var wakeGate = WakeGate()
    /// See `resumeWakeListening`.
    private var resumeWake = false
    /// Counts model passes, so a dropped one no longer reports to `wakeGate`.
    private var wakePass = 0
    /// Replies being spoken (or loading) now; wake listening is deaf meanwhile.
    private var speaking = 0
    /// Sound from before this moment is ignored.
    private var deafUntil = ContinuousClock.now
#if !ENTRY
    private var speakers: [VoiceVariety: Task<Speaker, Error>] = [:]
    /// Voices that wouldn't load, so there is no button that does nothing.
    @Published private var brokenVoices: Set<VoiceVariety> = []
#endif
    private var speakTask: Task<Void, Never>?

#if DEBUG
    private var replayID: UUID?
    private(set) var replayEvent: String?
    private var interruptedReplay: UUID?
    private var replayPassed = true
#endif

    var isBusy: Bool { isTranscribing || isRequestingPermission }

    /// Loads the chosen model before the first recording, so its load time is not added to the first words, and
    /// frees OmniASR when another one is chosen. Wake listening loads the live model itself (`prepareLive`).
    func preloadModels() async {
#if DEBUG
        // Keep command-line benchmarks cold and report their own session startup.
        guard !ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--") }) else { return }
#endif
        await recognizer.use(model)
    }

    /// Low memory: the next recording loads its model again.
    func freeMemory() {
        detection?.cancel()
        if isRecording, model == .automatic || model == .omniASR {  // another draft would load OmniASR straight back
            previewTask?.cancel()
            previewFailed = true
        }
        Task { await recognizer.freeMemory() }
    }

    /// A model picked by hand in Settings. It stays, also after a restart, until a dialect is chosen.
    func pick(_ picked: SpeechModel) {
        cancelQuestions()
        reset()
        guard picked.installed else { errorMessage = Self.missingModel; return }
        languageSettings.pickedModel = picked.name
        model = picked
    }

    private static let missingModel = "The speech model is missing from this iPhone."

    /// After a dialect change, or when model files were copied in. Leaves the reply on the screen.
    private func useChosenModel() {
        let chosen = SpeechModel.chosen(languageSettings)
        if model != chosen { model = chosen }
    }

    func reset() {
#if DEBUG
        replayID = nil
        replayEvent = nil
#endif
        detection?.cancel()
        previewTask?.cancel()
        previewTask = nil
        preview = ""
        previewFailed = false
        transcriptionTask?.cancel()
        transcriptionTask = nil
        isTranscribing = false
        isRequestingPermission = false  // Home or Help while the microphone is starting: it must not start any more
        transcript = ""
        errorMessage = ""
        microphoneDenied = false
        calling?.message = ""
        answer = ""
        hinting = false
        note = ""
        reviewed = ReviewedText()
        entry = nil
        sayFirst = ""
        guard !questionOpen else { return }  // the recording may be the «بەڵێ» to the corrected reminder
        firstReminders = []
        reminders?.recent = []
    }

    /// One tap back to the home screen: stops the voice, cancels every question and clears the screen, not the History.
    func goHome() {
        speakTask?.cancel()  // a confirmed call that isn't dialled yet is dropped too
        dropHeldCommand()
        cancelQuestions()
        reset()
    }

    func transcribeSample(_ resource: String) {
        guard !isBusy, !isRecording else { return }
        reset()
        cancelQuestions()
        guard let sample = Bundle.main.url(forResource: resource, withExtension: "wav") else {
            errorMessage = "The Hawrami sample is missing from this build."
            return
        }
        transcribe(sample, temporaryRecording: false)
    }

    /// Listens until stopped, also when locked: an energy gate opens a live Sorani pass only while
    /// someone speaks, and what follows «برادەر» is handled like a recording (calling, reminders, answers).
    func startWakeListening() async throws {
        guard !isWakeListening else { return }
        if isRecording { stopRecording() }
        // Load the live model first: if it can't load, the intent ends the Live Activity as failed
        // instead of showing "listening" while nothing can answer.
        detection?.cancel()  // it would hold up the model
        let start = UUID()
        pendingWakeStart = start
        do { try await recognizer.prepareLive() } catch {
            guard pendingWakeStart == start else { return }  // already stopped: nothing to report
            pendingWakeStart = nil
            throw LiveModelUnavailable()
        }
        guard pendingWakeStart == start else { return }  // stopped, or started again, while the model loaded
        pendingWakeStart = nil
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth])
        // iOS mutes system sounds while an app records, and this can last all day: a reminder must still be heard.
        try? audioSession.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try? audioSession.setPreferredIOBufferDuration(0.01)  // 10 ms buffers: less speech held back from the model
        try audioSession.setActive(true)
        let blocks = try wakeMicrophone.start { [weak self] paused in
            Task { await self?.showOnLockScreen(.init(paused: paused)) }
        }
        isWakeListening = true
        wakeGate = WakeGate()
        if let threshold { wakeGate.threshold = threshold / 32_768 }  // SpeechWindow stores RMS in sample units
        wakeTask = Task { [recognizer] in
            var audio: AsyncStream<[Int16]>.Continuation?
            var pass: Task<String, Error>?
            @MainActor func feed(_ samples: [[Int16]]) {
                if audio == nil, !samples.isEmpty {
                    let (stream, continuation) = AsyncStream<[Int16]>.makeStream()
                    audio = continuation
                    wakePass += 1
                    let id = wakePass
                    pass = Task {
                        try await recognizer.live(stream, onChunk: { [self] text, samples in
                            guard wakePass == id else { return }  // a dropped pass may still report
                            wakeGate.heard(text, samples: samples)
                        }) { _ in }
                    }
                }
                for block in samples { audio?.yield(block) }
            }
            @MainActor func drop() {
                pass?.cancel()
                pass = nil
                audio?.finish()
                audio = nil
                wakePass += 1
            }
            for await block in blocks {
                // Deaf to the app's own voice, and to what was said before the last request was carried out:
                // it can't answer a question that wasn't asked yet. An empty block: the microphone restarted.
                guard speaking == 0, block.heard > deafUntil, !block.samples.isEmpty else {
                    wakeGate.deafen()
                    drop()
                    continue
                }
                let step = wakeGate.push(block.samples, asked: yesNoOpen)
                feed(step.feed)
                guard let end = step.end else { continue }
                var final = ""
                if end.text == nil {
                    audio?.finish()
                    final = (try? await pass?.value) ?? ""
                }
                drop()
                if let request = end.request(final: final, asked: yesNoOpen) {
                    await wake(request)
                    deafen()
                } else {
                    feed(step.next)
                }
            }
            drop()
            // The stream ends on its own only when the mic couldn't restart.
            if !Task.isCancelled { stopWakeListening(failed: true) }
        }
    }

    /// Only a yes/no question takes an answer without «برادەر».
    private var yesNoOpen: Bool {
        calling?.awaitingYes == true || commands?.confirming == true || reminders?.confirming == true
    }

    /// Only states, never the words: the phone may be locked.
    private func showOnLockScreen(_ state: ListeningActivity.ContentState) async {
        for activity in Activity<ListeningActivity>.activities {
            await activity.update(.init(state: state, staleDate: nil))
        }
    }

#if DEBUG
    /// Phone check (--stop-check): after the Lock Screen's Stop, the microphone must be off, also when Stop came
    /// while the model was still loading.
    @available(iOS 18.0, *)
    func checkStop() async {
        let starting = Task { try await startWakeListening() }
        try? await Task.sleep(for: .milliseconds(50))
        _ = try? await StopListeningIntent().perform()
        _ = try? await starting.value
        print("EKV_STOP while=loading mic=\(isWakeListening) \(isWakeListening ? "FAIL" : "PASS")")
        stopWakeListening()
        try? await startWakeListening()
        let started = isWakeListening
        _ = try? await StopListeningIntent().perform()
        print("EKV_STOP while=listening started=\(started) mic=\(isWakeListening) \(started && !isWakeListening ? "PASS" : "FAIL")")
    }
#endif

    /// `failed` leaves "microphone not working" on the Lock Screen for a minute instead of "listening".
    func stopWakeListening(failed: Bool = false) {
        resumeWake = false
        guard isWakeListening || pendingWakeStart != nil else { return }
        pendingWakeStart = nil
        if isWakeListening {
            wakeTask?.cancel()
            wakeTask = nil
            wakeMicrophone.stop()
            isWakeListening = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        Task {
            for activity in Activity<ListeningActivity>.activities {
                if failed {
                    await activity.end(.init(state: .init(failed: true), staleDate: nil), dismissalPolicy: .after(.now + 60))
                } else {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
        }
    }

    private func wake(_ request: WakeGate.Request, heard: Date = .now) async {
#if DEBUG
        print("EKV_WAKE \(request)")
#endif
        guard !isRecording, !isBusy else {
            // An answer is for the question open now, so it never waits.
            if case .command(let command) = request { pendingWake.hold(command, at: heard) }
            return
        }
        Chime.cancel()  // otherwise the recording would wipe the question this may open
        reset()
        resultModel = .soraniLive
        transcript = request.text
        let understood = await handle(request.text, wake: true, recording: "\(heard.timeIntervalSince1970)")
        if isWakeListening { await showOnLockScreen(.init(heard: understood)) }
    }

    /// Speak was tapped while the app listened for «برادەر»: listen again once the sentence and its reply are done.
    func resumeWakeListening() {
        guard resumeWake, #available(iOS 18.0, *) else { return }
        Task {
            await speakTask?.value
            try? await Task.sleep(for: .seconds(1))  // a confirmed call is dialled first
            // Otherwise the next change, or coming back to the app, tries again.
            guard resumeWake, !isRecording, !isBusy, speaking == 0, calling?.outgoing == nil,
                  UIApplication.shared.applicationState == .active else { return }
            resumeWake = false
            _ = try? await StartListeningIntent().perform()  // shows a failure on the Lock Screen
        }
    }

    private func runPendingWake() {
        resumeWakeListening()
        guard !isRecording, !isBusy, let next = pendingWake.take() else { return }
        Task {
            // A question asked meanwhile is newer than the held command: the command must not replace it.
            // Help isn't dropped, unless the Help question is already there: the same cry may have opened it.
            guard !questionOpen || (CallMatcher.asksForHelp(next.command) && calling?.askingHelp != true) else { return }
            await wake(.command(next.command), heard: next.heard)
        }
    }

    /// First of all in Help and Home: ending a recording or a transcription would run it, over the Help question.
    func dropHeldCommand() { pendingWake.drop() }

    /// Cancels any waiting question: calling, reminders and «switch language?».
    func cancelQuestions() {
        Chime.cancel()
        if commands?.waiting == true { answer = "" }
        VoiceCommands.cancelQuestions(calling, reminders, commands)
        languageSettings.dropSwitch()
        deafen(for: .milliseconds(300))  // a yes still being heard was for the old question; the next block then drops it
    }

    private func deafen(for time: Duration = .zero) { deafUntil = max(deafUntil, .now + time) }

    /// Before "Delete all my data": what was said, the open questions and a held wake command.
    func forget() {
        cancelQuestions()
        reset()
        speakTask?.cancel()
        lastDictation = ""
        dropHeldCommand()
    }

    func sayNotSaved() { speak(Phrase.notSaved.text(languageSettings.current.replyDialect)) }

    /// After the reply, once: the sentence was handled but isn't in History, because the phone is full.
    /// While a call or question is open it waits for the next sentence.
    private func sayHistoryNotSaved() {
        guard !questionOpen, calling?.outgoing == nil, history?.takeFailure() == true else { return }
        let note = Phrase.historyNotSaved.text(languageSettings.current.replyDialect)
        answer = answer.isEmpty ? note : answer + "\n\n" + note
        let reply = speakTask
        Task {
            await reply?.value
            if reply?.isCancelled != true, !isRecording { speak(note) }
        }
    }

    /// A tapped reminder waits: questions nobody answered in time, and «switch language?», make room for it.
    func makeRoom() {
        calling?.dropExpired()
        if commands?.expired == true { commands?.clear(); answer = "" }
        if switchAnswers != nil { languageSettings.dropSwitch(); answer = "" }
    }

    /// Takes an unanswered command question off the screen.
    func dropCommand() {
        if commands?.waiting == true { answer = "" }
        commands?.clear()  // also stops a message still being prepared
    }

    /// Settings changed the language: forget the session's dialect count and any waiting switch question,
    /// and listen with that dialect's model from now on.
    func languageChosen() {
        detection?.cancel()
        languageSettings = LanguageSettings()
        useChosenModel()
    }

    /// Says the call reply, then dials a confirmed call, so the call doesn't cut off its own reply.
    func speakThenDial() {
        guard let calling else { return }
        speak(calling.message)
        let speech = speakTask
        Task { [weak self] in
            await speech?.value
            // Stop, Cancel or a newer reply cancels the speech: then the call is dropped, not dialled.
            guard speech?.isCancelled != true else { return }
            calling.placeCall { self?.speak($0) }
        }
    }

    /// The voice for the app's own words when there is no sentence to follow.
    private var interfaceVoice: VoiceVariety { KurdishText.interfaceIsKurmanji ? .kurmanji : .sorani }

    private static func voice(for text: String) -> VoiceVariety { KurdishText.isKurmanji(text) == false ? .sorani : .kurmanji }

    /// Whether the speaker button would say something: the voice is on this iPhone, and it loaded if it was tried.
    func canSpeak(_ text: String) -> Bool {
#if ENTRY
        return false
#else
        let voice = Self.voice(for: text)
        return !text.isEmpty && !brokenVoices.contains(voice) && Speaker.installed(voice)
#endif
    }

    /// Says a reply aloud with the on-device Kurdish voice: Kurmanji when it starts in Latin script (a name in it may be Arabic), otherwise Sorani
    /// (also used for Southern Kurdish and Hawrami). Works locked while the audio session is active.
    func speak(_ text: String) {
        speakTask?.cancel()
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if !sayFirst.isEmpty { text = sayFirst + "\n" + text }
        sayFirst = ""
        if ![QuickAnswer.unlockFirst.sorani, QuickAnswer.unlockFirst.kurmanji].contains(text) { QuickAnswer.lastReply = text }  // so «دووبارە» repeats any reply, not only answers
#if !ENTRY  // the entry build has no Kurdish voice: replies stay on screen as text
        let variety = Self.voice(for: text)
        speaking += 1
        speakTask = Task {
            defer {
                speaking -= 1
                deafen()
            }
            do {
                // Loading takes ~0.5 s: off the main actor, and once when two replies ask for the same voice.
                let loading = speakers[variety] ?? Task.detached(priority: .userInitiated) { try Speaker(variety) }
                speakers[variety] = loading
                let speaker: Speaker
                do { speaker = try await loading.value } catch { speakers[variety] = nil; brokenVoices.insert(variety); throw error }
                brokenVoices.remove(variety)
                try Task.checkCancellation()  // a recording or newer reply came while it loaded
                try await speaker.speak(text)
            } catch {
#if DEBUG
                print("EKV_TTS_ERROR \(error)")
#endif
            }
        }
#endif
    }

    /// Asks the first time. iOS can't show the question on a locked phone or in the background: then the answer is no.
    static func microphoneAllowed() async -> Bool {
        if AVAudioApplication.shared.recordPermission == .undetermined, UIApplication.shared.applicationState == .background { return false }
        return await withCheckedContinuation { (request: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { request.resume(returning: $0) }
        }
    }

    func startRecording(calibrate: Bool = false) {
        guard !isBusy, !isRecording else { return }
        speakTask?.cancel()
        let listening = isWakeListening
        stopWakeListening()  // one microphone user at a time
        resumeWake = listening
        useChosenModel()
        reset()  // also stops dialect detection, which would hold up the model
        guard calibrate || model.installed else { errorMessage = Self.missingModel; return }
        reminders?.stopSpeaking()
        isRequestingPermission = true
        Task {
            defer { isRequestingPermission = false }
            guard await Self.microphoneAllowed() else {
                microphoneDenied = true
                errorMessage = "Allow microphone access in Settings to record. You can still transcribe the sample."
                return
            }

            guard isRequestingPermission, UIApplication.shared.applicationState != .background else { return }
            let audioSession = AVAudioSession.sharedInstance()
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
            do {
                try audioSession.setCategory(.record, mode: .measurement)
                try? audioSession.setAllowHapticsAndSystemSoundsDuringRecording(false)  // seconds only: keep the start buzz out of the recording
                try? audioSession.setPreferredIOBufferDuration(0.01)
                try audioSession.setActive(true)
                let recorder = Microphone(url: url)
                let (windows, previews) = AsyncStream<DraftAudio>.makeStream(bufferingPolicy: .bufferingNewest(1))
                var window = SpeechWindow(calibrating: calibrate, threshold: threshold ?? 220, previews: previews)
                // Every block must reach the stream; the 29-second limit bounds the buffer.
                let (blocks, live) = AsyncStream<[Int16]>.makeStream()
                let streaming = model == .soraniLive && !calibrate
                if streaming { window.live = live } else { live.finish() }
                try recorder.start(seconds: calibrate ? 5 : Self.limit, window: window, stopOnPause: stopOnPause) { [weak session = self] error in
                    session?.finishRecording(at: url, error: error)
                }
#if DEBUG
                if !calibrate {
                    print("EKV_START id=\(url.deletingPathExtension().lastPathComponent) readyNs=\(DispatchTime.now().uptimeNanoseconds)")
                }
#endif
                self.recorder = recorder
                calibrating = calibrate
                isRecording = true
                if calibrate { return }
                if streaming {
                    let id = url.deletingPathExtension().lastPathComponent
                    liveTask = Task { [recognizer] in
                        try await recognizer.live(blocks) { [weak self] text in
#if DEBUG
                            print("EKV_LIVE_TEXT id=\(id) timeNs=\(DispatchTime.now().uptimeNanoseconds) text=\(text)")
#endif
                            guard let self, self.recorder === recorder else { return }
                            self.preview = text
                        }
                    }
                    return
                }
                previewTask = Task { [model] in
                    await recognizer.prepare(model: model, url: url)
                    var draft = DraftTranscript()
                    for await audio in windows {
                        do {
                            let text = try await draft.update(audio, using: recognizer, model: model, url: url)
                            guard !Task.isCancelled, self.recorder === recorder else { return }
#if DEBUG
                            print("EKV_DRAFT_STATE id=\(url.deletingPathExtension().lastPathComponent) timeNs=\(DispatchTime.now().uptimeNanoseconds)")
#endif
                            if preview != text { preview = text }
                        } catch HawramiTranscriber.Failure.emptyTranscript {
                            continue
                        } catch {
                            guard !Task.isCancelled, self.recorder === recorder else { return }
                            // A batch decoder may reject the short opening clips.
                            if audio.phrases.isEmpty && audio.current.count < 15_360 { continue }
                            previewFailed = true
                            return
                        }
                    }
                }
            } catch {
                try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
                try? FileManager.default.removeItem(at: url)
                errorMessage = "Couldn’t start recording. Check that the microphone is available and try again."
            }
        }
    }

    func interruptRecording() {
#if DEBUG
        if let replayID {
            interruptedReplay = replayID
            reset()
            return
        }
#endif
        if isTranscribing && questionOpen { reset() }
        guard let recorder else { return }
        recorder.cancel()
        finishRecording(at: recorder.url, error: CancellationError())
    }

    func discardRecording() {
        interruptRecording()
        cancelQuestions()
        reset()
    }

    func stopRecording() {
#if DEBUG
        if let recorder, !calibrating {
            print("EKV_STOP id=\(recorder.url.deletingPathExtension().lastPathComponent) stopNs=\(DispatchTime.now().uptimeNanoseconds)")
        }
#endif
        previewTask?.cancel()
        recorder?.stop()
    }

    private func finishRecording(at url: URL, error: Error?) {
        guard recorder?.url == url else { return }
        previewTask?.cancel()
        previewTask = nil
        let live = liveTask
        liveTask = nil
        recorder?.stop()
        let calibration = recorder?.calibratedThreshold
        let setup = calibrating
        if recorder?.reachedLimit == true, !setup { note = Reply.limit(Self.limit).text(interfaceVoice) }
        calibrating = false
        recorder = nil
        isRecording = false
        if !isWakeListening { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }  // it may just have started
        if let error {
            live?.cancel()
            preview = ""
            Task { await recognizer.release(url) }
            cancelQuestions()
            try? FileManager.default.removeItem(at: url)
            errorMessage = error is CancellationError ? "Recording stopped before it was ready. Try again." : error.localizedDescription
            return
        }
        if setup {
            if let calibration { threshold = calibration }
            else { errorMessage = "Couldn’t separate your voice from the room. Pause, then speak for a few seconds." }
            return
        }
        // The decode deletes the recording, so dialect detection gets its own copy.
        var probe: URL?
        if dialectCheck.needed, model == .automatic || model == .soraniLive,
           UserDefaults.standard.object(forKey: "followSpeakerDialect") as? Bool ?? true {
            let copy = url.deletingPathExtension().appendingPathExtension("dialect.wav")
            probe = (try? FileManager.default.copyItem(at: url, to: copy)).map { copy }
        }
        if let live { finishLive(live, url: url, probe: probe) } else { transcribe(url, temporaryRecording: true, probe: probe) }
    }

    /// The streaming pass already heard every sample, so its flushed result is the final text.
    private func finishLive(_ live: Task<String, Error>, url: URL, probe: URL? = nil) {
        isTranscribing = true
        transcriptionTask = Task {
            defer {
                try? FileManager.default.removeItem(at: url)
                if Task.isCancelled, let probe { try? FileManager.default.removeItem(at: probe) }
                if !Task.isCancelled {
                    preview = ""
                    isTranscribing = false
                }
            }
            do {
                let text = try await withTaskCancellationHandler { try await live.value } onCancel: { live.cancel() }
                guard !Task.isCancelled else { return }
#if DEBUG
                print("EKV_FINAL_STATE id=\(url.deletingPathExtension().lastPathComponent) timeNs=\(DispatchTime.now().uptimeNanoseconds)")
#endif
                resultModel = .soraniLive
                transcript = text
                await handle(text, recording: url.lastPathComponent)
                detectDialect(probe)
            } catch {
                if let probe { try? FileManager.default.removeItem(at: probe) }
                guard !Task.isCancelled else { return }
                cancelQuestions()
                errorMessage = error.localizedDescription
            }
        }
    }

    /// Everything a correction must know about the text it corrects.
    struct Edited {
        fileprivate let transcript: String, model: SpeechModel, reviewed: ReviewedText, entry: HistoryEntry.ID?
        /// `reviewed`, with what the reminders did.
        fileprivate let kept: ReviewedText
        fileprivate let reminders: [Reminder]
    }

    func edited() -> Edited {
        var kept = reviewed
        if let reply = reminders?.settled { kept.keep(reply) }
        let recent = reminders?.recent ?? []
        return Edited(transcript: transcript, model: resultModel, reviewed: reviewed, entry: entry, kept: kept,
                      reminders: firstReminders + recent.filter { item in !firstReminders.contains { $0.id == item.id } })
    }

    func offersConfirm(_ text: String) -> Bool {
        !isBusy && !isRecording && reviewed.offers(text, waiting: commands?.waiting == true)
    }

    /// «ئەمە ڕاستە», or a saved correction: the text is a new request, never the answer to an open question.
    /// `ReviewedText` keeps it from running twice.
    /// `before`: the text being corrected, from when the person began to type. A wake command may have taken the screen since.
    func confirm(_ text: String, from before: Edited? = nil) {
        guard !isBusy, !isRecording else { return }
        let before = before ?? edited()
        let moved = before.transcript != transcript
        if moved { (transcript, resultModel) = (before.transcript, before.model) }
        (reviewed, entry) = (before.reviewed, before.entry)
        let step = reviewed.step(text)
        if moved, step == .sayAgain { return }  // nothing was corrected
        let shown = [calling?.message, reminders?.message, answer].compactMap { $0 }.first { !$0.isEmpty }
        if step == .sayAgain, let shown {  // without a reply (a closed reminder editor, "stop") it is safe to run again
            if calling?.outgoing == nil { speak(shown) }  // otherwise it is being said, and then the call is dialled
            return
        }
        reviewed = before.kept
        firstReminders = before.reminders
        reminders?.recent = before.reminders
        detection?.cancel()  // its question would seem to come from this text
        speakTask?.cancel()
        cancelQuestions()
        note = ""
        hinting = false
        if case .done(let reply) = step {
            reviewed.run(text)
            answer = Reply.earlier(reply).text(interfaceVoice)
            speak(answer)
            return
        }
        isTranscribing = true
        transcriptionTask = Task {
            defer { if !Task.isCancelled { isTranscribing = false } }
            if let earlier = reviewed.takeEarlier() {
                sayFirst = Reply.earlier(earlier).text(interfaceVoice)
                note = sayFirst
            }
            if let still = reminders?.stillThere(firstReminders) {  // the screen shows it as long as it is true
                sayFirst = still
                note = ""
            }
            await handle(text, confirmed: true)
            sayFirst = ""
        }
    }

    /// The answer buttons of a command question do the same as saying it.
    func answerCommand(_ word: String) {
        tapped(keeps: word == commands?.answers.first) { commands, context in await commands.receive(word, context: context) }
    }

    func pickCommand(_ match: CommandMatch) {
        tapped(keeps: Routing.leavesSomething(.run(match))) { commands, context in await commands.pick(match, context: context) }
    }

    func pickPerson(_ person: Person) {
        tapped { commands, context in await commands.pick(person, context: context) }
    }

    /// The buttons under «switch language?», in the language it was asked in. nil when it isn't open.
    var switchAnswers: [String]? {
        guard let variety = languageSettings.pendingSwitch, !answer.isEmpty, !questionOpen else { return nil }
        return CallMatcher.yesNo(kurmanji: variety.replyDialect == .kurmanji)
    }

    func answerSwitch(_ word: String) {
        guard !isBusy, !isRecording, switchAnswers != nil else { return }
        isTranscribing = true
        transcriptionTask = Task {
            defer { if !Task.isCancelled { isTranscribing = false } }
            await handle(word, rerouted: true)  // the answer is not a new text to confirm
            sayHistoryNotSaved()
        }
    }

    /// Runs like a recording being written down: the Speak button waits, and Home stops it.
    /// `keeps`: it changes something that stays, unless it asks first.
    private func tapped(keeps: Bool = false, _ work: @escaping @MainActor (VoiceCommands, VoiceCommands.Context) async -> VoiceCommands.Outcome) {
        guard let commands, !isBusy, !isRecording else { return }
        isTranscribing = true
        transcriptionTask = Task {
            defer { if !Task.isCancelled { isTranscribing = false } }
            let context = await commandContext()
            guard !Task.isCancelled else { return }
            guard commands.waiting else { answer = ""; return }  // older than 60 s
            let outcome = await work(commands, context)
            guard !Task.isCancelled else { return }
            if outcome != .cancelled { reviewed.answered = true }
            if keeps, outcome != .cancelled, !commands.waiting { reviewed.keep(commands.message) }
            // A choice with a `canonical` sentence belongs to the older code.
            if let sentence = finish(outcome) { await handle(sentence, rerouted: true) }
        }
    }

    /// A call, reminder or command is waiting for its answer.
    private var questionOpen: Bool { otherQuestionOpen || commands?.waiting == true }
    private var otherQuestionOpen: Bool { calling?.waiting == true || reminders?.waiting == true }

    private func commandContext() async -> VoiceCommands.Context {
        await reminders?.refresh()
        return .init(book: calling?.book ?? FamilyBook(), transcript: lastDictation, lastDialled: calling?.lastDialled,
                     reminders: reminders?.items ?? [],
                     whatsAppAllowed: UserDefaults.standard.bool(forKey: Calling.whatsAppKey))
    }

    /// Shows and says the result. Returns the sentence the older code should handle instead, if any.
    private func finish(_ outcome: VoiceCommands.Outcome) -> String? {
        if case .reroute(let sentence) = outcome { return sentence }
        if outcome == .cancelled { return nil }  // Cancel or a newer sentence: nothing to say
        if case .call(let person) = outcome, let calling {
            calling.confirmed(person)
            speakThenDial()
            return nil
        }
        answer = commands?.message ?? ""
        speak(answer)
        guard case .app(let action) = outcome else { return nil }
        guard action == .listenAgain || action == .findPhone else { appAction = action; return nil }
        // These use the sound: the reply first. A newer recording or reply drops them.
        let speech = speakTask
        Task {
            await speech?.value
            if speech?.isCancelled != true, !isRecording { appAction = action }
        }
        return nil
    }

    /// Routing order: Help, fixed commands, calling, then reminders, then fixed answers; reminders and fixed answers such as
    /// prayer time skip calling (see `Routing`). Every final transcript is saved to history.
    /// False when nothing understood the sentence.
    /// `confirmed`: the person typed the text or said it is correct (`confirm`).
    @discardableResult
    private func handle(_ said: String, wake: Bool = false, rerouted: Bool = false, confirmed: Bool = false, recording: String? = nil) async -> Bool {
        if !rerouted { reviewed.run(said) }
        let understood = await route(said, wake: wake, rerouted: rerouted, confirmed: confirmed, recording: recording)
        guard !rerouted else { return understood }
        // The screen may already show something else.
        if !Task.isCancelled, confirmed || said == transcript { reviewed.answered = understood || (confirmed && commands?.waiting != true) }
        sayHistoryNotSaved()
        return understood
    }

    private func route(_ said: String, wake: Bool, rerouted: Bool, confirmed: Bool, recording: String?) async -> Bool {
        func record(_ action: HistoryEntry.Action = .none) {
            entry = history?.record(text: said, action: action, replacing: confirmed ? entry : nil)
        }
        hinting = false
        var text = confirmed ? said : SpokenTime.repair(said)  // misheard «بیرم بخەرەوە», «تایمەر» and lengths of time
        answer = ""
        if CallMatcher.asksForHelp(text) {  // drops every other question; `Calling` keeps or replaces its own
            reminders?.clear()
            dropCommand()
            languageSettings.dropSwitch()
        }
        // A call, reminder or command question comes first: its «بەڵێ» must never switch the language instead.
        if let variety = languageSettings.pendingSwitch, !questionOpen {
            if let yes = CallMatcher.answer(text) {
                languageSettings.answerSwitch(yes: yes)
                if yes {
                    UserDefaults.standard.set(variety.code, forKey: "interfaceLanguage")
                    useChosenModel()
                }
                record()
                let voice: VoiceVariety = (yes ? variety : languageSettings.current).voice == "kurmanji" ? .kurmanji : .sorani
                answer = (yes ? Reply.done : Reply.cancelled).text(voice)
                speak(answer)
                return true
            }
            languageSettings.dropSwitch()  // another request instead of yes or no
        }
        var commandDropped = ""
        var found = rerouted ? nil : await commands?.find(text)
        if confirmed, let first = found {
            let repaired = Routing.asWritten(text, first)
            if repaired != text {
                text = repaired
                found = await commands?.find(text)
            }
        }
        guard !Task.isCancelled, !isRecording, !isRequestingPermission else { return false }  // a new recording came meanwhile
        if let found, let commands,
           !(calling?.askingHelp == true && CallMatcher.isCry(text)),  // «دڵم دێشێت» never opens an app over the Help question
           Routing.commandsFirst(text, found, waiting: commands.waiting, otherQuestion: otherQuestionOpen) {
            calling?.clear()
            calling?.message = ""
            reminders?.clear()
            let agreed = commands.confirming && CallMatcher.answer(text) == true
            let outcome = await commands.receive(text, found: found, context: commandContext())
            guard !Task.isCancelled else { return false }
            if outcome == .notMine {
                commandDropped = commands.message
            } else if let sentence = finish(outcome) {
                text = sentence
            } else {
                record(.answer)
                if outcome != .cancelled, !commands.waiting, agreed || Routing.leavesSomething(found) { reviewed.keep(commands.message) }
                return outcome != .cancelled && commands.choices.isEmpty  // «کامیان؟» is only a guess
            }
        }
        // A yes/no question gets a reply that isn't yes or no: it is dropped and the sentence routed anew.
        let callAsked = calling?.waiting == true
        let asked = callAsked || reminders?.waiting == true
        if let calling, Routing.callingFirst(text, callWaiting: calling.waiting), await calling.receive(text, recording: recording) {
            reminders?.clear()
            record(.call)
            speakThenDial()
            return true
        }
        let dropped = callAsked ? calling?.message ?? "" : commandDropped
        calling?.message = ""
        if let reminders {
            await reminders.receive(text)
            if reminders.waiting || !reminders.message.isEmpty || reminders.draft != nil || reminders.showingList {
                record(.reminder)
                speak(reminders.message)
                return true
            }
        }
        var understood = false
        if let reply = QuickAnswer.answer(text) {
            record(.answer)
            if reply.action == .stop {
                speakTask?.cancel()
                stopWakeListening()
                return true
            }
            answer = reply.text
            speak(reply.text)
            if let failure = reply.action?.perform(kurmanji: KurdishText.isKurmanji(text) == true) {
                answer = failure
                speak(failure)
            }
            understood = true
        } else {
            record()
            lastDictation = said
            if asked || !dropped.isEmpty {  // nothing else understood it either: say the question was dropped
                answer = dropped.isEmpty ? Phrase.nothingChanged.text(reminders?.dialect ?? .sorani) : dropped
                speak(answer)
            } else if confirmed {
                hinting = true
                answer = (history?.saveFailed == false ? Reply.saved : .hint).text(interfaceVoice)
                speak(answer)
            } else if Routing.looksLikeRequest(text) {
                hinting = true
                answer = Reply.hint.text(interfaceVoice)
                speak(answer)
            } else {
                speak(note)  // nothing when the sentence ended by itself
            }
        }
        // Wake commands always use the Sorani live model: not a dialect signal. While `DialectCheck` runs, it decides.
        if !wake, !confirmed, !dialectCheck.needed { askLanguageSwitch(KurdishVariety.heard(recognizer: String(describing: resultModel), text: text)) }
        return understood
    }

    /// After two sentences in another dialect, asks once, in that dialect, whether to switch (`LanguageSettings`).
    /// Only when detection chose the model, and when Settings → "Switch to the speaker's dialect" is on.
    private func askLanguageSwitch(_ heard: KurdishVariety?) {
        guard model == .automatic || model == .soraniLive, !questionOpen, !holdsSwitch,
              UserDefaults.standard.object(forKey: "followSpeakerDialect") as? Bool ?? true,
              case .ask(let variety) = languageSettings.heard(heard)
        else { return }
        let question = LanguageSettings.switchQuestion(to: variety)
        answer = answer.isEmpty ? question : answer + "\n\n" + question
        let reply = speakTask
        Task {
            await reply?.value  // after the answer, not over it
            guard reply?.isCancelled != true, languageSettings.pendingSwitch != nil, !isRecording, calling?.outgoing == nil else { return }
            speak(question)
        }
    }

    /// After the reply: runs `DialectDetector` on the first sentences (`DialectCheck`) and feeds the ask-once switch.
    /// Only while nothing else goes on: `reset` cancels it when a recording starts, and a later sentence tries again.
    private func detectDialect(_ probe: URL?) {
        guard let probe, !Task.isCancelled else { return }
        let sentence = transcriptionTask, reply = speakTask
        detection = Task(priority: .utility) { [recognizer] in
            defer { try? FileManager.default.removeItem(at: probe) }
            await sentence?.value
            await reply?.value
            guard !isRecording, !isBusy, !isWakeListening, !questionOpen,
                  UIApplication.shared.applicationState == .active,
                  let variety = await recognizer.detect(probe), !Task.isCancelled, !isBusy, !holdsSwitch else { return }
            dialectCheck.done()
            askLanguageSwitch(variety)
        }
    }

    private func transcribe(_ url: URL, temporaryRecording: Bool, probe: URL? = nil) {
        let model = model
        isTranscribing = true
        transcriptionTask = Task {
            defer {
                if Task.isCancelled, let probe { try? FileManager.default.removeItem(at: probe) }
                if !Task.isCancelled {
                    preview = ""
                    isTranscribing = false
                }
            }
            do {
                let (text, used) = try await recognizer.run(url, model: model, temporary: temporaryRecording)
                guard !Task.isCancelled else { return }
#if DEBUG
                if temporaryRecording {
                    print("EKV_FINAL_STATE id=\(url.deletingPathExtension().lastPathComponent) timeNs=\(DispatchTime.now().uptimeNanoseconds)")
                }
#endif
                resultModel = used
                transcript = text
                if temporaryRecording { await handle(text, recording: url.lastPathComponent) }
                detectDialect(probe)
            } catch {
                if let probe { try? FileManager.default.removeItem(at: probe) }
                guard !Task.isCancelled else { return }
                cancelQuestions()
                errorMessage = error.localizedDescription
            }
#if DEBUG
            if !temporaryRecording, ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--transcribe-") }) {
                print("EKV_SAMPLE_RESULT: \(transcript.isEmpty ? errorMessage : transcript)")
            }
#endif
        }
    }

#if DEBUG
    func checkCleanInstall() async {
        let isolated = ProcessInfo.processInfo.arguments.contains("--check-missing-model")
        guard isolated || !FileManager.default.fileExists(atPath: OmniASRTranscriber.folder.path) else {
            print("EKV_CLEAN_INSTALL skipped: model folder already exists")
            return
        }
        model = .omniASR
        transcribeSample("hawrami-comparison")
        await transcriptionTask?.value
        let missing = errorMessage.contains("OmniASR-CTC") && transcript.isEmpty && !isBusy
        print("EKV_CLEAN_MISSING pass=\(missing) message=\(errorMessage)")
        model = .hawrami
        transcribeSample("hawrami-comparison")
        await transcriptionTask?.value
        let recovered = transcript == "سەعات دوانزە خەریکە تەمامیۊ" && errorMessage.isEmpty && !isBusy
        let check = isolated ? "EKV_MISSING_MODEL_RECOVERY" : "EKV_CLEAN_INSTALL"
        print("\(check) pass=\(missing && recovered) recovered=\(recovered) text=\(transcript)")
    }

    func checkPacedReplay(reviewed: Bool, drafts: Bool = false) async {
        guard !isBusy, !isRecording, let short = Bundle.main.url(forResource: "hawrami-sample", withExtension: "wav") else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = false }
        let medium = URL.documentsDirectory.appendingPathComponent("sorani-dev/10623784092146445277.wav")
        let near = URL.documentsDirectory.appendingPathComponent("ekv-replay-near.wav")
        let shortHash = "170ff1a608c7c9d1786d1444b447043383b526e5b0274f09c1457a5a76916803"
        let mediumHash = "2fc57e12f5c864c59d43fb42e44561ef06309bf21fe567ad2cff389fda12f3de"
        let nearHash = "21afb43c28b569b98f82f37464a6e2e44bd688f5e0d5f2d1dcfcfa529f34b397"
        replayPassed = true
        func start(_ url: URL, _ hash: String, _ frames: Int, expecting: String) -> Task<Void, Never> {
            let id = UUID()
            replayID = id
            isTranscribing = true
            let job = Task {
                let (windows, queue) = AsyncStream<DraftAudio>.makeStream(bufferingPolicy: .bufferingNewest(1))
                var updates = 0
                let draftJob = Task {
                    guard drafts else { return }
                    await recognizer.prepare(model: model, url: url)
                    var draft = DraftTranscript()
                    for await audio in windows {
                        guard !Task.isCancelled, replayID == id else { return }
                        guard let text = try? await draft.update(audio, using: recognizer, model: model, url: url),
                              !Task.isCancelled, replayID == id else { continue }
                        guard text != preview else { continue }
                        updates += 1
                        replayEvent = "id=\(id) stage=DRAFT seq=\(updates)"
                        preview = text
                        print("EKV_REPLAY_DRAFT id=\(id) seq=\(updates) stateNs=\(DispatchTime.now().uptimeNanoseconds) text=\(text)")
                    }
                }
                let result = await recognizer.replay(url, hash: hash, expected: frames,
                    stallConsumer: expecting == "overflow", drafts: drafts ? queue : nil)
                let replayEnd = DispatchTime.now().uptimeNanoseconds
                queue.finish()
                draftJob.cancel()
                await draftJob.value
                if drafts {
                    print("EKV_REPLAY_DRAIN id=\(id) waitNs=\(DispatchTime.now().uptimeNanoseconds - replayEnd)")
                    defer { if replayID == id { preview = "" } }
                    if updates == 0 { print("EKV_REPLAY_MISSED_DRAFT id=\(id)") }
                    if replayID == id, !Task.isCancelled, result.valid,
                       let (final, used) = try? await recognizer.run(url, model: model, temporary: false),
                       replayID == id, !Task.isCancelled {
                        resultModel = used
                        replayEvent = "id=\(id) stage=FINAL seq=0"
                        transcript = final
                        print("EKV_REPLAY_FINAL id=\(id) drafts=\(updates) stateNs=\(DispatchTime.now().uptimeNanoseconds) text=\(final)")
                    } else {
                        await recognizer.release(url)
                        replayPassed = false
                    }
                }
                let outcome = interruptedReplay == id ? "interrupted" : (Task.isCancelled ? "cancelled" : result.outcome)
                if drafts { print("EKV_REPLAY_MEMORY id=\(id) peak_bytes=\(peakBytes)") }
                let current = replayID == id
                let ok = result.valid && outcome == expecting && current == (outcome == "end" || outcome == "overflow")
                if !ok { replayPassed = false }
                print("EKV_REPLAY id=\(id) file=\(url.lastPathComponent) sha256=\(hash) expected=\(frames) outcome=\(outcome) pass=\(ok) \(result.summary)")
                if interruptedReplay == id { interruptedReplay = nil }
                if current {
                    replayID = nil
                    isTranscribing = false
                    if !ok { errorMessage = "Public audio replay failed. See the device log." }
                }
            }
            transcriptionTask = job
            return job
        }
        if drafts && !reviewed {
            model = .hawrami
            await start(short, shortHash, 57600, expecting: "end").value
            return
        }
        if reviewed {
            // Only file identities and frame counts go to the phone. Align the trace after replay.
            struct Input: Decodable {
                let folder: String
                let file: String
                let frames: Int
                let sha256: String
            }
            let manifest = URL.documentsDirectory.appendingPathComponent("paced-inputs.json")
            guard let data = try? Data(contentsOf: manifest),
                  SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() ==
                    "8f65444fd48549f1bd6997e6a68dd86eacbeb2d90194fd554b86a8b9ae5266e3",
                  let inputs = try? JSONDecoder().decode([Input].self, from: data) else {
                errorMessage = "Copy the verified paced-inputs.json into the app's Documents folder."
                print("EKV_REVIEWED_REPLAY pass=false error=manifest")
                return
            }
            for input in inputs {
                if drafts { model = input.folder == "bundle" ? .hawrami : .omniASR; reset() }
                let folder = input.folder == "bundle" ? Bundle.main.bundleURL :
                    URL.documentsDirectory.appendingPathComponent(input.folder)
                await start(folder.appendingPathComponent(input.file), input.sha256, input.frames, expecting: "end").value
                if !replayPassed { break }
                if drafts {
                    isTranscribing = true
                    try? await Task.sleep(for: .milliseconds(500))
                    guard isTranscribing else { replayPassed = false; break }
                    isTranscribing = false
                }
            }
            print("EKV_REVIEWED_REPLAY pass=\(replayPassed) draftsEnabled=\(drafts)")
            return
        }
        for interruption in [false, true] {
            let previous = start(short, shortHash, 57600, expecting: interruption ? "interrupted" : "cancelled")
            try? await Task.sleep(nanoseconds: 500_000_000)
            if interruption { interruptRecording() } else { reset() }
            let next = start(short, shortHash, 57600, expecting: "end")
            await previous.value
            await next.value
        }
        await start(short, shortHash, 57600, expecting: "overflow").value
        await start(medium, mediumHash, 192960, expecting: "end").value
        await start(near, nearHash, 463937, expecting: "end").value
        if !replayPassed { errorMessage = "Public audio replay failed. See the device log." }
        print("EKV_REPLAY_SUITE pass=\(replayPassed)")
    }

    /// Replays public Sorani clips (FLEURS dev, CC BY 4.0) at real-time pace through the live path and logs each visible update.
    func checkLiveReplay() async {
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = false }
        model = .soraniLive
        let folder = StreamingTranscriber.folder.appendingPathComponent("test_wavs")
        let clips = [("10597422955130323492.wav", "3171e8404f61da881c78d4baf0ac5fe0de7656c7028a9ff7b1e682965a4faf77", 108_480),
                     ("10708002182179586505.wav", "97f1c98dedcf6b24656fb3bd2b60fcbb49481a2136ade3576d902c3b880f840c", 163_200),
                     ("10376614085066511744.wav", "957c23d1a044cd5bc1882d0e43e9eac98e49326614b81adf6755dee938efa6fa", 256_320)]
        await recognizer.prepare(model: .soraniLive, url: folder)
        var passed = true
        for (name, hash, frames) in clips {
            reset()
            isTranscribing = true
            let (blocks, live) = AsyncStream<[Int16]>.makeStream()
            let job = Task { [recognizer] in
                try await recognizer.live(blocks) { [weak self] text in
                    print("EKV_LIVE_TEXT file=\(name) timeNs=\(DispatchTime.now().uptimeNanoseconds) text=\(text)")
                    self?.preview = text
                }
            }
            let result = await recognizer.replay(folder.appendingPathComponent(name), hash: hash, expected: frames,
                                                 stallConsumer: false, drafts: nil, live: live)
            let ended = DispatchTime.now().uptimeNanoseconds
            let final = try? await job.value
            let done = DispatchTime.now().uptimeNanoseconds
            if let final { transcript = final; resultModel = .soraniLive }
            isTranscribing = false
            passed = passed && result.valid && final != nil
            print("EKV_LIVE_FINAL file=\(name) replayEndNs=\(ended) finalNs=\(done) flushMs=\((done - ended) / 1_000_000) peak_bytes=\(peakBytes) pass=\(result.valid && final != nil) text=\(final ?? "") \(result.summary)")
            // Same model on the whole file at once, to separate model errors from feed errors.
            let whole = try? await recognizer.run(folder.appendingPathComponent(name), model: .soraniLive, temporary: false).0
            print("EKV_LIVE_WHOLE_FILE file=\(name) text=\(whole ?? "")")
            try? await Task.sleep(for: .seconds(1))
        }
        print("EKV_LIVE_REPLAY pass=\(passed)")
    }

    func transcribeFixtures(batchFolder: String?) async {
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = false }
        var clips = [URL.documentsDirectory.appendingPathComponent("sorani-fixture.wav")]
        let regional = batchFolder == "regional-dev"
        if regional {
            let folder = URL.documentsDirectory.appendingPathComponent("regional-dev")
            let ids = Array(1000..<1020) + Array(2000..<2013) + Array(3000..<3020)
            let more = URL.documentsDirectory.appendingPathComponent("regional-more")
            clips = ids.map { folder.appendingPathComponent("\($0).wav") }
            clips += (1020..<1073).map { more.appendingPathComponent("\($0).wav") }
        } else if let batchFolder {
            let folder = URL.documentsDirectory.appendingPathComponent(batchFolder)
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            clips = files.filter { $0.pathExtension == "wav" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
            guard clips.count == 20 else { print("EKV_BATCH missing clips"); return }
        }
        for clip in clips {
            if regional {
                model = clip.lastPathComponent.hasPrefix("1") ? .southern : .kurmanji
            }
            reset()
            let start = ProcessInfo.processInfo.systemUptime
            transcribe(clip, temporaryRecording: false)
            let run = transcriptionTask
            await run?.value
            guard run?.isCancelled == false else { return }
            print("EKV_DEVICE_METRICS file=\(clip.lastPathComponent) seconds=\(ProcessInfo.processInfo.systemUptime - start) peak_bytes=\(peakBytes) model=\(resultModel) text=\(transcript)")
            if !errorMessage.isEmpty { print("EKV_BATCH failed"); return }
        }
        if regional { print("EKV_BATCH complete") }
    }

    private var peakBytes: Int64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int64(info.ledger_phys_footprint_peak) : -1
    }

    /// Typed Kurdish through the same routing as speech: answer, reminder, call by number (then «نەخێر»).
    func checkRouting() async {
        for text in ["سەعات چەندە؟", "بیرم بخەرەوە دوای یەک خولەک دەرمانەکەم بخۆم", "بەڵێ",
                     "پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە", "نەخێر"] {
            reset()
            transcript = text
            resultModel = .soraniLive
            await handle(text)
            let reply = [calling?.message, reminders?.message, answer].compactMap { $0 }.first { !$0.isEmpty } ?? ""
            print("EKV_ROUTE text=\(text) action=\(history?.entries.first?.action.rawValue ?? "-") reply=\(reply)")
            await speakTask?.value
        }
        print("EKV_ROUTE_DONE historyCount=\(history?.entries.count ?? -1)")
    }

    /// Every fixed command through the real matcher on the phone, with its time; then the harmless ones for real.
    /// Opens no app, asks no permission, and takes its test note back.
    func checkCommands() async {
        guard let commands else { return }
        // Locked, the undo below is refused and the test note would stay.
        for _ in 0..<50 where UIApplication.shared.applicationState != .active { try? await Task.sleep(for: .milliseconds(100)) }
        guard UIApplication.shared.applicationState == .active else { print("EKV_COMMAND_LOCKED unlock the phone"); return }
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = false }
        history = nil
        var right = 0, worst = Duration.zero
        for spec in VoiceCommandCatalog.all where spec.id != nil {
            let start = ContinuousClock.now
            let found = await commands.find(spec.title)
            worst = max(worst, ContinuousClock.now - start)
            if case .run(let match) = found, match.spec.id == spec.id { right += 1 } else { print("EKV_COMMAND_MISS \(spec.title)") }
        }
        print("EKV_COMMAND_MATCH right=\(right)/\(VoiceCommandID.allCases.count) slowest=\(worst)")
        for id in [VoiceCommandID.isCharging, .isOnline, .freeSpace, .tomorrow, .untilNewroz, .month, .nextPrayer, .timeLeft, .emergencyNumbers] {
            guard let spec = VoiceCommandCatalog.all.first(where: { $0.id == id }) else { continue }
            await handle(spec.title)
            print("EKV_COMMAND_RUN \(id.rawValue) said=\(spec.title) reply=\(answer)")
            speakTask?.cancel()
        }
        for text in ["تێبینی بنووسە تاقیکردنەوە", "پاشگەز بەرەوە", "بەڵێ", "بە کوڕەکەم بڵێ من باشم", "نەخێر"] {
            await handle(text)
            print("EKV_COMMAND_TALK said=\(text) asking=\(commands.confirming) choices=\(commands.choices.map(\.spec.title)) people=\(commands.people.count) replied=\(!answer.isEmpty)")
            speakTask?.cancel()
        }
        cancelQuestions()
        reset()
        print("EKV_COMMAND_DONE")
    }

    func checkRecovery() async {
        history = nil  // test fixtures are not things the owner said
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = false }
        let files = FileManager.default
        let url = files.temporaryDirectory.appendingPathComponent("\(UUID()).wav")
        let next = files.temporaryDirectory.appendingPathComponent("\(UUID()).wav")
        defer {
            try? files.removeItem(at: url)
            try? files.removeItem(at: next)
        }
        var stage = "assets"
        do {
            let sample = model == .hawrami ? Bundle.main.url(forResource: "hawrami-comparison", withExtension: "wav")!
                : URL.documentsDirectory.appendingPathComponent("sorani-fixture.wav")
            if model == .omniASR {
                try await Self.checkFiles(sample)
            }
            let audio = try AVAudioFile(forReading: sample)
            let buffer = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 29 * 16_000)!
            func writeFixture() throws {
                let output = try AVAudioFile(forWriting: url, settings: audio.fileFormat.settings)
                try output.write(from: buffer)
            }

            stage = "interruption"
            // Exercise the interruption notification without starting the microphone.
            recorder = Microphone(url: url)
            if !files.fileExists(atPath: url.path) { try files.copyItem(at: sample, to: url) }
            isRecording = true
            NotificationCenter.default.post(name: AVAudioSession.interruptionNotification,
                object: AVAudioSession.sharedInstance(), userInfo: [
                    AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue
                ])
            guard recorder == nil, !isRecording, !errorMessage.isEmpty, !files.fileExists(atPath: url.path)
                else { throw CocoaError(.fileReadCorruptFile) }

            stage = "silence"
            reset()
            buffer.frameLength = buffer.frameCapacity
            buffer.floatChannelData![0].update(repeating: 0, count: Int(buffer.frameLength))
            try writeFixture()
            finishRecording(at: url, error: nil) // Delayed callback from the interrupted recorder.
            guard !isBusy else { throw CocoaError(.fileReadCorruptFile) }
            transcribe(url, temporaryRecording: true)
            await transcriptionTask?.value
            guard errorMessage == HawramiTranscriber.Failure.emptyTranscript.localizedDescription,
                  transcript.isEmpty, !files.fileExists(atPath: url.path) else { throw CocoaError(.fileReadCorruptFile) }

            stage = "reset"
            reset()
            try files.copyItem(at: Bundle.main.url(forResource: "hawrami-sample", withExtension: "wav")!, to: url)
            try files.copyItem(at: sample, to: next)
            transcribe(url, temporaryRecording: true)
            let old = transcriptionTask
            try await Task.sleep(nanoseconds: 100_000_000)
            guard isTranscribing else { throw CocoaError(.userCancelled) }
            reset()
            guard !isBusy, transcript.isEmpty else { throw CocoaError(.userCancelled) }
            let start = ProcessInfo.processInfo.systemUptime
            transcribe(next, temporaryRecording: true)
            await old?.value
            print("EKV_CANCEL seconds=\(ProcessInfo.processInfo.systemUptime - start)")
            guard !files.fileExists(atPath: url.path) else { throw CocoaError(.fileReadCorruptFile) }
            stage = "retry"
            await transcriptionTask?.value
            let expected = model == .hawrami ? "سەعات دوانزە خەریکە تەمامیۊ" : "کاری یان وشک یان تەڕە بەپێی بڕیشلەمەنی"
            guard transcript == expected, !isBusy, errorMessage.isEmpty, !files.fileExists(atPath: next.path)
                else { throw CocoaError(.fileReadCorruptFile) }
            print("EKV_RETRY pass text=\(transcript) seconds=\(ProcessInfo.processInfo.systemUptime - start)")

            stage = "29 seconds"
            reset()
            try audio.read(into: buffer)
            buffer.frameLength = buffer.frameCapacity
            try writeFixture()
            guard try AVAudioFile(forReading: url).length == 464_000 else { throw CocoaError(.fileReadCorruptFile) }
            transcribe(url, temporaryRecording: true)
            await transcriptionTask?.value
            guard !transcript.isEmpty, !isBusy, errorMessage.isEmpty, !files.fileExists(atPath: url.path)
                else { throw CocoaError(.fileReadCorruptFile) }
            print("EKV_RECOVERY_RESULT pass \(model) \(transcript)")
        } catch {
            print("EKV_RECOVERY_RESULT failed \(stage) \(error) \(errorMessage)")
        }
    }

    private nonisolated static func checkFiles(_ sample: URL) async throws {
        let space = try URL.documentsDirectory.resourceValues(forKeys: [.volumeAvailableCapacityKey])
        print("EKV_FREE bytes=\(space.volumeAvailableCapacity ?? -1)")
        let folder = OmniASRTranscriber.folder
        let names = OmniASRTranscriber.modelFiles.keys
        for file in names.map({ folder.appendingPathComponent($0) }) + [sample] {
            let input = try FileHandle(forReadingFrom: file)
            defer { try? input.close() }
            var hash = SHA256()
            while let chunk = try input.read(upToCount: 1 << 20) { hash.update(data: chunk) }
            print("EKV_HASH \(file.lastPathComponent) \(hash.finalize())")
        }
    }
#endif
}

private struct DraftTranscript {
    private var completed = [String]()

    mutating func update(_ audio: DraftAudio, using recognizer: LocalRecognizer,
                         model: SpeechModel, url: URL) async throws -> String {
        assert(completed.count <= audio.phrases.count)
        for samples in audio.phrases.dropFirst(completed.count) {
            do {
                let phrase = try await recognizer.preview(samples, model: model, url: url)
                completed.append(phrase)
            } catch HawramiTranscriber.Failure.emptyTranscript {
                completed.append("")
            }
        }
        var parts = completed
        if !audio.current.isEmpty {
            parts.append(try await recognizer.preview(audio.current, model: model, url: url))
        }
        let draft = parts.filter { !$0.isEmpty }.joined(separator: " ")
        guard !draft.isEmpty else { throw HawramiTranscriber.Failure.emptyTranscript }
        return draft
    }
}

// Keep native model allocations serial while Reset makes the recorder available immediately.
/// Shown by Shortcuts or the Action Button when wake listening can't start: "the voice model didn't load".
private struct LiveModelUnavailable: LocalizedError {
    var errorDescription: String? { KurdishText.interfaceIsKurmanji ? "Modela deng nehat barkirin." : "مۆدێلی دەنگ بار نەبوو." }
}

private actor LocalRecognizer {
    private var whisper: (url: URL, model: SpeechModel, decoder: HawramiTranscriber)?
    private var streaming: StreamingTranscriber?
    /// Stands for "the next recording" in `whisper.url`: a decoder loaded before anyone speaks.
    private static let nextRecording = URL.documentsDirectory

    /// Makes `model` ready, after freeing what another choice left in memory. Never in the middle of a decode:
    /// OmniASR and Whisper decodes don't suspend this actor.
    func use(_ model: SpeechModel) {
        guard !Task.isCancelled else { return }  // another model was chosen meanwhile
        if model != .automatic && model != .omniASR { OmniASRTranscriber.unload() }
        if whisper?.url == Self.nextRecording, whisper?.model != model { whisper = nil }
        prepare(model: model, url: Self.nextRecording)
    }

    func freeMemory() {
        OmniASRTranscriber.unload()
        release(Self.nextRecording)
    }

    func prepare(model: SpeechModel, url: URL) {
        guard !Task.isCancelled else { return }
#if DEBUG
        let start = DispatchTime.now().uptimeNanoseconds
#endif
        do {
            switch model {
            case .automatic, .omniASR: try OmniASRTranscriber.prepare()
            case .hawrami, .kurmanji, .southern: _ = try whisperDecoder(model, url: url)
            case .soraniLive: _ = try streamingDecoder()
            }
#if DEBUG
            print("EKV_PREPARE id=\(url.deletingPathExtension().lastPathComponent) startNs=\(start) readyNs=\(DispatchTime.now().uptimeNanoseconds)")
#endif
        } catch {
            // Keep the recording. The normal decode path retries and reports any error.
            return
        }
    }

    private func whisperDecoder(_ model: SpeechModel, url: URL) throws -> HawramiTranscriber {
        if let ready = whisper, ready.model == model,
           url == Self.nextRecording || [url, Self.nextRecording].contains(ready.url) {
            if url != Self.nextRecording { whisper?.url = url }  // this recording takes it, and frees it at its end
            return ready.decoder
        }
        whisper = nil
        let variant: HawramiTranscriber.Model = model == .hawrami ? .hawrami : model == .kurmanji ? .kurmanji : .southern
        let decoder = try HawramiTranscriber(model: variant)
        whisper = (url, model, decoder)
        return decoder
    }

    /// Throws when the live model can't load, so wake listening never starts without it.
    func prepareLive() throws { _ = try streamingDecoder() }

    private func streamingDecoder() throws -> StreamingTranscriber {
        if let streaming { return streaming }
        let decoder = try StreamingTranscriber()
        decoder.warmUp()
        streaming = decoder
        return decoder
    }

    /// Feeds live blocks through the streaming model and returns its final text.
    /// `onChunk` gets the text after every decoded chunk, also when no word changed, and the chunk's length in samples.
    func live(_ blocks: AsyncStream<[Int16]>, onChunk: (@MainActor (String, Int) -> Void)? = nil,
              onText: @escaping @MainActor (String) -> Void) async throws -> String {
        let decoder = try streamingDecoder()
        let text = KurdishText.transcript(try await decoder.run(blocks) { partial in
            await onChunk?(KurdishText.transcript(partial.text), decoder.model.chunkSamples)
            if partial.changed { await onText(KurdishText.transcript(partial.text)) }
        })
        guard !text.isEmpty else { throw HawramiTranscriber.Failure.emptyTranscript }
        return text
    }

    func release(_ url: URL) {
        if whisper?.url == url { whisper = nil }
    }

    private static let dialects: DialectDetector? = Bundle.main.url(forResource: "Spelling", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap { try? JSONDecoder().decode([String: [String]].self, from: $0) }
        .map(DialectDetector.init)

    /// The live Sorani model and the three Whisper specialists on the same recording; nil without the Sorani model.
    func detect(_ url: URL) -> KurdishVariety? {
        guard let detector = Self.dialects, let buffer = try? HawramiTranscriber.loadPCM(url),
              let sorani = try? streamingDecoder(), let text = try? sorani.transcribe(buffer),
              let confidence = sorani.confidence else { return nil }
        var heard: [DialectDetector.Variety: DialectDetector.Heard] = [.sorani: .init(text: text, confidence: confidence)]
        let specialists: [(DialectDetector.Variety, HawramiTranscriber.Model)] = [(.kurmanji, .kurmanji), (.southern, .southern), (.hawrami, .hawrami)]
        for (variety, model) in specialists {
            guard !Task.isCancelled else { return nil }
            guard let decoder = try? HawramiTranscriber(model: model), let text = try? decoder.transcribe(buffer, isDraft: false),
                  let confidence = decoder.confidence else { continue }
            heard[variety] = .init(text: text, confidence: confidence)
        }
        guard !Task.isCancelled else { return nil }  // the last model may have been cut off
        return detector.pick(heard).kurdish
    }

    func preview(_ samples: [Int16], model: SpeechModel, url: URL) throws -> String {
#if DEBUG
        let started = DispatchTime.now().uptimeNanoseconds
        defer {
            print("EKV_DECODE id=\(url.deletingPathExtension().lastPathComponent) stage=draft samples=\(samples.count) startNs=\(started) endNs=\(DispatchTime.now().uptimeNanoseconds)")
        }
#endif
        try Task.checkCancellation()
        let count = AVAudioFrameCount(samples.count)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
              let floats = buffer.floatChannelData?[0] else { throw HawramiTranscriber.Failure.invalidAudio }
        buffer.frameLength = count
        for i in samples.indices { floats[i] = Float(samples[i]) / 32768 }
        return try decode(buffer, model: model, url: url, isDraft: true)
    }

    func run(_ url: URL, model: SpeechModel, temporary: Bool) throws -> (String, SpeechModel) {
        defer {
            release(url)
            if temporary { try? FileManager.default.removeItem(at: url) }
        }
        try Task.checkCancellation()
#if DEBUG
        let started = DispatchTime.now().uptimeNanoseconds
        defer {
            print("EKV_DECODE id=\(url.deletingPathExtension().lastPathComponent) stage=final startNs=\(started) endNs=\(DispatchTime.now().uptimeNanoseconds)")
        }
#endif
        let buffer = try HawramiTranscriber.loadPCM(url)
        let text = try decode(buffer, model: model, url: url)
        guard model == .automatic else { return (text, model) }
        let estimate = Spelling.estimate(text)
        guard estimate != .automatic, estimate != .omniASR else { return (text, estimate) }
        // Preserve mixed scripts when a specialist would discard the Latin words.
        let latin = text.range(of: #"[A-Za-z]"#, options: .regularExpression) != nil
        let arabic = text.range(of: #"\p{Arabic}"#, options: .regularExpression) != nil
        guard !(latin && arabic) else { return (text, .automatic) }
        try Task.checkCancellation()
        guard let specialized = try? decode(buffer, model: estimate, url: url) else { return (text, .automatic) }
        return (specialized, estimate)
    }

    /// Every model's text goes through `KurdishText.transcript`, so nothing non-Kurdish is shown or saved.
    private func decode(_ buffer: AVAudioPCMBuffer, model: SpeechModel, url: URL, isDraft: Bool = false) throws -> String {
        let text = KurdishText.transcript(try decodeRaw(buffer, model: model, url: url, isDraft: isDraft))
        guard !text.isEmpty else { throw HawramiTranscriber.Failure.emptyTranscript }
        return text
    }

    private func decodeRaw(_ buffer: AVAudioPCMBuffer, model: SpeechModel, url: URL, isDraft: Bool) throws -> String {
        try Task.checkCancellation()
        if let whisper, whisper.url != url, whisper.url != Self.nextRecording { self.whisper = nil }
        switch model {
        case .soraniLive:
            return try streamingDecoder().transcribe(buffer)
        case .hawrami, .kurmanji, .southern:
            return try whisperDecoder(model, url: url).transcribe(buffer, isDraft: isDraft)
        case .automatic, .omniASR:
            let latin = LanguageSettings().current.keepsLatin(model: model.name)
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--transcribe-kurmanji") {  // Kurmanji clips, whatever the phone's dialect
                return try OmniASRTranscriber.transcribe(buffer, latin: true)
            }
            if ProcessInfo.processInfo.arguments.contains("--check-missing-model") {
                let empty = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: false)
                defer { try? FileManager.default.removeItem(at: empty) }
                return try OmniASRTranscriber.transcribe(buffer, folder: empty, latin: latin)
            }
#endif
            return try OmniASRTranscriber.transcribe(buffer, latin: latin)
        }
    }
}

#if DEBUG
// Estimate the next refresh after SwiftUI installs this revision. Superseded revisions
// have no frame event and must not be scored as visible.
private struct ReplayFrame: UIViewRepresentable {
    let event: String

    final class Probe: UIView {
        var event = ""
        var link: CADisplayLink?

        @objc func tick(_ sender: CADisplayLink) {
            sender.invalidate()
            link = nil
            guard window?.windowScene?.activationState == .foregroundActive else { return }
            let delay = max(0, sender.targetTimestamp - CACurrentMediaTime())
            let estimate = DispatchTime.now().uptimeNanoseconds + UInt64(delay * 1e9)
            print("EKV_REPLAY_FRAME \(event) estimatedNs=\(estimate)")
        }
    }

    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ view: Probe, context: Context) {
        guard view.event != event else { return }
        view.event = event
        view.link?.invalidate()
        let link = CADisplayLink(target: view, selector: #selector(Probe.tick(_:)))
        view.link = link
        link.add(to: .main, forMode: .common)
    }

    static func dismantleUIView(_ view: Probe, coordinator: ()) {
        view.link?.invalidate()
    }
}

private struct ReplayBlock {
    let offset: Int
    let pcm: Data
    let arrived: UInt64
}

extension LocalRecognizer {
    fileprivate nonisolated func replay(_ url: URL, hash: String, expected: Int, stallConsumer: Bool,
                                         drafts: AsyncStream<DraftAudio>.Continuation?,
                                         live: AsyncStream<[Int16]>.Continuation? = nil) async -> (valid: Bool, outcome: String, summary: String) {
        var window = drafts.map { SpeechWindow(calibrating: false, threshold: 220, previews: $0) }
        if let live {
            if window == nil { window = SpeechWindow(calibrating: false, threshold: 220, previews: AsyncStream.makeStream().continuation) }
            window?.live = live
        }
        defer { live?.finish() }
        var consumed = 0, holes = 0, repeats = 0, early = 0
        var delays: [UInt64] = []
        var first: UInt64 = 0, last: UInt64 = 0
        var start: UInt64 = 0, maxLate: UInt64 = 0
        var depth = 0, dropped = 0
        var failure = ""
        do {
            let bytes = try Data(contentsOf: url)
            guard SHA256.hash(data: bytes).map({ String(format: "%02x", $0) }).joined() == hash else {
                throw CocoaError(.fileReadCorruptFile)
            }
            // These SHA-pinned PCM16 WAVs all have a 44-byte header.
            // Read the declared payload directly to preserve trailing samples.
            let payloadStart = 44
            guard bytes.count == payloadStart + expected * 2 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let (stream, queue) = AsyncStream<ReplayBlock>.makeStream(bufferingPolicy: .bufferingOldest(100))
            let origin = DispatchTime.now().uptimeNanoseconds
            start = origin
            let producer = Task.detached { () -> (Int, Int, String) in
                defer { queue.finish() }
                var offset = 0, peak = 0
                do {
                    while offset < expected {
                        try Task.checkCancellation()
                        let count = min(160, expected - offset)
                        let deadline = origin + UInt64(offset + count) * 62_500
                        var now = DispatchTime.now().uptimeNanoseconds
                        while now < deadline {
                            try await Task.sleep(nanoseconds: deadline - now)
                            now = DispatchTime.now().uptimeNanoseconds
                        }
                        let startByte = payloadStart + offset * 2
                        let pcm = bytes.subdata(in: startByte..<(startByte + count * 2))
                        try Task.checkCancellation()
                        let block = ReplayBlock(offset: offset, pcm: pcm, arrived: DispatchTime.now().uptimeNanoseconds)
                        switch queue.yield(block) {
                        case .enqueued(let remaining): peak = max(peak, 100 - remaining)
                        case .dropped: return (peak, count, "queue overflow")
                        case .terminated: return (peak, 0, "")
                        @unknown default: return (peak, 0, "unknown queue state")
                        }
                        offset += count
                    }
                } catch is CancellationError {
                } catch { return (peak, 0, error.localizedDescription) }
                return (peak, 0, "")
            }
            await withTaskCancellationHandler {
                if stallConsumer {
                    // Let the producer fill the one-second queue and report the first rejected block.
                    _ = await producer.value
                }
                for await block in stream {
                    if Task.isCancelled { break }
                    let now = DispatchTime.now().uptimeNanoseconds
                    let frames = block.pcm.count / 2
                    if window != nil {
                        block.pcm.withUnsafeBytes { bytes in
                            _ = window?.append(bytes.bindMemory(to: Int16.self))
                        }
                    }
                    holes += max(0, block.offset - consumed)
                    repeats += max(0, consumed - block.offset)
                    let due = origin + UInt64(block.offset + frames) * 62_500
                    if block.arrived < due { early += 1 } else { maxLate = max(maxLate, block.arrived - due) }
                    consumed += frames
                    if delays.isEmpty { first = block.arrived }
                    last = now
                    delays.append(now - block.arrived)
                }
            } onCancel: { producer.cancel() }
            (depth, dropped, failure) = await producer.value
        } catch { failure = error.localizedDescription }
        delays.sort()
        let p95 = delays.isEmpty ? 0 : delays[(delays.count * 95 + 99) / 100 - 1]
        let validCount = Task.isCancelled ? (0 < consumed && consumed < expected) : consumed == expected
        let valid = validCount && holes == 0 && repeats == 0 && early == 0 && dropped == 0 && failure.isEmpty
        let summary = "consumed=\(consumed) holes=\(holes) repeats=\(repeats) early=\(early) overflows=\(dropped > 0 ? 1 : 0) droppedFrames=\(dropped) remainder160ms=\(consumed % 2560) queuePeakBlocks=\(depth) queueP95ns=\(p95) maxArrivalLatenessNs=\(maxLate) originNs=\(start) firstArrivalNs=\(first) lastConsumeNs=\(last) error=\(failure)"
        let overflowReported = failure == "queue overflow" && dropped == 160 && depth == 100
        let validOverflow = overflowReported && consumed == 16_000 && holes == 0 && repeats == 0 && early == 0
        return (stallConsumer ? validOverflow : valid, overflowReported ? "overflow" : "end", summary)
    }
}
#endif
