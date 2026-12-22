import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// "One calmer design", chosen by the owner on 2026-12-22 (.scratch/ui-v3/round-2.png): one big button in a fixed place,
// one smaller choice under it, big family photos, red only for Help. Sizes are the picture's, in points.
// Pure SwiftUI with plain values, so the Mac can render the real screens for review (.scratch/ui-v2/render-screens.sh).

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

/// The picture's own sizes. They grow with Dynamic Type like a large title (at most 1.8 times), and never get below 20 pt.
private struct BigText: ViewModifier {
    let weight: Font.Weight
    let arabic: Bool?
    @Environment(\.layoutDirection) private var direction
    @Environment(\.labelScale) private var labelScale
    @Environment(\.textScale) private var textScale
    @ScaledMetric private var scaled: CGFloat

    init(size: CGFloat, weight: Font.Weight, arabic: Bool?) {
        self.weight = weight
        self.arabic = arabic
        _scaled = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle)
    }

    func body(content: Content) -> some View {
        let script = arabic ?? (direction == .rightToLeft)
        let size = max(20, scaled * labelScale * textScale)
        content
            .font(.system(size: size, weight: weight))
            .lineSpacing(KurdishType.lineSpacing(arabic: script, size: size))
            .padding(.vertical, script ? size * 0.08 : 0)
    }
}

extension View {
    func big(_ size: CGFloat, _ weight: Font.Weight = .semibold, arabic: Bool? = nil) -> some View {
        modifier(BigText(size: size, weight: weight, arabic: arabic))
    }
}

extension Text {
    /// Said by the person or the app, in the picture's sizes.
    static func big(_ text: String, _ size: CGFloat, _ weight: Font.Weight = .semibold) -> some View {
        Text(verbatim: text).big(size, weight, arabic: KurdishType.isArabicScript(text))
    }
}

// MARK: - Button size

/// The size of the app's own buttons, chosen in Settings. Saved as a step, like the text size: 0 is the design's own size.
enum ButtonSize {
    static let key = "buttonSizeStep"
    static let steps = -2...3
    private static let names: [LocalizedStringKey] = ["Very small", "Small", "Normal", "Large", "Very large", "Largest"]

    /// A damaged value counts as 0.
    static func valid(_ step: Int) -> Int { steps.contains(step) ? step : 0 }
    static func scale(_ step: Int) -> CGFloat { [0.7, 0.85, 1, 1.15, 1.3, 1.5][valid(step) + 2] }
    static func name(_ step: Int) -> LocalizedStringKey { names[valid(step) + 2] }
    /// 60 pt is a comfortable target for an older hand. Only who chooses smaller buttons gets less, and never below 48 (Apple's least is 44).
    static func height(_ design: CGFloat, _ scale: CGFloat) -> CGFloat { max(scale < 1 ? 48 : 60, design * scale) }
}

private struct ButtonScaleKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }
private struct LabelScaleKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }
private struct TextScaleKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }

extension EnvironmentValues {
    /// How much larger than the design the buttons are. Only the shared buttons in this file read it.
    var buttonScale: CGFloat {
        get { self[ButtonScaleKey.self] }
        set { self[ButtonScaleKey.self] = newValue }
    }
    /// Makes `big` text smaller than iOS does by itself (`TextSize.scale`).
    var textScale: CGFloat {
        get { self[TextScaleKey.self] }
        set { self[TextScaleKey.self] = newValue }
    }
    /// The same for `big` words; set only inside a button, so other text keeps its size.
    fileprivate var labelScale: CGFloat {
        get { self[LabelScaleKey.self] }
        set { self[LabelScaleKey.self] = newValue }
    }
}

struct ButtonSizeStep: ViewModifier {
    @AppStorage(ButtonSize.key) private var step = 0
    func body(content: Content) -> some View { content.environment(\.buttonScale, ButtonSize.scale(step)) }
}

/// The slider in Settings, with a real button under it that changes while you drag.
struct ButtonSizeSetting: View {
    @AppStorage(ButtonSize.key) private var step = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Button size").big(21, .regular).accessibilityHidden(true)  // the slider says it
            StepSlider(title: "Button size", steps: ButtonSize.steps, value: Text(ButtonSize.name(step)),
                       step: Binding { ButtonSize.valid(step) } set: { step = $0 }) { $0 ? end(40, 27) : end(24, 16) }
            MainButton(kind: .speak, title: "Speak")
                .environment(\.mainHeight, 84)
                .environment(\.buttonScale, ButtonSize.scale(step))
                .allowsHitTesting(false).accessibilityHidden(true)  // only to look at
        }
        .padding(.vertical, 8)
    }

    private func end(_ width: CGFloat, _ height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: height * 0.35, style: .continuous).fill(Color.brand).frame(width: width, height: height)
    }
}

/// A slider with whole steps. VoiceOver says its name and value, and a swipe moves it one step.
private struct StepSlider<End: View>: View {
    let title: LocalizedStringKey
    let steps: ClosedRange<Int>
    let value: Text
    @Binding var step: Int
    var editing: (Bool) -> Void = { _ in }
    /// The mark at an end: true is the large one.
    @ViewBuilder let end: (Bool) -> End

