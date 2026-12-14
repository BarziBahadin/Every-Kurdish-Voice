import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Design A, chosen by the owner on 2026-12-14: calm and minimal, like Voice Memos and Health.
// Grouped grey background, white rounded cards, big rows with coloured icons, one red button at the bottom.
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
#if canImport(UIKit)
    // The system's grouped colours: native, with dark and Increase Contrast variants.
    static let calmBackground = Color(uiColor: .systemGroupedBackground)
    static let calmCard = Color(uiColor: .secondarySystemGroupedBackground)
#else
    static let calmBackground = Color.kurdish(light: 0xF2F2F7, dark: 0x000000)
    static let calmCard = Color.kurdish(light: 0xFFFFFF, dark: 0x1C1C1E)
#endif
}

/// A white rounded card on the grey background.
struct CalmCard<Content: View>: View {
    var padding: CGFloat = 20
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.calmCard, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// A section title above a card, like Health's.
struct CalmHeader: View {
    let title: LocalizedStringKey
    var body: some View {
        Text(title).kurdish(.title3, .semibold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A white symbol on a coloured rounded square, like Settings and Health.
struct CalmIcon: View {
    let systemName: String
    let tint: Color
    @ScaledMetric(relativeTo: .title3) private var size = 44.0

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint, in: RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A big tappable row: icon, title, optional detail, and a chevron that follows the reading direction.
struct CalmRow: View {
    let icon: String
    let tint: Color
    let title: Text
    var detail: String?
    var chevron = true

    var body: some View {
        HStack(spacing: 16) {
            CalmIcon(systemName: icon, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                title.kurdish(.title3).foregroundStyle(.primary)
                if let detail, !detail.isEmpty { Text.said(detail, .body).secondaryText() }
            }
            Spacer(minLength: 8)
            if chevron {
                Image(systemName: "chevron.forward")  // mirrors itself in right-to-left
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 76)
        .contentShape(Rectangle())
    }
}

/// Rows in one card, divided like an inset grouped list.
struct CalmRows<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(Color.calmCard, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct CalmDivider: View {
    var inset: CGFloat = 76
    var body: some View { Divider().padding(.leading, inset) }
}

/// A round contact photo, or the first letter on dark green (white stays readable at about 7:1).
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
                    .font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0x14 / 255, green: 0x5A / 255, blue: 0x26 / 255).gradient)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// One family member: photo, name, and a big green call button. The whole row asks first, then calls.
struct CalmPersonRow: View {
    let name: String
    let photo: Image?
    let action: () -> Void
    @ScaledMetric(relativeTo: .title2) private var size = 64.0

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                CalmPhoto(name: name, photo: photo, size: size)
                Text.said(name, .title2, .medium).foregroundStyle(.primary)
                Spacer(minLength: 8)
                Image(systemName: "phone.fill")
                    .font(.system(size: size * 0.36))
                    .foregroundStyle(.white)
                    .frame(width: size * 0.94, height: size * 0.94)
                    // Fixed flag green: white stays readable (about 5:1) in dark mode too.
                    .background(Color(red: 0x1E / 255, green: 0x7B / 255, blue: 0x3A / 255), in: Circle())
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityHint(Text("Asks before calling"))
        .accessibilityAddTraits(.isButton)
    }
}

/// The red Help row, shown once an emergency contact is set.
struct CalmHelpRow: View {
    let action: () -> Void
    @ScaledMetric(relativeTo: .title2) private var size = 64.0

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: "sos")
                    .accessibilityHidden(true)
                    .font(.system(size: size * 0.34, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Color.red.gradient, in: Circle())
                Text("Help").kurdish(.title2, .semibold).foregroundStyle(.red)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Asks before calling"))
    }
}

/// "What you said last", the calm first card on an idle main screen.
struct LastSaidCard: View {
    let text: String
    let date: Date

    var body: some View {
        CalmCard {
            HStack {
                Label { Text("Last said") } icon: { Image(systemName: "waveform") }
                    .kurdish(.subheadline, .semibold)
                    .foregroundStyle(Color.kurdishGreen)
                Spacer()
                Text(date, format: .dateTime.hour().minute()).font(.subheadline).secondaryText()
            }
            Text.said(text, .title2)
                .padding(.top, 8)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A short message from the app (a reminder set, an answer), with an optional button.
struct CalmMessageCard<Actions: View>: View {
    let icon: String
    let tint: Color
    let message: Text
    /// The message's own script, when it isn't the interface's (an answer in Kurmanji under Sorani).
    var arabic: Bool?
    @ViewBuilder var actions: Actions

    var body: some View {
        CalmCard {
            HStack(alignment: .top, spacing: 14) {
                CalmIcon(systemName: icon, tint: tint)
                message.kurdish(.title2, .semibold, arabic: arabic)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            actions.padding(.top, 14)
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

    var body: some View {
        CalmCard(padding: 24) {
            VStack(spacing: 18) {
                if let photoName { CalmPhoto(name: photoName, photo: photo, size: 96) }
                Text.said(message, .title2, .semibold)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                if confirming {
                    Button { answer("بەڵێ") } label: {
                        Label { Text(verbatim: "بەڵێ") } icon: { Image(systemName: "phone.fill") }
                            .kurdish(.title2, .semibold, arabic: true)
                            .frame(maxWidth: .infinity, minHeight: 60)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    Button { answer("نەخێر") } label: {
                        Text(verbatim: "نەخێر")
                            .kurdish(.title2, arabic: true)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.bordered)
                } else {
                    ForEach(choices, id: \.self) { name in
                        Button { answer(name) } label: {
                            Text.said(name, .title3).frame(maxWidth: .infinity, minHeight: 52)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// While listening: the time, the Siri-style wave and the live text.
struct ListeningCard: View {
    let elapsed: Double
    let level: () -> Double
    let preview: String
    let hint: Text?

    var body: some View {
        CalmCard {
            VStack(spacing: 10) {
                Text("Listening…").kurdish(.title3, .semibold).secondaryText()
                Text(verbatim: String(format: "%d:%02d", Int(elapsed) / 60, Int(elapsed) % 60))
                    .font(.system(.largeTitle, design: .default).weight(.light).monospacedDigit())
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityLabel(Text("\(Int(elapsed)) seconds"))
                ListeningWave(level: level, height: 120)
                if let hint { hint.kurdish(.title3).multilineTextAlignment(.center) }
                if !preview.isEmpty {
                    Text.said(preview, .title).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - The bottom bar

/// The round red record button from Voice Memos: a circle that becomes a square while recording.
struct RecordButton: View {
    let recording: Bool
    let level: () -> Double
    let action: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var size = 104.0
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(Color.gray.opacity(0.4), lineWidth: size * 0.06)
                if recording { ListeningRing(level: level) }
                RoundedRectangle(cornerRadius: recording ? size * 0.1 : size * 0.4, style: .continuous)
                    .fill(isEnabled ? Color.red : Color.gray.opacity(0.5))
                    .frame(width: size * (recording ? 0.42 : 0.8), height: size * (recording ? 0.42 : 0.8))
                if !recording {
                    Image(systemName: "mic.fill")
                        .font(.system(size: size * 0.3, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
            .padding(size * 0.16)  // room for the listening ring, which grows to 1.3×
            .animation(.snappy(duration: 0.2), value: recording)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(recording ? "Stop" : "Speak"))
    }
}

/// A green ring around the record button that swells with the voice while listening.
struct ListeningRing: View {
    let level: () -> Double
    @State private var smoother = ListeningWave.Smoother()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { _ in
            let swell = reduceMotion ? 0 : smoother.next(level())
            Circle()
                .stroke(.tint, lineWidth: 4)
                .scaleEffect(1.12 + swell * 0.18)
                .opacity(0.55 + swell * 0.45)
        }
        .accessibilityHidden(true)
    }
}

/// The bottom of every main-screen state: the red button, what it does, and one quiet line under it.
struct RecordBar<Footer: View>: View {
    let recording: Bool
    let level: () -> Double
    let title: Text
    let action: () -> Void
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 6) {
            RecordButton(recording: recording, level: level, action: action)
            title.kurdish(.title2, .semibold).accessibilityHidden(true)
            footer
        }
        .padding(.horizontal)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }
}

/// The quiet "only on this iPhone" line.
struct PrivacyLine: View {
    var body: some View {
        Label("Processed on this iPhone", systemImage: "lock.fill")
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

    var body: some View {
        VStack(spacing: 22) {
            top
            if showsFamily {
                if !family.isEmpty || hasHelp {
                    VStack(spacing: 8) {
                        CalmHeader(title: "Family")
                        CalmRows {
                            if hasHelp {
                                CalmHelpRow(action: help)
                                if !family.isEmpty { CalmDivider(inset: 96) }
                            }
                            ForEach(Array(family.enumerated()), id: \.element.id) { index, person in
                                CalmPersonRow(name: person.name, photo: person.photo) { call(person) }
                                if index < family.count - 1 { CalmDivider(inset: 96) }
                            }
                        }
                    }
                } else if canAskForFamily {
                    Button(action: askForFamily) {
                        CalmRow(icon: "person.2.fill", tint: .kurdishGreen, title: Text("Show family photos"))
                    }
                    .buttonStyle(.plain)
                    .background(Color.calmCard, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                if let last { LastSaidCard(text: last.text, date: last.date) }
                CalmRows {
                    Button(action: openReminders) {
                        CalmRow(icon: "bell.fill", tint: .kurdishGold, title: Text("Reminders"))
                    }
                    .buttonStyle(.plain)
                    CalmDivider()
                    Button(action: openHistory) {
                        CalmRow(icon: "clock.arrow.circlepath", tint: .gray, title: Text("History"))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
    }
}
