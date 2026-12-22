import AudioToolbox
import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit  // the Mac renders the real screens for review (.scratch/ui-v2/render-screens.sh)
#endif

/// Calm teal on a warm page, red only for Help and gold only for Stop: `.scratch/ui-v3/round-2.png`, chosen by the owner on 2026-12-22.
/// Every text colour is measured against its background (WCAG AA) in `.scratch/ui-v2/check/`.
enum Palette {
    // Light
    static let lightBackground: UInt32 = 0xF7F4EE, lightCard: UInt32 = 0xFFFFFF
    static let lightInk: UInt32 = 0x15201E, lightInk2: UInt32 = 0x4A5653, lightInk2High: UInt32 = 0x34413F
    static let lightBrand: UInt32 = 0x0F5E59, lightBrandHigh: UInt32 = 0x0A4541
    static let lightToneTeal: UInt32 = 0xD3E3DF, lightToneWarm: UInt32 = 0xE9DCC6
    static let lightBars: UInt32 = 0xA06F12
    // Dark
    static let darkBackground: UInt32 = 0x0B1716, darkCard: UInt32 = 0x17302D
    static let darkInk: UInt32 = 0xF3F7F6, darkInk2: UInt32 = 0xB9CBC8, darkInk2High: UInt32 = 0xD6E6E4
    /// Links and icons. Filled buttons with white text use `brandFill`.
    static let darkBrand: UInt32 = 0xA5DDD6
    /// The big button, with dark words on it.
    static let darkMain: UInt32 = 0x8FD3CA, darkOnMain: UInt32 = 0x08211F
    static let darkToneTeal: UInt32 = 0x24504B, darkToneWarm: UInt32 = 0x4D4230
    // Either mode
    static let helpRed: UInt32 = 0xC4281C
    /// Words and symbols that delete, on the dark card and page (the fixed red is too dark there).
    static let darkRed: UInt32 = 0xFF9A90
    static let gold: UInt32 = 0xE3B661
    static let callGreen: UInt32 = 0x1B7237
    /// The call icon in dark mode (the fixed green is too dark on the dark card).
    static let darkGreen: UInt32 = 0x3DBE6A
    static let white: UInt32 = 0xFFFFFF

    /// WCAG 2 contrast ratio between two sRGB colours, 1 to 21.
    static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ v: UInt32) -> Double {
            func channel(_ c: UInt32) -> Double {
                let x = Double(c) / 255
                return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(v >> 16 & 0xFF) + 0.7152 * channel(v >> 8 & 0xFF) + 0.0722 * channel(v & 0xFF)
        }
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// Every text or symbol colour on the background it is drawn on. 4.5 for text, 3 for symbols.
    static let pairs: [(name: String, fg: UInt32, bg: UInt32, min: Double)] = [
        ("light text on page", lightInk, lightBackground, 4.5),
        ("light text on card", lightInk, lightCard, 4.5),
        ("light grey text on page", lightInk2, lightBackground, 4.5),
        ("light grey text on card", lightInk2, lightCard, 4.5),
        ("light high-contrast grey on page", lightInk2High, lightBackground, 7),
        ("light teal text on page", lightBrand, lightBackground, 4.5),
        ("light teal text on card", lightBrand, lightCard, 4.5),
        ("light high-contrast teal on card", lightBrandHigh, lightCard, 7),
        ("light initial on teal tone", lightBrand, lightToneTeal, 4.5),
        ("light initial on warm tone", lightBrand, lightToneWarm, 4.5),
        ("light bars on page", lightBars, lightBackground, 3),
        ("light green call icon on card", callGreen, lightCard, 3),
        ("dark text on page", darkInk, darkBackground, 4.5),
        ("dark text on card", darkInk, darkCard, 4.5),
        ("dark grey text on page", darkInk2, darkBackground, 4.5),
        ("dark grey text on card", darkInk2, darkCard, 4.5),
        ("dark high-contrast grey on card", darkInk2High, darkCard, 7),
        ("dark teal text on page", darkBrand, darkBackground, 4.5),
        ("dark teal text on card", darkBrand, darkCard, 4.5),
        ("dark initial on teal tone", darkBrand, darkToneTeal, 4.5),
        ("dark initial on warm tone", darkBrand, darkToneWarm, 4.5),
        ("dark bars on page", gold, darkBackground, 3),
        ("dark green call icon on card", darkGreen, darkCard, 3),
        ("Speak, light", white, lightBrand, 4.5),
        ("Speak, dark", darkOnMain, darkMain, 4.5),
        ("Stop", lightInk, gold, 4.5),
        ("Help", white, helpRed, 4.5),
        ("light delete on card", helpRed, lightCard, 4.5),
        ("light delete on page", helpRed, lightBackground, 4.5),
        ("dark delete on card", darkRed, darkCard, 4.5),
        ("dark delete on page", darkRed, darkBackground, 4.5),
        ("light warning sign on card", lightBars, lightCard, 3),
        ("dark warning sign on card", gold, darkCard, 3),
        ("Yes", white, callGreen, 4.5),
    ]
}

