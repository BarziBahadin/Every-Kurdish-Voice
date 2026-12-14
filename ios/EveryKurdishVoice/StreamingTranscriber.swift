import AVFoundation
import SherpaOnnxC

/// A streaming transducer (sherpa-onnx) that turns audio into text while it arrives.
/// Not wired into the UI yet: it waits for an eligible Kurdish streaming model.
/// The model goes in Documents/streaming as encoder.onnx, decoder.onnx, joiner.onnx and tokens.txt.
final class StreamingTranscriber {
    enum Failure: LocalizedError {
        case missingModel, modelLoad

        var errorDescription: String? {
            switch self {
            case .missingModel: return "Copy the streaming model folder to Every Kurdish Voice in Files."
            case .modelLoad: return "The streaming speech model could not be loaded."
            }
        }
    }

    static let folder = URL.documentsDirectory.appendingPathComponent("streaming", isDirectory: true)
    private static let files = ["encoder.onnx", "decoder.onnx", "joiner.onnx", "tokens.txt"]
    // Trailing silence lets the encoder emit the last word once input ends.
    private static let tail = [Float](repeating: 0, count: 8_000)

    private let recognizer: OpaquePointer
    /// Compute time (feeding plus finalising) of the last `run`, for the latency bench's RTF.
    private(set) var lastBusyNs: UInt64 = 0

    /// `threads`: 2 in the app; the latency bench uses 1 to stand in for a mid-range phone.
    init(threads: Int32 = 2) throws {
        let paths = Self.files.map { Self.folder.appendingPathComponent($0).path }
        guard paths.allSatisfy(FileManager.default.fileExists) else { throw Failure.missingModel }
        var config = SherpaOnnxOnlineRecognizerConfig()
        config.feat_config = SherpaOnnxFeatureConfig(sample_rate: 16_000, feature_dim: 80)
        let created: OpaquePointer? = paths[0].withCString { encoder in
            paths[1].withCString { decoder in
                paths[2].withCString { joiner in
                    paths[3].withCString { tokens in
                        "cpu".withCString { provider in
                            "greedy_search".withCString { method in
                                config.model_config.transducer.encoder = encoder
                                config.model_config.transducer.decoder = decoder
                                config.model_config.transducer.joiner = joiner
                                config.model_config.tokens = tokens
                                config.model_config.num_threads = threads
                                config.model_config.provider = provider
                                config.decoding_method = method
                                return SherpaOnnxCreateOnlineRecognizer(&config)
                            }
                        }
                    }
                }
            }
        }
        guard let created else { throw Failure.modelLoad }
        recognizer = created
    }

    deinit { SherpaOnnxDestroyOnlineRecognizer(recognizer) }

    /// Feeds blocks as they arrive, reports each changed hypothesis and returns the final text.
    func run(_ blocks: AsyncStream<[Int16]>, onText: (String) async -> Void) async throws -> String {
        let stream = SherpaOnnxCreateOnlineStream(recognizer)
        defer { SherpaOnnxDestroyOnlineStream(stream) }
        var shown = ""
        var busy: UInt64 = 0, samples = 0
        for await block in blocks {
            try Task.checkCancellation()
            let start = DispatchTime.now().uptimeNanoseconds
            accept(block.map { Float($0) / 32_768 }, stream)
            let text = result(stream)
            busy += DispatchTime.now().uptimeNanoseconds - start
            samples += block.count
            if text != shown {
                shown = text
                await onText(text)
            }
        }
        try Task.checkCancellation()
        let start = DispatchTime.now().uptimeNanoseconds
        let text = finish(stream)
        lastBusyNs = busy + DispatchTime.now().uptimeNanoseconds - start
#if DEBUG
        let flush = DispatchTime.now().uptimeNanoseconds - start
        print("EKV_LIVE_COST samples=\(samples) busyMs=\(busy / 1_000_000) flushMs=\(flush / 1_000_000) rtf=\(Double(busy + flush) / 1e9 / max(1, Double(samples) / 16_000))")
#endif
        return text
    }

    /// Mean token log-probability of the last `transcribe`, for `DialectDetector`.
    private(set) var confidence: Double?

    /// Decodes a whole recording through the same streaming path.
    func transcribe(_ buffer: AVAudioPCMBuffer) throws -> String {
        guard let samples = buffer.floatChannelData?[0] else { throw HawramiTranscriber.Failure.invalidAudio }
        let stream = SherpaOnnxCreateOnlineStream(recognizer)
        defer { SherpaOnnxDestroyOnlineStream(stream) }
        accept(Array(UnsafeBufferPointer(start: samples, count: Int(buffer.frameLength))), stream)
        let text = finish(stream)
        confidence = SherpaOnnxGetOnlineStreamResult(recognizer, stream).flatMap { result in
            defer { SherpaOnnxDestroyOnlineRecognizerResult(result) }
            return result.pointee.json.flatMap { DialectDetector.meanLogProb(sherpaJSON: String(cString: $0)) }
        }
        guard !text.isEmpty else { throw HawramiTranscriber.Failure.emptyTranscript }
        return text
    }

    private func accept(_ samples: [Float], _ stream: OpaquePointer?) {
        SherpaOnnxOnlineStreamAcceptWaveform(stream, 16_000, samples, Int32(samples.count))
        while SherpaOnnxIsOnlineStreamReady(recognizer, stream) == 1 {
            SherpaOnnxDecodeOnlineStream(recognizer, stream)
        }
    }

    private func finish(_ stream: OpaquePointer?) -> String {
        accept(Self.tail, stream)
        SherpaOnnxOnlineStreamInputFinished(stream)
        accept([], stream)
        return result(stream)
    }

    private func result(_ stream: OpaquePointer?) -> String {
        guard let result = SherpaOnnxGetOnlineStreamResult(recognizer, stream) else { return "" }
        defer { SherpaOnnxDestroyOnlineRecognizerResult(result) }
        return result.pointee.text.map { String(cString: $0) }?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
