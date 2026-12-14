# Pauses and Whisper · 14 December 2026 · Mac only

Older-voice set: 20 Hewramî segments, 4 narrators aged about 75–85, independent. App Hawrami Whisper, greedy.

| Audio | Uncut CER | Pauses cut to 0.4 s |
| --- | ---: | ---: |
| Segments as cut | 39.59% | 39.07% |
| + 3 s room-noise tail (the app's auto-stop) | 39.46% | 40.88% |
| + 2.5 s room-noise pause mid-clip | 40.36% | 40.23% |

- **No speech at all:** 2 s of pure zeros gave about 70 invented words, and quiet hiss about 30. This is the real bug.
- **Pauses inside speech:** cutting them changed CER by −0.5, +1.4 and −0.1 points, which is noise. The 37% vs 18% gap for older voices comes from words, word boundaries and other voices at the segment edges, not from silence.
- **Live Sorani and OmniASR CTC:** both wrote nothing on 12 pause-only clips (CTC 2 stray tokens out of 14).
- **Fix:** `SilenceGate.hasSpeech` blocks Whisper when the loudest 10% of the audio is at or below 80 (int16 RMS). Audio with speech goes through unchanged. FLEURS isn't affected: Sorani doesn't use Whisper.
- **Limit:** steady field noise above 80 still reaches Whisper.

Tests: `zsh engine/evals/asr/vad/run-tests.sh`. Loop: `.scratch/vad/pause_loop.py`.
