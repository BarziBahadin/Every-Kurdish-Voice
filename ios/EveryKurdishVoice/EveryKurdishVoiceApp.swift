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
        // Set at launch, not in a view: the Action Button can start the app in the background, locked.
        Listening.shared.start = { try await AppObjects.dictation.startWakeListening() }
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
        }
    }
}

/// «نووسینەکە گەورەتر بکە»: steps added to the iPhone's own text size, in this app only.
private struct TextSizeStep: ViewModifier {
    static let key = "textSizeStep"
    @Environment(\.dynamicTypeSize) private var size
    @AppStorage(key) private var step = 0

    func body(content: Content) -> some View {
        let sizes = DynamicTypeSize.allCases
        let index = (sizes.firstIndex(of: size) ?? 3) + step
        content.dynamicTypeSize(sizes[min(max(index, 0), sizes.count - 1)])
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
    @State private var findingPhone = false
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage(TextSizeStep.key) private var textStep = 0
    @State private var showFamily = false  // Debug screenshots only
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.strongContrast) private var strongContrast
    @Environment(\.openURL) private var openURL
    @AppStorage("continueRecordingInBackground") private var continueRecording = false
    @AppStorage("setupDone") private var setupDone = false
    @AppStorage("profileAsked") private var profileAsked = false
    @AppStorage("interfaceLanguage") private var language = "ckb"
    @State private var confirmClear = false
    @State private var showSetup = false
    @State private var showSettings = false
    @State private var afterSettings: AfterSettings?

