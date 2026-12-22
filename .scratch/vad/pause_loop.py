#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Feedback loop for 'models add words in long pauses' (older Hewramî voices).

For each clip: find the quiet stretches (by 30 ms frame energy relative to the clip's
own speech level), cut the longest one, and give ONLY that pause to the app's Hawrami
Whisper. A correct system writes nothing for a pause. Prints words written per pause.

Usage: python3 -I pause_loop.py <dir with older wavs> [min_pause_s]
Exit 1 if any pause >= min_pause_s produces words (red), 0 otherwise.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
WHISPER = ROOT / ".scratch/offline-whisper/local/build/bin/whisper-cli"
MODEL = ROOT / "EveryKurdishVoice/LocalAssets/hawrami-base.bin"


def quiet_runs(audio, frame=480):
    """(start, end) sample ranges of frames below a level set from the clip itself."""
    n = len(audio) // frame
    rms = np.sqrt((audio[: n * frame].reshape(n, frame) ** 2).mean(1) + 1e-12)
    speech = np.percentile(rms, 90)
    floor = np.percentile(rms, 10)
    quiet = rms < max(floor * 2.5, speech * 0.1)
    runs, start = [], None
    for i, q in enumerate(list(quiet) + [False]):
        if q and start is None:
            start = i
        if not q and start is not None:
            runs.append((start * frame, i * frame)); start = None
    return runs


def whisper(path):
    r = subprocess.run([str(WHISPER), "-m", str(MODEL), "-t", "2", "-bs", "1", "-bo", "1", "-nt", "-np", "-l", "fa",
                        "-f", str(path)], capture_output=True, text=True, errors="replace", check=True)
    return " ".join(r.stdout.split())


def main():
    folder = Path(sys.argv[1])
    min_pause = float(sys.argv[2]) if len(sys.argv) > 2 else 0.5
    tmp = folder / "pauses"
    tmp.mkdir(exist_ok=True)
    red = 0
    for wav in sorted(folder.glob("*.wav")):
        audio, sr = sf.read(wav, dtype="float32")
        runs = [r for r in quiet_runs(audio) if (r[1] - r[0]) / sr >= min_pause]
        if not runs:
            continue
        s, e = max(runs, key=lambda r: r[1] - r[0])
        pause = audio[s:e]
        p = tmp / wav.name
        sf.write(p, np.pad(pause, (0, max(0, 16_320 - len(pause)))), sr, subtype="PCM_16")  # app pads short input
        text = whisper(p)
        red += bool(text)
        print(f"{wav.stem:7s} pause {len(pause) / sr:4.2f}s -> {len(text.split())} words  {text}")
    print(f"pauses with words: {red}")
    sys.exit(1 if red else 0)


if __name__ == "__main__":
    main()
