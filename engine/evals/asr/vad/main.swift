// Self-check for SilenceGate.swift. Run from the repo root: zsh engine/evals/asr/vad/run-tests.sh
import Foundation

var failed = 0
func check(_ ok: Bool, _ what: String) { if !ok { failed += 1; print("FAIL", what) } }
let s = { (seconds: Double) in [Int16](repeating: 0, count: Int(seconds * 16_000)) }
let v = { (seconds: Double) in (0..<Int(seconds * 16_000)).map { Int16($0 % 2 == 0 ? 3_000 : -3_000) } }
var seed: UInt64 = 1
let hiss = (0..<32_000).map { _ -> Int16 in seed = seed &* 6364136223846793005 &+ 1; return Int16(Int(seed >> 33) % 201 - 100) }

// No speech (silence, or quiet hiss like a phone mic in a still room): Whisper would invent text.
check(!SilenceGate.hasSpeech(s(2)), "silence has no speech")
check(!SilenceGate.hasSpeech(hiss), "quiet hiss has no speech")
check(!SilenceGate.hasSpeech([]), "empty has no speech")

// Speech, with long pauses or none at all.
check(SilenceGate.hasSpeech(s(1) + v(0.5) + s(2) + v(0.5) + s(3)), "speech with pauses")
check(SilenceGate.hasSpeech(v(2)), "speech without any pause")

print(failed == 0 ? "all passed" : "\(failed) failed")
exit(failed == 0 ? 0 : 1)
