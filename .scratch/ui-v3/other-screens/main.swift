// Draws the app's other screens with made-up family, reminders and notes. Run: .scratch/ui-v3/render-other-screens.sh
import ActivityKit
import SwiftUI
import UIKit
import UserNotifications

let out = CommandLine.arguments[1]
let only = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : ""

// Never the real family book, history or contacts of the person whose Mac this is.
guard URL.applicationSupportDirectory.path.contains("/T/") || URL.applicationSupportDirectory.path.contains("/tmp") else {
    print("render: not in a folder of its own: \(URL.applicationSupportDirectory.path)"); exit(1)
}

// The Mac ignores Dynamic Type. These stand-ins shadow SwiftUI's in the app's files, with iOS's own sizes (as in .scratch/ui-v2/screens).
nonisolated(unsafe) var largest = false
func points(_ style: Font.TextStyle) -> CGFloat {
    guard largest else { return KurdishType.baseSize(style) }
    return switch style {
    case .largeTitle: 60
    case .title: 58
    case .title2: 56
    case .title3: 55
    case .headline, .body: 53
    default: 49
    }
}
extension Font {
    static func system(_ style: Font.TextStyle, weight: Font.Weight) -> Font { .system(size: points(style), weight: weight) }
    static var title: Font { .system(size: points(.title)) }
    static var title2: Font { .system(size: points(.title2)) }
    static var title3: Font { .system(size: points(.title3)) }
}
@propertyWrapper struct ScaledMetric {
    let wrappedValue: CGFloat
    init(wrappedValue: CGFloat, relativeTo style: Font.TextStyle) { self.wrappedValue = wrappedValue * points(style) / KurdishType.baseSize(style) }
}

struct Look { let name, language: String; let dark: Bool; let size: DynamicTypeSize; let uiSize: UIContentSizeCategory }
let looks = [
    Look(name: "ckb", language: "ckb", dark: false, size: .large, uiSize: .large),
    Look(name: "ckb-dark", language: "ckb", dark: true, size: .large, uiSize: .large),
    Look(name: "ckb-largest", language: "ckb", dark: false, size: .accessibility5, uiSize: .accessibilityExtraExtraExtraLarge),
    Look(name: "kmr", language: "kmr", dark: false, size: .large, uiSize: .large),
]

@MainActor func fakeReminders(_ items: [Reminder]) -> Reminders {
    let requests = items.map { item in
        let content = UNMutableNotificationContent()
        content.userInfo = ["reminder": try! JSONEncoder().encode(item)]
        return UNNotificationRequest(identifier: item.id.uuidString, content: content, trigger: item.trigger)
    }
    return Reminders(notifications: .init(allow: { true }, pending: { requests }, add: { _ in }, remove: { _ in }, removeShown: {}), unlocked: { true })
}

@MainActor struct Shots {
    let kurmanji: Bool
    func w(_ sorani: String, _ latin: String) -> String { kurmanji ? latin : sorani }

    func lockScreen(heard: Bool) -> some View {
        var state = ListeningActivity.ContentState(); state.heard = heard
        return ListeningCard(state: state, language: kurmanji ? "ku" : "ckb").background(ListeningCard.teal, in: RoundedRectangle(cornerRadius: 24)).padding(10)
    }