extension Color {
    /// The brand tint: buttons, links, switches, selected rows.
    static let brand = dynamic(light: Palette.lightBrand, dark: Palette.darkBrand,
                               lightHigh: Palette.lightBrandHigh, darkHigh: Palette.darkBrand)
    /// The in-app high-contrast switch's tint.
    static let brandStrong = dynamic(light: Palette.lightBrandHigh, dark: Palette.darkBrand,
                                     lightHigh: Palette.lightBrandHigh, darkHigh: Palette.darkBrand)
    /// Grey hint text, AA on both background and card.
    static let ink2 = dynamic(light: Palette.lightInk2, dark: Palette.darkInk2,
                              lightHigh: Palette.lightInk2High, darkHigh: Palette.darkInk2High)
    static let ink2Strong = dynamic(light: Palette.lightInk2High, dark: Palette.darkInk2High,
                                    lightHigh: Palette.lightInk2High, darkHigh: Palette.darkInk2High)
    static let callGreen = fixed(Palette.callGreen)
    /// A call in History: green that reads on the card in both modes.
    static let callIcon = dynamic(light: Palette.callGreen, dark: Palette.darkGreen, lightHigh: Palette.callGreen, darkHigh: Palette.darkGreen)
    /// Filled buttons with white words: one fill in both modes (7.6:1).
    static let brandFill = fixed(Palette.lightBrand)
    static let helpFill = fixed(Palette.helpRed)
    static let deleteRed = kurdish(light: Palette.helpRed, dark: Palette.darkRed)
    static let stopGold = fixed(Palette.gold)
    static let onGold = fixed(Palette.lightInk)
    static let ink = kurdish(light: Palette.lightInk, dark: Palette.darkInk)
    static let mainFill = kurdish(light: Palette.lightBrand, dark: Palette.darkMain)
    static let onMain = kurdish(light: Palette.white, dark: Palette.darkOnMain)
    static let toneTeal = kurdish(light: Palette.lightToneTeal, dark: Palette.darkToneTeal)
    static let toneWarm = kurdish(light: Palette.lightToneWarm, dark: Palette.darkToneWarm)
    static let bars = kurdish(light: Palette.lightBars, dark: Palette.gold)

    static func fixed(_ v: UInt32) -> Color {
        Color(red: Double(v >> 16 & 0xFF) / 255, green: Double(v >> 8 & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

extension Color {
    /// A light/dark pair, for backgrounds.
    static func kurdish(light: UInt32, dark: UInt32) -> Color {
        dynamic(light: light, dark: dark, lightHigh: light, darkHigh: dark)
    }

    static func dynamic(light: UInt32, dark: UInt32, lightHigh: UInt32, darkHigh: UInt32) -> Color {
        func rgb(_ v: UInt32) -> (CGFloat, CGFloat, CGFloat) {
            (CGFloat(v >> 16 & 0xFF) / 255, CGFloat(v >> 8 & 0xFF) / 255, CGFloat(v & 0xFF) / 255)
        }
#if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            let high = traits.accessibilityContrast == .high
            let (r, g, b) = rgb(traits.userInterfaceStyle == .dark ? (high ? darkHigh : dark) : (high ? lightHigh : light))
            return UIColor(red: r, green: g, blue: b, alpha: 1)
        })
#else
        return Color(nsColor: NSColor(name: nil) { appearance in
            let (r, g, b) = rgb(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
            return NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        })
#endif
    }
}

/// Appearance chosen in Settings: follow the iPhone, or always light or dark.
enum Appearance: String, CaseIterable {
    case system, light, dark
    var scheme: ColorScheme? { self == .light ? .light : self == .dark ? .dark : nil }
}

private struct HighContrastLook: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on {
            // Grey text turns black (white in dark mode), all text bold, and the tint darkens: like
            // the system's Increase Contrast and Bold Text, for people who never open those settings.
            content
                .environment(\.strongContrast, true)
                .environment(\.legibilityWeight, .bold)
                .tint(.brandStrong)
        } else {
            // The system settings already apply: Bold Text sets legibilityWeight and
            // Increase Contrast picks the asset's high-contrast colours.
            content.tint(.brand)
        }
    }
}

private struct StrongContrastKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    var strongContrast: Bool {
        get { self[StrongContrastKey.self] }
        set { self[StrongContrastKey.self] = newValue }
    }
}

private struct SecondaryText: ViewModifier {
    @Environment(\.strongContrast) private var strong
    func body(content: Content) -> some View { content.foregroundStyle(strong ? Color.ink2Strong : Color.ink2) }
}

extension View {
    func highContrast(_ on: Bool) -> some View { modifier(HighContrastLook(on: on)) }
    /// Grey hint text, shown in full colour when the in-app high-contrast switch is on.
    func secondaryText() -> some View { modifier(SecondaryText()) }
}

/// Short system sounds when listening starts and stops: no audio files, and they follow the ring/silent switch.
enum Chime {
    /// Plays the start sound, then calls `then`, so the sound is not cut off by, or recorded into, the microphone.
    /// A second tap while the sound plays is ignored, so a double tap starts listening once.
    @MainActor static func start(then: @escaping () -> Void) {
        guard waiting == nil else { return }
        let id = UUID()
        waiting = id
        play {
            DispatchQueue.main.async {
                guard waiting == id else { return }
                waiting = nil
                then()
            }
        }
    }

    /// Help, Home or an answer while the sound plays: `then` never runs, so no recording wipes the newer question.
    @MainActor static func cancel() { waiting = nil }

    @MainActor private static var waiting: UUID?
    /// The start sound. The Mac tests replace it.
    @MainActor static var play: (@escaping @Sendable () -> Void) -> Void = { AudioServicesPlaySystemSoundWithCompletion(1113, $0) }

    static func stop() { AudioServicesPlaySystemSound(1114) }
}

/// Smooths the microphone level: rises fast and falls slowly, so the bars do not flicker between syllables.
final class LevelSmoother {
    private var value = 0.0
    func next(_ input: Double) -> Double {
        let target = min(1, max(0, input) * 1.6)
        value += (target - value) * (target > value ? 0.5 : 0.12)
        return value
    }
}
