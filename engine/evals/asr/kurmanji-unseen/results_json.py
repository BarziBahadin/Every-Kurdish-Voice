#!/usr/bin/env python3
"""Join the Kurmanji-unseen references per recording and pair them with whisper.cpp's long-form text.

The WOWA text has no timestamps, so each recording is one scored item: CER is total edits ÷ total
reference characters over the whole recording (as score.py does for clips).
Usage: python3 results_json.py <out_A.txt> > outputs.json; python3 ../score.py outputs.json
"""
import csv, json, sys
from pathlib import Path

rows = list(csv.DictReader(open(Path(__file__).resolve().parent.parent / "sets/kurmanji-unseen.tsv", encoding="utf-8"),
                           delimiter="\t", quoting=csv.QUOTE_NONE))
clips = []
for rec, out in zip("A", sys.argv[1:2]):  # recording B's WAV and PDF are different stories
    ref = " ".join(r["reference"] for r in rows if r["source"] == f"wowa-mus-{rec}")
    hyp = " ".join(Path(out).read_text(encoding="utf-8").split())
    clips.append({"source": f"wowa-mus-{rec}", "reference": ref, "prediction": hyp})
json.dump({"model": "whisper-small-kurmanji-v10 q5_1, whisper.cpp greedy, long-form, -l tr", "clips": clips},
          sys.stdout, ensure_ascii=False, indent=1)
