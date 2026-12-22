import AVFoundation
import Foundation
import whisper

final class HawramiTranscriber {
    enum Model { case hawrami, kurmanji, southern }

    enum Failure: LocalizedError {
        case missingModel, missingFile(String), invalidAudio, modelLoad, inference, emptyTranscript

        var errorDescription: String? {
            switch self {
            case .missingModel: return "The offline speech model is missing from this build."
            case .missingFile(let name): return "Copy \(name) to Every Kurdish Voice in Files."
            case .invalidAudio: return "Use a short mono recording at 16 kHz."
            case .modelLoad: return "The offline speech model could not be loaded."
            case .inference: return "Transcription failed. Try the recording again."
            case .emptyTranscript: return "No speech was transcribed. Try speaking clearly and closer to the microphone."
            }
        }
    }

    static func loadPCM(_ audioURL: URL) throws -> AVAudioPCMBuffer {
        let audio = try AVAudioFile(forReading: audioURL)
        let format = audio.processingFormat
        guard format.sampleRate == 16_000, format.channelCount == 1,
              audio.length > 0, audio.length <= 29 * 16_000,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(audio.length)) else {
            throw Failure.invalidAudio
        }
        try audio.read(into: buffer)
        guard buffer.frameLength > 0, let samples = buffer.floatChannelData?[0] else {
            throw Failure.invalidAudio
        }
        guard UnsafeBufferPointer(start: samples, count: Int(buffer.frameLength)).contains(where: { $0 != 0 }) else {
            throw Failure.emptyTranscript
        }
        return buffer
    }

    private let model: Model
    private let context: OpaquePointer
    /// Mean token log-probability of the last `transcribe`, for `DialectDetector`.
    private(set) var confidence: Double?

    /// The model's file; throws when it isn't on the phone.
    static func file(_ model: Model) throws -> URL {
        if model == .hawrami {
            guard let bundled = Bundle.main.url(forResource: "hawrami-base", withExtension: "bin") else {
                throw Failure.missingModel
            }
            return bundled
        }
        let name = model == .kurmanji ? "kurmanji-q5_1.bin" : "southern-q5_1.bin"
        let url = URL.documentsDirectory.appendingPathComponent(name)
        guard (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) == 190_085_504 else {
            throw Failure.missingFile(name)
        }
        return url
    }

    init(model: Model) throws {
        self.model = model
        let modelURL = try Self.file(model)
        var options = whisper_context_default_params()
        options.use_gpu = model != .hawrami
#if DEBUG
        if model == .hawrami && ProcessInfo.processInfo.arguments.contains("--hawrami-metal") {
            options.use_gpu = true
        }
#endif
        guard let context = modelURL.path.withCString({ whisper_init_from_file_with_params($0, options) }) else {
            throw Failure.modelLoad
        }
        self.context = context
    }

    deinit { whisper_free(context) }

    func transcribe(_ buffer: AVAudioPCMBuffer, isDraft: Bool) throws -> String {
        guard buffer.frameLength > 0, let raw = buffer.floatChannelData?[0] else { throw Failure.invalidAudio }
        var audio = Array(UnsafeBufferPointer(start: raw, count: Int(buffer.frameLength)))
        // Whisper invents text for audio without speech.
        guard SilenceGate.hasSpeech(audio.map { Int16(max(-1, min(1, $0)) * 32_767) }) else { throw Failure.emptyTranscript }
        let frames = audio.count

        // whisper.cpp 1.7.5 skips encoding at 100 mel frames or fewer.
        let inputFrames = max(frames, 16_320)

        var parameters = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        try Task.checkCancellation()
        parameters.abort_callback = { _ in Task.isCancelled }
        parameters.n_threads = 2
        parameters.translate = false
        parameters.no_context = true
        parameters.no_timestamps = true
        if isDraft {
            // A newer window replaces this one. Don't retry it at multiple temperatures.
            parameters.temperature_inc = 0
            parameters.greedy.best_of = 1
            parameters.n_threads = 4
            // Short contexts can loop. Bound generation and return to the trained
            // encoder context as soon as there is enough real audio for Whisper.
            parameters.max_tokens = max(10, Int32(frames / 800))
            if frames < 16_320 {
                parameters.audio_ctx = 64
                assert(Int(parameters.audio_ctx) * 320 >= inputFrames)
            }
        }
        parameters.print_progress = false
        parameters.print_realtime = false
        parameters.print_timestamps = false
        // These are decoder tokens for each fine-tune. Translation stays off.
        let token: String
        switch model {
        case .hawrami: token = "fa"
        case .kurmanji: token = "tr"
        case .southern: token = "nl"
        }
        let status = token.withCString { language -> Int32 in
            parameters.language = language
            audio += [Float](repeating: 0, count: inputFrames - frames)
            return whisper_full(context, parameters, audio, Int32(inputFrames))
        }
        try Task.checkCancellation()
        guard status == 0 else { throw Failure.inference }

        let segments = (0..<whisper_full_n_segments(context)).compactMap { index in
            whisper_full_get_segment_text(context, index).map { String(cString: $0) }
        }
        let transcript = segments.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !transcript.isEmpty else { throw Failure.emptyTranscript }
        // Mean log-probability of the text tokens (special tokens sit at and above end-of-text).
        let eot = whisper_token_eot(context)
        var logProbs: [Double] = []
        for segment in 0..<whisper_full_n_segments(context) {
            for token in 0..<whisper_full_n_tokens(context, segment) where whisper_full_get_token_id(context, segment, token) < eot {
                logProbs.append(log(max(Double(whisper_full_get_token_p(context, segment, token)), 1e-9)))
            }
        }
        confidence = logProbs.isEmpty ? nil : logProbs.reduce(0, +) / Double(logProbs.count)
        if isDraft {
            // Never publish a forced cutoff. Keep the last draft until a complete decode.
            let count = whisper_full_n_tokens(context, 0)
            guard count > 0, whisper_full_get_token_id(context, 0, count - 1) == whisper_token_eot(context) else {
                throw Failure.emptyTranscript
            }
            if frames < 16_320 {
                let words = transcript.split(whereSeparator: \.isWhitespace)
                guard Set(words).count == words.count else { throw Failure.emptyTranscript }
            }
        }
        return transcript
    }
}