    var body: some View {
        Slider(value: Binding { Double(step) } set: { step = Int($0.rounded()) }, in: Double(steps.lowerBound)...Double(steps.upperBound), step: 1) {
            Text(title)
        } minimumValueLabel: { end(false) } maximumValueLabel: { end(true) } onEditingChanged: { editing($0) }
            .frame(minHeight: 60)
            .accessibilityValue(value)
            .accessibilityAdjustableAction { step = min(max(step + ($0 == .increment ? 1 : -1), steps.lowerBound), steps.upperBound) }
    }
}

// MARK: - Text size

/// Steps added to the iPhone's own text size, in this app only: by voice («نووسینەکە گەورەتر بکە») or with the slider in Settings.
enum TextSize {
    private static let all = DynamicTypeSize.allCases
    private static func index(_ phone: DynamicTypeSize) -> Int { all.firstIndex(of: phone) ?? 3 }

    static func size(phone: DynamicTypeSize, step: Int) -> DynamicTypeSize {
        all[min(max(index(phone) + min(max(step, -all.count), all.count), 0), all.count - 1)]
    }
    /// iOS's sizes below normal differ by only 3 %. This makes both smaller steps clear; no text gets below 20 pt.
    static func scale(_ step: Int) -> CGFloat { step >= 0 ? 1 : step == -1 ? 0.88 : 0.76 }
    /// The slider's steps: only those that look different, since iOS has a largest size.
    static func steps(phone: DynamicTypeSize) -> ClosedRange<Int> { -2...min(6, all.count - 1 - index(phone)) }
    /// Where the slider stands. The voice commands can go further than its ends.
    static func position(_ step: Int, phone: DynamicTypeSize) -> Int { min(max(step, steps(phone: phone).lowerBound), steps(phone: phone).upperBound) }
    /// What to save after the slider was let go: a step beyond its ends stays until it really moves.
    static func moved(_ step: Int, to new: Int, phone: DynamicTypeSize) -> Int { new == position(step, phone: phone) ? step : new }
}

private struct PhoneTextSizeKey: EnvironmentKey { static let defaultValue = DynamicTypeSize.large }

private extension EnvironmentValues {
    /// The size chosen in the iPhone's own settings, before this app's steps.
    var phoneTextSize: DynamicTypeSize {
        get { self[PhoneTextSizeKey.self] }
        set { self[PhoneTextSizeKey.self] = newValue }
    }
}

private extension View {
    func textSize(phone: DynamicTypeSize, step: Int) -> some View {
        dynamicTypeSize(TextSize.size(phone: phone, step: step)).environment(\.textScale, TextSize.scale(step))
    }
}

struct TextSizeStep: ViewModifier {
    static let key = "textSizeStep"
    @Environment(\.dynamicTypeSize) private var phone
    @AppStorage(key) private var step = 0

    func body(content: Content) -> some View {
        content.textSize(phone: phone, step: step).environment(\.phoneTextSize, phone)
    }
}

/// The slider in Settings, with a sentence under it that changes while you drag. The rest of the app follows when the
/// finger lifts, or the slider would move away under it.
struct TextSizeSetting: View {
    @AppStorage(TextSizeStep.key) private var saved = 0
    @State private var dragged: Int?
    @Environment(\.phoneTextSize) private var phone
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let shown = dragged ?? TextSize.position(saved, phone: phone)
        VStack(alignment: .leading, spacing: 8) {
            Text("Text size").big(21, .regular).accessibilityHidden(true)  // the slider says it
            StepSlider(title: "Text size", steps: TextSize.steps(phone: phone), value: shown == 0 ? Text("Same as iPhone") : Text(shown, format: .number.sign(strategy: .always())),
                       step: Binding { shown } set: { if dragged == nil { save($0) } else { dragged = $0 } },
                       editing: { if $0 { dragged = shown } else { save(dragged ?? shown); dragged = nil } }) { letter($0 ? 38 : 20) }
            // Always takes its room, so nothing moves when it shows.
            Text("Same as iPhone").big(20, .regular).secondaryText().opacity(shown == 0 ? 1 : 0).accessibilityHidden(true)
            Text("Tap the button and speak").big(26).fixedSize(horizontal: false, vertical: true)
                .textSize(phone: phone, step: dragged ?? saved)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
    }

    private func save(_ new: Int) { saved = TextSize.moved(saved, to: new, phone: phone) }

    private func letter(_ size: CGFloat) -> some View {
        Text(verbatim: direction == .rightToLeft ? "ک" : "Ê").font(.system(size: size, weight: .semibold)).foregroundStyle(Color.brand)
    }
}

/// Two quiet buttons side by side, or one above the other when their words need the room.
struct ButtonPair<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.buttonScale) private var scale

    var body: some View {
        let stacked = typeSize.isAccessibilitySize || scale > 1.15
        let row = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 14))
        row { content }
    }
}

// MARK: - What the main screen shows

/// One screen at a time. A question or reply wins over the text, which stays one tap away.
enum MainScreen: Equatable {
    case home, listening, working, question, choice, done, message, notUnderstood, error, text, reminder

