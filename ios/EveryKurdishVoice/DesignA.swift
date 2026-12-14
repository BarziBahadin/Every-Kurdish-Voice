import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// v5 "deep teal", chosen by the owner on 2026-12-14, then a "de-AI" pass the same day: flat grouped cards like
// Settings, plain text rows, system type sizes, leading alignment, and gold only on the orb (the one primary action).
// Pure SwiftUI with plain values, so the Mac can render the real screens for review.

// MARK: - Kurdish type

/// Arabic-script Kurdish (ە ێ ۆ ڵ ڕ) needs more room between lines than Latin Kurmanji, or marks touch and clip.
enum KurdishType {
    static func isArabicScript(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) || (0xFB50...0xFEFF).contains($0.value) }
    }

    static func lineSpacing(_ text: String, size: CGFloat) -> CGFloat {
        lineSpacing(arabic: isArabicScript(text), size: size)
    }

    static func lineSpacing(arabic: Bool, size: CGFloat) -> CGFloat { size * (arabic ? 0.35 : 0.18) }

    /// The default (Large) point size of each text style; Dynamic Type scales from these.
    static func baseSize(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        default: 12
        }
    }
}

/// System font (SF Arabic for Kurdish script, which iOS draws well at every size), Dynamic Type,
/// and line spacing plus a little top and bottom room so ە ێ ۆ are never clipped.
private struct KurdishLines: ViewModifier {
    let style: Font.TextStyle
    let weight: Font.Weight
    /// nil: decide from the layout direction (right to left means Arabic script).
    let arabic: Bool?
    @Environment(\.layoutDirection) private var direction
    @ScaledMetric private var size: CGFloat

    init(style: Font.TextStyle, weight: Font.Weight, arabic: Bool?) {
        self.style = style
        self.weight = weight
        self.arabic = arabic
        _size = ScaledMetric(wrappedValue: KurdishType.baseSize(style), relativeTo: style)
    }

    func body(content: Content) -> some View {
        let script = arabic ?? (direction == .rightToLeft)
        content
            .font(.system(style, weight: weight))
            .lineSpacing(KurdishType.lineSpacing(arabic: script, size: size))
            .padding(.vertical, script ? size * 0.08 : 0)
    }
}

extension View {
    /// Kurdish text in a Design A text style.
    func kurdish(_ style: Font.TextStyle, _ weight: Font.Weight = .regular, arabic: Bool? = nil) -> some View {
        modifier(KurdishLines(style: style, weight: weight, arabic: arabic))
    }
}

extension Text {
    /// Text the person said or the app replied: its own script decides the spacing, not the interface's.
    static func said(_ text: String, _ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> some View {
        Text(verbatim: text).kurdish(style, weight, arabic: KurdishType.isArabicScript(text))
    }
}

// MARK: - What the main screen shows

/// One card at a time at the top of the main screen, in the order the app always used.
enum HomeCard: Equatable {
    case listening, working, call, reminder, answer, error, idle

    struct State {
        var recording = false
        var busy = false
        var callMessage = ""
        var callConfirming = false
        var callChoosing = false
        var reminderMessage = ""
        var reminderWaiting = false
        var answer = ""
        var error = ""
    }

    static func pick(_ s: State) -> HomeCard {
        if s.recording { return .listening }
        // A question stays on screen while the spoken answer is written down (the view adds a spinner).
        if !s.callMessage.isEmpty { return .call }
        if !s.reminderMessage.isEmpty { return .reminder }
        if s.busy { return .working }
        if !s.answer.isEmpty { return .answer }
        if !s.error.isEmpty { return .error }
        return .idle
    }

    /// Family rows only when a tap can act on them: not while listening or waiting for an answer.
    static func showsFamily(_ s: State) -> Bool {
        !s.recording && !s.busy && !s.callConfirming && !s.callChoosing && !s.reminderWaiting
    }

