# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Cut short segments from the Hewramî corpus (Zenodo 15419952, CC BY 4.0) using its ELAN
transcription tier. Picks 5 per recording: 2.5-6 s, 4-10 words, no editorial marks, spread out.

Usage: <venv python> -I cut_segments.py <extracted corpus dir> <out dir>
Writes <out>/<id>.wav (16 kHz mono) and <out>/segments.json (Latin transcription, timing, words/s).
"""
import json
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import soundfile as sf

RECORDINGS = {  # file stem: narrator, from the corpus PDFs
    "ZB-001-speaker4": "Salihaw Rahimi, man, about 80",
    "JSH-001-speaker5": "Say (Sey) Muhammad, man, about 85",
    "HB-001-speaker1": "Amin, man, about 75",
    "ZHA-001-speaker": "woman, age not given (her grandson was present)",
}
corpus, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
segments = []
for stem, narrator in RECORDINGS.items():
    eaf = next(corpus.rglob(f"{stem}.eaf"))
    root = ET.parse(eaf).getroot()
    slots = {s.get("TIME_SLOT_ID"): int(s.get("TIME_VALUE")) for s in root.iter("TIME_SLOT") if s.get("TIME_VALUE")}
    tier = next(t for t in root.iter("TIER") if t.get("TIER_ID") == "A_Transcription-txt-hac")
    candidates = []
    for a in tier.iter("ALIGNABLE_ANNOTATION"):
        text = (a.findtext("ANNOTATION_VALUE") or "").strip()
        start, end = slots.get(a.get("TIME_SLOT_REF1")), slots.get(a.get("TIME_SLOT_REF2"))
        if start is None or end is None:
            continue
        seconds, words = (end - start) / 1000, len(text.split())
        if 2.5 <= seconds <= 6 and 4 <= words <= 10 and not any(c in text for c in "[]()?…<>/="):
            candidates.append((start, end, text))
    step = max(1, len(candidates) // 5)
    picked = candidates[step // 2::step][:5]
    audio, sr = sf.read(next(corpus.rglob(f"{stem}.wav")), dtype="float32")
    for n, (start, end, text) in enumerate(picked):
        sid = f"{stem.split('-')[0]}-{n + 1}"
        raw = out / f"{sid}.48k.wav"
        sf.write(raw, audio[int(start * sr / 1000):int(end * sr / 1000)].mean(axis=1), sr)
        subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(raw), str(out / f"{sid}.wav")], check=True)
        raw.unlink()
        seconds = (end - start) / 1000
        segments.append({"id": sid, "recording": stem, "narrator": narrator, "start_ms": start, "end_ms": end,
                         "latin": text, "words_per_second": round(len(text.split()) / seconds, 2)})
(out / "segments.json").write_text(json.dumps(segments, ensure_ascii=False, indent=1), encoding="utf-8")
for s in segments:
    print(s["id"], s["words_per_second"], s["latin"])
