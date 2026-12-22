// Renders the app's real main screens (ios/EveryKurdishVoice/DesignA.swift) on the Mac, with the app's own Kurdish
// strings and made-up names, to compare with .scratch/ui-v3/round-2.png. Run: .scratch/ui-v2/render-screens.sh
// Only the clock and battery are drawn here.
import AppKit
import SwiftUI

// macOS ignores Dynamic Type, and ImageRenderer can't draw AppKit's scroll views and spinners. These stand-ins shadow SwiftUI's
// for the app's files compiled into this tool; the point sizes are iOS's own (Human Interface Guidelines, "Dynamic Type sizes").
nonisolated(unsafe) var textSize = DynamicTypeSize.large
func points(_ style: Font.TextStyle) -> CGFloat {
    guard textSize == .accessibility5 else { return KurdishType.baseSize(style) }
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
}
@propertyWrapper struct ScaledMetric {
    let wrappedValue: CGFloat
    init(wrappedValue: CGFloat, relativeTo style: Font.TextStyle) { self.wrappedValue = wrappedValue * points(style) / KurdishType.baseSize(style) }
}
/// Shows the top of what scrolls on the phone.
struct ScrollView<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        Color.clear.overlay(alignment: .top) { content.fixedSize(horizontal: false, vertical: true) }.clipped()
    }
}
struct ProgressView: View {
    var body: some View { Image(systemName: "progress.indicator").font(.system(size: 34)) }
}

struct Phone { let name: String; let width, height, top, bottom: CGFloat }
let phones = [Phone(name: "", width: 402, height: 874, top: 54, bottom: 30), Phone(name: "-small", width: 375, height: 667, top: 20, bottom: 0)]
nonisolated(unsafe) var phone = phones[0]
/// The steps from Settings: [folder] [button size] [text size, only the smaller ones].
let step = CommandLine.arguments.count > 2 ? Int(CommandLine.arguments[2])! : 0
let textStep = CommandLine.arguments.count > 3 ? Int(CommandLine.arguments[3])! : 0

struct Lang {
    let code, locale: String; let rtl: Bool
    let said, hint, call, answer, doneHeading, doneTitle, when, ask, error, time, undo, which, warning, rang, still: String
    let yesNo, family, parts: [String]
}
let langs = [
    Lang(code: "ckb", locale: "ckb", rtl: true, said: "بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم",
         hint: "تێنەگەیشتم چیت دەوێت. دەست لە «چی بڵێم؟» بدە.", call: "پەیوەندی بە دایکم بکەم؟", answer: "سەعات ١٠:١٠ی بەیانییە.",
         doneHeading: "باشە، لە بیرم دەبێت.", doneTitle: "دەرمانەکەم بخۆم", when: "سەعات ٥ی ئێوارە",
         ask: "بیرت دەخەمەوە: «دەرمانەکەم بخۆم»، ئەمڕۆ سەعات ٥ی ئێوارە. ڕاستە؟ بڵێ بەڵێ.",
         error: "Allow microphone access in Settings to record. You can still transcribe the sample.", time: "سەعات چەندە؟", undo: "پاشگەز بەرەوە",
         which: "بەیانی یان ئێوارە؟",
         warning: "ئاگاداربە: لەوانەیە بیرخستنەوەکان نەبینیت یان نەبیستیت. لە ڕێکخستنەکانی مۆبایلەکەت، پیشاندان و دەنگی ئاگادارکردنەوەکان بکەرەوە.",
         rang: "بیرخستنەوە: «دەرمانەکەم بخۆم»، ئەمڕۆ سەعات ٥ی ئێوارە", still: "بیرخستنەوەی پێشوو هێشتا ماوە: «دەرمانەکەم بخۆم»، سەعات ٥ی ئێوارە", yesNo: ["بەڵێ", "نەخێر"], family: ["دایکم", "باوکم", "کوڕەکەم", "کچەکەم"], parts: ["بەیانی", "ئێوارە"]),
    Lang(code: "kmr", locale: "kmr", rtl: false, said: "Bîne bîra min saet pênc derman bixwim",
         hint: "Min fêm nekir tu çi dixwazî. «Çi bêjim?» bitikîne.", call: "Telefonî Dayik bikim?", answer: "Saet 10:10 sibehê ye.",
         doneHeading: "Baş e, ez ê ji bîr nekim.", doneTitle: "Derman bixwim", when: "saet 5 êvarê",
         ask: "Ez ê bînim bîra te: «Derman bixwim», îro saet 5 êvarê. Rast e? Bêje erê.",
         error: "Allow microphone access in Settings to record. You can still transcribe the sample.", time: "Saet çend e?", undo: "Paşve vegerîne",
         which: "Sibehê an êvarê?",
         warning: "Hişyar be: dibe ku tu bîranînan nebînî an nebihîzî. Di mîhengên telefonê de, nîşandan û dengê agahdariyan veke.",
         rang: "Bîranîn: «Derman bixwim», îro saet 5 êvarê", still: "Bîranîna berê hîn heye: «Derman bixwim», saet 5 êvarê", yesNo: ["Erê", "Na"], family: ["Dayik", "Bav", "Kur", "Keç"], parts: ["Sibehê", "Êvarê"]),
]

