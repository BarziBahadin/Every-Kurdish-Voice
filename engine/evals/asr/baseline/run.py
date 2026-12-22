# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Run today's app models on the frozen challenge sets, on the Mac, one job.

Usage, from the main checkout's root:
  .scratch/live-sorani/local/venv/bin/python -I <this file> <wav dir> <outputs.json> [variety ...]
Writes the outputs file that challenge.py reads. Accuracy only: Mac speed is not the card's speed.
"""
import csv, io, json, subprocess, sys
from pathlib import Path

import pyarrow.parquet as pq
import soundfile as sf

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "robustness"))
from run import recognise  # noqa: E402  live Sorani model, as in the app

ROOT = Path.cwd()
AUDIO = ROOT / ".scratch/test-audio"
WHISPER = ROOT / ".scratch/offline-whisper/local/build/bin/whisper-cli"
MODELS = {  # variety: (model file, language token the app uses, label)
    "Kurmanji": (ROOT / ".scratch/offline-whisper/local/whisper-small-kurmanji-v10/q5_1.bin", "tr", "whisper-small-kurmanji-v10 q5_1, whisper.cpp greedy"),
    "Southern": (ROOT / ".scratch/offline-whisper/local/whisper-small-me/q5_1.bin", "nl", "whisper-small-me q5_1, whisper.cpp greedy"),
    "Hawrami": (ROOT / "ios/EveryKurdishVoice/LocalAssets/hawrami-base.bin", "fa", "hawrami-base (app), whisper.cpp greedy"),
}
SORANI = "Amin-khattab sorani-zipformer2-streaming@020d828, ONNX int8, greedy, 320 ms chunks"


def wav16k(row, wavs, cache):
    """16 kHz mono WAV for a frozen row."""
    out = wavs / f"{Path(row['source']).stem}-{row['row']}.wav"
    if out.exists():
        return out
    if row["source"] == "fleurs-ckb/test.tsv":
        if "ckb" not in cache:
            with open(AUDIO / row["source"], encoding="utf-8") as f:
                cache["ckb"] = [r[1] for r in csv.reader(f, delimiter="\t", quoting=csv.QUOTE_NONE)]
        src = AUDIO / "fleurs-ckb/extracted/test" / cache["ckb"][int(row["row"])]
    else:
        if row["source"] not in cache:
            cache[row["source"]] = pq.read_table(AUDIO / row["source"], columns=["audio"]).column("audio").to_pylist()
        audio, sr = sf.read(io.BytesIO(cache[row["source"]][int(row["row"])]["bytes"]), dtype="float32")
        src = wavs / "tmp.wav"
        sf.write(src, audio if audio.ndim == 1 else audio.mean(axis=1), sr)
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(src), str(out)], check=True)
    return out


def whisper(model, token, wav):
    r = subprocess.run([str(WHISPER), "-m", str(model), "-t", "2", "-bs", "1", "-bo", "1", "-nt", "-np", "-l", token,
                        "-f", str(wav)], capture_output=True, text=True, errors="replace", check=True)
    return " ".join(r.stdout.split())


def main(wavs, out, varieties):
    wavs.mkdir(parents=True, exist_ok=True)
    result, cache = {"device": "M1 Mac, CPU (accuracy only)", "varieties": {}}, {}
    for variety in varieties:
        model = variety.split("-")[0]  # Southern-unseen uses the Southern model
        with open(HERE.parent / "sets" / f"{variety.lower()}.tsv", encoding="utf-8") as f:
            rows = list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))
        clips = []
        for row in rows:
            wav = wav16k(row, wavs, cache)
            if model == "Sorani":
                text = recognise(sf.read(wav, dtype="float32")[0])
            else:
                text = whisper(MODELS[model][0], MODELS[model][1], wav)
            clips.append({"source": row["source"], "row": row["row"], "speaker": row["speaker"],
                          "reference": row["reference"], "prediction": text})
            print(variety, row["row"], "|", text, flush=True)
        cache.clear()
        result["varieties"][variety] = {"model": SORANI if model == "Sorani" else MODELS[model][2], "clips": clips}
        Path(out).write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main(Path(sys.argv[1]), sys.argv[2], sys.argv[3:] or ["Sorani", "Kurmanji", "Southern", "Hawrami"])