    /// The Reminders and History rows show with the family; when they're hidden the toolbar carries them.
    static func showsRows(_ s: State) -> Bool { showsFamily(s) }
}

// MARK: - Building blocks

extension Color {
    // Teal-tinted grouped colours (v5). Text on them is measured in Palette.pairs.
    static let calmBackground = Color.kurdish(light: Palette.lightBackground, dark: Palette.darkBackground)
    static let calmCard = Color.kurdish(light: Palette.lightCard, dark: Palette.darkCard)
    /// The header behind the navigation bar: teal in light mode, the page itself in dark mode.
    static let calmPanel = Color.kurdish(light: Palette.lightBrand, dark: Palette.darkBackground)
}

/// Corner radius of the flat grouped cards (continuous, like iOS 26 inset grouped lists).
let calmRadius: CGFloat = 24

extension View {
    /// A flat grouped card, like an inset grouped list section: no shadow, no border.
    func calmSurface() -> some View {
        background(Color.calmCard, in: RoundedRectangle(cornerRadius: calmRadius, style: .continuous))
    }
}

struct CalmCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .calmSurface()
    }
}

/// A section header, as grouped lists draw it: footnote, grey, inset to the text in the card.
struct CalmHeader: View {
    let title: LocalizedStringKey
    var body: some View {
        Text(title).kurdish(.footnote, .regular).secondaryText()
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A tinted symbol at body size, as Mail and Reminders draw a row's icon.
struct CalmIcon: View {
    let systemName: String
    let tint: Color
    @ScaledMetric(relativeTo: .body) private var size = 28.0

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.75))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A plain tappable row: title, optional detail, and a chevron that follows the reading direction.
struct CalmRow: View {
    let title: Text
    var detail: String?
    var chevron = true

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                title.kurdish(.body).foregroundStyle(.primary)
                if let detail, !detail.isEmpty { Text.said(detail, .subheadline).secondaryText() }
            }
            Spacer(minLength: 8)
            if chevron {
                Image(systemName: "chevron.forward")  // mirrors itself in right-to-left
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.ink2)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 64)  // roomy for older hands
        .contentShape(Rectangle())
    }
}

/// Rows in one card, divided like an inset grouped list.
struct CalmRows<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) { content }.calmSurface()
    }
}

/// A hairline between rows, inset to the text like a grouped list.
struct CalmDivider: View {
    var body: some View { Divider().padding(.leading, 16) }
}

/// A round contact photo, or the first letter in white on flat teal (7.6:1).
struct CalmPhoto: View {
    let name: String
    let photo: Image?
    let size: CGFloat

    var body: some View {
        Group {
            if let photo {
                photo.resizable().scaledToFill()
            } else {
                Text(verbatim: String(name.prefix(1)))
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.brandFill)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// One family member: a big photo circle and the name under it. A tap asks first, then calls.
struct CalmPersonTile: View {
    let name: String
    let photo: Image?
    let action: () -> Void
    @ScaledMetric(relativeTo: .title2) private var size = 64.0

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                CalmPhoto(name: name, photo: photo, size: size)
                Text.said(name, .body)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: size + 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityHint(Text("Asks before calling"))
        .accessibilityAddTraits(.isButton)
    }
}

/// The red Help tile, shown first once an emergency contact is set.
struct CalmHelpTile: View {
    let action: () -> Void
    @ScaledMetric(relativeTo: .title2) private var size = 64.0

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: "sos")
                    .accessibilityHidden(true)
                    .font(.system(size: size * 0.32, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Color.helpFill, in: Circle())
                Text("Help").kurdish(.body, .semibold).foregroundStyle(Color.helpRed)
            }
            .frame(maxWidth: .infinity, minHeight: size + 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Asks before calling"))
    }
}

/// "What you said last", the first card on an idle main screen.
struct LastSaidCard: View {
    let text: String
    let date: Date