    private var hasResult: Bool { !dictation.transcript.isEmpty }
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
        NavigationStack {
            Group {
                if hasResult {
                    TranscriptReview(original: dictation.transcript, model: dictation.resultModel) {
                        if !calling.message.isEmpty {
                            Section { callReply.listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
                        } else if !reminders.message.isEmpty {
                            Section { reminderReply.listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
                        } else if !dictation.answer.isEmpty {
                            Section { answerReply.listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
                        }
                    }
                    .id(dictation.transcript)
#if DEBUG
                    .background { if let event = dictation.replayEvent { ReplayFrame(event: event) } }
#endif
                } else {
                    ScrollViewReader { scroll in
                        ScrollView {
                            home
                        }
                        .task(id: dictation.preview) {
                            guard !dictation.preview.isEmpty else { return }
                            scroll.scrollTo("draft-end", anchor: .bottom)
                        }
                    }
                    .background(Color.calmBackground)
                    .task(id: calling.book) { if family.loadedBook != calling.book { await family.load(book: calling.book) } }
                    .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                        Task { await family.load(book: calling.book) }  // contacts or photos may have changed meanwhile
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { controls }
            .navigationTitle("Every Kurdish Voice")
            // v5 header: a teal panel in light mode (white title, 7.6:1), the deep page in dark mode.
            .toolbarBackground(Color.calmPanel, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationBarTitleDisplayMode(hasResult || dictation.isRecording ? .inline : .large)
            .sheet(isPresented: $reminders.showingList) { ReminderList(reminders: reminders) }
            .sheet(item: Binding(get: { reminders.showingList ? nil : reminders.draft },
                                 set: { reminders.draft = $0 })) { item in
                ReminderEditor(reminders: reminders, item: item)
            }
            .sheet(isPresented: $showHistory) { HistoryList(history: history) }
            .sheet(isPresented: $showPhotos) {
                FamilyPhotosScreen(people: family.members.map { ($0.id, $0.person.name, $0.photo.map(Image.init(uiImage:))) })
            }
            .sheet(isPresented: $showDialPad) { DialPadScreen() }
            .sheet(isPresented: $showCommands) { CommandListScreen() }
            .sheet(item: $sharing) { ShareScreen(text: $0.text) }
            .fullScreenCover(item: $commands.camera) { CommandCamera(use: $0) }
            .alert(Text(verbatim: "مۆبایلەکەت لێرەیە"), isPresented: $findingPhone) {
                Button { FindPhoneSound.stop() } label: { Text(verbatim: "بیوەستێنە") }
            }
            // A command can ask for a screen while its words are still being written down: wait for that to end.
            .onChange(of: dictation.isBusy ? nil : dictation.appAction) { _, action in
                if let action { dictation.appAction = nil; perform(action) }
            }
            .sheet(isPresented: $showFamily) { NavigationStack { FamilySetupView(calling: calling) } }
            .sheet(isPresented: $showSettings, onDismiss: runAfterSettings) {
                SetupView(dictation: dictation, reminders: reminders, firstLaunch: false, afterSettings: $afterSettings)
            }
            .sheet(isPresented: showProfile) {
                NavigationStack {
                    CalmForm { ProfileSection() }
                        .calmList()
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { profileAsked = true } } }
                }
                .presentationDetents([.medium])
            }
            .fullScreenCover(isPresented: showFirstLaunch) {
                SetupView(dictation: dictation, reminders: reminders, firstLaunch: true, afterSettings: $afterSettings)
            }
            .toolbar {
                if dictation.isRecording {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dictation.discardRecording() }.tint(.white)
                    }
                } else if dictation.isTranscribing {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dictation.cancelQuestions(); dictation.reset() }.tint(.white)
                    }
                } else if !dictation.isBusy {
                    if hasResult || !dictation.errorMessage.isEmpty {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Clear") {
                                if hasResult { confirmClear = true } else { dictation.reset() }
                            }
                            .confirmationDialog("Clear this text?", isPresented: $confirmClear, titleVisibility: .visible) {
                                Button("Clear text", role: .destructive, action: { dictation.cancelQuestions(); dictation.reset() })
                                Button("No", role: .cancel) {}
                            }
                            .tint(.white)  // after the dialog, so its buttons keep the app tint
                        }
                    }
                    ToolbarItemGroup(placement: .primaryAction) {
                        if hasResult || !HomeCard.showsRows(homeState) {
                            Button { showHistory = true } label: {
                                Label("History", systemImage: "clock.arrow.circlepath")
                            }
                            .tint(.white)
                            Button { reminders.clear(); reminders.showingList = true } label: {
                                Label("Reminders", systemImage: "bell")
                            }
                            .tint(.white)
                        }
                        Button { showSettings = true } label: {
                            Label("Settings", systemImage: "gearshape")
                        }
                        .tint(.white)
                    }
                }
            }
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
        .sensoryFeedback(trigger: dictation.isRecording) { _, recording in recording ? .start : .stop }
        .onChange(of: dictation.isRecording) { _, recording in if !recording { Chime.stop() } }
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
        case .darkScreen: appearance = .dark
        case .lightScreen: appearance = .light
        case .copy(let text): UIPasteboard.general.string = text
        case .share(let text): sharing = SharedText(text: text)
        case .listenAgain:
            guard !dictation.isRecording else { return }
            Chime.start { dictation.startRecording() }
        case .changeDialect: showSettings = true
        case .todayReminders: reminders.clear(); reminders.showingList = true
        case .dialPad: showDialPad = true
        case .commandList: showCommands = true
        case .findPhone:
            dictation.stopWakeListening()
            FindPhoneSound.play()
            findingPhone = true
        }
    }

    private var home: some View {
        let people: [HomeContent<AnyView>.Person] = family.members.map {
            .init(id: $0.id, name: $0.person.name, photo: $0.photo.map(Image.init(uiImage:)))
        }
        let last: (text: String, date: Date)? = history.entries.first.map { ($0.text, $0.date) }
        let top = AnyView(VStack(spacing: 22) {
            if dictation.isWakeListening && !dictation.isRecording { wakeCard }
            homeTop
            Color.clear.frame(height: 1).id("draft-end")
        })
        return HomeContent(
            showsFamily: HomeCard.showsFamily(homeState), family: people,
            hasHelp: calling.book.emergency != nil, canAskForFamily: family.status == .notDetermined, last: last,
            call: { person in
                guard let member = family.members.first(where: { $0.id == person.id }) else { return }
                reminders.clear()
                dictation.dropCommand()
                calling.confirm(member.person)
            },
            help: { reminders.clear(); dictation.dropCommand(); calling.askForHelp() },
            askForFamily: { Task { await family.askAccess(book: calling.book) } },
            openReminders: { reminders.clear(); reminders.showingList = true },
            openHistory: { showHistory = true },
            top: { top })
    }

    private var homeState: HomeCard.State {
        HomeCard.State(recording: dictation.isRecording, busy: dictation.isBusy, callMessage: calling.message,
                       callConfirming: calling.confirming, callChoosing: !calling.choices.isEmpty,
                       reminderMessage: reminders.message, reminderWaiting: reminders.waiting || commands.waiting,
                       answer: dictation.answer, error: dictation.errorMessage)
    }

    /// The one card at the top of the main screen.
    @ViewBuilder private var homeTop: some View {
        switch HomeCard.pick(homeState) {
        case .listening:
            RecordingMeter(session: dictation)
        case .working:
            CalmCard {
                VStack(spacing: 18) {
                    if !dictation.preview.isEmpty {
                        Text.said(dictation.preview, .title2)
                            .frame(maxWidth: .infinity, alignment: .leading)
#if DEBUG
                            .background { if let event = dictation.replayEvent { ReplayFrame(event: event) } }
#endif
                    }
                    ProgressView {
                        Text(dictation.isTranscribing ? "Writing it down…" : "Checking microphone access…").kurdish(.title3)
                    }
                    .controlSize(.large)
                }
                .frame(maxWidth: .infinity)
            }
        case .call:
            callReply
            if dictation.isBusy { ProgressView().controlSize(.large) }
        case .reminder:
            reminderReply
            if dictation.isBusy { ProgressView().controlSize(.large) }
        case .answer: answerReply
        case .error:
            CalmCard {
                ContentUnavailableView {
                    Label { Text(LocalizedStringKey(dictation.errorMessage)).kurdish(.title3, .semibold) }
                        icon: { Image(systemName: dictation.microphoneDenied ? "mic.slash" : "exclamationmark.triangle") }
                } actions: {
                    if dictation.microphoneDenied {
                        Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                            .buttonStyle(.borderedProminent)
                            .tint(.brandFill)
                            .controlSize(.large)
                    }
                }
            }
        case .idle:
            if history.entries.isEmpty {
                CalmCard {
                    Text("Tap the button and speak").kurdish(.headline)
                    Text(dictation.stopOnPause ? "It stops by itself when you finish." : "Tap again when you finish.")
                        .kurdish(.body)
                        .secondaryText()
                        .padding(.top, 6)
                }
            }
        }
    }

    /// «برادەر» listening from the Action Button.
    private var wakeCard: some View {
        CalmCard {
            Text(verbatim: "گوێ دەگرم · بڵێ «برادەر»").kurdish(.title3, .semibold, arabic: true)
            Button("Stop listening") { dictation.stopWakeListening() }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .padding(.top, 12)
        }
    }

    /// The call question, answered by voice or by tapping: «بەڵێ» / «نەخێر», or a name when several match.
    private var callReply: some View {
        let person = calling.confirming ? calling.pending : nil
        return CallQuestionCard(
            message: calling.message,
            photoName: person?.name,
            photo: person.flatMap { p in family.members.first { $0.person.phone == p.phone }?.photo }.map(Image.init(uiImage:)),
            confirming: calling.confirming && !dictation.isBusy,
            choices: dictation.isBusy ? [] : calling.choices.map(\.name),
            answer: { word in Task { _ = await calling.receive(word); dictation.speakThenDial() } })
    }

    private var answerReply: some View {
        CalmMessageCard(message: Text(verbatim: dictation.answer),
                        arabic: KurdishType.isArabicScript(dictation.answer)) {
            if commands.waiting && !dictation.isBusy {
                VStack(spacing: 12) {
                    if commands.confirming {
                        commandButton("بەڵێ", prominent: true) { dictation.answerCommand("بەڵێ") }
                        commandButton("نەخێر") { dictation.answerCommand("نەخێر") }
                    }
                    ForEach(commands.choices.indices, id: \.self) { i in
                        let choice = commands.choices[i]
                        commandButton(choice.spec.title) { dictation.pickCommand(choice) }
                    }
                    ForEach(commands.people, id: \.phone) { person in
                        commandButton(person.name) { dictation.pickPerson(person) }
                    }
                }
            }
        }
    }

    @ViewBuilder private func commandButton(_ title: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        let button = Button(action: action) {
            Text.said(title, .title3, .semibold).frame(maxWidth: .infinity, minHeight: 56)
        }
        if prominent { button.buttonStyle(.borderedProminent).tint(.brandFill) } else { button.buttonStyle(.bordered) }
    }

    private var reminderReply: some View {
        CalmMessageCard(message: Text(LocalizedStringKey(reminders.message))) {
#if !ENTRY  // the entry build shows replies as text only
            if reminders.voiceUnavailable {
                Text("No matching Kurdish voice is available on this iPhone.").kurdish(.body).secondaryText()
            } else if !dictation.isBusy {
                Button { dictation.speak(reminders.message) } label: {
                    Label("Read reply", systemImage: "speaker.wave.2.fill").kurdish(.title3)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
#endif
        }
    }

    private var controls: some View {
        RecordBar(recording: dictation.isRecording, level: { dictation.recorder?.level ?? 0 },
                  title: Text(dictation.isRecording ? "Stop" : reminders.confirming || calling.confirming || commands.confirming ? "Say yes or no" : reminders.waiting || calling.waiting || commands.waiting ? "Say your reply" : hasResult ? "Speak again" : "Speak"),
                  action: {
                      if dictation.isRecording {
                          dictation.stopRecording()
                      } else {
                          Chime.start { dictation.startRecording() }
                      }
                  }) {
            if (reminders.waiting || calling.waiting || commands.waiting) && !dictation.isRecording && !dictation.isBusy {
                Text(reminders.confirming || calling.confirming || commands.confirming ? "Say yes, بەڵێ or erê within 60 seconds." : "Say your reply within 60 seconds.")
                    .kurdish(.body)
                    .secondaryText()
                    .multilineTextAlignment(.center)
                Button("Discard change") { dictation.cancelQuestions() }.kurdish(.body)
            } else if !typeSize.isAccessibilitySize && !dictation.isRecording {
                PrivacyLine()
            }
        }
        .disabled(dictation.isBusy)
        .foregroundStyle(dictation.isBusy && !strongContrast ? .secondary : .primary)
    }
}

extension View {
    /// Design A for lists: inset grouped cards on the calm grey background.
    func calmList() -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.calmBackground)
    }
}

