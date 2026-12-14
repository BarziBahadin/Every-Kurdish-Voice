import Foundation

/// Whisper writes words for audio with no speech (about 70 words for 2 s of pure zeros), so a
/// recording without speech must not reach it. Cutting pauses inside speech did not help
/// (older Hewramî voices, Mac, 14 Dec 2026), so audio with speech goes through unchanged.
enum SilenceGate {
    static func hasSpeech(_ samples: [Int16]) -> Bool {
        let frame = 160  // 10 ms at 16 kHz
        let count = samples.count / frame
        guard count > 0 else { return false }
        let levels = (0..<count).map { i -> Double in
            (samples[(i * frame)..<((i + 1) * frame)].reduce(0.0) { $0 + Double($1) * Double($1) } / Double(frame)).squareRoot()
        }.sorted()
        // The loudest 10% must pass the microphone calibration's 80 minimum.
        return levels[count * 9 / 10] > 80
    }
}