    struct State {
        var recording = false
        var busy = false
        /// A reminder was tapped in Notification Centre.
        var tapped = false
        /// Something was written down, and the person asked to see it instead of the reply.
        var hasText = false
        var showsText = false
        var callMessage = ""
        var callConfirming = false
        var callChoosing = false
        var reminderMessage = ""
        var reminderConfirming = false
        var reminderWaiting = false
        var reminderDone = false
        var answer = ""
        var answerConfirming = false
        var answerChoosing = false
        var hinting = false
        var error = ""
    }

    static func pick(_ s: State) -> MainScreen {
        if s.recording { return .listening }
        let reply = reply(s)
        // Live questions first: a «بەڵێ» must never answer something hidden.
        if s.tapped, !s.busy, reply != .question, reply != .choice { return .reminder }
        // A question is never hidden behind the text.
        if s.showsText, s.hasText, !s.busy, reply != .question, reply != .choice { return .text }
        return reply ?? (s.hasText ? .text : .home)
    }

    private static func reply(_ s: State) -> MainScreen? {
        // A question stays on screen while the spoken answer is written down.
        if !s.callMessage.isEmpty { return s.callConfirming ? .question : s.callChoosing ? .choice : .message }
        if !s.reminderMessage.isEmpty {
            return s.reminderConfirming ? .question : s.reminderWaiting ? .choice : s.reminderDone ? .done : .message
        }
        if s.busy { return .working }
        if !s.answer.isEmpty { return s.answerConfirming ? .question : s.answerChoosing ? .choice : s.hinting ? .notUnderstood : .message }
        return s.error.isEmpty ? nil : .error
    }
}

/// A new button often appears where the last one was (Stop, then Yes). A tap this soon was meant for the old one.
/// Help never asks this.
struct TapGate {
    static let wait = Duration.milliseconds(500)
    private var changed: ContinuousClock.Instant?

    mutating func screenChanged(at now: ContinuousClock.Instant = .now) { changed = now }
    func allows(at now: ContinuousClock.Instant = .now) -> Bool { changed.map { now - $0 >= Self.wait } ?? true }
}

/// A saved reminder's reply in its parts: «باشە، لە بیرم دەبێت.», then what, then when.
struct DoneText: Equatable {
    var heading: String
    var title = ""
    var detail = ""
    /// A warning after it, one of `notes`.
    var note = ""

    /// nil when `message` starts with none of `headings`.
    init?(_ message: String, headings: [String], notes: [String] = []) {
        guard let heading = headings.first(where: message.hasPrefix) else { return nil }
        self.heading = heading
        note = notes.first(where: message.hasSuffix) ?? ""
        let rest = message.dropFirst(heading.count).dropLast(note.count).trimmingCharacters(in: .whitespacesAndNewlines)
        // One reminder reads «what», when. Several stay as they are.
        let parts = rest.components(separatedBy: "»")
        if parts.count == 2, parts[0].hasPrefix("«") {
            title = String(parts[0].dropFirst())
            detail = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "،, "))
        } else {
            title = rest
        }
    }
}

// MARK: - Building blocks

extension Color {
    // Text on these is measured in Palette.pairs.
    static let calmBackground = Color.kurdish(light: Palette.lightBackground, dark: Palette.darkBackground)
    static let calmCard = Color.kurdish(light: Palette.lightCard, dark: Palette.darkCard)
}

/// A tinted symbol at body size, as Mail and Reminders draw a row's icon.
struct CalmIcon: View {
    let systemName: String
    let tint: Color
    @ScaledMetric(relativeTo: .largeTitle) private var size = 28.0  // like the words beside it

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.75))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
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

/// An inset grouped list whose rows sit on the teal-tinted card colour (rows that set their own background keep it).
struct CalmList<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        List { Group { content }.listRowBackground(Color.calmCard) }.modifier(RowText())
    }
}

/// The same for forms (Settings, the reminder editor).
struct CalmForm<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        Form { Group { content }.listRowBackground(Color.calmCard) }.modifier(RowText())
    }
}

/// Rows without a size of their own (switches, buttons, fields): 21 pt in a row of at least 60 pt.
private struct RowText: ViewModifier {
    @Environment(\.layoutDirection) private var direction
    @ScaledMetric(wrappedValue: 21, relativeTo: .largeTitle) private var size: CGFloat

    func body(content: Content) -> some View {
        content
            .font(.system(size: max(20, size)))
            .lineSpacing(KurdishType.lineSpacing(arabic: direction == .rightToLeft, size: 21))
            .environment(\.defaultMinListRowHeight, 60)
    }
}

extension View {
    /// A row whose content is already 60 pt high.
    func tightRow() -> some View { listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20)) }
}

extension Text {
    /// Words in the bar of a sheet. One size: the bar doesn't grow with Dynamic Type, and larger words were cut off or hidden.
    func barText() -> some View { font(.system(size: 22, weight: .semibold)).lineLimit(1).frame(minHeight: 60) }
}