/// What was said, newest first, with what the app did. Kept only on this iPhone.
private struct HistoryList: View {
    @ObservedObject var history: History
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDeleteAll = false

    var body: some View {
        NavigationStack {
            CalmList {
                ForEach(history.entries) { entry in
                    HStack(alignment: .top, spacing: 14) {
                        CalmIcon(systemName: Self.icon(entry.action), tint: Self.tint(entry.action))
                        VStack(alignment: .leading, spacing: 4) {
                            Text.said(entry.text, .title3)
                            Text(entry.date, format: .dateTime.day().month().hour().minute())
                                .kurdish(.subheadline)
                                .secondaryText()
                        }
                    }
                    .padding(.vertical, 6)
                }
                .onDelete { offsets in
                    for id in offsets.map({ history.entries[$0].id }) { history.delete(id) }
                }
            }
            .calmList()
            .overlay {
                if history.entries.isEmpty {
                    ContentUnavailableView("No history yet", systemImage: "clock",
                                           description: Text("What you say is saved here, only on this iPhone."))
                }
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Delete All", role: .destructive) { confirmDeleteAll = true }
                        .disabled(history.entries.isEmpty)
                        .confirmationDialog("Delete all history?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
                            Button("Delete All", role: .destructive) { history.deleteAll() }
                            Button("No", role: .cancel) {}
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
                    CalmIcon(systemName: step.icon, tint: .brand)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: KurdishTime.digits("\(number + 1)", .sorani))
                            .kurdish(.headline)
                            .secondaryText()
                        Text(step.text).kurdish(.title3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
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
            Section {
                NavigationLink {
                    ActionButtonGuide()
                } label: {
                    Text("Set up the Action Button").kurdish(.body, .semibold)
                        .frame(minHeight: 60)
                }
            } footer: {
                Text("One press on the side button, even when the phone is locked, and the app listens for «برادەر».")
            }
            Section {
                Button { picking = .emergency } label: {
                    row(Text("Emergency contact"), names: book.emergency.map { [$0.name] } ?? [])
                }
                .swipeActions {
                    if book.emergency != nil {
                        Button("Remove", role: .destructive) { book.emergency = nil }
                    }
                }
            } footer: {
                Text("Saying «یارمەتی» asks once, then calls this person. With no one chosen, it calls 112.")
            }
            Section {
                ForEach(Role.choices(for: book.gender), id: \.self) { role in
                    let linked = book.roles[role] ?? []
                    Button { picking = .role(role) } label: {
                        row(Text(verbatim: role.title), names: linked.map(\.name))
                    }
                    .swipeActions {
                        if !linked.isEmpty {
                            Button("Remove", role: .destructive) { for person in linked { book.unlink(person, from: role) } }
                        }
                    }
                }
            } header: {
                Text("Family")
            } footer: {
                Text("Tap a family word, then choose the contact. Swipe left to remove.")
            }
        }
        .calmList()
        .navigationTitle("Family")
        .onAppear { book = calling.book }
        .onChange(of: book) {
            calling.book = book
            book.save()
            calling.objectWillChange.send()
        }
        .sheet(item: $picking) { pick in
            ContactPicker(calling: calling) { person in
                switch pick {
                case .role(let role): book.link(person, as: role)
                case .emergency: book.emergency = person
                }
            }
        }
    }

    private func row(_ title: Text, names: [String]) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                title.kurdish(.body)
                if !names.isEmpty { Text.said(names.joined(separator: "، "), .body).secondaryText() }
            }
            Spacer()
        }
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .foregroundStyle(.primary)
    }
}

