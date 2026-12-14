# Live text while speaking

**Goal:** words appear on screen while the person is still speaking, offline, in all four varieties. First word ≤ 300 ms, final text ≤ 800 ms after speech ends. This is the top engineering priority, because reminders, the wake phrase and the assistant all build on it.

## Status

- **2026-12-14** · Step 1 in progress: sherpa-onnx with a free English streaming model, timed on the iPhone with public English clips. Session: "Live text on iPhone: English streaming test". Notes go in `.scratch/streaming-runtime/`.
- **2026-12-14** · Next: decision D2 (GPU budget) to train a Kurdish streaming model, Sorani first. See [roadmap Phase 2](../../docs/roadmap.md#phase-2--live-sorani-with-our-own-model-19-dec--8-jan).

## Tried, and what happened

| Date | Tried | Result |
| --- | --- | --- |
| 2026-12-13 | Whisper "drafts": re-decode short windows while recording | Missed both targets. Short windows produced wrong or looping words. First draft state at 1.7–2.5 s. |
| 2026-12-13 | Searched Hugging Face, GitHub and others for a Kurdish streaming model | 88 revisions checked. None has both reusable weights and 160 ms steps. Don't repeat this; check new releases monthly. |
| 2026-12-13 | Sorani XLS-R INT8, Qwen3-ASR Sorani, Amin-khattab Zipformer2 | No encoder state, too large, or unclear rights / fixed 320 ms steps. |

## Files that matter

`EveryKurdishVoice/StreamingTranscriber.swift` · `EveryKurdishVoice/Microphone.swift` (SpeechWindow) · [streaming research](../../docs/streaming-research.md) · [candidate search](../../.scratch/ovanya/licensing/candidate-search.md)