    var body: some View {
        CalmCard {
            HStack {
                Text("Last said").kurdish(.footnote).secondaryText()
                Spacer()
                Text(date, format: .dateTime.hour().minute()).font(.footnote).secondaryText()
            }
            Text.said(text, .title3)
                .padding(.top, 4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A short message from the app (a reminder set, an answer), with an optional button.
struct CalmMessageCard<Actions: View>: View {
    let message: Text
    /// The message's own script, when it isn't the interface's (an answer in Kurmanji under Sorani).
    var arabic: Bool?
    @ViewBuilder var actions: Actions

    var body: some View {
        CalmCard {
            message.kurdish(.title3, .semibold, arabic: arabic)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            actions.padding(.top, 12)
        }
    }
}

/// «پەیوەندی بە دایکم بکەم؟» with two huge answers, or a list of names when several match.
struct CallQuestionCard: View {
    let message: String
    let photoName: String?
    let photo: Image?
    let confirming: Bool
    let choices: [String]
    let answer: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        CalmCard {
            VStack(alignment: .leading, spacing: 16) {
                // Photo beside the question; above it at the largest text sizes, so the question isn't squeezed.
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                         : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    if let photoName { CalmPhoto(name: photoName, photo: photo, size: 56) }
                    Text.said(message, .title3, .semibold)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                if confirming {
                    Button { answer("بەڵێ") } label: {
                        Label { Text(verbatim: "بەڵێ") } icon: { Image(systemName: "phone.fill") }
                            .kurdish(.title3, .semibold, arabic: true)
                            .frame(maxWidth: .infinity, minHeight: 60)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.callGreen)
                    Button { answer("نەخێر") } label: {
                        Text(verbatim: "نەخێر")
                            .kurdish(.title3, arabic: true)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.bordered)
                } else {
                    ForEach(choices, id: \.self) { name in
                        Button { answer(name) } label: {
                            Text.said(name, .body).frame(maxWidth: .infinity, minHeight: 52)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// An inset grouped list whose rows sit on the teal-tinted card colour (rows that set their own background keep it).
struct CalmList<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        List { Group { content }.listRowBackground(Color.calmCard) }
    }
}

/// The same for forms (Settings, the reminder editor).
struct CalmForm<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        Form { Group { content }.listRowBackground(Color.calmCard) }
    }
}

// MARK: - Live text

/// The newest word is still forming; the words before it are settled.
enum LiveWords {
    static func split(_ text: String) -> (settled: String, forming: String) {
        guard let space = text.lastIndex(where: \.isWhitespace) else { return ("", text) }
        let cut = text.index(after: space)
        return (String(text[..<cut]), String(text[cut...]))
    }
}

/// While listening: a quiet status line, then the words themselves, large, as they arrive.
struct ListeningCard: View {
    let elapsed: Double
    let level: () -> Double
    let preview: String
    let hint: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 8) {
                Circle().fill(Color.helpRed).frame(width: 10, height: 10).accessibilityHidden(true)
                Text("Listening…").kurdish(.headline, .semibold)
                Text(verbatim: String(format: "%d:%02d", Int(elapsed) / 60, Int(elapsed) % 60))
                    .font(.headline.monospacedDigit())
                    .secondaryText()
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityLabel(Text("\(Int(elapsed)) seconds"))
                Spacer()
            }
            if !preview.isEmpty {
                let words = LiveWords.split(preview)
                // Settled words in full colour, the word still forming in grey.
                Text("\(Text(verbatim: words.settled))\(Text(verbatim: words.forming).foregroundStyle(Color.ink2))")
                    .kurdish(.largeTitle, .semibold, arabic: KurdishType.isArabicScript(preview))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let hint { hint.kurdish(.title3).secondaryText() }
            LevelBars(level: level).frame(height: 56)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A fine row of grey level bars that follows the microphone.
struct LevelBars: View {
    let level: () -> Double
    @State private var smoother = LevelSmoother()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let amplitude = reduceMotion ? 0.4 : smoother.next(level())
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                let count = 48
                let step = size.width / CGFloat(count)
                for i in 0..<count {
                    let x = Double(i) / Double(count - 1)
                    let envelope = pow(sin(x * .pi), 1.5)
                    let ripple = 0.5 + 0.5 * sin(Double(i) * 0.9 + time * 6)
                    let h = max(4, size.height * (0.08 + 0.92 * amplitude * envelope * ripple))
                    let bar = CGRect(x: CGFloat(i) * step + step * 0.3, y: (size.height - h) / 2, width: step * 0.4, height: h)
                    canvas.fill(Path(roundedRect: bar, cornerRadius: step * 0.2),
                                with: .color(Color.ink2.opacity(0.7)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The bottom bar

/// The orb: flat deep teal, a gold mic (the app's one accent), and a soft gold glow that breathes.
/// While recording the mic becomes a gold stop square and the glow follows the voice.
struct RecordButton: View {
    let recording: Bool
    let level: () -> Double
    let action: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var size = 96.0
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            ZStack {
                OrbGlow(recording: recording, level: level, enabled: isEnabled).frame(width: size * 1.3, height: size * 1.3)
                Circle().fill(isEnabled ? Color.brandFill : Color.gray.opacity(0.5))
                if recording {
                    RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
                        .fill(Color.orbGold)
                        .frame(width: size * 0.3, height: size * 0.3)
                } else {
                    Image(systemName: "mic.fill")
                        .font(.system(size: size * 0.32, weight: .medium))
                        .foregroundStyle(isEnabled ? Color.orbGold : .white)
                }
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
            .padding(size * 0.16)  // room for the glow
            .animation(.snappy(duration: 0.2), value: recording)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(recording ? "Stop" : "Speak"))
    }
}

/// The orb's soft gold glow: breathes slowly while idle, swells with the voice while recording, still with Reduce Motion.
struct OrbGlow: View {
    let recording: Bool
    let level: () -> Double
    let enabled: Bool
    @State private var smoother = LevelSmoother()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !enabled)) { context in
            let breath = 0.5 + 0.5 * sin(context.date.timeIntervalSinceReferenceDate * 2 * .pi / 4)  // one breath every 4 s
            let swell = recording && !reduceMotion ? smoother.next(level()) : 0
            let strength = !enabled ? 0 : reduceMotion ? 0.2 : recording ? 0.22 + swell * 0.3 : 0.12 + breath * 0.1
            Circle()
                .fill(Color.orbGold.opacity(strength))
                .blur(radius: 18)
                .scaleEffect(recording ? 1 + swell * 0.12 : 0.95 + breath * 0.04)
        }
        .accessibilityHidden(true)
    }
}

/// The bottom of every main-screen state: the orb, what it does, and one quiet line under it.
struct RecordBar<Footer: View>: View {
    let recording: Bool
    let level: () -> Double
    let title: Text
    let action: () -> Void
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 4) {
            RecordButton(recording: recording, level: level, action: action)
            title.kurdish(.title3, .semibold).accessibilityHidden(true)
            footer
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(Color.calmBackground)  // solid, so the hint text under the orb is measured AA
    }
}

/// The quiet "only on this iPhone" line.
struct PrivacyLine: View {
    var body: some View {
        Text("Processed on this iPhone")
            .kurdish(.footnote)
            .secondaryText()
    }
}

// MARK: - The main screen

/// The scrolling part of the main screen. The app and the Mac preview both build it from plain values.
struct HomeContent<Top: View>: View {
    struct Person: Identifiable {
        let id: String
        let name: String
        let photo: Image?
    }

    let showsFamily: Bool
    let family: [Person]
    let hasHelp: Bool
    /// Contacts not asked yet: offer to show family photos.
    let canAskForFamily: Bool
    let last: (text: String, date: Date)?
    let call: (Person) -> Void
    let help: () -> Void
    let askForFamily: () -> Void
    let openReminders: () -> Void
    let openHistory: () -> Void
    @ViewBuilder let top: Top
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Photos to a row: five when there are exactly five (Help and four family) at default text, so none sits alone;
    /// fewer as text grows, so a photo never gets wider than its column.
    static func columns(_ count: Int, size: DynamicTypeSize) -> Int {
        if size.isAccessibilitySize { return 2 }
        if size >= .xxLarge { return 3 }
        return count == 5 && size <= .large ? 5 : 4
    }

    var body: some View {
        VStack(spacing: 32) {
            top
            if showsFamily {
                if !family.isEmpty || hasHelp {
                    VStack(spacing: 8) {
                        CalmHeader(title: "Family")
                        // One row of photos (two to a row at the largest text sizes); a tap asks, «بەڵێ» calls.
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top),
                                                 count: Self.columns(family.count + (hasHelp ? 1 : 0), size: typeSize)),
                                  spacing: 16) {
                            if hasHelp { CalmHelpTile(action: help) }
                            ForEach(family) { person in
                                CalmPersonTile(name: person.name, photo: person.photo) { call(person) }
                            }
                        }
                    }
                } else if canAskForFamily {
                    Button(action: askForFamily) {
                        CalmRow(title: Text("Show family photos"))
                    }
                    .buttonStyle(.plain)
                    .calmSurface()
                }
                if let last { LastSaidCard(text: last.text, date: last.date) }
                CalmRows {
                    Button(action: openReminders) {
                        CalmRow(title: Text("Reminders"))
                    }
                    .buttonStyle(.plain)
                    CalmDivider()
                    Button(action: openHistory) {
                        CalmRow(title: Text("History"))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal)  // the system's default margins
        .padding(.vertical, 8)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
    }
}
