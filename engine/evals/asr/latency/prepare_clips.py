#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Pick 20 FLEURS ckb test clips (first 20 distinct sentences in test.tsv) and write them as
16 kHz mono PCM16 WAVs for the latency bench, plus clips.tsv (file, sha256, seconds, reference).

Usage: <venv>/bin/python -I prepare_clips.py <fleurs-ckb folder> <out folder>
FLEURS: Google (Conneau et al. 2022), CC BY 4.0. The audio stays out of Git.
"""
import csv, hashlib, sys
from pathlib import Path
import soundfile as sf

src, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
seen, rows = set(), []
with open(src / "test.tsv", newline="", encoding="utf-8") as f:
    for row in csv.reader(f, delimiter="\t", quoting=csv.QUOTE_NONE):
        if row[0] in seen: continue
        seen.add(row[0])
        audio, rate = sf.read(src / "extracted" / "test" / row[1], dtype="float32")
        assert rate == 16000 and audio.ndim == 1, row[1]
        sf.write(out / row[1], audio, 16000, subtype="PCM_16")
        digest = hashlib.sha256((out / row[1]).read_bytes()).hexdigest()
        rows.append((row[1], digest, f"{len(audio) / 16000:.2f}", row[2]))
        if len(rows) == 20: break
with open(Path(__file__).with_name("clips.tsv"), "w", encoding="utf-8") as f:
    f.write("file\tsha256\tseconds\treference\n")
    f.writelines("\t".join(r) + "\n" for r in rows)
print(len(rows), "clips")
