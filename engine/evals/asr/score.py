"""Score recognition results with the project's reporting rules.

Usage: python3 evals/asr/score.py RESULTS.json [--check CER WER]
RESULTS.json holds {"clips": [{"reference": ..., "prediction": ...}, ...]}.
"""

import json
import sys
import unicodedata


def distance(a, b):
    row = list(range(len(b) + 1))
    for i, left in enumerate(a, start=1):
        next_row = [i]
        for j, right in enumerate(b, start=1):
            next_row.append(min(next_row[j - 1] + 1, row[j] + 1, row[j - 1] + (left != right)))
        row = next_row
    return row[-1]


# Same letter, different code point: Arabic kaf/yeh/alef maksura are written Kurdish ک/ی.
LETTERS = str.maketrans({"ك": "ک", "ي": "ی", "ى": "ی"})


def normalize(text):
    text = unicodedata.normalize("NFC", text).translate(LETTERS)
    # Drop punctuation (P*) and invisible format marks (Cf: LRM, RLM, ZWNJ, ZWJ, BOM).
    return " ".join("".join(c for c in text if unicodedata.category(c)[0] != "P" and unicodedata.category(c) != "Cf").split())


def score(pairs):
    edits = sum(distance(ref, hyp) for ref, hyp in pairs)
    units = sum(len(ref) for ref, _ in pairs)
    return {"edits": edits, "units": units, "rate": edits / units}


def main():
    clips = json.load(open(sys.argv[1], encoding="utf-8"))["clips"]
    # Missing output counts as deleting every reference unit.
    pairs = [(normalize(c["reference"]), normalize(c.get("prediction") or "")) for c in clips]
    cer = score(pairs)
    wer = score([(r.split(), h.split()) for r, h in pairs])
    failed = sum(1 for c in clips if not c.get("prediction"))
    print(f"clips={len(clips)} failed={failed}")
    print(f"CER {cer['rate']:.2%} ({cer['edits']}/{cer['units']} characters)")
    print(f"WER {wer['rate']:.2%} ({wer['edits']}/{wer['units']} words)")
    if "--check" in sys.argv:
        want = sys.argv[sys.argv.index("--check") + 1:][:2]
        got = [f"{cer['rate']:.2%}", f"{wer['rate']:.2%}"]
        if got != want:
            sys.exit(f"FAIL expected {want}, got {got}")
        print("PASS")


if __name__ == "__main__":
    main()
