import AVFoundation

@MainActor
final class Microphone {
    let url: URL
    private let engine = AVAudioEngine()
    private var input: AsyncThrowingStream<AVAudioPCMBuffer, Error>.Continuation?
    private var configurationObserver: NSObjectProtocol?
    private var worker: Task<Void, Never>?
    private var timeout: Task<Void, Never>?
    private(set) var currentTime = 0.0
    private(set) var level = 0.0
    private(set) var calibratedThreshold: Double?
    /// The recording was stopped at its longest length.
    private(set) var reachedLimit = false

    init(url: URL) {
        self.url = url
    }

    func start(seconds: Int, window: SpeechWindow, stopOnPause: Bool,
               completion: @escaping @MainActor (Error?) -> Void) throws {
        let node = engine.inputNode
        let format = node.outputFormat(forBus: 0)
        guard format.sampleRate >= 100, format.channelCount > 0,
              format.commonFormat == .pcmFormatFloat32, !format.isInterleaved else {
            throw HawramiTranscriber.Failure.invalidAudio
        }
        let size = AVAudioFrameCount(format.sampleRate / 100)
        let (stream, queue) = AsyncThrowingStream<AVAudioPCMBuffer, Error>.makeStream(
            bufferingPolicy: .bufferingOldest(100))
        input = queue
#if DEBUG
        let probe = LatencyBench.TapProbe("recording", rate: format.sampleRate)
#endif
        node.installTap(onBus: 0, bufferSize: size, format: format) { @Sendable buffer, _ in
#if DEBUG
            probe.add(frames: Int(buffer.frameLength))
#endif
            // Tap buffers are borrowed and iOS may deliver more than the requested 10 ms.
            var offset: AVAudioFrameCount = 0
            while offset < buffer.frameLength {
                let count = min(size, buffer.frameLength - offset)
                guard let copy = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
                      let source = buffer.floatChannelData, let destination = copy.floatChannelData else {
                    queue.finish(throwing: HawramiTranscriber.Failure.invalidAudio)
                    return
                }
                copy.frameLength = count
                for channel in 0..<Int(format.channelCount) {
                    destination[channel].update(from: source[channel] + Int(offset), count: Int(count))
                }
                switch queue.yield(copy) {
                case .enqueued: offset += count
                case .dropped:
                    queue.finish(throwing: CaptureError.overflow)
                    return
                default: return
                }
            }
        }
        do {
            try engine.start()
        } catch {
            stop()
            throw error
        }
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { _ in
            queue.finish(throwing: CaptureError.routeChange)
        }
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.reachedLimit = true
            self?.stop()
        }
        worker = Task.detached(priority: .userInitiated) { [weak self, url] in
            defer {
                window.previews.finish()
                window.live?.finish()
            }
            do {
                let threshold = try await Self.write(stream, format: format, url: url, seconds: seconds,
                                     window: window, stopOnPause: stopOnPause) { time, power in
                    self?.currentTime = time
                    self?.level = power
                    if time >= Double(seconds) { self?.reachedLimit = true }
                }
                try Task.checkCancellation()
                await MainActor.run { [weak self] in
                    self?.calibratedThreshold = threshold
                    completion(nil)
                }
            } catch {
                try? FileManager.default.removeItem(at: url)
                if !Task.isCancelled { await completion(error) }
            }
        }
    }

    func stop() {
        timeout?.cancel()
        guard let input else { return }
        self.input = nil
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
            self.configurationObserver = nil
        }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        input.finish()
    }

    func cancel() {
        worker?.cancel()
        stop()
    }

    private enum CaptureError: LocalizedError {
        case overflow, routeChange
        var errorDescription: String? {
            switch self {
            case .overflow: return "Audio processing fell behind. Please record again."
            case .routeChange: return "Audio device changed. Please record again."
            }
        }
    }

    private nonisolated static func write(
        _ stream: AsyncThrowingStream<AVAudioPCMBuffer, Error>, format: AVAudioFormat,
        url: URL, seconds: Int, window: SpeechWindow, stopOnPause: Bool,
        progress: @MainActor (Double, Double) -> Void
    ) async throws -> Double? {
        guard let pcm = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000,
                                      channels: 1, interleaved: true),
              let converter = AVAudioConverter(from: format, to: pcm),
              let block = AVAudioPCMBuffer(pcmFormat: pcm, frameCapacity: 2560),
              let output = AVAudioPCMBuffer(pcmFormat: pcm, frameCapacity: 160) else {
            throw HawramiTranscriber.Failure.invalidAudio
        }
        let file = window.calibrating ? nil : try AVAudioFile(forWriting: url, settings: pcm.settings,
                                   commonFormat: .pcmFormatInt16, interleaved: true)
        let limit = seconds * 16_000
        var detector = window
        var endpoint = false
        var total = 0
#if DEBUG
        var onset: Int?
        var lastSpeech = 0
