# Live text while speaking

**Goal:** words appear on screen while the person is still speaking, offline, in all four varieties. First word ≤ 300 ms, final text ≤ 800 ms after speech ends. This is the top engineering priority, because reminders, the wake phrase and the assistant all build on it.

## Status

- **2026-12-14** · No spending (owner). Training plan must move to free compute; cloud cost table in `.scratch/sorani-training-data/README.md` is no longer an option. Silence before final: 3 s.

- ~~**2026-12-14** · Step 1 in progress: sherpa-onnx with a free English streaming model, timed on the iPhone with public English clips.~~ Done 2026-12-14.
- **2026-12-14** · Step 1 done. On the iPhone, live English words appear every ~320 ms while the clip plays. Final text is ready ~30 ms after audio ends, at 0.07× real time and 175 MB peak. The runtime is fast enough; the Kurdish model is the missing piece. [Results](../../.scratch/streaming-runtime/README.md)
- **2026-12-14** · The English test was dropped at the owner's request: the English model, its picker entry, the `--live-replay` test and the app's live wiring are gone. Kept: sherpa-onnx 1.13.4, ONNX Runtime 1.27, a model-neutral `StreamingTranscriber` (reads `Documents/streaming/{encoder,decoder,joiner}.onnx` + `tokens.txt`) and the `SpeechWindow.live` hook. The full app wiring is in commit `5094eec` for reuse. Live text now waits on a Kurdish streaming model (roadmap D2).
- **2026-12-14** · Training prep done (nothing downloaded or rented). About 110–130 h of Sorani from ~2,000 speakers: Common Voice v28 (CC0 plus MDC terms) and FLEURS train (CC BY 4.0). Recipe: Icefall Zipformer1 streaming, 160 ms, encoder from desh2608's Apache-2.0 20M model, unigram 500 vocabulary covering both scripts. Estimate ~5–15 A100-hours, ~$15–35. Waiting on the owner to approve the files, download Common Voice via an MDC account, and set a GPU budget. [Plan](../../.scratch/sorani-training-data/README.md) · [Recipe](../../.scratch/sorani-training-data/RECIPE.md)
- **2026-12-14** · Next: decision D2 (GPU budget) to train a Kurdish streaming model, Sorani first. See [roadmap Phase 2](../../docs/roadmap.md#phase-2--live-sorani-with-our-own-model-19-dec--8-jan).

- **2026-12-14** · No training (owner). Best public live Sorani model: [Amin-khattab/sorani-zipformer2-streaming](https://huggingface.co/Amin-khattab/sorani-zipformer2-streaming) @ `020d828`: 66M, 320 ms steps, CER 4.54% on its own test set. Blockers: weights have no licence ("not yet specified"), and it's TorchScript only, so it needs an ONNX export. Fallback already in the app: OmniASR CTC (Apache-2.0, 8.51% CER, final text only, not live).

- **2026-12-14** · **Live Sorani works on the iPhone.** The Amin-khattab model was converted to ONNX (INT8, 70 MB) and wired in as "Sorani · live". On 3 FLEURS clips the final text arrives +45 ms after the clip ends, at RTF 0.12 and 227 MB peak. Mac CER on 20 clips is 10.7%, against 8.5% for final-only CTC. Only 1 valid phone run so far. [Results](../../.scratch/live-sorani/README.md)

## Tried, and what happened

| Date | Tried | Result |
| --- | --- | --- |
| 2026-12-13 | Whisper "drafts": re-decode short windows while recording | Missed both targets. Short windows produced wrong or looping words. First draft state at 1.7–2.5 s. |
| 2026-12-13 | Searched Hugging Face, GitHub and others for a Kurdish streaming model | 88 revisions checked. None has both reusable weights and 160 ms steps. Don't repeat this; check new releases monthly. |
| 2026-12-14 | sherpa-onnx 1.13.4 + English Zipformer 20M (320 ms export), paced replay on iPhone | Works: live words, final +30 ms, RTF 0.07. But the model skips each clip's opening words, in live and whole-file decoding alike, so it isn't the feed. |
| 2026-12-13 | Sorani XLS-R INT8, Qwen3-ASR Sorani, Amin-khattab Zipformer2 | No encoder state, too large, or unclear rights / fixed 320 ms steps. |

## Files that matter

`ios/EveryKurdishVoice/StreamingTranscriber.swift` · `ios/EveryKurdishVoice/Microphone.swift` (SpeechWindow) · [streaming research](../../docs/streaming-research.md) · [candidate search](../../.scratch/ovanya/licensing/candidate-search.md)

- **2026-12-14** · Locked-screen wake word «برادەر» prototyped (branch `claude/calling-420690`, `.scratch/wake-word/`): Action Button → `AudioRecordingIntent` (iOS 18, must start a Live Activity) → `audio` background mode → energy gate → live Sorani model → `WakeWord` text match. Mac: 6/6 synthetic wake sentences, 0 false wakes on 20 FLEURS clips, gating ~3× less CPU. Needs a widget extension and an iPhone battery test. Not wired in.
- **2026-12-14** · WBS 3.3.4: dialect detection wired on branch `claude/dialect-wiring` (from main d7f74ec). It runs once on the first 3 sentences, feeds `LanguageSettings` ask-once, and a chosen variety routes to its Whisper model. Builds for iphoneos; not tried on the iPhone.
- **2026-12-14** · First-word work (results: `engine/evals/asr/results/2026-12-14-first-word.md`). The bench now also reports `quiet start n/N` (clips with ≥ 50 ms of quiet first). On the iPhone the median is 333 ms with the two-stream race and blank penalty 1. Ruled out: chunk 4 export (downsampling needs chunk ≥ 8), 4 streams (+10 ms for 2× more compute), priming alone. Next lever: a fine-tune with a delay penalty (emit earlier).
- **2026-12-22** · Live text is now the default for Sorani (finish-app issue 02). A model picked in Settings is remembered until a dialect is chosen. OmniASR loads only when it is the chosen model, and is freed on a model change or memory warning. Dialect detection runs only when idle and stops when a recording starts. Mac tests and both iOS builds pass; not tried on the iPhone yet.