    /// Name, height (0: a phone; larger: the whole scrolled page), the screen.
    func all() -> [(String, CGFloat, AnyView)] {
        let calling = AppObjects.calling, dictation = AppObjects.dictation
        let people = [Person(name: w("شیرین ئەحمەد", "Şîrîn Ehmed"), phone: "0750 000 0001"), Person(name: w("ئازاد عەلی", "Azad Elî"), phone: "0750 000 0002"),
                      Person(name: w("هێمن کەریم", "Hêmin Kerîm"), phone: "0750 000 0003"), Person(name: w("نەسرین عومەر", "Nesrîn Omer"), phone: "0750 000 0004")]
        calling.loadContacts = { people }
        _ = calling.save(FamilyBook(roles: [.mother: [people[0]], .father: [people[1]], .son: [people[2]]], emergency: people[2], gender: .female))
        let store = CommandStore(file: .applicationSupportDirectory.appending(path: "commands.json"))
        _ = store.load()
        _ = store.change {
            $0.birthYear = 1950
            $0.pressure = [.init(text: "120/80", date: .now.addingTimeInterval(-7200))]
            $0.sugar = [.init(text: "110", date: .now.addingTimeInterval(-9000))]
            $0.medicine = [.now.addingTimeInterval(-3600)]
            $0.water = [.now.addingTimeInterval(-600)]
        }
        let history = History(file: URL.temporaryDirectory.appending(path: "history-\(UUID()).json"))
        for (text, action) in [(w("سوپاس، من باشم", "Spas, ez baş im"), HistoryEntry.Action.none), (w("سەعات چەندە", "Saet çend e"), .answer),
                               (w("پەیوەندی بە دایکم بکە", "Telefonî dayika min bike"), .call),
                               (w("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم", "Bîne bîra min saet pênc derman bixwim"), .reminder)] {
            history.record(text: text, action: action, date: .now.addingTimeInterval(-4000))
        }
        let empty = History(file: URL.temporaryDirectory.appending(path: "history-\(UUID()).json"))
        let items = [Reminder(title: w("دەرمانەکەم بخۆم", "Derman bixwim"), date: .now.addingTimeInterval(5000), frequency: .daily),
                     Reminder(title: w("بچم بۆ لای دکتۆر", "Biçim cem doktor"), date: .now.addingTimeInterval(90_000))]
        let reminders = fakeReminders(items), none = fakeReminders([])
        let faces = [w("دایکم", "Dayik"), w("باوکم", "Bav"), w("کوڕەکەم", "Kur"), w("کچەکەم", "Keç")].enumerated().map { FamilyFace(id: "\($0.offset)", name: $0.element, photo: nil) }
        func setup(_ first: Bool) -> some View { SetupView(dictation: dictation, reminders: none, firstLaunch: first, afterSettings: .constant(nil)) }
        let numbers = w("ژمارەی فریاکەوتن: ١١٢\nهێمن کەریم: ٠٧٥٠٠٠٠٠٠٠٣", "Hejmara lezgîn: 112\nHêmin Kerîm: 07500000003")
        return [
            ("01-first-run", 0, AnyView(setup(true))),
            ("01b-first-run-all", 1500, AnyView(setup(true))),
            ("02-settings", 0, AnyView(setup(false))),
            ("02b-settings-all", 3000, AnyView(setup(false))),
            ("03-family-setup", 0, AnyView(NavigationStack { FamilySetupView(calling: calling) })),
            ("03b-family-setup-all", 2300, AnyView(NavigationStack { FamilySetupView(calling: calling) })),
            ("04-contact-picker", 0, AnyView(ContactPicker(calling: calling) { _ in })),
            ("05-all-family", 0, AnyView(FamilyScreen(family: faces, calling: calling, goHome: {}, call: { _ in }))),
            ("05b-no-family", 0, AnyView(FamilyScreen(family: [], calling: calling, goHome: {}, call: { _ in }))),
            ("05c-home-no-family", 0, AnyView(ScreenFrame(isHome: true, help: {}, corner: {}) {
                HomeScreen(next: nil, family: [], canAskForFamily: true, stopListening: nil, call: { _ in }, askForFamily: {}, openFamily: {}, openReminders: {}, openHistory: {})
            } bottom: { MainButton(kind: .speak, title: "Speak"); WhatCanISayButton {} })),
            ("06-reminders", 0, AnyView(ReminderList(reminders: reminders))),
            ("06b-no-reminders", 0, AnyView(ReminderList(reminders: none))),
            ("07-reminder-new", 0, AnyView(ReminderEditor(reminders: none, item: Reminder()))),
            ("07b-reminder-edit", 0, AnyView(ReminderEditor(reminders: none, item: items[0]))),
            ("08-history", 0, AnyView(HistoryList(history: history, goHome: {}))),
            ("08b-no-history", 0, AnyView(HistoryList(history: empty, goHome: {}))),
            ("09-health-notes", 0, AnyView(NavigationStack { HealthNotes(commands: AppObjects.commands) })),
            ("10-action-button", 0, AnyView(NavigationStack { ActionButtonGuide() })),
            ("11-camera", 0, AnyView(CommandCamera(use: .photo))),
            ("11b-magnifier", 0, AnyView(CommandCamera(use: .magnify))),
            ("12-number-pad", 0, AnyView(DialPadScreen())),
            ("14-lock-screen", 200, AnyView(lockScreen(heard: false))),
            ("14b-lock-screen-understood", 200, AnyView(lockScreen(heard: true))),
            ("13-emergency-numbers", 0, AnyView(ScreenFrame(isHome: false, help: {}, corner: {}) { MessageScreen(message: numbers, listen: nil) { EmptyView() } }
                bottom: { MainButton(kind: .speak, title: "Speak"); WhatCanISayButton {} })),
        ]
    }
}

