#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Stage 2: run the app's three Whisper specialists on every dev clip and record how sure each is
(mean token probability), so the most confident one can pick the variety.
Same models, language tokens and settings as the app (HawramiTranscriber.swift): Hawrami "fa",
Kurmanji "tr", Southern "nl"; greedy, 2 threads, CPU.

Usage: python3 -I whisper_all.py <main checkout> <live-output.json> <out.json>
"""
import json, math, subprocess, sys, tempfile, time
from pathlib import Path

root, rows_path, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
cli = root / ".scratch/offline-whisper/local/build/bin/whisper-cli"
models = {
    # The app's files (docs/kurmanji-benchmark.md, docs/regional-benchmark.md; SHA-256 checked 14 Dec):
    # kurmanji-q5_1.bin = samil24/whisper-small-kurmanji-v10, southern-q5_1.bin = razhan/whisper-small-me.
    "kurmanji": (root / ".scratch/offline-whisper/local/whisper-small-kurmanji-v10/q5_1.bin", "tr"),
    "southern": (root / ".scratch/offline-whisper/local/whisper-small-me/q5_1.bin", "nl"),
    "hawrami": (root / "ios/EveryKurdishVoice/LocalAssets/hawrami-base.bin", "fa"),
}
rows = json.loads(rows_path.read_text())
done = json.loads(out.read_text()) if out.exists() else {}
with tempfile.TemporaryDirectory() as tmp:
    for row in rows:
        key = row["file"]
        if key in done:
            continue
        result = {}
        for name, (model, lang) in models.items():
            base = Path(tmp) / name
            t0 = time.perf_counter()
            cmd = [str(cli), "-m", str(model), "-t", "2", "-ng", "-bs", "1", "-bo", "1", "-np",
                   "-l", lang, "-ojf", "-of", str(base), "-f", str(root / key)]
            try:
                subprocess.run(cmd, check=True, capture_output=True, timeout=300)
            except subprocess.CalledProcessError:  # once killed from outside (SIGTERM); one retry
                subprocess.run(cmd, check=True, capture_output=True, timeout=300)
            data = json.loads(Path(str(base) + ".json").read_bytes().decode("utf-8", "replace"))  # tokens can split a letter
            probs = [t["p"] for seg in data["transcription"] for t in seg.get("tokens", [])
                     if not t["text"].startswith("[_") and not t["text"].startswith("<|")]
            text = "".join(seg["text"] for seg in data["transcription"]).strip()
            result[name] = {"text": text, "tokens": len(probs),
                            "mean_logp": round(sum(math.log(max(p, 1e-9)) for p in probs) / max(len(probs), 1), 4),
                            "seconds": round(time.perf_counter() - t0, 2)}
        done[key] = result
        out.write_text(json.dumps(done, ensure_ascii=False, indent=1))
        print(row["variety"], {k: v["mean_logp"] for k, v in result.items()}, flush=True)
