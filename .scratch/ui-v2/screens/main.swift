// Renders the app's real views (v5 deep teal since 2026-12-14, ios/EveryKurdishVoice/DesignA.swift) on the Mac, with the app's
// own Kurdish strings, in Sorani right to left and Kurmanji left to right. Run: .scratch/ui-v2/render-screens.sh
// The navigation bar and status bar are drawn here (UIKit can't render on the Mac); everything below them is the app's code.
import AppKit
import SwiftUI

let out = CommandLine.arguments[1]
let width = 440.0, height = 956.0

struct Lang { let code, locale: String; let rtl: Bool; let title, said, call, reminder, answer: String; let family: [String] }
let langs = [
    Lang(code: "ckb", locale: "ckb", rtl: true, title: "هەموو دەنگێکی کوردی",
         said: "سبەی کاتژمێر دە بیرم بخەرەوە دەرمانەکەم بخۆم", call: "پەیوەندی بە دایکم بکەم؟",
         reminder: "باشە، سبەی کاتژمێر ١٠ بیرت دەخەمەوە: دەرمان.", answer: "ئەمڕۆ دووشەممەیە، ١٤ی کانوونی یەکەم.",
         family: ["دایکم", "باوکم", "کوڕەکەم", "کچەکەم"]),
    Lang(code: "kmr", locale: "ku", rtl: false, title: "Hemû Dengê Kurdî",
         said: "Sibê saet deh bîne bîra min ku dermanê xwe bixwim", call: "Ez li dayika te bigerim?",
         reminder: "Baş e, ez ê sibê saet 10 bînim bîra te: derman.", answer: "Îro duşem e, 14ê Kanûna Pêşîn.",
         family: ["Dayika min", "Bavê min", "Kurê min", "Keça min"]),
]

/// Status bar and large-title bar, standing in for iOS's own: the app sets the bar to `Color.calmPanel`
/// (teal in light mode, the page in dark mode) with a dark colour scheme, so its title and buttons are white.
struct Chrome<Content: View>: View {
    let title: String?
    let inline: String?
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Text(verbatim: "9:41").font(.system(size: 17, weight: .semibold)); Spacer()
                    Image(systemName: "battery.100").font(.system(size: 17))
                }
                .environment(\.layoutDirection, .leftToRight).padding(.horizontal, 32).frame(height: 54)
                HStack {
                    if let inline { Text(verbatim: inline).font(.headline).frame(maxWidth: .infinity) }
                    Spacer()
                    Image(systemName: "gearshape").font(.system(size: 22))
                }
                .padding(.horizontal, 20).frame(height: 44)
                if let title {
                    Text.said(title, .largeTitle, .bold).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20).padding(.bottom, 12)
                }
            }
            .foregroundStyle(.white)
            .background(Color.calmPanel)
            content
        }
        .frame(width: width, height: height, alignment: .top)
        .background(Color.calmBackground)
    }
}

func people(_ l: Lang) -> [HomeContent<EmptyView>.Person] {
    l.family.enumerated().map { .init(id: "\($0.offset)", name: $0.element, photo: nil) }
}

func screen<Top: View>(_ l: Lang, title: Bool = true, family: Bool = true, last: Bool = true, bar: Text,
                       recording: Bool = false, footer: AnyView = AnyView(PrivacyLine()), @ViewBuilder top: () -> Top) -> some View {
    Chrome(title: title ? l.title : nil, inline: title ? nil : l.title) {
        VStack {  // the app wraps this in a ScrollView, which ImageRenderer can't draw
            HomeContent(showsFamily: family,
                        family: people(l).map { .init(id: $0.id, name: $0.name, photo: nil) },
                        hasHelp: true, canAskForFamily: false,
                        last: last ? (l.said, Date(timeIntervalSince1970: 1_797_000_000)) : nil,
                        call: { _ in }, help: {}, askForFamily: {}, openReminders: {}, openHistory: {}, top: top)
        }
        .frame(maxHeight: .infinity, alignment: .top).clipped()  // scrolls in the app
        RecordBar(recording: recording, level: { 0.6 }, title: bar, action: {}) { footer }.layoutPriority(1)
    }
}

@MainActor func save(_ view: some View, _ name: String, _ l: Lang, dark: Bool = false) {
    let renderer = ImageRenderer(content: view
        .environment(\.locale, Locale(identifier: l.locale))
        .environment(\.layoutDirection, l.rtl ? .rightToLeft : .leftToRight)
        .environment(\.colorScheme, dark ? .dark : .light)
        .environment(\.dynamicTypeSize, .xxLarge)  // "large text"
        .tint(Color.brand))
    renderer.scale = 2
    let image = NSBitmapImageRep(cgImage: renderer.cgImage!)
    let path = "\(out)/\(name)-\(l.code)\(dark ? "-dark" : "").png"
    try! image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    print("wrote \(path)")
}

MainActor.assumeIsolated {
    for l in langs {
        save(screen(l, bar: Text("Speak")) { EmptyView() }, "1-home", l)
        save(screen(l, bar: Text("Speak")) { EmptyView() }, "1-home", l, dark: true)
        for dark in [false, true] {
            save(screen(l, title: false, family: false, bar: Text("Stop"), recording: true, footer: AnyView(EmptyView())) {
                ListeningCard(elapsed: 7, level: { 0.7 }, preview: l.said, hint: nil)
            }, "2-listening", l, dark: dark)
        }
        for dark in [false, true] {
        save(screen(l, title: false, family: false, bar: Text("Say yes or no"),
                    footer: AnyView(Text("Say yes, بەڵێ or erê within 60 seconds.").kurdish(.body).secondaryText())) {
            CallQuestionCard(message: l.call, photoName: l.family[0], photo: nil, confirming: true, choices: [], answer: { _ in })
        }, "3-call", l, dark: dark)
        }
        save(screen(l, bar: Text("Speak")) {
            CalmMessageCard(icon: "bell.fill", tint: .gold, message: Text(verbatim: l.reminder)) {
                Button {} label: { Label("Read reply", systemImage: "speaker.wave.2.fill").kurdish(.title3) }
                    .buttonStyle(.bordered).controlSize(.large)
            }
        }, "4-reminder", l)
        save(screen(l, bar: Text("Speak")) {
            CalmMessageCard(icon: "bubble.left.fill", tint: .brand, message: Text(verbatim: l.answer)) { EmptyView() }
        }, "5-answer", l)
    }
}
