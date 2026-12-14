import Foundation

/// Timing maths for the challenge targets (docs/challenge-gaps.md): first word ≤ 300 ms after speech
/// starts, final text ≤ 800 ms after the input ends (the app's 3 s pause is not counted), RTF ≤ 0.3.
/// Pure Foundation, so the Mac checks it (engine/evals/asr/latency/) and reuses it for Mac runs.
enum LatencyBench {
    static let firstWordTargetMs = 300, finalTargetMs = 800
    static let rtfTarget = 0.3
    /// The same loudness gate as the app's SpeechWindow: RMS over 10 ms frames, in 16-bit units.
    static let threshold = 220.0
    /// A clip must be quiet this long before the gate fires, or its speech start cannot be told from noise.
    static let quietLeadSeconds = 0.05

    /// Seconds into the clip where speech starts and ends; nil when no frame is loud enough.
    static func speechBounds(_ samples: [Int16], rate: Int = 16_000) -> (start: Double, end: Double)? {
        let frame = rate / 100
        var first: Int?, last = 0
        for index in stride(from: 0, to: samples.count - frame + 1, by: frame) {
            let energy = samples[index..<index + frame].reduce(0.0) { $0 + Double($1) * Double($1) }
            guard (energy / Double(frame)).squareRoot() > threshold else { continue }
            if first == nil { first = index }
            last = index + frame
        }
        guard let first else { return nil }
        return (Double(first) / Double(rate), Double(last) / Double(rate))
    }

    /// One clip fed in real time. Times are uptime nanoseconds; `speechStart` is seconds into the clip.
    struct Result {
        let file: String, audioSeconds: Double, speechStart: Double, speechEnd: Double
        let feedStartNs: UInt64, firstTextNs: UInt64?, inputEndNs: UInt64, finalNs: UInt64, busyNs: UInt64
        let peakBytes: Int64, text: String
        /// The first chunk result after speech started (`firstPartial`); nil when chunk times were not recorded.
        var firstPartialNs: UInt64? = nil

        var firstPartialMs: Int? { firstPartialNs.map(msAfterSpeech) }
        private func msAfterSpeech(_ ns: UInt64) -> Int {
            Int((Int64(ns) - Int64(feedStartNs) - Int64(speechStart * 1e9)) / 1_000_000)
        }

        /// From the moment speech starts in the fed audio to the first words on screen. Can be negative
        /// only if the model shows text before the gate hears speech; reported as is.
        var firstWordMs: Int? {
            firstTextNs.map(msAfterSpeech)
        }
        /// False when the clip is loud from its first frames (a click, room noise): then the gate fires on
        /// the noise and `firstWordMs` counts the silence-like noise before the speaker starts.
        var onsetKnown: Bool { speechStart >= LatencyBench.quietLeadSeconds }
        /// From the last fed sample to the final text: the finalisation the user waits for after the pause.
        var finalMs: Int { Int((Int64(finalNs) - Int64(inputEndNs)) / 1_000_000) }
        var rtf: Double { Double(busyNs) / 1e9 / audioSeconds }
        var passes: Bool {
            guard let first = firstWordMs else { return false }
            return first <= firstWordTargetMs && finalMs <= finalTargetMs && rtf <= rtfTarget
        }
        var logLine: String {
            "file=\(file) firstPartialMs=\(firstPartialMs.map(String.init) ?? "none") firstWordMs=\(firstWordMs.map(String.init) ?? "none") finalMs=\(finalMs) rtf=\(String(format: "%.3f", rtf)) peakMB=\(peakBytes / 1_048_576) pass=\(passes) text=\(text)"
        }
    }

    /// The first chunk result at or after speech starts in the fed audio: the model's own floor for showing
    /// anything, whatever its words. nil when no chunk was decoded after speech started.
    static func firstPartial(chunkNs: [UInt64], speechStartsNs: UInt64) -> UInt64? {
        chunkNs.first { $0 >= speechStartsNs }
    }

    /// Sizes of the microphone tap's buffers. Each buffer's length is delay the app cannot avoid
    /// before it sees new speech, whatever the model.
    /// Debug: logs the first 50 tap buffers' sizes once, as `EKV_MIC_TAP`. Safe to call from the audio thread.
    final class TapProbe: @unchecked Sendable {
        private let lock = NSLock()
        private var log: TapLog
        private let name: String
        init(_ name: String, rate: Double) { self.name = name; log = TapLog(rate: rate) }
        func add(frames: Int) {
            lock.lock(); defer { lock.unlock() }
            guard log.ms.count < 50 else { return }
            log.add(frames: frames)
            if log.ms.count == 50 { print("EKV_MIC_TAP \(name) \(log.summary)") }
        }
    }

    struct TapLog {
        let rate: Double
        private(set) var ms: [Int] = []

        init(rate: Double) { self.rate = rate }

        mutating func add(frames: Int) { ms.append(Int((Double(frames) / rate * 1000).rounded())) }

        var summary: String {
            guard !ms.isEmpty else { return "tap buffers 0" }
            let sorted = ms.sorted()
            return "tap buffers \(ms.count), median \(sorted[sorted.count / 2]) ms, max \(sorted.last!) ms"
        }
    }

    static func summary(_ results: [Result]) -> String {
        func median(_ values: [Int]) -> Int {
            let sorted = values.sorted()
            guard !sorted.isEmpty else { return 0 }
            let mid = sorted.count / 2
            return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
        }
        let firsts = results.compactMap(\.firstWordMs), finals = results.map(\.finalMs)
        let partials = results.compactMap(\.firstPartialMs)
        let rtfs = results.map(\.rtf)
        let quiet = results.filter(\.onsetKnown)
        let quietFirsts = quiet.compactMap(\.firstWordMs).sorted()
        // Nearest-rank p95.
        let p95 = quietFirsts.isEmpty ? 0 : quietFirsts[Int((0.95 * Double(quietFirsts.count)).rounded(.up)) - 1]
        return "\(results.filter(\.passes).count)/\(results.count) within targets; "
            + (partials.isEmpty ? "" : "first partial median \(median(partials)) ms, worst \(partials.max()!) ms; ")
            + "first word median \(median(firsts)) ms, worst \(firsts.max() ?? 0) ms, \(results.count - firsts.count) with no words; "
            + "final median \(median(finals)) ms, worst \(finals.max() ?? 0) ms; "
            + "RTF median \(String(format: "%.3f", rtfs.sorted()[rtfs.count / 2])), worst \(String(format: "%.3f", rtfs.max() ?? 0)); "
            + "peak \((results.map(\.peakBytes).max() ?? 0) / 1_048_576) MB; "
            + "quiet start \(quiet.count)/\(results.count): first word median \(median(quietFirsts)) ms, p95 \(p95) ms"
    }
}