/// Contacts with a phone number, searchable. Uses the app's own Contacts read, only on this iPhone.
private struct ContactPicker: View {
    let calling: Calling
    let pick: (Person) -> Void
    @Environment(\.dismiss) private var dismiss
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
                            Text.said(person.name, .title3)
                            Text(verbatim: person.phone).font(.subheadline).secondaryText()
                                .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                    .frame(minHeight: 60)
                }
                .foregroundStyle(.primary)
            } }
            .calmList()
            .searchable(text: $query)
            .overlay {
                if denied {
                    ContentUnavailableView("Allow Contacts in Settings", systemImage: "person.crop.circle.badge.exclamationmark")
                } else if people == nil {
                    ProgressView()
                }
            }
            .navigationTitle("Choose a contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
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
    @State private var homeNote = ""  // the result of «شوێنی ماڵەوە لەبیر بکە»
    @AppStorage("profileAsked") private var profileAsked = false
    /// Sorani until the family member picks another variety here.
    @State private var variety = LanguageSettings().current
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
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
                                Text.said(item?.name ?? "English · debug", .title2)
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark").font(.title3.weight(.semibold)).foregroundStyle(.tint)
                                }
                            }
                            .frame(minHeight: 64)
                            .contentShape(Rectangle())
                        }
                        .foregroundStyle(.primary)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                    Toggle("Switch to the speaker’s dialect", isOn: $followSpeaker)
                        .frame(minHeight: 44)
                } header: {
                    Text("Interface language")
                } footer: {
                    Text("You can change this later in Settings.")
                }

                ProfileSection()

                Section {
                    NavigationLink {
                        FamilySetupView(calling: AppObjects.calling)
                    } label: {
                        Text("Family and emergency contact").kurdish(.body)
                            .frame(minHeight: 60)
                    }
                    if !firstLaunch {
                        Toggle("WhatsApp calls", isOn: $allowWhatsApp)
                        if AppObjects.commands.knowsHome || !homeNote.isEmpty {
                            Button { _ = AppObjects.commands.forgetHome(); homeNote = AppObjects.commands.message } label: {
                                Text(verbatim: homeNote.isEmpty ? "شوێنی ماڵەوە لەبیر بکە" : homeNote)
                                    .kurdish(.body, arabic: true).frame(minHeight: 60)
                            }
                            .disabled(!AppObjects.commands.knowsHome)
                        }
                    }
                } footer: {
                    Text("Link each family word to a contact, so «call my son» never guesses.")
                    if !firstLaunch {
                        Text("WhatsApp uses the internet. When it's off, «call on WhatsApp» makes a normal phone call.")
                    }
                }

                if !firstLaunch {
                    Section {
                        Toggle("Stop by itself when the speaker is quiet", isOn: $dictation.stopOnPause)
                            .frame(minHeight: 44)
                        Toggle("Keep listening when locked or in another app", isOn: $continueRecording)
                            .frame(minHeight: 44)
                        if !reminders.waiting {
                            Button("Voice level setup") { afterSettings = .calibrate; dismiss() }
                                .frame(minHeight: 44)
                        }
                        if dictation.threshold != nil {
                            Button("Delete voice level", role: .destructive) { dictation.threshold = nil }
                                .frame(minHeight: 44)
                        }
                    } header: { Text("Listening") }

                    Section {
                        Picker("Appearance", selection: $appearance) {
                            Text("Same as iPhone").tag(Appearance.system)
                            Text("Light").tag(Appearance.light)
                            Text("Dark").tag(Appearance.dark)
                        }
                        .frame(minHeight: 44)
                        Toggle("High contrast", isOn: $highContrast)
                            .frame(minHeight: 44)
                    } header: { Text("Display") } footer: {
                        Text("Bold text and darker colours. The iPhone’s Increase Contrast and Bold Text settings also work.")
                    }

                    Section {
                        Picker("Speech model", selection: $dictation.model) {
                            Text("Detect automatically").tag(SpeechModel.automatic)
                            Text(SpeechModel.soraniLive.displayName).tag(SpeechModel.soraniLive)
                            Text(SpeechModel.omniASR.displayName).tag(SpeechModel.omniASR)
                            Text(SpeechModel.kurmanji.displayName).tag(SpeechModel.kurmanji)
                            Text(SpeechModel.southern.displayName).tag(SpeechModel.southern)
                            Text(SpeechModel.hawrami.displayName).tag(SpeechModel.hawrami)
                        }
                        .frame(minHeight: 44)
                    } header: { Text("Dialect to listen for") } footer: {
                        Text("Automatic detection is experimental. Choose one dialect if the speaker always uses it.")
                    }

                    Section {
                        Button("New conversation") { reminders.newConversation(); dictation.reset(); dismiss() }
                            .frame(minHeight: 44)
                    }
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
            .navigationBarTitleDisplayMode(firstLaunch ? .large : .inline)
            .safeAreaInset(edge: .bottom) {
                if firstLaunch {
                    // The first-launch screen already asked «دەربارەی خۆت»: no second sheet after Start.
                    Button { profileAsked = true; setupDone = true } label: {
                        Text("Start")
                            .font(.title3.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.brandFill)
                    .controlSize(.large)
                    .padding()
                    .background(Color.calmBackground)
                }
            }
            .toolbar {
                if !firstLaunch {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
        .disabled(dictation.isBusy || dictation.isRecording)
    }
}

/// «دەربارەی خۆت»: gender and an optional name. Lives in the family book: on the phone only, never backed up or sent.
private struct ProfileSection: View {
    @State private var gender = AppObjects.calling.book.gender
    @State private var name = AppObjects.calling.book.name ?? ""

    var body: some View {
        Section {
            HStack(spacing: 12) {
                genderButton(.male, "Man")
                genderButton(.female, "Woman")
            }
            .padding(.vertical, 6)
            TextField("Name (optional)", text: $name)
                .font(.title3)
                .frame(minHeight: 52)
        } header: {
            Text("About you")
        } footer: {
            Text("Stays on this iPhone only.")
        }
        .onChange(of: gender) { saveProfile() }
        .onChange(of: name) { saveProfile() }
    }

    private func genderButton(_ value: Gender, _ label: LocalizedStringKey) -> some View {
        let selected = gender == value
        return Button { gender = value } label: {
            Text(label).kurdish(.title3, .semibold)
                .frame(maxWidth: .infinity, minHeight: 64)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .background(selected ? Color.brandFill : Color.calmBackground, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func saveProfile() {
        let calling = AppObjects.calling
        calling.book.setGender(gender)
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        calling.book.name = trimmed.isEmpty ? nil : trimmed
        calling.book.save()
    }
}

/// The listening card, with the elapsed time read from the microphone.
private struct RecordingMeter: View {
    @ObservedObject var session: DictationSession
    @State private var elapsed = 0.0

    var body: some View {
        ListeningCard(elapsed: elapsed, level: { session.recorder?.level ?? 0 }, preview: session.preview,
                      hint: session.calibrating ? Text("Pause briefly, then speak naturally.")
                          : session.previewFailed ? Text("Text will appear when you finish.") : nil)
            .task {
                while !Task.isCancelled, let recorder = session.recorder {
                    elapsed = recorder.currentTime
                    try? await Task.sleep(for: .milliseconds(250))
                }
            }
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

private struct TranscriptReview<Top: View>: View {
    let original: String
    let model: SpeechModel
    let top: Top

    init(original: String, model: SpeechModel, @ViewBuilder top: () -> Top) {
        self.original = original
        self.model = model
        self.top = top()
    }
    @State private var revision: String?
    @State private var showOriginal = false
    @State private var editing = false
    @State private var draft = ""
    @State private var copied = false

    @State private var suggestion: Spelling.Suggestion?

    private func review(_ text: String, from offset: Int = 0) {
        revision = text
        suggestion = Spelling(model).next(in: text, after: offset)
    }

    private func highlighted(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        if !showOriginal, let suggestion, let range = Range(suggestion.range, in: result) {
            result[range].underlineStyle = .single
            result[range].backgroundColor = Color.yellow.opacity(0.3)
        }
        return result
    }

    private var displayed: String { showOriginal ? original : revision ?? original }
    private var direction: LayoutDirection {
        if model == .automatic {
            return displayed.range(of: #"\p{Arabic}"#, options: .regularExpression) == nil ? .leftToRight : .rightToLeft
        }
        return model.latin ? .leftToRight : .rightToLeft
    }

    private static func clean(_ text: String) -> String {
        let result = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"[ \t]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #" +([،؛؟,;!?\.])"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"([،؛؟,;!?])(?=\p{L})"#, with: "$1 ", options: .regularExpression)
        assert(result.filter { !$0.isWhitespace } == text.filter { !$0.isWhitespace })
        return result
    }

    var body: some View {
        CalmList {
            top
            if let revision, revision != original {
                Section {
                    Picker("Text version", selection: $showOriginal) {
                        Text("Corrected").tag(false)
                        Text("Original").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .controlSize(.large)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }
            Section {
                Text(highlighted(displayed))
                    .font(.title)
                    .lineSpacing(6)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, direction)
                    .padding(.vertical, 6)
            } header: {
                Text(model.displayName).font(.headline)
            } footer: {
#if DEBUG
                Text(verbatim: model.rawValue)
#endif
            }
            if !showOriginal, let suggestion, let revision {
                let word = String(revision[suggestion.range])
                let start = revision.distance(from: revision.startIndex, to: suggestion.range.lowerBound)
                Section {
                    ForEach(suggestion.options, id: \.self) { option in
                        Button {
                            let updated = revision.replacingCharacters(in: suggestion.range, with: option)
                            review(updated, from: start + option.count)
                        } label: {
                            Label { Text(verbatim: option) } icon: { Image(systemName: "arrow.triangle.2.circlepath") }
                        }
                        .accessibilityLabel(Text("Replace \(word) with \(option)"))
                    }
                    Button { review(revision, from: start + word.count) } label: {
                        Label("Keep", systemImage: "checkmark")
                    }
                } header: {
                    Text(LocalizedStringKey(suggestion.label)) + Text(verbatim: " · \(word)")
                }
                .font(.title3)
            }
            Section {
                Button {
                    UIPasteboard.general.string = displayed
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .task(id: copied) {
                    guard copied else { return }
                    try? await Task.sleep(for: .seconds(2))
                    copied = false
                }
                ShareLink(item: displayed) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                Button {
                    draft = displayed
                    editing = true
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
            }
            .font(.title3)
        }
        .calmList()
        .task(id: original) {
            guard revision == nil else { return }
            let cleaned = Self.clean(original)
            if !cleaned.isEmpty { review(Spelling(model).normalize(cleaned)) }
        }
        .task(id: displayed) { copied = false }
        .sheet(isPresented: $editing) {
            NavigationStack {
                VStack {
                    TextEditor(text: $draft)
                        .font(.title2)
                        .environment(\.layoutDirection, direction)
                        .autocorrectionDisabled()
                        .accessibilityLabel(Text("Text"))
                    if model != .kurmanji && (draft.contains("ي") || draft.contains("ك")) {
                        Button("Use Kurdish letters (ي → ی, ك → ک)") {
                            draft = KurdishText.letters(draft)
                        }
                    }
                }
                .padding()
                .navigationTitle("Edit text")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { editing = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            review(Self.clean(draft))
                            showOriginal = false
                            editing = false
                        }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }
}

private enum SpeechModel: String {
    /// The Whisper specialist for a chosen variety; nil for Sorani, which keeps the default model.
    init?(chosen variety: KurdishVariety) {
        switch variety {
        case .sorani: return nil
        case .kurmanji, .badini: self = .kurmanji
        case .southern: self = .southern
        case .hawrami: self = .hawrami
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
    @Published var model: SpeechModel = OmniASRTranscriber.installed ? .automatic : .hawrami {
        didSet { cancelQuestions(); reset() }
    }
    @Published private(set) var resultModel = SpeechModel.hawrami
    @Published private(set) var preview = ""
    @Published private(set) var previewFailed = false
    // On by default so one tap is enough: the recording ends after a pause.
    @Published var stopOnPause = true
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
    private let recognizer = LocalRecognizer()
    private let wakeMicrophone = WakeMicrophone()
    private var wakeTask: Task<Void, Never>?
    @Published private(set) var isWakeListening = false
    /// Set while a start waits for the model; Stop clears it, so that start never opens the microphone.
    private var pendingWakeStart: UUID?
#if !ENTRY
    private var speakers: [VoiceVariety: Speaker] = [:]
#endif
    private var speakTask: Task<Void, Never>?

#if DEBUG
    private var replayID: UUID?
    private(set) var replayEvent: String?
    private var interruptedReplay: UUID?
    private var replayPassed = true
#endif

    var isBusy: Bool { isTranscribing || isRequestingPermission }

    /// Loads models before the first recording, so their load time is not added to the first words.
    /// The live Sorani model is always loaded when installed: wake listening and the Action Button use it.
    func preloadModels() async {
#if DEBUG
        // Keep command-line benchmarks cold and report their own session startup.
        guard !ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--") }) else { return }
#endif
        if model == .automatic || model == .omniASR {
            await recognizer.prepare(model: model, url: OmniASRTranscriber.folder)
        }
        await recognizer.prepare(model: .soraniLive, url: StreamingTranscriber.folder)
    }

    func reset() {
#if DEBUG
        replayID = nil
        replayEvent = nil
#endif
        previewTask?.cancel()
        previewTask = nil
        preview = ""
        previewFailed = false
        transcriptionTask?.cancel()
        transcriptionTask = nil
        isTranscribing = false
        transcript = ""
        errorMessage = ""
        microphoneDenied = false
        calling?.message = ""
        answer = ""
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
        try? audioSession.setPreferredIOBufferDuration(0.01)  // 10 ms buffers: less speech held back from the model
        try audioSession.setActive(true)
        let blocks = try wakeMicrophone.start()
        isWakeListening = true
        let calibrated = threshold.map { $0 / 32_768 }  // SpeechWindow stores RMS in sample units
        wakeTask = Task { [recognizer] in
            var gate = WakeGate()
            if let calibrated { gate.threshold = calibrated }
            var segment: AsyncStream<[Int16]>.Continuation?
            var pass: Task<String, Error>?
            for await block in blocks {
                let (open, ended) = gate.push(block)
                if !open.isEmpty, segment == nil {
                    let (stream, continuation) = AsyncStream<[Int16]>.makeStream()
                    segment = continuation
                    pass = Task { try await recognizer.live(stream) { _ in } }
                }
                for samples in open { segment?.yield(samples) }
                guard ended, let finished = pass else { continue }
                segment?.finish()
                segment = nil
                pass = nil
                if let text = try? await finished.value,
                   let command = WakeWord.command(in: text, final: true), !command.isEmpty {
                    await wake(command)
                }
            }
            // The stream ends on its own only when the mic couldn't restart after a call or Siri.
            if !Task.isCancelled { stopWakeListening(failed: true) }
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

    private func wake(_ command: String, heard: Date = .now) async {
#if DEBUG
        print("EKV_WAKE command=\(command)")
#endif
        for activity in Activity<ListeningActivity>.activities {
            await activity.update(.init(state: .init(heard: true), staleDate: nil))  // never the words: the phone may be locked
        }
        guard !isRecording, !isBusy else {
            pendingWake.hold(command, at: heard)
            return
        }
        reset()
        resultModel = .soraniLive
        transcript = command
        await handle(command, wake: true)
    }

    private func runPendingWake() {
        guard !isRecording, !isBusy, let next = pendingWake.take() else { return }
        // A question asked meanwhile is newer than the held command: the command must not replace it.
        guard !questionOpen else { return }
        Task { await wake(next.command, heard: next.heard) }
    }

    /// Cancels any waiting question: calling, reminders and «switch language?».
    func cancelQuestions() {
        reminders?.clear()
        calling?.clear()
        dropCommand()
        languageSettings.dropSwitch()
    }

    /// Takes an unanswered command question off the screen.
    func dropCommand() {
        if commands?.waiting == true { answer = "" }
        commands?.clear()  // also stops a message still being prepared
    }

    /// Settings changed the language: forget the session's dialect count and any waiting switch question.
    func languageChosen() {
        languageSettings = LanguageSettings()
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

    /// Says a reply aloud with the on-device Kurdish voice: Kurmanji for Latin script, otherwise Sorani
    /// (also used for Southern Kurdish and Hawrami). Works locked while the audio session is active.
    func speak(_ text: String) {
        speakTask?.cancel()
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        QuickAnswer.lastReply = text  // so «دووبارە» repeats any reply, not only answers
#if !ENTRY  // the entry build has no Kurdish voice: replies stay on screen as text
        let variety: VoiceVariety = text.range(of: #"\p{Arabic}"#, options: .regularExpression) == nil ? .kurmanji : .sorani
        speakTask = Task {
            do {
                // shortcut: loads (~0.5 s) and renders on the main actor; move off it if the UI stutters.
                let speaker = try speakers[variety] ?? Speaker(variety)
                speakers[variety] = speaker
                try await speaker.speak(text)
            } catch {
#if DEBUG
                print("EKV_TTS_ERROR \(error)")
#endif
            }
        }
#endif
    }

    func startRecording(calibrate: Bool = false) {
        guard !isBusy, !isRecording else { return }
        speakTask?.cancel()
        stopWakeListening()  // one microphone user at a time
        // The chosen variety picks its Whisper model, unless a specialist was picked by hand.
        if model == .automatic || model == .soraniLive, let chosen = SpeechModel(chosen: languageSettings.current) {
            model = chosen
        }
        reset()
        reminders?.stopSpeaking()
        isRequestingPermission = true
        Task {
            defer { isRequestingPermission = false }
            let allowed = await withCheckedContinuation { (request: CheckedContinuation<Bool, Never>) in
                let complete: @Sendable (Bool) -> Void = { request.resume(returning: $0) }
                if #available(iOS 17, *) {
                    AVAudioApplication.requestRecordPermission(completionHandler: complete)
                } else {
                    AVAudioSession.sharedInstance().requestRecordPermission(complete)
                }
            }
            guard allowed else {
                microphoneDenied = true
                errorMessage = "Allow microphone access in Settings to record. You can still transcribe the sample."
                return
            }

            guard UIApplication.shared.applicationState != .background else { return }
            let audioSession = AVAudioSession.sharedInstance()
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
            do {
                try audioSession.setCategory(.record, mode: .measurement)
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
        calibrating = false
        recorder = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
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
                await handle(text)
                detectDialect(probe)
            } catch {
                if let probe { try? FileManager.default.removeItem(at: probe) }
                guard !Task.isCancelled else { return }
                cancelQuestions()
                errorMessage = error.localizedDescription
            }
        }
    }

    /// The answer buttons of a command question do the same as saying it.
    func answerCommand(_ word: String) {
        tapped { commands, context in await commands.receive(word, context: context) }
    }

    func pickCommand(_ match: CommandMatch) {
        tapped { commands, context in await commands.pick(match, context: context) }
    }

    func pickPerson(_ person: Person) {
        tapped { commands, context in await commands.pick(person, context: context) }
    }

    /// Runs like a recording being written down: the Speak button waits, and Cancel stops it.
    private func tapped(_ work: @escaping @MainActor (VoiceCommands, VoiceCommands.Context) async -> VoiceCommands.Outcome) {
        guard let commands, !isBusy, !isRecording else { return }
        isTranscribing = true
        transcriptionTask = Task {
            defer { if !Task.isCancelled { isTranscribing = false } }
            let context = await commandContext()
            guard !Task.isCancelled else { return }
            guard commands.waiting else { answer = ""; return }  // older than 60 s
            let outcome = await work(commands, context)
            guard !Task.isCancelled else { return }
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

    /// Routing order: fixed commands, calling, then reminders, then fixed answers; reminders and fixed answers such as
    /// prayer time skip calling (see `Routing`). Every final transcript is saved to history.
    private func handle(_ said: String, wake: Bool = false, rerouted: Bool = false) async {
        var text = SpokenTime.repair(said)  // misheard «بیرم بخەرەوە», «تایمەر» and lengths of time
        answer = ""
        // A call, reminder or command question comes first: its «بەڵێ» must never switch the language instead.
        if let variety = languageSettings.pendingSwitch, !questionOpen {
            if let yes = CallMatcher.answer(text) {
                languageSettings.answerSwitch(yes: yes)
                if yes { UserDefaults.standard.set(variety.code, forKey: "interfaceLanguage") }
                history?.record(text: said)
                let voice: VoiceVariety = (yes ? variety : languageSettings.current).voice == "kurmanji" ? .kurmanji : .sorani
                answer = (yes ? Reply.done : Reply.cancelled).text(voice)
                speak(answer)
                return
            }
            languageSettings.dropSwitch()  // another request instead of yes or no
        }
        var commandDropped = ""
        if !rerouted, let commands,
           Routing.commandsFirst(text, commands.find(text), waiting: commands.waiting, otherQuestion: otherQuestionOpen) {
            calling?.clear()
            calling?.message = ""
            reminders?.clear()
            let outcome = await commands.receive(text, context: commandContext())
            guard !Task.isCancelled else { return }
            if outcome == .notMine {
                commandDropped = commands.message
            } else if let sentence = finish(outcome) {
                text = sentence
            } else {
                history?.record(text: said, action: .answer)
                return
            }
        }
        // A yes/no question gets a reply that isn't yes or no: it is dropped and the sentence routed anew.
        let callAsked = calling?.waiting == true
        let asked = callAsked || reminders?.waiting == true
        if let calling, Routing.callingFirst(text, callWaiting: calling.waiting), await calling.receive(text) {
            reminders?.clear()
            history?.record(text: said, action: .call)
            speakThenDial()
            return
        }
        let dropped = callAsked ? calling?.message ?? "" : commandDropped
        calling?.message = ""
        if let reminders {
            await reminders.receive(text)
            if reminders.waiting || !reminders.message.isEmpty || reminders.draft != nil || reminders.showingList {
                history?.record(text: said, action: .reminder)
                speak(reminders.message)
                return
            }
        }
        if let reply = QuickAnswer.answer(text) {
            history?.record(text: said, action: .answer)
            if reply.action == .stop {
                speakTask?.cancel()
                stopWakeListening()
                return
            }
            answer = reply.text
            speak(reply.text)
            if let failure = reply.action?.perform() {
                answer = failure
                speak(failure)
            }
        } else {
            history?.record(text: said)
            lastDictation = said
            if asked || !dropped.isEmpty {  // nothing else understood it either: say the question was dropped
                answer = dropped.isEmpty ? Phrase.nothingChanged.text(reminders?.dialect ?? .sorani) : dropped
                speak(answer)
            }
        }
        // Wake commands always use the Sorani live model: not a dialect signal. While `DialectCheck` runs, it decides.
        if !wake, !dialectCheck.needed { askLanguageSwitch(KurdishVariety.heard(recognizer: String(describing: resultModel), text: text)) }
    }

    /// After two sentences in another dialect, asks once, in that dialect, whether to switch (`LanguageSettings`).
    /// Only when detection chose the model, and when Settings → "Switch to the speaker's dialect" is on.
    private func askLanguageSwitch(_ heard: KurdishVariety?) {
        guard model == .automatic || model == .soraniLive, !questionOpen,
              UserDefaults.standard.object(forKey: "followSpeakerDialect") as? Bool ?? true,
              case .ask(let variety) = languageSettings.heard(heard)
        else { return }
        let question = LanguageSettings.switchQuestion(to: variety)
        answer = answer.isEmpty ? question : answer + "\n\n" + question
        let reply = speakTask
        Task {
            await reply?.value  // after the answer, not over it
            speak(question)
        }
    }

    /// After the reply: runs `DialectDetector` on the first sentences (`DialectCheck`) and feeds the ask-once switch.
    private func detectDialect(_ probe: URL?) {
        guard let probe else { return }
        Task { [recognizer] in
            defer { try? FileManager.default.removeItem(at: probe) }
            guard let variety = await recognizer.detect(probe) else { return }
            dialectCheck.done()
            askLanguageSwitch(variety)
        }
    }

    private func transcribe(_ url: URL, temporaryRecording: Bool, probe: URL? = nil) {
        let model = model
        isTranscribing = true
        transcriptionTask = Task {
            defer {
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
                if temporaryRecording { await handle(text) }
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
                if drafts { model = input.folder == "bundle" ? .hawrami : .omniASR }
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
            } else {
                reset()
            }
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
            let found = commands.find(spec.title)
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
    var errorDescription: String? { "مۆدێلی دەنگ بار نەبوو." }
}

private actor LocalRecognizer {
    private var whisper: (url: URL, decoder: HawramiTranscriber)?
    private var streaming: StreamingTranscriber?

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
        if let whisper, whisper.url == url { return whisper.decoder }
        whisper = nil
        let variant: HawramiTranscriber.Model = model == .hawrami ? .hawrami : model == .kurmanji ? .kurmanji : .southern
        let decoder = try HawramiTranscriber(model: variant)
        whisper = (url, decoder)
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
    func live(_ blocks: AsyncStream<[Int16]>, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        let text = KurdishText.transcript(try await streamingDecoder().run(blocks) { partial in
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
        if whisper?.url != url { whisper = nil }
        switch model {
        case .soraniLive:
            return try streamingDecoder().transcribe(buffer)
        case .hawrami, .kurmanji, .southern:
            return try whisperDecoder(model, url: url).transcribe(buffer, isDraft: isDraft)
        case .automatic, .omniASR:
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--check-missing-model") {
                let empty = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: false)
                defer { try? FileManager.default.removeItem(at: empty) }
                return try OmniASRTranscriber.transcribe(buffer, folder: empty)
            }
#endif
            return try OmniASRTranscriber.transcribe(buffer)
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
