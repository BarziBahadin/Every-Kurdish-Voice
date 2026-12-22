import AVFoundation
import SherpaOnnxC

/// Reads Kurdish text aloud, offline, with a sherpa-onnx VITS voice (see .scratch/tts/README.md).
/// Numbers and letters are prepared by SpokenText.swift. The voice goes in Documents/tts/<variety>
/// as model.onnx and tokens.txt. Needs the sherpa-onnx build WITH text-to-speech: with the no-tts
/// build, SherpaOnnxCreateOfflineTts returns nil and init throws `.modelLoad`.
actor Speaker {
    typealias Variety = VoiceVariety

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

    static func installed(_ variety: Variety) -> Bool {
        ["model.onnx", "tokens.txt"].allSatisfy { FileManager.default.fileExists(atPath: folder(variety).appendingPathComponent($0).path) }
    }

    let variety: Variety
    private var turn = 0  // counts speak calls, so only the newest one cleans up
    private let tts: OpaquePointer
    private let format: AVAudioFormat
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()

    /// `speed` above 1 talks faster. 0.9 by default: older listeners, and times were heard better slower.
    init(_ variety: Variety, speed: Float = 0.9) throws {
        guard Self.installed(variety) else { throw Failure.missingModel }
        let model = Self.folder(variety).appendingPathComponent("model.onnx").path
        let tokens = Self.folder(variety).appendingPathComponent("tokens.txt").path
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
    /// A newer reply replaces an older one: the older call stops and leaves the newer one playing.
    func speak(_ text: String) async throws {
        turn += 1
        let mine = turn
        player.stop()  // drops whatever an older reply still had queued
        try start()
        defer {
            if turn == mine { finish() }
        }
        // Scheduled right here on the actor, so nothing lands after a newer reply's stop.
        // Each buffer reports when it has been heard, or when stop() drops it.
        let (heard, signal) = AsyncStream<Void>.makeStream()
        var count = 0, length = 0.0
        for sentence in SpokenText.sentences(SpokenText.normalised(text, variety)) {
            try Task.checkCancellation()
            guard let buffer = render(sentence) else { continue }
            player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in signal.yield() }
            count += 1
            length += Double(buffer.frameLength) / format.sampleRate
        }
        // A phone call or a new headset stops the engine, and then nothing reports: don't wait longer than the audio lasts.
        let limit = Task { [length] in
            try await Task.sleep(for: .seconds(length + 2))
            signal.finish()
        }
        defer { limit.cancel() }
        for await _ in heard.prefix(count) { try Task.checkCancellation() }
    }

    /// Writes the spoken text to a 16-bit WAV file, for tests on the Mac or phone.
    func save(_ text: String, to url: URL) throws {
        let buffers = SpokenText.sentences(SpokenText.normalised(text, variety)).compactMap(render)
        let file = try AVAudioFile(forWriting: url, settings: format.settings,
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        for buffer in buffers { try file.write(from: buffer) }
    }

    /// Stops playback and gives the audio back, so music or podcasts get loud again.
    /// The microphone's play-and-record session stays active: wake listening needs it.
    private func finish() {
        player.stop()
        let session = AVAudioSession.sharedInstance()
        if session.category != .playAndRecord {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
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
