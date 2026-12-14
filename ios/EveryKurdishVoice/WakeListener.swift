import AVFoundation

/// Continuous 16 kHz mono capture for wake-word listening («برادەر»), which keeps running with the
/// screen locked through the `audio` background mode. Restarts after interruptions (calls, Siri).
final class WakeMicrophone {
    enum Failure: Error { case format }

    private let engine = AVAudioEngine()
    private var continuation: AsyncStream<[Int16]>.Continuation?
    private var observer: NSObjectProtocol?

    /// Blocks of about 10 ms at 16 kHz. Keeps the newest ~20 s if the reader falls behind.
    func start() throws -> AsyncStream<[Int16]> {
        let (stream, continuation) = AsyncStream<[Int16]>.makeStream(bufferingPolicy: .bufferingNewest(2_000))
        let input = engine.inputNode
        let inFormat = input.outputFormat(forBus: 0)
        guard let outFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true),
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
            continuation.yield(Array(UnsafeBufferPointer(start: samples, count: Int(out.frameLength))))
        }
        do {
            engine.prepare()
            try engine.start()
        } catch {
            // A tap left behind makes the next start install a second one, which crashes.
            input.removeTap(onBus: 0)
            continuation.finish()
            throw error
        }
        self.continuation = continuation
        observer = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
                                                          object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
            do {
                try AVAudioSession.sharedInstance().setActive(true)
                try self?.engine.start()
            } catch {
                self?.continuation?.finish()  // ends the wake loop, which shows the failure
            }
        }
        return stream
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        continuation?.finish()
        continuation = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }
}