/// The heading over a group of rows.
struct GroupTitle: View {
    let title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }
    var body: some View {
        Text(title).big(24, .bold).foregroundStyle(Color.ink).textCase(nil).accessibilityAddTraits(.isHeader)
    }
}

/// The explanation under a group of rows.
struct GroupNote: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }
    var body: some View { Text(text).big(20, .regular).secondaryText().fixedSize(horizontal: false, vertical: true) }
}

/// Deletes one row, after asking.
struct TrashButton: View {
    let action: () -> Void
    @Environment(\.buttonScale) private var scale
    var body: some View {
        Button(action: action) {
            Image(systemName: "trash").font(.system(size: 24 * scale, weight: .semibold)).foregroundStyle(Color.deleteRed)
                .frame(width: ButtonSize.height(60, scale), height: ButtonSize.height(60, scale)).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text("Remove"))
    }
}

/// What an empty screen says, instead of a small grey system text.
struct EmptyNote: View {
    let icon: String
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon).font(.system(size: 46, weight: .semibold)).foregroundStyle(Color.brand).accessibilityHidden(true)
            Text(title).big(30, .bold)
            if let detail { Text(detail).big(22, .regular).secondaryText() }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Closes a sheet, at the top: Done, Back or Cancel.
struct CloseButton: View {
    let title: LocalizedStringKey
    let action: () -> Void
    init(_ title: LocalizedStringKey, action: @escaping () -> Void) { self.title = title; self.action = action }
    var body: some View {
        Button(action: action) { Text(title).barText().frame(minWidth: 60) }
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

// MARK: - The frame around every screen

private struct MainHeightKey: EnvironmentKey { static let defaultValue: CGFloat = 136 }

extension EnvironmentValues {
    /// The height of the big button: the same on every screen of one phone, smaller on small phones.
    var mainHeight: CGFloat {
        get { self[MainHeightKey.self] }
        set { self[MainHeightKey.self] = newValue }
    }
}

/// Help and Settings or Home on top, the screen itself, and the main button with one smaller choice under it.
struct ScreenFrame<Middle: View, Bottom: View>: View {
    let isHome: Bool
    let help: () -> Void
    /// Settings on the home screen, Home everywhere else.
    let corner: () -> Void
    @ViewBuilder let middle: Middle
    @ViewBuilder let bottom: Bottom
    @Environment(\.buttonScale) private var scale

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    HelpButton(roomy: isHome, action: help)
                    Spacer(minLength: 0)
                    CornerButton(isHome: isHome, action: corner)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
                middle.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                VStack(spacing: 12) { bottom }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
            }
            .environment(\.buttonScale, geo.size.height < 500 ? min(scale, 1) : scale)  // no room for more on its side
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .environment(\.mainHeight, geo.size.height < 500 ? 72 : geo.size.height < 700 ? 108 : 136)
        }
        .foregroundStyle(Color.ink)
        .background(Color.calmBackground.ignoresSafeArea())
    }
}

/// Fills the space it gets; scrolls only when the text is too big for it.
struct Fitting<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        let page = content.padding(.horizontal, 20).frame(maxWidth: .infinity, alignment: .leading)
        ViewThatFits(in: .vertical) {
            page
            ScrollView { page }
        }
    }
}

/// The red Help button, on every screen. It asks before it calls.
struct HelpButton: View {
    /// Nothing wide beside it. Otherwise the largest text and larger buttons need the room of the SOS sign, so «یارمەتی» is never cut off.
    let roomy: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.buttonScale) private var chosen

    var body: some View {
        let scale = max(1, chosen)  // Help never gets smaller
        Button(action: action) {
            HStack(spacing: 10) {
                if roomy || !typeSize.isAccessibilitySize && scale == 1 {
                    Text(verbatim: "SOS").font(.system(size: 17 * scale, weight: .heavy))
                        .padding(.horizontal, 6).padding(.vertical, 5)
                        .overlay { Capsule().strokeBorder(.white, lineWidth: 2.5) }
                        .fixedSize()
                        .accessibilityHidden(true)
                }
                Text("Help").big(24, .bold).lineLimit(1).minimumScaleFactor(0.5)
            }
            .environment(\.labelScale, scale)
            .environment(\.textScale, 1)  // nor with smaller text
            .padding(.horizontal, typeSize.isAccessibilitySize ? 12 : 20 * scale)
            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, minHeight: 64 * scale)
            .foregroundStyle(.white)
            .background(Color.helpFill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Asks before calling"))
    }
}

private struct CornerButton: View {
    let isHome: Bool
    let action: () -> Void
    @Environment(\.buttonScale) private var scale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: isHome ? "gearshape.fill" : "house.fill").font(.system(size: 28 * scale, weight: .semibold))
                    .accessibilityHidden(true)
                if !isHome { Text("Home").big(22).lineLimit(1).minimumScaleFactor(0.35) }
            }
            .environment(\.labelScale, scale)
            .frame(minWidth: ButtonSize.height(64, scale), minHeight: ButtonSize.height(64, scale))
            .foregroundStyle(Color.brand)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(isHome ? "Settings" : "Home"))
        .accessibilityHint(Text(isHome ? "" : "Clears the screen. What you said stays in History."))
    }
}

