# Engine: evaluation, training and tools

Model work that isn't app code.

| Path | What it is |
|---|---|
| [`evals/asr/`](evals/asr/README.md) | Accuracy and speed tests, the scorer and dated results |
| `evals/skills/` | Checks for the AI agents' instructions |
| [`training/`](training/README.md) | Fine-tuning scripts for free Kaggle GPUs |
| `tools/freeze-entry.sh` | Checks the entry's models, writes checksums and tags a version |

## What training gave us

| Run | Result | In the app? |
|---|---|---|
| Sorani fine-tune on FLEURS | 12.22% → 12.03% character error, 922 clips, 320 ms steps. The app runs it in 160 ms steps: 12.69% | Yes |
| Sorani, more training at 160 ms | No gain | No |
| Kurmanji on 24 hours of Common Voice | 23.9% → 26.1% on 30 new speakers (worse) | No |

Many scripts need public audio that was deleted from the Mac on 17 December 2026; each says so in its first lines. Scoring saved transcripts still works.

Score a set of transcripts:

```bash
cd engine && python3 evals/asr/score.py <outputs.json>
```

Quote the CER and WER from a dated file in `evals/asr/results/`, never from memory.
