"""Spelling-tolerant score: the project rules (score.py) after mapping Hewramî spelling variants to
one form on both sides, so a different convention for the same sound isn't counted as an error.
Usage: python3 tolerant.py RESULTS.json"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from score import normalize, score  # noqa: E402

VARIANTS = [("ْ", ""), ("ۊ", "و"), ("وو", "و"), ("ۋ", "و"), ("ۍ", "ی"), ("ې", "ێ"), ("ڐ", "ڎ"), ("ي", "ی"), ("ك", "ک")]


def fold(text):
    text = normalize(text)
    for a, b in VARIANTS:
        text = text.replace(a, b)
    return text


clips = json.load(open(sys.argv[1], encoding="utf-8"))["clips"]
pairs = [(fold(c["reference"]), fold(c.get("prediction") or "")) for c in clips]
cer, wer = score(pairs), score([(r.split(), h.split()) for r, h in pairs])
print(f"tolerant CER {cer['rate']:.2%} ({cer['edits']}/{cer['units']})  WER {wer['rate']:.2%}")
sure = [p for p, c in zip(pairs, clips) if not c.get("unsure")]
if len(sure) < len(pairs):
    print(f"tolerant CER without unsure references: {score(sure)['rate']:.2%} ({len(sure)} clips)")