// MARK: - The bottom: one big button, one smaller choice

/// Speak, Stop, or what the app is busy with. Always in the same place.
struct MainButton: View {
    enum Kind { case speak, stop, busy, confirm, add }
    let kind: Kind
    let title: LocalizedStringKey
    var action: () -> Void = {}
    @Environment(\.mainHeight) private var mainHeight
    @Environment(\.buttonScale) private var scale
    private var height: CGFloat { ButtonSize.height(mainHeight, scale) }

    var body: some View {
        if kind == .busy {
            HStack(spacing: 18) {
                ProgressView().controlSize(.large)
                Text(title).big(30).lineLimit(2).minimumScaleFactor(0.5)
            }
            .environment(\.labelScale, scale)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity).frame(height: height)
            .background(Color.calmCard, in: shape)
            .accessibilityElement(children: .combine)
        } else {
            Button(action: action) {
                HStack(spacing: 18) {
                    Image(systemName: kind == .stop ? "square.fill" : kind == .confirm ? "checkmark" : kind == .add ? "plus" : "mic.fill")
                        .font(.system(size: min((kind == .stop ? 46 : 52) * scale, height * 0.45), weight: .medium))
                        .accessibilityHidden(true)
                    Text(title).big(44, .bold).lineLimit(scale > 1 ? 2 : 1).minimumScaleFactor(0.25)  // or a larger button had smaller words
                }
                .environment(\.labelScale, scale)
                .padding(.horizontal, 16)
                .padding(.vertical, scale > 1 ? height * 0.12 : 0)  // two lines stay off the edge
                .frame(maxWidth: .infinity).frame(height: height)
                .foregroundStyle(kind == .stop ? Color.onGold : .onMain)
                .background(kind == .stop ? Color.stopGold : .mainFill, in: shape)
            }
            .buttonStyle(.plain)
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 36, style: .continuous) }
}

/// The smaller choice under the main button.
struct SecondButton: View {
    let title: Text
    let icon: String
    var boxed = false
    let action: () -> Void
    @Environment(\.buttonScale) private var scale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 28 * scale, weight: .semibold)).accessibilityHidden(true)
                    .environment(\.layoutDirection, .leftToRight)  // the undo arrow, as in the design
                title.big(25).lineLimit(1).minimumScaleFactor(0.35)
            }
            .environment(\.labelScale, scale)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity).frame(height: ButtonSize.height(64, scale))
            .foregroundStyle(Color.brand)
            .overlay { if boxed { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.brand, lineWidth: 2.5) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// One of two small choices side by side, above the main button.
struct QuietButton: View {
    let title: LocalizedStringKey
    let icon: String
    var tint = Color.brand
    let action: () -> Void
    @Environment(\.buttonScale) private var scale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 22 * scale, weight: .semibold)).accessibilityHidden(true)
                Text(title).big(22).lineLimit(1).minimumScaleFactor(0.5)
            }
            .environment(\.labelScale, scale)
            .frame(maxWidth: .infinity, minHeight: ButtonSize.height(60, scale))
            .foregroundStyle(tint)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// "What can I say?" with the question mark facing the reading direction.
struct WhatCanISayButton: View {
    let action: () -> Void
    @Environment(\.layoutDirection) private var direction
    var body: some View {
        SecondButton(title: Text("What can I say?"), icon: direction == .rightToLeft ? "questionmark.circle.ar" : "questionmark.circle", action: action)
    }
}

/// A quiet line where the smaller choice would be.
struct SecondHint: View {
    let title: LocalizedStringKey
    @Environment(\.buttonScale) private var scale

    var body: some View {
        Text(title).big(21, .medium).secondaryText()
            .lineLimit(2).minimumScaleFactor(0.4)
            .frame(maxWidth: .infinity).frame(height: ButtonSize.height(64, scale))  // fixed, so the main button never moves
    }
}

/// A large yes and no where the main button was. The words follow the language of the question.
struct YesNoButtons: View {
    let answers: [String]
    /// Yes places a call.
    let calls: Bool
    let answer: (String) -> Void
    @Environment(\.mainHeight) private var mainHeight
    @Environment(\.buttonScale) private var scale
    private var height: CGFloat { ButtonSize.height(mainHeight, scale) }

    var body: some View {
        HStack(spacing: 14) {
            button(answers[0], calls ? "phone.fill" : "checkmark")
                .foregroundStyle(.white)
                .background(Color.callGreen, in: shape)
            button(answers[1], "xmark")
                .foregroundStyle(Color.ink)
                .background(Color.calmCard, in: shape)
                .overlay { shape.strokeBorder(Color.ink, lineWidth: 3).allowsHitTesting(false) }
        }
        .buttonStyle(.plain)
    }

    private func button(_ word: String, _ icon: String) -> some View {
        Button { answer(word) } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: height * 0.42, weight: .bold)).accessibilityHidden(true)
                Text.big(word, 44, .bold).lineLimit(1).minimumScaleFactor(0.4)
            }
            .environment(\.labelScale, scale)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity).frame(height: height * 1.47)
            .contentShape(shape)
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 36, style: .continuous) }
}

