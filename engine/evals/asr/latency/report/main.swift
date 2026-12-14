// Turns raw timings (mac_bench.py JSON) into the challenge metrics with LatencyBench.swift.
// swiftc ios/EveryKurdishVoice/LatencyBench.swift engine/evals/asr/latency/report/main.swift -o /tmp/latency-report
// /tmp/latency-report <raw.json> <clips folder>
import AVFoundation

let args = CommandLine.arguments
let raw = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: args[1]))) as! [String: Any]
var results: [LatencyBench.Result] = []
for clip in raw["clips"] as! [[String: Any]] {
    let name = clip["file"] as! String
    let file = try! AVAudioFile(forReading: URL(fileURLWithPath: args[2]).appendingPathComponent(name),
                                commonFormat: .pcmFormatInt16, interleaved: false)
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try! file.read(into: buffer)
    let samples = Array(UnsafeBufferPointer(start: buffer.int16ChannelData![0], count: Int(buffer.frameLength)))
    let bounds = LatencyBench.speechBounds(samples)!
    let ns = { (key: String) in (clip[key] as? NSNumber)?.uint64Value }
    let result = LatencyBench.Result(file: name, audioSeconds: Double(samples.count) / 16_000,
                                     speechStart: bounds.start, speechEnd: bounds.end, feedStartNs: ns("feedStartNs")!,
                                     firstTextNs: ns("firstTextNs"), inputEndNs: ns("inputEndNs")!, finalNs: ns("finalNs")!,
                                     busyNs: ns("busyNs")!, peakBytes: (clip["peakBytes"] as! NSNumber).int64Value,
                                     text: clip["text"] as! String,
                                     firstPartialNs: (clip["chunkNs"] as? [Any]).flatMap {
                                         LatencyBench.firstPartial(chunkNs: $0.compactMap { ($0 as? NSNumber)?.uint64Value },
                                                                   speechStartsNs: ns("feedStartNs")! + UInt64(bounds.start * 1e9))
                                     })
    results.append(result)
    print("EKV_LATENCY threads=\(raw["threads"]!) \(result.logLine)")
}
print("EKV_LATENCY_SUMMARY threads=\(raw["threads"]!) \(LatencyBench.summary(results))")
