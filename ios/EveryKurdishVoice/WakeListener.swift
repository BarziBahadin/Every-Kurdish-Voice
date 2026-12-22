import AVFoundation

/// Continuous 16 kHz mono capture for wake-word listening («برادەر»), which keeps running with the
/// screen locked through the `audio` background mode. Restarts after interruptions (calls, Siri) and when the
/// microphone changes (a Bluetooth headset comes or goes).
final class WakeMicrophone {
    enum Failure: Error { case format }

    /// About 10 ms at 16 kHz. An empty block means that the microphone restarted: what comes next doesn't follow on.
    struct Block {
        var heard = ContinuousClock.now
        var samples: [Int16] = []
    }

    private var engine = AVAudioEngine()
    private var continuation: AsyncStream<Block>.Continuation?
    private var observers: [NSObjectProtocol] = []
    private var interrupted = false

    /// Keeps the newest ~20 s if the reader falls behind. `paused` tells when a call or Siri takes the microphone (true)
    /// and gives it back (false). The stream ends by itself only when the microphone can't be restarted.
    func start(paused: @escaping @MainActor (Bool) -> Void) throws -> AsyncStream<Block> {
        let (stream, continuation) = AsyncStream<Block>.makeStream(bufferingPolicy: .bufferingNewest(2_000))
        self.continuation = continuation
        interrupted = false
        do { try run() } catch {
            stop()
            throw error
        }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                guard let self, let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
                interrupted = type == .began
                let now = interrupted
                Task { @MainActor in paused(now) }
                if !interrupted { restart() }
            },
            // The engine stops itself when the input's format changes. During a call the end of the interruption restarts it.
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] note in
                guard let self, note.object as? AVAudioEngine === engine, !interrupted else { return }
                restart()
            },
        ]
        return stream
    }

    private func restart() {
        guard let continuation else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        engine = AVAudioEngine()  // an old engine keeps the old microphone's format
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try run()
            continuation.yield(Block())
        } catch {
            continuation.finish()  // ends the wake loop, which shows the failure
        }
    }

    private func run() throws {
        let input = engine.inputNode
        let inFormat = input.outputFormat(forBus: 0)
        guard let continuation, inFormat.sampleRate > 0,  // 0 without a microphone: a tap would crash
              let outFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true),
              let converter = AVAudioConverter(from: inFormat, to: outFormat) else { throw Failure.format }
#if DEBUG
        let probe = LatencyBench.TapProbe("wake", rate: inFormat.sampleRate)
#endif
        // 10 ms, as for recordings: a 4096-frame tap held ~85 ms of speech back from the live model.
        input.installTap(onBus: 0, bufferSize: AVAudioFrameCount(inFormat.sampleRate / 100), format: inFormat) { buffer, _ in
#if DEBUG
            probe.add(frames: Int(buffer.frameLength))
#endif
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * 16_000 / inFormat.sampleRate) + 64
            guard let out = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: capacity) else { return }
            var supplied = false
            var error: NSError?
            converter.convert(to: out, error: &error) { _, status in
                if supplied { status.pointee = .noDataNow; return nil }
                supplied = true
                status.pointee = .haveData
                return buffer
            }
            guard error == nil, out.frameLength > 0, let samples = out.int16ChannelData?[0] else { return }
            continuation.yield(Block(samples: Array(UnsafeBufferPointer(start: samples, count: Int(out.frameLength)))))
        }
        do {
            engine.prepare()
            try engine.start()
        } catch {
            // A tap left behind makes the next start install a second one, which crashes.
            input.removeTap(onBus: 0)
            throw error
        }
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        continuation?.finish()
        continuation = nil
    }
}
