import AVFoundation
import SwiftUI
#if DEBUG
import CryptoKit
#endif

@main
struct EveryKurdishVoiceApp: App {
    var body: some Scene {
        WindowGroup {
            DictationView()
        }
    }
}

private struct DictationView: View {
    @StateObject private var dictation = DictationSession()
    @StateObject private var reminders = Reminders()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @AppStorage("continueRecordingInBackground") private var continueRecording = false
    @State private var confirmClear = false
    @State private var showSetup = false

    private var violet: Color {
        scheme == .dark ? Color(red: 0.79, green: 0.72, blue: 1) : Color(red: 0.31, green: 0.19, blue: 0.71)
    }
    private let gold = Color(red: 1, green: 0.83, blue: 0.42)
    private var hasResult: Bool { !dictation.transcript.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                GeometryReader { geometry in
                    ScrollView {
                        VStack(spacing: 22) {
                            if !reminders.message.isEmpty && !dictation.isRecording {
                                Text(reminders.message)
                                    .font(.headline)
                                    .padding(.horizontal)
                                    .accessibilityAddTraits(.isHeader)
                                if reminders.voiceUnavailable {
                                    Text("No matching Kurdish voice is available on this iPhone.")
                                        .font(.footnote).foregroundStyle(.secondary)
                                } else if !dictation.isBusy {
                                    Button {
                                        reminders.readReply(language: (hasResult ? dictation.resultModel : dictation.model).language)
                                    } label: {
                                        Label("Read reply", systemImage: "speaker.wave.2")
                                    }
                                }
                            }
                            if hasResult {
                                TranscriptReview(original: dictation.transcript, model: dictation.resultModel)
                                    .id(dictation.transcript)
#if DEBUG
                                    .background { if let event = dictation.replayEvent { ReplayFrame(event: event) } }
#endif
                            } else {
                                modelPicker
                                    .disabled(dictation.isBusy || dictation.isRecording)
                                Spacer(minLength: 0)
                                status
                                    .multilineTextAlignment(.center)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 20)
                        .frame(minHeight: geometry.size.height)
                        .frame(maxWidth: 600)
                        .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .task(id: dictation.preview) {
                        guard !dictation.preview.isEmpty, !hasResult else { return }
                        scroll.scrollTo("draft-end", anchor: .bottom)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack {
                    if reminders.waiting && !dictation.isRecording && !dictation.isBusy {
                        Text(reminders.confirming ? "Record yes, بەڵێ or erê within 60 seconds." : "Record your reply within 60 seconds.")
                            .multilineTextAlignment(.center)
                        Button("Discard change") { reminders.clear() }
                    }
                    controls
                }
            }
            .background {
                if dictation.isRecording {
                    LinearGradient(colors: [Color(red: 0.35, green: 0.22, blue: 0.76),
                                            Color(red: 0.19, green: 0.1, blue: 0.49)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .ignoresSafeArea()
                } else {
                    LinearGradient(colors: [violet.opacity(0.09), violet.opacity(0.015)],
                                   startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea()
                }
            }
            .navigationTitle("Every Kurdish Voice")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $reminders.showingList) { ReminderList(reminders: reminders) }
            .sheet(item: Binding(get: { reminders.showingList ? nil : reminders.draft },
                                 set: { reminders.draft = $0 })) { item in
                ReminderEditor(reminders: reminders, item: item)
            }
            .toolbar {
                if !dictation.isBusy && !dictation.isRecording {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Reminders") { reminders.clear(); reminders.showingList = true }
                            if !hasResult && !reminders.waiting {
                                Button("Voice level setup") { showSetup = true }
                            }
                            if dictation.threshold != nil {
                                Button("Delete voice level", role: .destructive) { dictation.threshold = nil }
                            }
                            Toggle("Stop after 1.2 seconds of quiet", isOn: $dictation.stopOnPause)
                            Toggle("Keep recording when locked or in another app", isOn: $continueRecording)
                            Button("New conversation") { reminders.newConversation(); dictation.reset() }
                        } label: { Label("Reminders and conversation", systemImage: "bell") }
                    }
                }

                if hasResult || !dictation.errorMessage.isEmpty {
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            if hasResult { confirmClear = true } else { dictation.reset() }
                        } label: {
                            Label("Clear", systemImage: "xmark")
                        }
                        .confirmationDialog("Clear this transcript?", isPresented: $confirmClear, titleVisibility: .visible) {
                            Button("Clear transcript", role: .destructive, action: { reminders.clear(); dictation.reset() })
                        }
                    }
                }
                if !hasResult && !dictation.isRecording && !dictation.isBusy {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Section("Hawrami samples") {
                                Button("Transcribe sample") { dictation.transcribeSample("hawrami-sample") }
                                Button("Transcribe comparison sample") { dictation.transcribeSample("hawrami-comparison") }
                            }
                        } label: {
                            Label("Audio samples", systemImage: "ellipsis")
                        }
                    }
                }
            }
        }
        .alert("Optional voice level setup", isPresented: $showSetup) {
            Button("Start 5-second setup") {
                reminders.clear()
                dictation.startRecording(calibrate: true)
            }
            Button("Skip", role: .cancel) {}
        } message: {
            Text("Pause briefly, then speak naturally. This adjusts draft and pause sensitivity. Only a loudness threshold stays on this iPhone until you delete it. No audio or voiceprint is saved.")
        }
        .onAppear { dictation.reminders = reminders }
        .task(id: dictation.model) { await dictation.preloadCTC() }
        .tint(violet)
        .preferredColorScheme(dictation.isRecording ? .dark : nil)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            if (!continueRecording || dictation.calibrating) && dictation.isRecording {
                dictation.interruptRecording()
                reminders.clear()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { event in
            if let type = event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
               type == AVAudioSession.InterruptionType.began.rawValue {
                dictation.interruptRecording()
                reminders.clear()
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
        }
#endif
    }

    private var modelPicker: some View {
        Picker("Speech model", selection: $dictation.model) {
            Text("Automatic · experimental").tag(SpeechModel.automatic)
            Text("Hawrami").tag(SpeechModel.hawrami)
            Text("Sorani").tag(SpeechModel.omniASR)
            Text("Kurmanji (Badini, Bakur)").tag(SpeechModel.kurmanji)
            Text("Southern Kurdish").tag(SpeechModel.southern)
            Text("Sorani · live").tag(SpeechModel.soraniLive)
        }
        .pickerStyle(.menu)
        .buttonStyle(.bordered)
        .controlSize(.large)
        .frame(maxWidth: 350)
        .padding(.horizontal, 24)
    }

    @ViewBuilder private var status: some View {
        if dictation.isRecording {
            VStack(spacing: 12) {
                RecordingMeter(session: dictation, gold: gold)
                if dictation.calibrating {
                    Text("Pause briefly, then speak naturally.").padding(.horizontal)
                } else if !dictation.preview.isEmpty {
                    Text("Live draft").font(.caption.bold()).foregroundStyle(gold)
                    Text(dictation.preview).font(.title2).padding(.horizontal)
                }
                if dictation.previewFailed {
                    Text("Preview unavailable. Stop for the final transcript.").padding(.horizontal)
                }
                Button("Discard recording") { dictation.discardRecording() }
                    .foregroundStyle(.white)
                    .id("draft-end")
            }
        } else if dictation.isBusy {
            if !dictation.preview.isEmpty {
                Text("Live draft").font(.caption.bold())
                Text(dictation.preview).font(.title2).padding(.horizontal)
#if DEBUG
                    .background { if let event = dictation.replayEvent { ReplayFrame(event: event) } }
#endif
            }
            ProgressView {
                Text(dictation.isTranscribing ? "Transcribing…" : "Checking microphone access…")
                    .font(.title3.weight(.medium))
                    .padding(.top, 12)
            }
            .controlSize(.large)
            .id("draft-end")
        } else if !dictation.errorMessage.isEmpty {
            VStack(spacing: 16) {
                Image(systemName: dictation.microphoneDenied ? "mic.slash.fill" : "exclamationmark.circle")
                    .font(.largeTitle)
                    .foregroundStyle(violet)
                    .accessibilityHidden(true)
                Text(dictation.errorMessage)
                    .font(.body)
                if dictation.microphoneDenied {
                    Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                }
            }
            .padding(.horizontal, 28)
        } else {
            VStack(spacing: 12) {
                Canvas { context, size in
                    let w = size.width, h = size.height
                    let sun = CGRect(x: w * 0.63, y: h * 0.08, width: h * 0.3, height: h * 0.3)
                    context.fill(Path(ellipseIn: sun), with: .color(gold))
                    for i in 0..<16 {
                        let t = CGFloat(i) / 15
                        var wave = Path()
                        wave.move(to: CGPoint(x: 0, y: h * (0.43 + 0.4 * t)))
                        wave.addCurve(to: CGPoint(x: w * 0.53, y: h * (0.52 + 0.34 * t)),
                                      control1: CGPoint(x: w * 0.24, y: h * (-0.18 + 0.85 * t)),
                                      control2: CGPoint(x: w * 0.32, y: h * (0.67 + 0.3 * t)))
                        wave.addCurve(to: CGPoint(x: w, y: h * (0.3 + 0.26 * t)),
                                      control1: CGPoint(x: w * 0.7, y: h * (0.41 + 0.37 * t)),
                                      control2: CGPoint(x: w * 0.83, y: h * (0.04 + 0.54 * t)))
                        context.stroke(wave, with: .color(violet.opacity(1 - t * 0.87)), lineWidth: 2)
                    }
                }
                .aspectRatio(2.25, contentMode: .fit)
                .accessibilityHidden(true)
                Text("Ready to record")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal)
                if dictation.threshold != nil {
                    Label("Voice level saved", systemImage: "waveform.badge.checkmark")
                }
                if continueRecording {
                    Text("Recording continues when locked or in another app.")
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)
                }
                if dictation.stopOnPause {
                    Text("Stops after 1.2 seconds of quiet.").foregroundStyle(.secondary)
                }
                Text("Speak for up to \(DictationSession.limit) seconds.")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            if dictation.isTranscribing {
                Button("Cancel", action: { reminders.clear(); dictation.reset() })
                    .frame(minHeight: 44)
            } else {
                Button {
                    if dictation.isRecording { dictation.stopRecording() } else { dictation.startRecording() }
                } label: {
                    Label(dictation.isRecording ? "Stop recording" : (reminders.confirming ? "Record confirmation" : reminders.waiting ? "Record reply" : hasResult ? "Record again" : "Start recording"),
                          systemImage: dictation.isRecording ? "stop.fill" : "mic.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(dictation.isRecording ? gold : violet)
                .foregroundStyle(dictation.isRecording || scheme == .dark ? Color.black : .white)
                .disabled(dictation.isBusy)
            }
            if !typeSize.isAccessibilitySize {
                Label("Processed on this iPhone", systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }
}

private struct RecordingMeter: View {
    let session: DictationSession
    let gold: Color
    @State private var levels = Array(repeating: 0.0, count: 56)
    @State private var elapsed = 0.0
    @ScaledMetric(relativeTo: .largeTitle) private var timerSize = 72.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            Label("Recording", systemImage: "record.circle")
                .font(.headline)
                .foregroundStyle(gold)
            Text(String(format: "00:%04.1f", elapsed))
                .font(.system(size: timerSize, weight: .medium, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.25)
                .accessibilityLabel("\(Int(elapsed)) seconds recorded")
            Text("\(session.calibrating ? 5 : DictationSession.limit)-second limit")
            if !reduceMotion {
                HStack(spacing: 3) {
                    ForEach(levels.indices, id: \.self) { i in
                        Capsule().fill(gold).frame(height: max(4, levels[i] * 125))
                    }
                }
                .frame(height: 125)
                .padding(.top, 24)
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 24)
        .task {
            while !Task.isCancelled, let recorder = session.recorder {
                elapsed = recorder.currentTime
                if !reduceMotion {
                    levels.removeFirst()
                    levels.append(recorder.level)
                }
                try? await Task.sleep(for: .milliseconds(100))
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

private struct TranscriptReview: View {
    let original: String
    let model: SpeechModel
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
        VStack(alignment: .leading, spacing: 20) {
            Text("Transcript")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text(model.rawValue)
                .foregroundStyle(.secondary)
            if let revision, revision != original {
                Picker("Transcript version", selection: $showOriginal) {
                    Text("Reviewed").tag(false)
                    Text("Original").tag(true)
                }
                .pickerStyle(.segmented)
            }
            Divider()
            Text(highlighted(displayed))
                .font(.title)
                .lineSpacing(8)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.layoutDirection, direction)
            if !showOriginal, let suggestion, let revision {
                let word = String(revision[suggestion.range])
                let start = revision.distance(from: revision.startIndex, to: suggestion.range.lowerBound)
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(suggestion.label) · \(word)").font(.headline)
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack {
                            Button("Keep") { review(revision, from: start + word.count) }
                            ForEach(suggestion.options, id: \.self) { option in
                                Button(option) {
                                    let updated = revision.replacingCharacters(in: suggestion.range, with: option)
                                    review(updated, from: start + option.count)
                                }
                                .accessibilityLabel("Replace \(word) with \(option)")
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            HStack {
                Button {
                    draft = displayed
                    editing = true
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Spacer()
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
                ShareLink(item: displayed)
                    .labelStyle(.iconOnly)
            }
            .controlSize(.large)
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 24)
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
                        .accessibilityLabel("Transcript")
                    if model != .kurmanji && (draft.contains("ي") || draft.contains("ك")) {
                        Button("Use Kurdish letters (ي → ی, ك → ک)") {
                            draft = draft.replacingOccurrences(of: "ي", with: "ی")
                                .replacingOccurrences(of: "ك", with: "ک")
                        }
                    }
                }
                .padding()
                .navigationTitle("Edit transcript")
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
        didSet { reminders?.clear(); reset() }
    }
    @Published private(set) var resultModel = SpeechModel.hawrami
    @Published private(set) var preview = ""
    @Published private(set) var previewFailed = false
    @Published var stopOnPause = false
    @Published private(set) var calibrating = false
    @Published var threshold = UserDefaults.standard.object(forKey: "voiceLevel") as? Double {
        didSet { UserDefaults.standard.set(threshold, forKey: "voiceLevel") }
    }
    private var previewTask: Task<Void, Never>?
    private var liveTask: Task<String, Error>?
    @Published private(set) var transcript = ""
    @Published private(set) var errorMessage = ""
    @Published private(set) var isTranscribing = false
    @Published private(set) var isRecording = false
    static let limit = 29
    @Published private(set) var microphoneDenied = false
    @Published private var isRequestingPermission = false
    private(set) var recorder: Microphone?
    private var transcriptionTask: Task<Void, Never>?
    weak var reminders: Reminders?
    private let recognizer = LocalRecognizer()

#if DEBUG
    private var replayID: UUID?
    private(set) var replayEvent: String?
    private var interruptedReplay: UUID?
    private var replayPassed = true
#endif

    var isBusy: Bool { isTranscribing || isRequestingPermission }

    func preloadCTC() async {
        guard model == .automatic || model == .omniASR else { return }
#if DEBUG
        // Keep command-line benchmarks cold and report their own session startup.
        guard !ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--") }) else { return }
#endif
        await recognizer.prepare(model: model, url: OmniASRTranscriber.folder)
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
    }

    func transcribeSample(_ resource: String) {
        guard !isBusy, !isRecording else { return }
        reset()
        reminders?.clear()
        guard let sample = Bundle.main.url(forResource: resource, withExtension: "wav") else {
            errorMessage = "The Hawrami sample is missing from this build."
            return
        }
        transcribe(sample, temporaryRecording: false)
    }

    func startRecording(calibrate: Bool = false) {
        guard !isBusy, !isRecording else { return }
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
        if isTranscribing && reminders?.waiting == true { reset() }
        guard let recorder else { return }
        recorder.cancel()
        finishRecording(at: recorder.url, error: CancellationError())
    }

    func discardRecording() {
        interruptRecording()
        reminders?.clear()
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
            reminders?.clear()
            try? FileManager.default.removeItem(at: url)
            errorMessage = error is CancellationError ? "Recording stopped before it was ready. Try again." : error.localizedDescription
            return
        }
        if setup {
            if let calibration { threshold = calibration }
            else { errorMessage = "Couldn’t separate your voice from the room. Pause, then speak for a few seconds." }
            return
        }
        if let live { finishLive(live, url: url) } else { transcribe(url, temporaryRecording: true) }
    }

    /// The streaming pass already heard every sample, so its flushed result is the final text.
    private func finishLive(_ live: Task<String, Error>, url: URL) {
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
                await reminders?.receive(text)
            } catch {
                guard !Task.isCancelled else { return }
                reminders?.clear()
                errorMessage = error.localizedDescription
            }
        }
    }

    private func transcribe(_ url: URL, temporaryRecording: Bool) {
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
                if temporaryRecording { await reminders?.receive(text) }
            } catch {
                guard !Task.isCancelled else { return }
                reminders?.clear()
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
            print("EKV_DEVICE_METRICS file=\(clip.lastPathComponent) seconds=\(ProcessInfo.processInfo.systemUptime - start) peak_bytes=\(peakBytes)")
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

    func checkRecovery() async {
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

    private func streamingDecoder() throws -> StreamingTranscriber {
        if let streaming { return streaming }
        let decoder = try StreamingTranscriber()
        streaming = decoder
        return decoder
    }

    /// Feeds live blocks through the streaming model and returns its final text.
    func live(_ blocks: AsyncStream<[Int16]>, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        let text = try await streamingDecoder().run(blocks) { await onText($0) }
        guard !text.isEmpty else { throw HawramiTranscriber.Failure.emptyTranscript }
        return text
    }

    func release(_ url: URL) {
        if whisper?.url == url { whisper = nil }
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

    private func decode(_ buffer: AVAudioPCMBuffer, model: SpeechModel, url: URL, isDraft: Bool = false) throws -> String {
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