// MARK: - Family

struct FamilyFace: Identifiable {
    let id: String
    let name: String
    let photo: Image?
}

/// A photo, or the first letter on a calm colour, filling the space it gets. A number gets a phone instead of a letter.
struct FacePicture: View {
    let name: String
    let photo: Image?
    var warm = false

    var body: some View {
        GeometryReader { geo in
            Group {
                if let photo {
                    photo.resizable().scaledToFill()
                } else if let first = name.first, first.isLetter {
                    Text(verbatim: String(first)).font(.system(size: geo.size.height * 0.45, weight: .bold))
                } else {
                    Image(systemName: "phone.fill").font(.system(size: geo.size.height * 0.4))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .foregroundStyle(Color.brand)
        .background(warm ? Color.toneWarm : .toneTeal)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// One family member. A tap asks first, then calls.
struct FaceTile: View {
    let face: FamilyFace
    let warm: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.buttonScale) private var chosen

    var body: some View {
        let scale = max(1, chosen)  // calling the family never gets smaller, like Help
        Button(action: action) {
            VStack(spacing: 0) {
                FacePicture(name: face.name, photo: face.photo, warm: warm)
                    .frame(minHeight: 88 * scale, idealHeight: 88 * scale, maxHeight: 212 * scale)
                HStack(spacing: 10) {
                    if !typeSize.isAccessibilitySize { Image(systemName: "phone.fill").font(.system(size: 21 * scale)).foregroundStyle(Color.brand) }
                    Text.big(face.name, 26, .bold).lineLimit(1).minimumScaleFactor(0.4)
                }
                .environment(\.labelScale, scale)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: ButtonSize.height(60, scale))
            }
            .background(Color.calmCard)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: face.name))
        .accessibilityHint(Text("Asks before calling"))
        .accessibilityAddTraits(.isButton)
    }
}

/// Everyone in the family, two to a row.
struct FamilyGrid: View {
    let family: [FamilyFace]
    let call: (FamilyFace) -> Void
    @Environment(\.buttonScale) private var scale

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 2), spacing: 14) {
            ForEach(Array(family.enumerated()), id: \.element.id) { index, face in
                FaceTile(face: face, warm: index % 4 == 1 || index % 4 == 2) { call(face) }.frame(height: 240 * max(1, scale))
            }
        }
    }
}

// MARK: - The screens

struct HomeScreen: View {
    /// The next reminder: what and when.
    let next: (title: String, when: String)?
    let family: [FamilyFace]
    /// Nobody chosen yet: offer to choose the family.
    let canAskForFamily: Bool
    /// The app is listening for «برادەر»; this stops it.
    let stopListening: (() -> Void)?
    let call: (FamilyFace) -> Void
    let askForFamily: () -> Void
    let openFamily: () -> Void
    let openReminders: () -> Void
    let openHistory: () -> Void
    @Environment(\.buttonScale) private var scale

    var body: some View {
        Fitting {
            VStack(spacing: 0) {
                if let stopListening { listening(stopListening).padding(.top, 14) }
                if let next {
                    Button(action: openReminders) { NextReminder(title: next.title, when: next.when) }
                        .buttonStyle(.plain)
                        .padding(.top, 14)
                }
                if family.isEmpty {
                    Spacer(minLength: 16)
                    Text("Tap the button and speak").big(36, .bold).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if canAskForFamily {
                        OptionRow(icon: "person.2.fill", title: Text("Family and emergency contact").big(25), action: askForFamily).padding(.top, 20)
                    }
                    Spacer(minLength: 16)
                } else {
                    Button(action: openFamily) {
                        HStack {
                            Text("Family").big(27, .bold)
                            Spacer()
                            Image(systemName: "chevron.forward").font(.system(size: 24 * scale, weight: .bold)).foregroundStyle(Color.brand)
                                .accessibilityHidden(true)
                        }
                        .environment(\.labelScale, scale)
                        .frame(minHeight: ButtonSize.height(64, scale))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 10)
                    HStack(spacing: 14) {
                        ForEach(Array(family.prefix(2).enumerated()), id: \.element.id) { index, face in
                            FaceTile(face: face, warm: index == 1) { call(face) }
                        }
                    }
                    Spacer(minLength: 8)
                }
                // Always here, with or without a reminder above.
                ButtonPair {
                    QuietButton(title: "Reminders", icon: "bell.fill", action: openReminders)
                    QuietButton(title: "History", icon: "clock.arrow.circlepath", action: openHistory)
                }
            }
        }
    }

