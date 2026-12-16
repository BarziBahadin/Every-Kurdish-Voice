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
| Sorani fine-tune on FLEURS | 12.50% → 12.31% character error, 922 clips | Yes |
| Sorani, more training at 160 ms | No gain | No |
| Kurmanji on 24 hours of Common Voice | 23.9% → 26.1% on 30 new speakers (worse) | No |

Score a set of transcripts:

```bash
cd engine && python3 evals/asr/score.py <outputs.json>
```

Quote the CER and WER from a dated file in `evals/asr/results/`, never from memory.
