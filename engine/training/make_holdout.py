#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Build holdout.json: what training must never see. Run on the Mac (.scratch/live-sorani/local/venv python -I).

For every public test set in .scratch/test-audio: the speaker IDs and a short hash of each
normalized sentence. The Kaggle script drops train rows with a held-out sentence always, and
rows by a held-out speaker when that leaves at least half of the variety's train hours.
"""
import csv
import hashlib
import json
import sys
from pathlib import Path

import pyarrow.parquet as pq

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ekv_train160 import train_norm  # noqa: E402  same normalization as training

A = Path(__file__).resolve().parents[2] / ".scratch" / "test-audio"
SETS = {  # name: (parquet files, text column)
    "dolma_southern": (["dolma-speech/southern_kurdish_test-00000-of-00001.parquet"], "sentence"),
    "dolma_hawrami": (["dolma-speech/hawrami_test-00000-of-00001.parquet"], "sentence"),
    "hawrami_speech": (["hawrami-speech/test-00000-of-00001.parquet"], "sentence"),
    "kobani": (["fleurs-kobani/test-00000-of-00002.parquet", "fleurs-kobani/test-00001-of-00002.parquet"], "kurdish"),
}


def key(text):
    return hashlib.sha1(train_norm(text).encode()).hexdigest()[:12]


out = {}
for name, (files, col) in SETS.items():
    speakers, sentences = set(), set()
    for f in files:
        for r in pq.read_table(A / f, columns=[col, "speaker_id"]).to_pylist():
            speakers.add(str(r["speaker_id"]))
            sentences.add(key(r[col]))
    out[name] = {"speakers": sorted(speakers), "sentences": sorted(sentences)}
with open(A / "fleurs-ckb/test.tsv", newline="", encoding="utf-8") as f:
    out["fleurs_ckb"] = {"speakers": [], "sentences": sorted({key(r[2]) for r in csv.reader(f, delimiter="\t", quoting=csv.QUOTE_NONE)})}
Path(__file__).with_name("holdout.json").write_text(json.dumps(out, separators=(",", ":")))
for k, v in out.items():
    print(k, len(v["speakers"]), "speakers", len(v["sentences"]), "sentences")
