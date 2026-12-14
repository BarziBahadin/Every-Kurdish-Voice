import AudioToolbox
import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit  // the Mac renders the real screens for review (.scratch/ui-v2/render-screens.sh)
#endif

/// Deep teal with a warm gold accent, chosen by the owner on 2026-12-14 (v5 "deep teal"; indigo was picked first, then swapped).
/// Every text colour is measured against its background (WCAG AA) in `.scratch/ui-v2/check/`.
enum Palette {
    // Light
    static let lightBackground: UInt32 = 0xF2F6F5, lightCard: UInt32 = 0xFFFFFF
    static let lightInk: UInt32 = 0x111114, lightInk2: UInt32 = 0x52615F, lightInk2High: UInt32 = 0x34413F
    static let lightBrand: UInt32 = 0x0F5E59, lightBrandHigh: UInt32 = 0x0A4541
    static let lightGold: UInt32 = 0x8A6312, lightGoldHigh: UInt32 = 0x6E4E0A
    static let lightRed: UInt32 = 0xC4281C
    /// The header panel's second line on the teal panel.
    static let panelInk2: UInt32 = 0xC6E2DF
    // Dark
    static let darkBackground: UInt32 = 0x061A19, darkCard: UInt32 = 0x0C2826
    static let darkInk: UInt32 = 0xFFFFFF, darkInk2: UInt32 = 0xAFC8C5, darkInk2High: UInt32 = 0xD6E6E4
    /// Light enough to read on the dark card (filled buttons use `brandFill`).
    static let darkBrand: UInt32 = 0x31A196
    static let darkGold: UInt32 = 0xE3B661, darkGoldHigh: UInt32 = 0xF0CB85
    static let darkRed: UInt32 = 0xFF6961
    // Either mode
    /// The orb: deep teal with a gold mic, the same in light and dark.
    static let orbTop: UInt32 = 0x14665F, orbDeep: UInt32 = 0x082C2B, orbGold: UInt32 = 0xE3B661
    static let callGreen: UInt32 = 0x1E7B3A
    /// The call icon in dark mode (the fixed green is too dark on the dark card).
    static let darkGreen: UInt32 = 0x3DBE6A
    static let white: UInt32 = 0xFFFFFF

    /// `fg` drawn at `alpha` over `bg`, as the eye sees it (for tinted squares behind icons).
    static func blend(_ fg: UInt32, over bg: UInt32, _ alpha: Double) -> UInt32 {
        func mix(_ shift: UInt32) -> UInt32 {
            let f = Double(fg >> shift & 0xFF), b = Double(bg >> shift & 0xFF)
            return UInt32((f * alpha + b * (1 - alpha)).rounded()) << shift
        }
        return mix(16) | mix(8) | mix(0)
    }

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

    /// Every text or symbol colour on the background it is drawn on. 4.5 for text, 3 for large bold text and symbols.
    static let pairs: [(name: String, fg: UInt32, bg: UInt32, min: Double)] = [
        ("light text on background", lightInk, lightBackground, 4.5),
        ("light text on card", lightInk, lightCard, 4.5),
        ("light grey text on background", lightInk2, lightBackground, 4.5),
        ("light grey text on card", lightInk2, lightCard, 4.5),
        ("light high-contrast grey on background", lightInk2High, lightBackground, 7),
        ("light teal text on card", lightBrand, lightCard, 4.5),
        ("light teal text on background", lightBrand, lightBackground, 4.5),
        ("light gold text on card", lightGold, lightCard, 4.5),
        ("light gold text on background", lightGold, lightBackground, 4.5),
        ("light high-contrast gold on card", lightGoldHigh, lightCard, 7),
        ("light high-contrast teal on card", lightBrandHigh, lightCard, 7),
        ("white on the teal panel and buttons", white, lightBrand, 4.5),
        ("panel second line on teal", panelInk2, lightBrand, 4.5),
        ("light red Help label on background", lightRed, lightBackground, 4.5),
        ("white SOS on the Help circle", white, lightRed, 3),
        ("light teal icon on its tinted square", lightBrand, blend(lightBrand, over: lightCard, 0.14), 3),
        ("light gold icon on its tinted square", lightGold, blend(lightGold, over: lightCard, 0.14), 3),
        ("light grey icon on its tinted square", lightInk2, blend(lightInk2, over: lightCard, 0.14), 3),
        ("light green call icon on its tinted square", callGreen, blend(callGreen, over: lightCard, 0.14), 3),
        ("dark text on background", darkInk, darkBackground, 4.5),
        ("dark text on card", darkInk, darkCard, 4.5),
        ("dark grey text on background", darkInk2, darkBackground, 4.5),
        ("dark grey text on card", darkInk2, darkCard, 4.5),
        ("dark high-contrast grey on card", darkInk2High, darkCard, 7),
        ("dark teal text on card", darkBrand, darkCard, 4.5),
        ("dark teal text on background", darkBrand, darkBackground, 4.5),
        ("white on filled buttons (both modes)", white, lightBrand, 4.5),
        ("dark gold text on card", darkGold, darkCard, 4.5),
        ("dark gold text on background", darkGold, darkBackground, 4.5),
        ("dark high-contrast gold on card", darkGoldHigh, darkCard, 7),
        ("dark red Help label on background", darkRed, darkBackground, 4.5),
        ("dark teal icon on its tinted square", darkBrand, blend(darkBrand, over: darkCard, 0.14), 3),
        ("dark gold icon on its tinted square", darkGold, blend(darkGold, over: darkCard, 0.14), 3),
        ("dark grey icon on its tinted square", darkInk2, blend(darkInk2, over: darkCard, 0.14), 3),
        ("dark green call icon on its tinted square", darkGreen, blend(darkGreen, over: darkCard, 0.14), 3),
        ("gold mic and stop on the orb", orbGold, orbDeep, 3),
        ("gold mic on the orb's light edge", orbGold, orbTop, 3),
        ("white on the green call button", white, callGreen, 3),
    ]
}

