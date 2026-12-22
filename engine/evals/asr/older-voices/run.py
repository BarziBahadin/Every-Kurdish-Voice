# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Run the app's models on older Hewramî voices and on a younger Hewramî baseline. One process.

Usage, from the main checkout's root:
  <venv python> -I <this file> <segments dir from cut_segments.py> <worktree engine/evals/asr/older-voices> <scratch dir>
"""
import io
import json
import subprocess
import sys
import time
from pathlib import Path

import pyarrow.parquet as pq
import soundfile as sf

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "robustness"))
from run import recognise  # noqa: E402  the live Sorani model, as in the robustness test

ROOT = Path.cwd()
WHISPER = ROOT / ".scratch/offline-whisper/local/build/bin/whisper-cli"
HAWRAMI = ROOT / "ios/EveryKurdishVoice/LocalAssets/hawrami-base.bin"  # the app's Hawrami model; "fa" token as in the app
segments_dir, out, scratch = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])


def whisper(wav):
    r = subprocess.run([str(WHISPER), "-m", str(HAWRAMI), "-t", "2", "-bs", "1", "-bo", "1", "-nt", "-np", "-l", "fa",
                        "-f", str(wav)], capture_output=True, text=True, errors="replace", check=True)
    return " ".join(r.stdout.split())


def save(name, model, about, clips):
    (out / f"{name}.json").write_text(json.dumps({"model": model, "set": about, "device": "M1 Mac, CPU", "clips": clips},
                                                 ensure_ascii=False, indent=1), encoding="utf-8")


older = json.loads((out / "references.json").read_text(encoding="utf-8"))["segments"]
runs = {"older-hawrami-whisper": [], "older-live-sorani": []}
for s in older:
    wav = segments_dir / f"{s['id']}.wav"
    base = {"id": s["id"], "reference": s["reference"], "unsure": s["unsure"], "words_per_second": s["words_per_second"]}
    t = time.perf_counter(); text = whisper(wav)
    runs["older-hawrami-whisper"].append({**base, "prediction": text, "seconds": round(time.perf_counter() - t, 2)})
    audio, _ = sf.read(wav, dtype="float32")
    t = time.perf_counter(); text = recognise(audio)
    runs["older-live-sorani"].append({**base, "prediction": text, "seconds": round(time.perf_counter() - t, 2)})
    print(s["id"], "|", runs["older-hawrami-whisper"][-1]["prediction"], "|", text, flush=True)
about = "20 segments, 4 older Hewramî narrators (75-85), Corpus of Hewramî recordings, our transliteration"
save("older-hawrami-whisper", "hawrami-base.bin (app), whisper.cpp, greedy", about, runs["older-hawrami-whisper"])
save("older-live-sorani", "Amin-khattab Sorani streaming, ONNX int8, greedy", about, runs["older-live-sorani"])

# Baseline: 20 younger-voice clips from hawrami_speech test (CC BY 4.0), 2.5-6 s, spread over the split.
table = pq.read_table(ROOT / ".scratch/test-audio/hawrami-speech/test-00000-of-00001.parquet").to_pylist()
rows = [r for r in table if 2.5 <= r["duration"] <= 6]
rows = rows[::max(1, len(rows) // 20)][:20]
baseline = []
for i, r in enumerate(rows):
    audio, sr = sf.read(io.BytesIO(r["audio"]["bytes"]), dtype="float32")
    raw, wav = scratch / f"base-{i}.raw.wav", scratch / f"base-{i}.wav"
    sf.write(raw, audio if audio.ndim == 1 else audio.mean(axis=1), sr)
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(raw), str(wav)], check=True)
    baseline.append({"id": r["original_full_path"], "speaker": r["speaker_id"], "reference": r["sentence"], "prediction": whisper(wav)})
save("baseline-hawrami-whisper", "hawrami-base.bin (app), whisper.cpp, greedy",
     f"20 hawrami_speech test clips, 2.5-6 s, {len({b['speaker'] for b in baseline})} speakers, ages not given", baseline)
print("baseline speakers:", len({b["speaker"] for b in baseline}))
