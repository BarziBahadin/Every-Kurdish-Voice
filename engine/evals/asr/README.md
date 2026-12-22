# Speech accuracy eval

The test every model change must pass. Change one thing (model, quantization, decoding setting), run the same clips on the owner's iPhone, score, and keep the change only if the weakest variety didn't get worse.

## Run it

```bash
python3 engine/evals/asr/score.py <results.json>
python3 engine/evals/asr/score.py .scratch/omniasr-evaluation/iphone-ctc.json --check 8.29% 46.47%   # self-check (8.51% / 47.20% before the 2026-12-14 letter fold)
```

`score.py` uses the project's rules (NFC, Arabic ك/ي/ى folded to Kurdish ک/ی, invisible marks such as LRM/RLM/ZWNJ removed (since 2026-12-14), punctuation removed, spaces collapsed, case and script kept, total edits ÷ total units, missing output = all deletions). See the [score-transcripts skill](../../../.agents/skills/score-transcripts/SKILL.md) for how to report results.

## Case sets

| Set | Variety | Clips | Speakers | Independent? | Results file |
| --- | --- | ---: | --- | --- | --- |
| FLEURS ckb dev | Sorani | 20 | unknown | No, used to choose models | `.scratch/omniasr-evaluation/iphone-ctc.json` |
| Kobani | Kurmanji | 20 | — | No | `.scratch/offline-whisper/kurmanji-iphone.json` |
| Badini, Bakur | Kurmanji | 13 + 20 | 1 + 2 | No, too few speakers | `.scratch/offline-whisper/regions-iphone.json` |
| DOLMA sdh | Southern | 73 | 8, all in training data | No | `.scratch/offline-whisper/regions-iphone.json` |
| DOLMA hac | Hawrami | 10 | — | No, Mac only | `.scratch/kurdish-dictation-day-two/` |
| **Held-back set** | all four | 10 speakers each | unseen | **Yes** | Not recorded yet ([consent brief](../../../briefs/backlog/2026-12-14-speaker-consent-form.md)) |

Keep the held-back set sealed: run it only on a frozen build, so models get better at Kurdish rather than at these clips.

**Audio:** most public test audio was deleted from the Mac on 17 December 2026 to free space. Transcripts, references and scores are kept, so scoring works. Running a model again needs the clips downloaded again; ask the owner first. Sources: [test audio](../../../.scratch/test-audio/README.md).

## Rules for trusting a number

- Run each case twice on the phone. A clip whose text changes between runs is flagged, not averaged away.
- Write the time per clip and peak memory next to every score. A small accuracy gain that doubles the time may not be worth it.
- When the app gets something wrong in real use (with consent), add that clip to a case set so it's caught next time.

## Results

Dated results go in `results/`. Baseline: [2026-12-14](results/2026-12-14-baseline.md). Latency (first word, final, RTF, memory): [2026-12-14 Mac](results/2026-12-14-latency-mac.md), bench in `latency/`. Challenge card (all 4 varieties, speed targets): [2026-12-14 challenge](results/2026-12-14-challenge.md); make a new one with `challenge.py <outputs.json> <bench.json>` on the frozen lists in `sets/`.