extension Color {
    /// The brand tint: buttons, links, switches, selected rows.
    static let brand = dynamic(light: Palette.lightBrand, dark: Palette.darkBrand,
                               lightHigh: Palette.lightBrandHigh, darkHigh: Palette.darkBrand)
    /// The in-app high-contrast switch's tint.
    static let brandStrong = dynamic(light: Palette.lightBrandHigh, dark: Palette.darkBrand,
                                     lightHigh: Palette.lightBrandHigh, darkHigh: Palette.darkBrand)
    /// The one accent: reminders, the newest word, small labels.
    static let gold = dynamic(light: Palette.lightGold, dark: Palette.darkGold,
                              lightHigh: Palette.lightGoldHigh, darkHigh: Palette.darkGoldHigh)
    /// Grey hint text, AA on both background and card.
    static let ink2 = dynamic(light: Palette.lightInk2, dark: Palette.darkInk2,
                              lightHigh: Palette.lightInk2High, darkHigh: Palette.darkInk2High)
    static let ink2Strong = dynamic(light: Palette.lightInk2High, dark: Palette.darkInk2High,
                                    lightHigh: Palette.lightInk2High, darkHigh: Palette.darkInk2High)
    static let helpRed = dynamic(light: Palette.lightRed, dark: Palette.darkRed, lightHigh: Palette.lightRed, darkHigh: Palette.darkRed)
    static let callGreen = fixed(Palette.callGreen)
    /// A call in History: green that reads on the card in both modes.
    static let callIcon = dynamic(light: Palette.callGreen, dark: Palette.darkGreen, lightHigh: Palette.callGreen, darkHigh: Palette.darkGreen)
    /// Filled buttons, photo initials and the Help circle: one fill in both modes, so white on it stays AA (7.6:1).
    static let brandFill = fixed(Palette.lightBrand)
    static let helpFill = fixed(Palette.lightRed)
    static let orbGold = fixed(Palette.orbGold)
    static let orbTop = fixed(Palette.orbTop)
    static let orbDeep = fixed(Palette.orbDeep)
    static let panelInk2 = fixed(Palette.panelInk2)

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
        guard !playing else { return }
        playing = true
        AudioServicesPlaySystemSoundWithCompletion(1113) {
            DispatchQueue.main.async { playing = false; then() }
        }
    }

    @MainActor private static var playing = false

    static func stop() { AudioServicesPlaySystemSound(1114) }
}

/// Smooths the microphone level: rises fast and falls slowly, so the orb and bars do not flicker between syllables.
final class LevelSmoother {
    private var value = 0.0
    func next(_ input: Double) -> Double {
        let target = min(1, max(0, input) * 1.6)
        value += (target - value) * (target > value ? 0.5 : 0.12)
        return value
    }
}