    private func listening(_ stop: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Listening · say «برادەر»").big(22)
            Button(action: stop) {
                Text("Stop listening").big(22).foregroundStyle(Color.brand)
                    .environment(\.labelScale, scale)
                    .frame(maxWidth: .infinity, minHeight: ButtonSize.height(60, scale), alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16).padding(.top, 12)
        .card(20)
    }
}

/// «دەرمانەکەم بخۆم، سەعات ٥ی ئێوارە» on one line, or what above when, so the time is never cut off.
struct NextReminder: View {
    let title: String
    let when: String
    @Environment(\.buttonScale) private var scale

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "bell.fill").font(.system(size: 22 * scale)).foregroundStyle(Color.brand).accessibilityHidden(true)
            ViewThatFits(in: .horizontal) {
                Text.big(title + (KurdishType.isArabicScript(title) ? "، " : ", ") + when, 20).lineLimit(1)
                VStack(alignment: .leading, spacing: 0) {
                    Text.big(title, 20).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    Text.big(when, 20).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .environment(\.labelScale, scale)
        .padding(.horizontal, 14).padding(.vertical, 6)
        .frame(minHeight: ButtonSize.height(64, scale))
        .card(20)
        .accessibilityElement(children: .combine)
    }
}

/// While listening or writing down: the words, large, as they arrive.
struct WordsScreen: View {
    /// nil while the app writes the words down.
    let level: (() -> Double)?
    let words: String
    var hint: LocalizedStringKey?

    var body: some View {
        Fitting {
            VStack(alignment: .leading, spacing: 0) {
                if let level {
                    HStack(spacing: 14) {
                        LevelBars(level: level)
                        Text("Listening…").big(26).secondaryText()
                    }
                    .padding(.top, 20).padding(.bottom, 10)
                }
                if !words.isEmpty {
                    let parts = LiveWords.split(words)
                    // The word still forming is grey with dots under it.
                    Text("\(Text(verbatim: level == nil ? words : parts.settled))\(Text(verbatim: level == nil ? "" : parts.forming).foregroundStyle(Color.ink2).underline(pattern: .dot))")
                        .big(45, .bold, arabic: KurdishType.isArabicScript(words))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, level == nil ? 20 : 0)
                }
                if let hint { Text(hint).big(24).secondaryText().fixedSize(horizontal: false, vertical: true).padding(.top, 12) }
            }
        }
        .defaultScrollAnchor(.bottom)  // the newest words stay in view
    }
}

/// A yes/no question; the answers are the big buttons below it.
struct QuestionScreen: View {
    let message: String
    /// The person to call.
    var face: FamilyFace?
    let listen: (() -> Void)?
    var note = ""

    var body: some View {
        // When there isn't room for both, who is called matters more in words than as a picture.
        ViewThatFits(in: .vertical) {
            page(face).padding(.horizontal, 20)
            Fitting { page(nil) }
        }
    }

    private func page(_ face: FamilyFace?) -> some View {
        VStack(spacing: 0) {
            if let face {
                FacePicture(name: face.name, photo: face.photo)
                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                    .aspectRatio(1, contentMode: .fit)
                    .frame(minHeight: 96, idealHeight: 96, maxHeight: 230)
                    .padding(.top, 12)
            }
            Spacer(minLength: 12)
            Heading(text: message, listen: listen)
            SmallNote(text: note)
            Spacer(minLength: 12)
        }
    }
}

/// Something was done: what, and when.
struct DoneScreen: View {
    let done: DoneText
    let listen: (() -> Void)?
    var note = ""
    var removeFirst: (() -> Void)?
    /// What was heard; opens the text.
    var said: SaidCard?

    var body: some View {
        Fitting {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(systemName: "checkmark").font(.system(size: 46, weight: .bold)).foregroundStyle(Color.brand)
                        .frame(width: 96, height: 96)
                        .background(Color.toneTeal, in: Circle())
                        .accessibilityHidden(true)
                    Spacer()
                    if let listen { EarButton(action: listen) }
                }
                .padding(.top, 24)
                Text.big(done.heading, 40, .bold).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 14)
                // Above the card: two doses instead of one must not wait below the fold.
                if removeFirst != nil { SmallNote(text: note, remove: removeFirst) }
                if !done.title.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text.big(done.title, 32)
                        if !done.detail.isEmpty { Text.big(done.detail, 26).secondaryText() }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 22).padding(.vertical, 16)
                    .card(28)
                    .padding(.top, 16)
                }
                SmallNote(text: done.note)
                if removeFirst == nil { SmallNote(text: note) }
                if let said { said.padding(.top, 14) }
                Spacer(minLength: 0)
            }
        }
    }
}

/// Any other message, with things to tap when there is a choice.
struct MessageScreen<Options: View>: View {
    let message: String
    /// `message` is a key in the string catalog (an error), not Kurdish yet.
    var isKey = false
    let listen: (() -> Void)?
    /// The recording was cut off at its longest length, or what the app did before a correction.
    var note = ""
    var removeFirst: (() -> Void)?
    var said: SaidCard?
    @ViewBuilder let options: Options
    @Environment(\.mainHeight) private var mainHeight

    var body: some View {
        Fitting {
            VStack(alignment: .leading, spacing: 0) {
                Heading(text: message, isKey: isKey, listen: listen).padding(.top, 18)
                SmallNote(text: note, remove: removeFirst)
                Spacer(minLength: 12)
                VStack(spacing: mainHeight < 136 ? 8 : 12) { options }
                Spacer(minLength: 8)
                if let said { said.padding(.bottom, 8) }
            }
        }
    }
}

