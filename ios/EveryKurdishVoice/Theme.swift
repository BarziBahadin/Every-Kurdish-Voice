import AudioToolbox
import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit  // the Mac renders the real screens for review (.scratch/ui-v2/render-screens.sh)
#endif

/// Kurdish flag colours, used sparingly: the accent tint, the listening ring and the wave.
/// Each has a dark-mode and an Increase Contrast variant, so text tinted with them stays readable.
extension Color {
    static let kurdishGreen = dynamic(light: 0x1E7B3A, dark: 0x34C467, lightHigh: 0x145A26, darkHigh: 0x6BE08F)  // = AccentColor asset
    static let kurdishRed = dynamic(light: 0xD71920, dark: 0xFF5A52, lightHigh: 0xA50F15, darkHigh: 0xFF8A84)
    static let kurdishGold = dynamic(light: 0xE0A100, dark: 0xFEC72E, lightHigh: 0x8F6400, darkHigh: 0xFFD966)
    /// The tint when the in-app high-contrast switch is on (kurdishGreen already has Increase Contrast variants).
    static let kurdishGreenStrong = dynamic(light: 0x145A26, dark: 0x6BE08F, lightHigh: 0x145A26, darkHigh: 0x6BE08F)

    /// A light/dark pair, for backgrounds.
    static func kurdish(light: UInt32, dark: UInt32) -> Color {
        dynamic(light: light, dark: dark, lightHigh: light, darkHigh: dark)
    }

    private static func dynamic(light: UInt32, dark: UInt32, lightHigh: UInt32, darkHigh: UInt32) -> Color {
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
                .tint(.kurdishGreenStrong)
        } else {
            // The system settings already apply: Bold Text sets legibilityWeight and
            // Increase Contrast picks the asset's high-contrast colours.
            content.tint(.kurdishGreen)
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
    func body(content: Content) -> some View { content.foregroundStyle(strong ? .primary : .secondary) }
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

/// Siri-style wave: three soft lines in the flag colours whose height follows the microphone level.
struct ListeningWave: View {
    /// Read each frame; 0 is silence, about 1 is loud speech.
    let level: () -> Double
    var height: CGFloat = 120
    @State private var smoother = Smoother()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            // Reduce Motion: a still wave, as the ring stays still too.
            let amplitude = reduceMotion ? 0.5 : smoother.next(level())
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                Self.draw(in: &canvas, size: size, amplitude: amplitude, time: time)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    static func draw(in canvas: inout GraphicsContext, size: CGSize, amplitude: Double, time: Double) {
        let middle = size.height / 2
        let lines: [(Color, Double, Double, Double)] = [  // colour, speed, frequency, share of height
            (.kurdishGold, 1.3, 1.6, 0.7), (.kurdishRed, -1.7, 2.1, 0.8), (.kurdishGreen, 2.2, 1.3, 1.0),
        ]
        for (color, speed, frequency, share) in lines {
            var path = Path()
            let steps = 80
            for step in 0...steps {
                let x = Double(step) / Double(steps)
                // A bell-shaped envelope keeps the ends still, like Siri's wave.
                let envelope = pow(sin(x * .pi), 2)
                let wave = sin(x * .pi * 2 * frequency + time * speed)
                // A faint idle ripple shows it is listening even in silence.
                let y = middle - (0.04 + amplitude * share) * middle * 0.95 * envelope * wave
                let point = CGPoint(x: x * size.width, y: y)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            canvas.stroke(path, with: .color(color.opacity(0.9)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
    }

    /// Rises fast and falls slowly, so the wave does not flicker between syllables.
    final class Smoother {
        private var value = 0.0
        func next(_ input: Double) -> Double {
            let target = min(1, max(0, input) * 1.6)
            value += (target - value) * (target > value ? 0.5 : 0.12)
            return value
        }
    }
}
