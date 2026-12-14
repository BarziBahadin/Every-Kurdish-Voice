#!/usr/bin/env python3
"""Try dictionary spelling fixes on live Sorani output and score them.

Usage: python3 -I spell_check.py results.json
Prints CER/WER for: none, the app's normalize (ي/ك -> ی/ک), and a one-edit
dictionary fix (replace an unknown word with the single known word 1 edit away).
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "evals" / "asr"))
import score  # noqa: E402

WORDS = set(json.loads((ROOT / "EveryKurdishVoice" / "Spelling.json").read_text())["ckb"])
LETTERS = sorted({c for w in WORDS for c in w})


def edits1(w):
    splits = [(w[:i], w[i:]) for i in range(len(w) + 1)]
    return ({a + b[1:] for a, b in splits if b}
            | {a + c + b[1:] for a, b in splits if b for c in LETTERS}
            | {a + c + b for a, b in splits for c in LETTERS}
            | {a + b[1] + b[0] + b[2:] for a, b in splits if len(b) > 1})


def app_normalize(t):
    return " ".join(w.replace("ي", "ی").replace("ك", "ک") if w.replace("ي", "ی").replace("ك", "ک") in WORDS else w
                    for w in t.split())


def one_edit(t):
    out = []
    for w in t.split():
        if w in WORDS or len(w) < 4:
            out.append(w); continue
        near = edits1(w) & WORDS
        out.append(near.pop() if len(near) == 1 else w)
    return " ".join(out)


def main(path):
    clips = json.loads(Path(path).read_text())["clips"]
    print(f"dictionary words: {len(WORDS)}")
    for name, fix in (("none", lambda t: t), ("app normalize", app_normalize), ("one-edit fix", one_edit)):
        pairs = [(score.normalize(c["reference"]), score.normalize(fix(c["prediction"]))) for c in clips]
        print(name, score.score(pairs))


if __name__ == "__main__":
    main(sys.argv[1])