final class Delegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = RenderWindow.self
        return configuration
    }
}

final class RenderWindow: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        self.window = window
        Task { await draw(in: window); exit(0) }
    }

    func draw(in window: UIWindow) async {
        // Set by the caller: STEP=3 draws the largest buttons, SMALL=1 an iPhone SE.
        let small = ProcessInfo.processInfo.environment["SMALL"] != nil
        UserDefaults.standard.set(Int(ProcessInfo.processInfo.environment["STEP"] ?? "0")!, forKey: ButtonSize.key)
        UserDefaults.standard.set(Int(ProcessInfo.processInfo.environment["TEXT"] ?? "0")!, forKey: TextSizeStep.key)
        let root = window.rootViewController!
        for look in looks where InterfaceLanguage.bundleCode(look.language) == Locale.preferredLanguages[0].prefix { $0 != "-" } {
            UserDefaults.standard.set(look.language, forKey: "interfaceLanguage")
            largest = look.size == .accessibility5
            EveryKurdishVoiceApp.applyInterfaceLanguage(look.language)
            let right = InterfaceLanguage.isRightToLeft(look.language)
            var settings = LanguageSettings()
            settings.choose(KurdishVariety.allCases.first { $0.code == look.language }!)
            for (name, tall, view) in Shots(kurmanji: look.language == "kmr").all() where only.isEmpty || name.contains(only) {
                let height = tall == 0 ? 874 : look.size == .accessibility5 ? tall * 2.6 : tall
                let host = UIHostingController(rootView: view
                    .environment(\.locale, Locale(identifier: InterfaceLanguage.bundleCode(look.language)))
                    .environment(\.layoutDirection, right ? .rightToLeft : .leftToRight)
                    .environment(\.colorScheme, look.dark ? .dark : .light)
                    .dynamicTypeSize(look.size)
                    .highContrast(false)
                    .modifier(ButtonSizeStep())
                    .modifier(TextSizeStep()))
                host.overrideUserInterfaceStyle = look.dark ? .dark : .light
                host.traitOverrides.preferredContentSizeCategory = look.uiSize
                host.traitOverrides.horizontalSizeClass = .compact
                host.traitOverrides.userInterfaceIdiom = .phone
                host.traitOverrides.layoutDirection = right ? .rightToLeft : .leftToRight
                host.view.semanticContentAttribute = right ? .forceRightToLeft : .forceLeftToRight
                root.addChild(host)
                // An iPhone 17 Pro without its status bar and home indicator.
                host.view.frame = CGRect(x: 0, y: 0, width: small ? 375 : 402, height: tall == 0 ? (small ? 647 : 790) : height)
                root.view.addSubview(host.view)
                host.didMove(toParent: root)
                try? await Task.sleep(for: .milliseconds(700))
                let format = UIGraphicsImageRendererFormat(); format.scale = 2
                let image = UIGraphicsImageRenderer(bounds: host.view.bounds, format: format).image { _ in
                    host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
                }
                try! image.pngData()!.write(to: URL(fileURLWithPath: "\(out)/\(name)-\(look.name).png"))
                host.willMove(toParent: nil); host.view.removeFromSuperview(); host.removeFromParent()
            }
        }
        print("wrote \(out)")
    }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(Delegate.self))
