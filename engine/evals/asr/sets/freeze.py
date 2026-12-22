# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Freeze the challenge test lists: 100 clips per variety, test splits only.

Run once from the main checkout root; the TSVs it writes are the frozen sets.
Rules: one clip per distinct sentence, 1-25 s long, no digits in the
reference (number reading is a separate test), then the 100 clips whose
sha256(source:row) sorts first.
"""
import csv, hashlib, io, re, sys
from pathlib import Path
import pyarrow.parquet as pq
import soundfile as sf

AUDIO = Path(".scratch/test-audio")
OUT = Path(__file__).resolve().parent
N = 100
PER_SPEAKER = {"Southern-unseen": 30}  # one Laki speaker has 283 of 313 clips
DIGITS = re.compile(r"[0-9٠-٩۰-۹]")

def parquet_rows(files, text_col):
    for f in files:
        t = pq.read_table(AUDIO / f)
        for i, r in enumerate(t.to_pylist()):
            secs = r.get("duration") or sf.info(io.BytesIO(r["audio"]["bytes"])).duration
            yield f, i, r["speaker_id"], secs, r[text_col]

def fleurs_ckb():
    with open(AUDIO / "fleurs-ckb/test.tsv", encoding="utf-8") as f:
        for i, row in enumerate(csv.reader(f, delimiter="\t", quoting=csv.QUOTE_NONE)):
            wav = AUDIO / "fleurs-ckb/extracted/test" / row[1]
            # FLEURS test.tsv has no speaker id; row[0] is the sentence id.
            yield "fleurs-ckb/test.tsv", i, "", sf.info(wav).duration, row[2]

SOURCES = {
    "Sorani": fleurs_ckb,
    "Kurmanji": lambda: parquet_rows(["fleurs-kobani/test-00000-of-00002.parquet",
                                      "fleurs-kobani/test-00001-of-00002.parquet"], "kurdish"),
    "Southern": lambda: parquet_rows(["dolma-speech/southern_kurdish_test-00000-of-00001.parquet"], "sentence"),
    # Southern speakers outside the Southern model's known training data: DOLMA Laki test.
    # Its 4 speaker IDs are not among the 14 in DOLMA southern_kurdish train (5,912 rows).
    "Southern-unseen": lambda: parquet_rows(["dolma-speech/laki_kurdish_test-00000-of-00001.parquet"], "sentence"),
    "Hawrami": lambda: parquet_rows(["hawrami-speech/test-00000-of-00001.parquet"], "sentence"),
}

def freeze(variety):
    seen, keep = set(), []
    for src, row, spk, secs, text in SOURCES[variety]():
        text = " ".join(text.split())
        if text in seen or DIGITS.search(text) or not 1 <= secs <= 25:
            continue
        seen.add(text)
        keep.append((hashlib.sha256(f"{src}:{row}".encode()).hexdigest(), src, row, spk, round(secs, 2), text))
    cap, per = PER_SPEAKER.get(variety, N), {}
    keep = [k for k in sorted(keep) if per.setdefault(k[3], []).append(k) or len(per[k[3]]) <= cap][:N]
    with open(OUT / f"{variety.lower()}.tsv", "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, delimiter="\t", lineterminator="\n")
        w.writerow(["source", "row", "speaker", "seconds", "reference"])
        for _, *rest in sorted(keep, key=lambda k: (k[1], k[2])):
            w.writerow(rest)
    print(variety, len(keep), "clips", len({k[3] for k in keep}), "speakers")

if __name__ == "__main__":
    for v in sys.argv[1:] or SOURCES:
        freeze(v)