/// What was heard, to confirm or fix. Everything else waits behind "More".
struct TextScreen<More: View>: View {
    let text: AttributedString
    let length: Int
    let direction: LayoutDirection
    let listen: (() -> Void)?
    var note = ""
    let edit: () -> Void
    @Binding var showMore: Bool
    @ViewBuilder let more: More

    var body: some View {
        Fitting {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Last said").big(26).secondaryText().lineLimit(1).minimumScaleFactor(0.5)
                    Spacer(minLength: 8)
                    if let listen { EarButton(action: listen) }
                }
                .frame(minHeight: 64)
                .padding(.top, 12)
                Text(text).big(length > 110 ? 30 : 45, .bold, arabic: direction == .rightToLeft)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, direction)
                SmallNote(text: note)
                Spacer(minLength: 16)
                ButtonPair {
                    QuietButton(title: "Edit", icon: "pencil", action: edit)
                    QuietButton(title: "More", icon: showMore ? "chevron.up" : "ellipsis") { showMore.toggle() }
                }
                if showMore { VStack(alignment: .leading, spacing: 12) { more }.padding(.vertical, 12) }
            }
        }
    }
}

/// A quiet line under a message; nothing when it is empty.
private struct SmallNote: View {
    let text: String
    /// Deletes the reminder the note is about, after asking.
    var remove: (() -> Void)?
    var body: some View {
        if !text.isEmpty {
            Text.big(text, 22).secondaryText().fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
            if let remove { OptionRow(icon: "trash", title: Text("Cancel reminder").big(25), action: remove).padding(.top, 8) }
        }
    }
}

/// The message, large, with the speaker button beside it.
private struct Heading: View {
    let text: String
    var isKey = false
    let listen: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.mainHeight) private var mainHeight

    var body: some View {
        // The button goes under the words at the largest text sizes, so they aren't squeezed.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            (isKey ? Text(LocalizedStringKey(text)) : Text(verbatim: text))
                .big(text.count > 110 || text.count > 40 && mainHeight < 136 ? 26 : text.count > 40 ? 30 : 36, .bold, arabic: isKey ? nil : KurdishType.isArabicScript(text))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let listen { EarButton(action: listen) }
        }
    }
}

/// Reads the message aloud again.
struct EarButton: View {
    let action: () -> Void
    @Environment(\.buttonScale) private var scale
    var body: some View {
        Button(action: action) {
            Image(systemName: "speaker.wave.2.fill").font(.system(size: 27 * scale)).foregroundStyle(Color.brand)
                .environment(\.layoutDirection, .leftToRight)  // as in the design
                .frame(width: ButtonSize.height(64, scale), height: ButtonSize.height(64, scale))
                .background(Color.calmCard, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Read reply"))
    }
}

/// One large thing to tap.
struct OptionRow<Title: View>: View {
    var icon: String?
    let title: Title
    let action: () -> Void

    var body: some View {
        Button(action: action) { OptionLabel(icon: icon, title: title) }.buttonStyle(.plain)
    }
}

struct OptionLabel<Title: View>: View {
    var icon: String?
    let title: Title
    @Environment(\.mainHeight) private var mainHeight
    @Environment(\.buttonScale) private var scale

    var body: some View {
        HStack(spacing: 16) {
            if let icon {
                Image(systemName: icon).font(.system(size: 30 * scale)).foregroundStyle(Color.brand).frame(width: 38 * scale).accessibilityHidden(true)
            }
            title.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .environment(\.labelScale, scale)
        .padding(.horizontal, 18 * scale).padding(.vertical, 6 * scale)
        .frame(minHeight: ButtonSize.height(mainHeight < 136 ? 62 : 80, scale))  // three fit on a small phone
        .card(24)
    }
}

/// What was heard, under a reply. A tap opens the text to copy, share or edit.
struct SaidCard: View {
    let text: String
    let action: () -> Void
    @Environment(\.buttonScale) private var scale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text.big(text, 20, .medium).lineLimit(2).secondaryText()
                Spacer(minLength: 0)
                Image(systemName: "pencil").font(.system(size: 24 * scale, weight: .semibold)).foregroundStyle(Color.brand).accessibilityHidden(true)
            }
            .environment(\.labelScale, scale)
            .frame(minHeight: ButtonSize.height(60, scale))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Edit"))
    }
}

extension View {
    /// A flat card: no shadow, no border.
    func card(_ radius: CGFloat) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.calmCard, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Six bars that follow the microphone.
struct LevelBars: View {
    let level: () -> Double
    @State private var smoother = LevelSmoother()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let amplitude = reduceMotion ? 0.6 : smoother.next(level())
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 6) {
                ForEach(Array([14.0, 28, 42, 24, 36, 16].enumerated()), id: \.offset) { index, tall in
                    let ripple = 0.75 + 0.25 * sin(time * 6 + Double(index) * 1.7)
                    Capsule().frame(width: 7, height: max(8, tall * min(1, 0.25 + amplitude) * ripple))
                }
            }
            .frame(height: 42)
        }
        .foregroundStyle(Color.bars)
        .accessibilityHidden(true)
    }
}
