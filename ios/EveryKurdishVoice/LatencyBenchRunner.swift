#if DEBUG
import AVFoundation
import Darwin
import UIKit

/// `--latency-bench` (add `--one-thread` for the mid-range stand-in): replays the WAVs in
/// Documents/latency-bench at real-time pace through the live Sorani transducer (`StreamingTranscriber`)
/// and logs one `EKV_LATENCY` line per clip, then `EKV_LATENCY_SUMMARY`. Maths: `LatencyBench`.
/// Clips: 20 FLEURS ckb test clips (CC BY 4.0), prepared by engine/evals/asr/latency/prepare_clips.py.
enum LatencyBenchRunner {
    static let folder = URL.documentsDirectory.appendingPathComponent("latency-bench", isDirectory: true)

    static func startIfAsked() {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("--latency-bench") else { return }
        let threads: Int32 = arguments.contains("--one-thread") ? 1 : 2
        Task.detached(priority: .userInitiated) { await run(threads: threads) }
    }

    private final class Times: @unchecked Sendable { var firstText: UInt64?; var chunks: [UInt64] = [] }

    static func run(threads: Int32) async {
        await MainActor.run { UIApplication.shared.isIdleTimerDisabled = true }
        defer { Task { @MainActor in UIApplication.shared.isIdleTimerDisabled = false } }
        do {
            let transcriber = try StreamingTranscriber(threads: threads)
            let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "wav" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            var results: [LatencyBench.Result] = []
            for file in files {
                let samples = try pcm16(file)
                guard let bounds = LatencyBench.speechBounds(samples) else { print("EKV_LATENCY file=\(file.lastPathComponent) no speech"); continue }
                let (blocks, input) = AsyncStream<[Int16]>.makeStream()
                let times = Times()
                let job = Task { try await transcriber.run(blocks) { partial in
                    times.chunks.append(partial.ns)
                    if times.firstText == nil, !partial.text.isEmpty { times.firstText = partial.ns }
                } }
                let start = DispatchTime.now().uptimeNanoseconds
                for offset in stride(from: 0, to: samples.count, by: 160) {  // 10 ms blocks, like the microphone path
                    let end = min(offset + 160, samples.count)
                    let due = start + UInt64(end) * 62_500
                    let now = DispatchTime.now().uptimeNanoseconds
                    if due > now { try await Task.sleep(nanoseconds: due - now) }
                    input.yield(Array(samples[offset..<end]))
                }
                let inputEnd = DispatchTime.now().uptimeNanoseconds
                input.finish()
                let text = try await job.value
                let result = LatencyBench.Result(
                    file: file.lastPathComponent, audioSeconds: Double(samples.count) / 16_000,
                    speechStart: bounds.start, speechEnd: bounds.end, feedStartNs: start, firstTextNs: times.firstText,
                    inputEndNs: inputEnd, finalNs: DispatchTime.now().uptimeNanoseconds,
                    busyNs: transcriber.lastBusyNs, peakBytes: peakBytes(), text: text,
                    firstPartialNs: LatencyBench.firstPartial(chunkNs: times.chunks,
                                                              speechStartsNs: start + UInt64(bounds.start * 1e9)))
                results.append(result)
                print("EKV_LATENCY model=\(transcriber.model.name) chunkMs=\(transcriber.model.chunkMs) threads=\(threads) \(result.logLine)")
            }
            print("EKV_LATENCY_SUMMARY threads=\(threads) \(LatencyBench.summary(results))")
        } catch {
            print("EKV_LATENCY_ERROR \(error)")
        }
    }

    private static func pcm16(_ url: URL) throws -> [Int16] {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatInt16, interleaved: false)
        guard file.fileFormat.sampleRate == 16_000,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
        else { throw CocoaError(.fileReadCorruptFile) }
        try file.read(into: buffer)
        return Array(UnsafeBufferPointer(start: buffer.int16ChannelData![0], count: Int(buffer.frameLength)))
    }

    private static func peakBytes() -> Int64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int64(info.ledger_phys_footprint_peak) : -1
    }
}
#endif