#endif
        var nextMeter = 1600
        var peak = 0
        var iterator = stream.makeAsyncIterator()
        while total < limit && !endpoint {
            try Task.checkCancellation()
            let input = try await iterator.next()
            var supplied = false
            var status: AVAudioConverterOutputStatus
            repeat {
                output.frameLength = 0
                var error: NSError?
                status = converter.convert(to: output, error: &error) { _, state in
                    guard let input else { state.pointee = .endOfStream; return nil }
                    guard !supplied else { state.pointee = .noDataNow; return nil }
                    supplied = true
                    state.pointee = .haveData
                    return input
                }
                if let error { throw error }
                guard status != .error, status != .haveData || output.frameLength > 0 else {
                    throw HawramiTranscriber.Failure.invalidAudio
                }
                let samples = output.int16ChannelData![0]
                let count = min(Int(output.frameLength), limit - total)
                if detector.append(UnsafeBufferPointer(start: samples, count: count)) && stopOnPause {
                    endpoint = true
                }
#if DEBUG
                if detector.active && count > 0 {
                    if onset == nil { onset = total }
                    lastSpeech = total + count
                }
#endif
                var index = 0
                while index < Int(output.frameLength) && total < limit {
                    let count = min(Int(block.frameCapacity - block.frameLength),
                                    Int(output.frameLength) - index, limit - total)
                    let destination = block.int16ChannelData![0] + Int(block.frameLength)
                    destination.update(from: samples + index, count: count)
                    for i in index..<(index + count) { peak = max(peak, abs(Int(samples[i]))) }
                    index += count
                    total += count
                    block.frameLength += AVAudioFrameCount(count)
                    if block.frameLength == block.frameCapacity {
                        try file?.write(from: block)
                        block.frameLength = 0
                    }
                }
                if total >= nextMeter {
                    await progress(Double(total) / 16_000, sqrt(Double(peak) / 32768))
                    peak = 0
                    nextMeter += 1600
                }
            } while status == .haveData && total < limit
            if input == nil { break }
        }
        try Task.checkCancellation()
        guard total > 0 else { throw HawramiTranscriber.Failure.emptyTranscript }
        if block.frameLength > 0 { try file?.write(from: block) }
        if let file { assert(file.framePosition == Int64(total)) }
        assert(total <= limit)
#if DEBUG
        if !window.calibrating {
            print("EKV_CAPTURE id=\(url.deletingPathExtension().lastPathComponent) samples=\(total) estimatedOnset=\(onset ?? -1) estimatedEnd=\(lastSpeech) pauseStop=\(endpoint) finishedNs=\(DispatchTime.now().uptimeNanoseconds)")
        }
#endif
        return detector.calibration
    }
}

// A newer snapshot can replace a queued one without losing a phrase boundary.
// These arrays share storage and are bounded by the recording limit.
struct DraftAudio {
    var phrases = [[Int16]]()
    var current = [Int16]()
}

struct SpeechWindow {
    private var audio = DraftAudio()
    private var voiced = 0
    private var quiet = 0
    private var sincePreview = 0
    private var draftRequests = 0
    private var hasSpeech = false
    var active: Bool { quiet == 0 }
    private var levels = [Double]()
    let calibrating: Bool
    let threshold: Double
    var calibration: Double? {
        guard calibrating, levels.count >= 200 else { return nil }
        let sorted = levels.sorted()
        let floor = sorted[sorted.count / 10]
        let voice = sorted[sorted.count * 9 / 10]
        guard voice > max(80, floor * 3) else { return nil }
        return min(voice / 2, max(40, floor * 2, voice * 0.12))
    }
    let previews: AsyncStream<DraftAudio>.Continuation
    /// Every 16 kHz block, in order, for a streaming recognizer.
    var live: AsyncStream<[Int16]>.Continuation?

    mutating func append(_ samples: UnsafeBufferPointer<Int16>) -> Bool {
        guard !samples.isEmpty else { return false }
        live?.yield(Array(samples))
        let energy = samples.reduce(0.0) { $0 + Double($1) * Double($1) } / Double(samples.count)
        if calibrating {
            levels.append(sqrt(energy))
            return false
        }
        if energy > threshold * threshold {
            if voiced == 0 && draftRequests == 0 {
                // Keep 80 ms before onset for soft consonants. The final WAV is untouched.
                audio.current = Array(audio.current.suffix(1280))
                sincePreview = 0
            }
            voiced += samples.count
            quiet = 0
        } else {
            quiet += samples.count
        }
        audio.current.append(contentsOf: samples)
        sincePreview += samples.count

        // Keep a little room before the next onset without decoding long silences.
        if voiced < 2400 && quiet >= 6400 && audio.current.count >= 6400 {
            audio.current = Array(audio.current.suffix(2560))
            voiced = 0
            sincePreview = 0
            if audio.phrases.isEmpty { draftRequests = 0 }
        }
        // Count elapsed audio from onset, including gaps inside short words.
        // Keep the stronger speech threshold for the automatic stop decision.
        if voiced >= 2400 { hasSpeech = true }
        if draftRequests == 0 && voiced >= 960 && sincePreview >= 2560 {
            assert(audio.current.count >= 2560)
            previews.yield(audio)
            draftRequests = 1
            sincePreview = 0
        } else if voiced >= 2400 {
            // Prefer a pause after four seconds, then cap uninterrupted drafts at six.
            let longPhrase = audio.current.count >= 64_000
            let boundary = quiet >= 6400 || (longPhrase && quiet >= 1600) || audio.current.count >= 96_000
            // Revise every 160 ms through the first second, then every 960 ms.
            let due = sincePreview >= (draftRequests < 6 ? 2560 : 15_360)
            if boundary || (due && quiet == 0) {
                if boundary {
                    audio.phrases.append(audio.current)
                    audio.current = []
                    voiced = 0
                }
                draftRequests += 1
                sincePreview = 0
                previews.yield(audio)
            }
        }
        assert(audio.current.count < 96_000 || voiced < 2400)
        return hasSpeech && quiet >= Self.endPause
    }

    /// Silence that ends a recording: 3 s, so older speakers can pause to think (owner, 2026-12-14).
    static let endPause = 3 * 16_000
}
