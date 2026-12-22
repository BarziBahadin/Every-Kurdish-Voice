#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Held-out test clips for dialect detection, from the public test audio (.scratch/test-audio,
read only). 30 per variety, spread evenly through each test split, skipping any sentence that is
also in the dev clips. Converts to 16 kHz mono WAV with macOS afconvert into <out dir>.

Usage: venv/bin/python -I heldout.py <main checkout> <dev live-output.json> <out dir>
Badini has no public test audio here, so it has no held-out row.
"""
import io, json, subprocess, sys, tempfile
from pathlib import Path
import pyarrow.parquet as pq

root, dev_path, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
ta = root / ".scratch/test-audio"
seen = {r["reference"].strip() for r in json.loads(dev_path.read_text())}
out.mkdir(parents=True, exist_ok=True)
N = 30

def spread(items):
    items = [x for x in items if x[1].strip() not in seen]
    step = max(len(items) // N, 1)
    return items[::step][:N]

def convert(name, data, suffix):
    target = out / f"{name}.wav"
    if not target.exists():
        with tempfile.NamedTemporaryFile(suffix=suffix) as src:
            src.write(data); src.flush()
            subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", src.name, str(target)], check=True)
    return target

rows = []
def parquet(variety, files, text_key):
    items = []
    for f in files:
        t = pq.read_table(f, columns=["audio", text_key])
        items += [(a, s) for a, s in zip(t["audio"].to_pylist(), t[text_key].to_pylist())]
    for i, (audio, text) in enumerate(spread(items)):
        path = convert(f"{variety.lower()}-{i:02d}", audio["bytes"], Path(audio["path"]).suffix or ".wav")
        rows.append({"variety": variety, "source": files[0].parent.name, "file": str(path), "reference": text})

lines = [l.split("\t") for l in (ta / "fleurs-ckb/test.tsv").read_text().splitlines()]
for line, text in spread([(l, l[2]) for l in lines]):
    rows.append({"variety": "Sorani", "source": "fleurs-ckb test", "file": str(ta / "fleurs-ckb/extracted/test" / line[1]), "reference": text})
parquet("Kurmanji", sorted((ta / "fleurs-kobani").glob("test-*.parquet")), "kurdish")
parquet("Southern", [ta / "dolma-speech/southern_kurdish_test-00000-of-00001.parquet"], "sentence")
parquet("Hawrami", [ta / "dolma-speech/hawrami_test-00000-of-00001.parquet"], "sentence")
(out / "manifest.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1))
print({v: sum(r["variety"] == v for r in rows) for v in ["Sorani", "Kurmanji", "Southern", "Hawrami"]})
