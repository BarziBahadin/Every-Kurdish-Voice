// Self-check for LatencyBench.swift (timing maths only). Run from the repo root:
// zsh engine/evals/asr/latency/run-tests.sh
import Foundation

var failed = 0
func check(_ ok: Bool, _ what: String) { if !ok { failed += 1; print("FAIL", what) } }

// Speech bounds: 10 ms frames (160 samples at 16 kHz) whose loudness passes the threshold.
let silence = [Int16](repeating: 0, count: 16_000)       // 1 s
let speech = [Int16](repeating: 3_000, count: 8_000)     // 0.5 s, well above the threshold
let clip = silence + speech + silence
let bounds = LatencyBench.speechBounds(clip)
check(bounds?.start == 1.0 && bounds?.end == 1.5, "bounds \(String(describing: bounds))")
check(LatencyBench.speechBounds(silence) == nil, "silence has no speech")
check(LatencyBench.speechBounds([Int16](repeating: 100, count: 1_600)) == nil, "quiet noise below threshold")

// One clip: feeding started at 10 s (uptime); speech starts 1 s into the clip.
let ns: (Double) -> UInt64 = { UInt64($0 * 1e9) }
let r = LatencyBench.Result(file: "a.wav", audioSeconds: 4, speechStart: 1, speechEnd: 3,
                            feedStartNs: ns(10), firstTextNs: ns(11.25), inputEndNs: ns(14), finalNs: ns(14.05),
                            busyNs: ns(0.8), peakBytes: 300_000_000, text: "سڵاو")
check(r.firstWordMs == 250, "first word \(r.firstWordMs)")
check(r.finalMs == 50, "final \(r.finalMs)")
check(abs(r.rtf - 0.2) < 1e-9, "rtf \(r.rtf)")
check(r.passes, "within targets")
let slow = LatencyBench.Result(file: "b.wav", audioSeconds: 4, speechStart: 1, speechEnd: 3,
                               feedStartNs: ns(10), firstTextNs: ns(11.5), inputEndNs: ns(14), finalNs: ns(15),
                               busyNs: ns(1.6), peakBytes: 1, text: "x")
check(slow.firstWordMs == 500 && slow.finalMs == 1_000 && !slow.passes, "over target fails")
let none = LatencyBench.Result(file: "c.wav", audioSeconds: 4, speechStart: 1, speechEnd: 3,
                               feedStartNs: ns(10), firstTextNs: nil, inputEndNs: ns(14), finalNs: ns(14.1),
                               busyNs: ns(0.4), peakBytes: 1, text: "")
check(none.firstWordMs == nil && !none.passes, "no words is a fail")

// Summary over clips: median and worst, and how many pass.
let summary = LatencyBench.summary([r, slow, none])
check(summary.contains("1/3 within targets"), summary)
check(summary.contains("first word median 375 ms"), summary)
check(summary.contains("final median 100 ms, worst 1000 ms"), summary)  // 50, 100, 1000

// First partial: speech starts at 11 s (uptime); the first chunk after it came back at 11.18 s.
var p = r
p.firstPartialNs = ns(11.18)
check(p.firstPartialMs == 180, "first partial \(String(describing: p.firstPartialMs))")
check(r.firstPartialMs == nil, "no chunk times, no first partial")
check(p.logLine.contains("firstPartialMs=180"), p.logLine)
check(LatencyBench.summary([p]).contains("first partial median 180 ms"), LatencyBench.summary([p]))

// A clip already loud in its first 50 ms (a click or room noise) has no measurable speech start:
// the gate fires on the noise, so its first word looks seconds late. The summary also reports the
// clips with a quiet start, and p95.
let noisy = LatencyBench.Result(file: "d.wav", audioSeconds: 4, speechStart: 0.01, speechEnd: 3,
                                feedStartNs: ns(10), firstTextNs: ns(11.9), inputEndNs: ns(14), finalNs: ns(14.05),
                                busyNs: ns(0.8), peakBytes: 1, text: "x")
check(!noisy.onsetKnown && r.onsetKnown && slow.onsetKnown, "onset known only after a quiet start")
let quietSummary = LatencyBench.summary([r, slow, noisy])
check(quietSummary.contains("first word median 500 ms"), quietSummary)  // all clips, as before
check(quietSummary.contains("quiet start 2/3: first word median 375 ms, p95 500 ms"), quietSummary)

// Microphone tap: how much audio each buffer holds is the delay before the app sees new speech.
var taps = LatencyBench.TapLog(rate: 48_000)
for frames in [480, 480, 4_800, 480] { taps.add(frames: frames) }
check(taps.summary == "tap buffers 4, median 10 ms, max 100 ms", taps.summary)
check(LatencyBench.TapLog(rate: 48_000).summary == "tap buffers 0", "empty")

print(failed == 0 ? "ALL PASS" : "\(failed) FAILED")
exit(failed == 0 ? 0 : 1)
