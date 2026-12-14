"""Score the public Hawrami sample set with the same decoder as the iOS app."""

import json
from pathlib import Path
import subprocess
import sys
from time import perf_counter
import unicodedata


def distance(a, b):
    row = list(range(len(b) + 1))
    for i, left in enumerate(a, start=1):
        next_row = [i]
        for j, right in enumerate(b, start=1):
            next_row.append(min(next_row[j - 1] + 1, row[j] + 1, row[j - 1] + (left != right)))
        row = next_row
    return row[-1]


def normalize(text):
    text = unicodedata.normalize("NFC", text)
    return " ".join("".join(c for c in text if not unicodedata.category(c).startswith("P")).split())


def main():
    executable, manifest = map(Path, sys.argv[1:])
    clips = json.loads(manifest.read_text(encoding="utf-8"))
    if not clips:
        raise SystemExit("No audio clips in manifest")

    for clip in clips:
        started = perf_counter()
        run = subprocess.run(
            [str(executable), str(manifest.parent / f'{clip["name"]}.wav')],
            capture_output=True, text=True, timeout=30,
        )
        if run.returncode:
            raise SystemExit(f'{clip["name"]}: {run.stderr[-1500:]}')
        clip["prediction"] = run.stdout.strip()
        clip["host_seconds_including_load"] = round(perf_counter() - started, 3)

    raw = [(c["reference"].strip(), c["prediction"]) for c in clips]
    normalized = [(normalize(ref), normalize(pred)) for ref, pred in raw]
    words = [(ref.split(), pred.split()) for ref, pred in normalized]

    def score(pairs):
        edits = sum(distance(ref, pred) for ref, pred in pairs)
        units = sum(len(ref) for ref, _ in pairs)
        return {"edits": edits, "reference_units": units, "rate": round(edits / units, 4)}

    print(json.dumps({
        "clips": len(clips),
        "dataset_speaker_ids": len({c["speaker"] for c in clips}),
        "raw_cer": score(raw),
        "normalized_cer": score(normalized),
        "normalized_wer": score(words),
        "results": clips,
    }, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
