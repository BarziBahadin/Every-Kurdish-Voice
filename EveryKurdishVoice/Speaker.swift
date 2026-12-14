import AVFoundation
import SherpaOnnxC

/// Reads Kurdish text aloud, offline, with a sherpa-onnx VITS voice (see .scratch/tts/README.md).
/// Not wired into the UI yet. The voice goes in Documents/tts/<variety> as model.onnx and tokens.txt.
/// Needs the sherpa-onnx build WITH text-to-speech: the current no-tts build links,
/// but its SherpaOnnxCreateOfflineTts returns nil, so init throws `.modelLoad`.
actor Speaker {
    enum Variety: String { case sorani, kurmanji }

    enum Failure: LocalizedError {
        case missingModel, modelLoad, audio

        var errorDescription: String? {
            switch self {
            case .missingModel: return "Copy the voice folder to Every Kurdish Voice in Files."
            case .modelLoad: return "The Kurdish voice could not be loaded."
            case .audio: return "The phone could not play the Kurdish voice."
            }
        }
    }

    static func folder(_ variety: Variety) -> URL {
        URL.documentsDirectory.appendingPathComponent("tts/\(variety.rawValue)", isDirectory: true)
    }

    let variety: Variety
    private let tts: OpaquePointer
    private let format: AVAudioFormat
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()

    /// `speed` above 1 talks faster. 0.9 by default: older listeners, and times were heard better slower.
    init(_ variety: Variety, speed: Float = 0.9) throws {
        let model = Self.folder(variety).appendingPathComponent("model.onnx").path
        let tokens = Self.folder(variety).appendingPathComponent("tokens.txt").path
        guard [model, tokens].allSatisfy(FileManager.default.fileExists) else { throw Failure.missingModel }
        let espeak = Self.folder(variety).appendingPathComponent("espeak-ng-data").path
        let dataDir = FileManager.default.fileExists(atPath: espeak) ? espeak : ""
        var config = SherpaOnnxOfflineTtsConfig()
        config.max_num_sentences = 1
        config.silence_scale = 0.2
        let created: OpaquePointer? = model.withCString { model in
            tokens.withCString { tokens in
                dataDir.withCString { dataDir in
                    "cpu".withCString { provider in
                        config.model.vits.model = model
                        config.model.vits.tokens = tokens
                        config.model.vits.data_dir = dataDir
                        config.model.vits.noise_scale = 0.667
                        config.model.vits.noise_scale_w = 0.8
                        config.model.vits.length_scale = 1 / max(speed, 0.5)
                        config.model.num_threads = 2
                        config.model.provider = provider
                        return SherpaOnnxCreateOfflineTts(&config)
                    }
                }
            }
        }
        guard let created else { throw Failure.modelLoad }
        guard let format = AVAudioFormat(standardFormatWithSampleRate:
                Double(SherpaOnnxOfflineTtsSampleRate(created)), channels: 1) else {
            SherpaOnnxDestroyOfflineTts(created)
            throw Failure.audio
        }
        self.variety = variety
        self.tts = created
        self.format = format
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    deinit { SherpaOnnxDestroyOfflineTts(tts) }

    /// Speaks sentence by sentence, so the first sentence plays while the next is made.
    /// Returns when the last sentence has been heard. Cancel the task to stop early.
    func speak(_ text: String) async throws {
        try start()
        defer { player.stop() }
        var heard: [Task<Void, Never>] = []
        for sentence in Self.sentences(Self.normalised(text, variety)) {
            try Task.checkCancellation()
            guard let buffer = render(sentence) else { continue }
            let player = player
            heard.append(Task { await player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) })
        }
        for done in heard {
            try Task.checkCancellation()
            await done.value
        }
    }

    /// Writes the spoken text to a 16-bit WAV file, for tests on the Mac or phone.
    func save(_ text: String, to url: URL) throws {
        let buffers = Self.sentences(Self.normalised(text, variety)).compactMap(render)
        let file = try AVAudioFile(forWriting: url, settings: format.settings,
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        for buffer in buffers { try file.write(from: buffer) }
    }

    private func start() throws {
        let session = AVAudioSession.sharedInstance()
        // Keep the microphone's play-and-record session if it is running; otherwise just play.
        if session.category != .playAndRecord {
            try session.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        }
        try session.setActive(true)
        if !engine.isRunning { try engine.start() }
        player.play()
    }

    private func render(_ sentence: String) -> AVAudioPCMBuffer? {
#if DEBUG
        let start = DispatchTime.now().uptimeNanoseconds
#endif
        var config = SherpaOnnxGenerationConfig()
        config.speed = 1
        config.silence_scale = 0.2
        guard let audio = sentence.withCString({ SherpaOnnxOfflineTtsGenerateWithConfig(tts, $0, &config, nil, nil) })
        else { return nil }
        defer { SherpaOnnxDestroyOfflineTtsGeneratedAudio(audio) }
        let count = Int(audio.pointee.n)
        guard count > 0, let samples = audio.pointee.samples,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        channel.update(from: samples, count: count)
        buffer.frameLength = AVAudioFrameCount(count)
#if DEBUG
        let ms = (DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
        print("EKV_TTS_COST chars=\(sentence.count) audioMs=\(count * 1_000 / Int(format.sampleRate)) renderMs=\(ms)")
#endif
        return buffer
    }

    /// Character voices read letters, not digits (dropped for now) or Arabic-keyboard look-alikes.
    /// The Sorani voice knows Arabic punctuation (؟ ، ؛), so Latin marks become Arabic ones.
    /// It was trained on decomposed text: ئ is ي plus a hamza mark, so the text is decomposed too.
    /// Southern Kurdish and Hawrami use this voice too: their extra letters ۊ ڎ ۉ become the nearest Sorani ones.
    static func normalised(_ text: String, _ variety: Variety) -> String {
        switch variety {
        case .kurmanji:
            return text.lowercased()
        case .sorani:
            var text = text
            for (from, to) in [("ۊ", "وو"), ("ڎ", "د"), ("ۉ", "و"), ("ي", "ی"), ("ى", "ی"), ("ك", "ک"), ("ة", "ە"), ("ه\u{200C}", "ە"),
                               ("\u{200C}", ""), ("ـ", ""), ("?", "؟"), (",", "،"), (";", "؛")] {
                text = text.replacingOccurrences(of: from, with: to)
            }
            return text.decomposedStringWithCanonicalMapping
        }
    }

    /// Splits after sentence ends, keeping the mark for the tune, so long answers start playing quickly.
    static func sentences(_ text: String) -> [String] {
        var sentences: [String] = [], current = ""
        for character in text {
            if character != "\n" { current.append(character) }
            if ".!?؟\n".contains(character) {
                sentences.append(current)
                current = ""
            }
        }
        sentences.append(current)
        return sentences.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains(where: \.isLetter) }
    }
}

#if DEBUG
extension Speaker {
    /// Phone test (--speak-test): loads each voice, writes WAVs to Documents/tts-out and plays two lines aloud.
    static func phoneTest() async {
        let lines: [Variety: [String]] = [
            .sorani: [Reply.listening.text(.sorani), Reply.reminderSet(hour: 9, minute: 30).text(.sorani),
                      Reply.notUnderstood.text(.sorani), "زانایان دەڵێن ئەو تەقینەوەی بەهۆی پێکدادانەکە ڕوویدا زۆر گەورە بوو."],
            .kurmanji: [Reply.listening.text(.kurmanji), Reply.reminderSet(hour: 9, minute: 30).text(.kurmanji),
                        Reply.notUnderstood.text(.kurmanji), "Wexta dermanê te hat."],
        ]
        let out = URL.documentsDirectory.appendingPathComponent("tts-out", isDirectory: true)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        for variety in [Variety.sorani, .kurmanji] {
            let start = DispatchTime.now().uptimeNanoseconds
            do {
                let speaker = try Speaker(variety)
                print("EKV_TTS_LOAD variety=\(variety.rawValue) ms=\((DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)")
                for (n, line) in lines[variety, default: []].enumerated() {
                    try await speaker.save(line, to: out.appendingPathComponent("\(variety.rawValue)-\(n).wav"))
                }
                for line in lines[variety, default: []].prefix(2) {
                    let played = DispatchTime.now().uptimeNanoseconds
                    try await speaker.speak(line)
                    print("EKV_TTS_PLAYED variety=\(variety.rawValue) ms=\((DispatchTime.now().uptimeNanoseconds - played) / 1_000_000)")
                }
            } catch {
                print("EKV_TTS_ERROR variety=\(variety.rawValue) \(error)")
            }
        }
        print("EKV_TTS_DONE")
    }
}
#endif

/// What the app says aloud: short, warm and simple, for older listeners.
/// Draft wording; a native speaker of each variety should check it (see .scratch/tts/phrases.md).
enum Reply {
    case listening, wait, done, cancelled, notUnderstood, notFound
    case confirm(String)               // repeats the request back before acting
    case calling(String)               // a name or a family word, e.g. کوڕەکەت / kurê te
    case reminderSet(hour: Int, minute: Int)  // 24-hour clock
    case reminderDue(String)

    func text(_ variety: Speaker.Variety) -> String {
        let sorani = variety == .sorani
        switch self {
        case .listening: return sorani ? "بەڵێ، گوێم لێتە." : "Erê, ez guhdarî te dikim."
        case .wait: return sorani ? "تۆزێک چاوەڕێ بکە." : "Hinekî li bendê be."
        case .done: return sorani ? "باشە، کرا." : "Temam, hat kirin."
        case .cancelled: return sorani ? "باشە، نایکەم." : "Baş e, ez nakim."
        case .notUnderstood:
            return sorani ? "ببورە، تێنەگەیشتم. تکایە دووبارەی بکەرەوە."
                          : "Bibore, min fêm nekir. Ji kerema xwe dîsa bêje."
        case .notFound: return sorani ? "ببورە، ئەو ناوەم نەدۆزییەوە." : "Bibore, min ew nav nedît."
        case .confirm(let request): return sorani ? "باشە، گوتت: \(request). ڕاستە؟" : "Baş e, te got: \(request). Rast e?"
        case .calling(let name): return sorani ? "ئێستا پەیوەندی بە \(name) دەکەم." : "Niha ez li \(name) digerim."
        case .reminderSet(let hour, let minute):
            let time = Self.time(hour, minute, variety)
            return sorani ? "باشە، کاتژمێر \(time)، بیرت دەخەمەوە." : "Baş e, saet \(time), ez ê bînim bîra te."
        case .reminderDue(let item): return sorani ? "کاتی \(item) هات." : "Wexta \(item) hat."
        }
    }

    /// "nine and a half, morning": the voices can't read digits. The commas add short pauses,
    /// which made spoken times easier to hear in the Mac round-trip test (.scratch/tts/README.md).
    static func time(_ hour: Int, _ minute: Int, _ variety: Speaker.Variety) -> String {
        let sorani = variety == .sorani
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        let and = sorani ? " و " : " û "
        let minutes = minute == 0 ? "" : minute == 30 ? and + (sorani ? "نیو" : "nîv")
            : and + words(minute, variety) + (sorani ? " خولەک" : " deqîqe")
        let part: String
        switch hour {
        case 5..<12: part = sorani ? "بەیانی" : "sibehê"
        case 12..<17: part = sorani ? "دوای نیوەڕۆ" : "piştî nîvro"
        case 17..<21: part = sorani ? "ئێوارە" : "êvarê"
        default: part = sorani ? "شەو" : "şevê"
        }
        return words(twelve, variety) + minutes + (sorani ? "، " : ", ") + part
    }

    /// Numbers 1 to 59 in words.
    static func words(_ n: Int, _ variety: Speaker.Variety) -> String {
        let sorani = variety == .sorani
        let ones = sorani
            ? ["", "یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "دوازدە",
               "سیازدە", "چواردە", "پازدە", "شازدە", "حەڤدە", "هەژدە", "نۆزدە"]
            : ["", "yek", "du", "sê", "çar", "pênc", "şeş", "heft", "heşt", "neh", "deh", "yazdeh", "dozdeh",
               "sêzdeh", "çardeh", "panzdeh", "şanzdeh", "hivdeh", "hejdeh", "nozdeh"]
        let tens = sorani ? ["", "", "بیست", "سی", "چل", "پەنجا"] : ["", "", "bîst", "sî", "çil", "pêncî"]
        guard (1..<60).contains(n) else { return "" }
        if n < 20 { return ones[n] }
        return tens[n / 10] + (n % 10 == 0 ? "" : (sorani ? " و " : " û ") + ones[n % 10])
    }
}