/// The screen between the phone's own status bar and home indicator.
struct Chrome<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(verbatim: "10:10").font(.system(size: phone.top > 30 ? 17 : 12, weight: .semibold)); Spacer()
                Image(systemName: "battery.100").font(.system(size: phone.top > 30 ? 17 : 12))
            }
            .environment(\.layoutDirection, .leftToRight).padding(.horizontal, phone.top > 30 ? 34 : 8).frame(height: phone.top)
            .foregroundStyle(Color.ink)
            content
            Color.clear.frame(height: phone.bottom)
        }
        .frame(width: phone.width, height: phone.height)
        .background(Color.calmBackground)
    }
}

func faces(_ l: Lang) -> [FamilyFace] { l.family.enumerated().map { .init(id: "\($0.offset)", name: $0.element, photo: nil) } }

@MainActor func save(_ name: String, _ l: Lang, dark: Bool = false, _ view: () -> some View) {
    let renderer = ImageRenderer(content: Chrome { view() }
        .environment(\.locale, Locale(identifier: l.locale))
        .environment(\.layoutDirection, l.rtl ? .rightToLeft : .leftToRight)
        .environment(\.colorScheme, dark ? .dark : .light)
        .environment(\.dynamicTypeSize, textSize)
        .environment(\.buttonScale, ButtonSize.scale(step))
        .environment(\.textScale, TextSize.scale(textStep))
        .tint(Color.brand))
    renderer.scale = 2
    let image = NSBitmapImageRep(cgImage: renderer.cgImage!)
    let path = "\(CommandLine.arguments[1])/\(name)-\(l.code)\(phone.name)\(textSize == .accessibility5 ? "-largest" : "")\(dark ? "-dark" : "").png"
    try! image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

/// Light, dark, largest text, a small iPhone, and both of the last two together.
@MainActor func all(_ name: String, _ l: Lang, home: Bool = false, @ViewBuilder _ middle: () -> some View, @ViewBuilder bottom: () -> some View) {
    for (size, dark, model) in [(DynamicTypeSize.large, false, 0), (.large, true, 0), (.accessibility5, false, 0), (.large, false, 1), (.accessibility5, false, 1)] {
        textSize = size
        phone = phones[model]
        save(name, l, dark: dark) { ScreenFrame(isHome: home, help: {}, corner: {}) { middle() } bottom: { bottom() } }
    }
}

MainActor.assumeIsolated {
    for l in langs {
        let said = SaidCard(text: l.said) {}
        func home(_ next: (title: String, when: String)?, _ family: [FamilyFace], ask: Bool = false, wake: Bool = false) -> HomeScreen {
            HomeScreen(next: next, family: family, canAskForFamily: ask, stopListening: wake ? {} : nil, call: { _ in }, askForFamily: {}, openFamily: {}, openReminders: {}, openHistory: {})
        }
        all("1-home", l, home: true) { home((l.doneTitle, l.when), faces(l)) } bottom: { MainButton(kind: .speak, title: "Speak"); WhatCanISayButton {} }
        all("1b-home-no-reminder", l, home: true) { home(nil, faces(l)) } bottom: { MainButton(kind: .speak, title: "Speak"); WhatCanISayButton {} }
        all("1c-home-no-family", l, home: true) { home(nil, [], ask: true, wake: true) } bottom: { MainButton(kind: .speak, title: "Speak"); WhatCanISayButton {} }
        all("2-listening", l) { WordsScreen(level: { 0.5 }, words: l.said) } bottom: {
            MainButton(kind: .stop, title: "Stop"); SecondHint(title: "It stops by itself when you finish.")
        }
        all("2b-writing", l) { WordsScreen(level: nil, words: l.said) } bottom: {
            MainButton(kind: .busy, title: "Writing it down…"); SecondHint(title: "")
        }
        func text(more: Bool) -> some View {
            TextScreen(text: AttributedString(l.said), length: l.said.count, direction: l.rtl ? .rightToLeft : .leftToRight, listen: {}, edit: {}, showMore: .constant(more)) {
                OptionRow(icon: "doc.on.doc", title: Text("Copy").big(25)) {}
                OptionLabel(icon: "square.and.arrow.up", title: Text("Share").big(25))
                OptionRow(icon: "doc.text", title: Text("Original").big(25)) {}
            }
        }
        all("3-text", l) { text(more: false) } bottom: {
            MainButton(kind: .confirm, title: "This is correct"); SecondButton(title: Text("Speak again"), icon: "mic.fill", boxed: true) {}
        }
        all("3b-text-more", l) { text(more: true) } bottom: {
            MainButton(kind: .confirm, title: "This is correct"); SecondButton(title: Text("Speak again"), icon: "mic.fill", boxed: true) {}
        }
        all("4-call", l) { QuestionScreen(message: l.call, face: faces(l)[0], listen: {}) } bottom: {
            YesNoButtons(answers: l.yesNo, calls: true) { _ in }; SecondButton(title: Text("Say yes or no"), icon: "mic.fill") {}
        }
        all("4b-question", l) { QuestionScreen(message: l.ask, listen: {}) } bottom: {
            YesNoButtons(answers: l.yesNo, calls: false) { _ in }; SecondButton(title: Text("Say yes or no"), icon: "mic.fill") {}
        }
        all("4c-choice", l) { MessageScreen(message: l.which, listen: {}) { ForEach(l.parts, id: \.self) { OptionRow(title: Text.big($0, 27)) {} } } } bottom: {
            MainButton(kind: .speak, title: "Speak"); SecondHint(title: "Say your reply")
        }
        all("5-done", l) {
            DoneScreen(done: DoneText("\(l.doneHeading) «\(l.doneTitle)»، \(l.when)", headings: [l.doneHeading])!, listen: {}, said: said)
        } bottom: {
            MainButton(kind: .speak, title: "Speak"); SecondButton(title: Text(verbatim: l.undo), icon: "arrow.uturn.backward", boxed: true) {}
        }
        func settings() -> some View { SecondButton(title: Text("Open Settings"), icon: "gearshape.fill", boxed: true) {} }
        all("5c-done-warning", l) {
            DoneScreen(done: DoneText("\(l.doneHeading) «\(l.doneTitle)»، \(l.when) \(l.warning)", headings: [l.doneHeading], notes: [l.warning])!, listen: {}, said: said)
        } bottom: {
            MainButton(kind: .speak, title: "Speak"); settings()
        }
        all("5d-warning", l) { MessageScreen(message: l.warning, listen: {}) { EmptyView() } } bottom: { MainButton(kind: .speak, title: "Speak"); settings() }
        all("5e-reminder-tapped", l) { MessageScreen(message: l.rang, listen: {}, note: l.answer) { EmptyView() } } bottom: { MainButton(kind: .speak, title: "Speak"); WhatCanISayButton {} }
        all("5f-corrected-question", l) { QuestionScreen(message: l.ask, listen: {}, note: l.still) } bottom: {
            YesNoButtons(answers: l.yesNo, calls: false) { _ in }; SecondButton(title: Text("Say yes or no"), icon: "mic.fill") {}
        }
        all("5g-corrected-done", l) {
            DoneScreen(done: DoneText("\(l.doneHeading) «\(l.doneTitle)»، \(l.when)", headings: [l.doneHeading])!, listen: {}, note: l.still, removeFirst: {}, said: said)
        } bottom: {
            MainButton(kind: .speak, title: "Speak"); SecondButton(title: Text(verbatim: l.undo), icon: "arrow.uturn.backward", boxed: true) {}
        }
        all("5b-answer", l) { MessageScreen(message: l.answer, listen: {}, said: said) { EmptyView() } } bottom: { MainButton(kind: .speak, title: "Speak"); WhatCanISayButton {} }
        all("6-not-understood", l) {
            MessageScreen(message: l.hint, listen: {}, said: said) {
                OptionRow(icon: "phone.fill", title: Text("Call").big(27)) {}
                OptionRow(icon: "bell.fill", title: Text("New reminder").big(27)) {}
                OptionRow(icon: "clock", title: Text.big(l.time, 27)) {}
            }
        } bottom: { MainButton(kind: .speak, title: "Speak again"); WhatCanISayButton {} }
        all("7-error", l) {
            MessageScreen(message: l.error, isKey: true, listen: nil) { OptionRow(icon: "mic.slash.fill", title: Text("Open Settings").big(27)) {} }
        } bottom: { MainButton(kind: .speak, title: "Speak again"); WhatCanISayButton {} }
    }
    print("wrote \(CommandLine.arguments[1])")
}
