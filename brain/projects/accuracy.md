# Accuracy across the four varieties

**Goal:** low error in every variety on speakers the models have never heard, with the weakest variety named and improving. Accuracy has the highest weight in the competition FAQ.

## Status

- **2026-12-14** · No volunteer recordings (owner). Build test sets from Kurdish speech found online, preferring Creative Commons/public sources and older voices; keep them sealed and never redistribute.

- **2026-12-14** · Only development clips exist, and they were used to choose models. Southern Kurdish speakers overlap with training data. Badini has 1 speaker, Bakur 2. Hawrami has no phone benchmark.
- ~~**2026-12-14** · Next: recruit 10 consenting speakers per variety plus fluent reviewers (roadmap Phase 1, decision D3). Keep their audio sealed until a build is frozen.~~ Cancelled 2026-12-14: no volunteer recordings.
- Score every run with [engine/evals/asr](../../engine/evals/asr/README.md).

## Tried, and what happened

| Date | Tried | Result |
| --- | --- | --- |
| 2026-12-13 | Meta OmniASR LLM → CTC for Sorani | 14× faster on the phone; word error rose (33% → 47%), partly from joined words. |
| 2026-12-13 | Spelling review screen (dictionary suggestions) | Shipped in the app; effect on error rate not measured. |
| 2026-12-13 | Whisper Small vs smaller options for Southern Kurdish | 190 MB model made 47 fewer word edits than the 82 MB one. |

## Files that matter

[docs/handoff/Results.md](../../docs/handoff/Results.md) · [regional benchmark](../../docs/regional-benchmark.md) · [Sorani benchmark](../../docs/sorani-benchmark.md) · `.scratch/omniasr-evaluation/` · `.scratch/offline-whisper/`
- **2026-12-14** · Public Kurdish test-audio sources researched (no downloads): top 10 and one approval list in `.scratch/test-audio/sources.md`. Only confirmed older speakers: Hewramî Zenodo corpus (5 speakers over 60, CC BY 4.0). No CC Badini test set.
- **2026-12-14** · Public test audio downloaded (4.3 GB, kept): FLEURS ckb test (clean Sorani set), Hewramî over-60 speakers, MacKenzie 1950s Sorani/Badini, WOWA (Southern, Sorani, Gorani, Kurmanji), FLEURS-Kobani, DOLMA, hawrami_speech, Multi-CAST, Laki. See `.scratch/test-audio/README.md`.
- **2026-12-14** · Entry licence check (`research`, `.scratch/entry/licence-check.md`): the disclaimer's "Everything else is Apache-2.0, CC BY or CC0" is inaccurate. The runtimes are MIT, and the app links espeak-ng (GPL-3.0) through the sherpa-onnx TTS build. Owner decision needed: no-tts build, or GPL notice. Entry docs in `docs/entry/`.
- 2026-12-14 · Entry build config added (no TTS, Speaker excluded, text replies). Earlier espeak-in-main claim was a false positive: main's sherpa-onnx is already no-tts (247 objects, 0 espeak); TTS build only in spoken-replies worktree.
- 2026-12-14 · SampleAttribution.txt fixed (ONNX Runtime 1.27.0, card DOLMA credit, Amin-khattab + sherpa-onnx added). Entry build clean after Design A merge.
- 2026-12-14 · Entry freeze prepared (WBS 2.6): engine/tools/freeze-entry.sh <tag> <Documents copy> + test (11/11), docs/entry/SUBMIT-CHECKLIST.md. Entry models: 3 bundled + 8 in app Documents. Tag not run.
- 2026-12-14 · Entry docs refreshed with today's numbers (160 ms Sorani row left as placeholder). freeze-entry.sh now follows streaming/model.json (fine-tuned files are encoder-ft.int8.onnx…); dry run in a temp clone: 12 checksums, 12 s, main untagged.
