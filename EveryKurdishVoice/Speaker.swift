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

    /// `speed` above 1 talks faster; older listeners may want 0.9.
    init(_ variety: Variety, speed: Float = 1) throws {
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
    static func normalised(_ text: String, _ variety: Variety) -> String {
        switch variety {
        case .kurmanji:
            return text.lowercased()
        case .sorani:
            var text = text
            for (from, to) in [("ي", "ی"), ("ى", "ی"), ("ك", "ک"), ("ة", "ە"), ("ه\u{200C}", "ە"),
                               ("\u{200C}", ""), ("ـ", ""), ("?", "؟"), (",", "،"), (";", "؛")] {
                text = text.replacingOccurrences(of: from, with: to)
            }
            return text
        }
    }

    /// Splits at sentence ends so long answers start playing quickly.
    static func sentences(_ text: String) -> [String] {
        text.split(whereSeparator: { ".!?؟\n".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.contains(where: \.isLetter) }
    }
}
