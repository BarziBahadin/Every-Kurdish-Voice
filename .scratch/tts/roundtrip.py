"""Round-trip check: the Sorani voice (Vekol) speaks each dialect's sentences, a recogniser for
that dialect types them back, and we score the character error rate (CER). Lower is better.

Usage (from the repo root, with the live-sorani venv, which has onnxruntime and soundfile):
  .scratch/live-sorani/local/venv/bin/python -I .scratch/tts/roundtrip.py <vekol dir> <out dir>
<vekol dir> holds model.onnx and model.onnx.json (the original Piper files).
"""
import json
import re
import subprocess
import sys
import unicodedata
from pathlib import Path

import numpy as np
import onnxruntime
import soundfile

ROOT = Path.cwd()
WHISPER = ROOT / ".scratch/offline-whisper/local"
CLI = WHISPER / "build/bin/whisper-cli"
vekol, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)

config = json.loads((vekol / "model.onnx.json").read_text(encoding="utf-8"))
ids = config["phoneme_id_map"]
session = onnxruntime.InferenceSession(str(vekol / "model.onnx"))

# Southern and Hawrami letters the Sorani voice lacks, mapped to its nearest letters.
NEAREST = {"ۊ": "وو", "ڎ": "د", "ۉ": "و", "ي": "ی", "ك": "ک", "ى": "ی", "ة": "ە", "?": "؟", ",": "،"}


def speak(text, path):
    text = "".join(NEAREST.get(c, c) for c in text)
    chars = unicodedata.normalize("NFD", text)
    sequence = ids["^"] + ids["_"]
    for c in chars:
        if c in ids:
            sequence += ids[c] + ids["_"]
    sequence += ids["$"]
    audio = session.run(None, {
        "input": np.array([sequence], dtype=np.int64),
        "input_lengths": np.array([len(sequence)], dtype=np.int64),
        "scales": np.array([0.667, 1.0, 0.8], dtype=np.float32),
        "sid": np.array([0], dtype=np.int64),
    })[0].squeeze()
    soundfile.write(path, audio, config["audio"]["sample_rate"])
    wav16 = path.with_suffix(".16k.wav")
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(path), str(wav16)], check=True)
    return wav16


def transcribe(model, language, wav):
    result = subprocess.run([str(CLI), "-m", str(model), "-t", "4", "-bs", "1", "-bo", "1", "-nt", "-np",
                             "-l", language, "-f", str(wav)], capture_output=True, text=True, errors="replace", check=True)
    return result.stdout.strip()


def clean(text):
    text = unicodedata.normalize("NFC", text.lower())
    text = "".join(NEAREST.get(c, c) for c in text)
    text = re.sub(r"[^\w\s]", "", text)
    return " ".join(text.split())


def cer(reference, hypothesis):
    a, b = clean(reference), clean(hypothesis)
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        previous, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            previous, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, previous + (x != y))
    return row[-1], len(a)


# Kurmanji (Latin) to Kurdish Arabic script, as Badini is usually written in Iraq.
LATIN = {"a": "ا", "b": "ب", "c": "ج", "ç": "چ", "d": "د", "e": "ە", "ê": "ێ", "f": "ف", "g": "گ", "h": "ه",
         "i": "", "î": "ی", "j": "ژ", "k": "ک", "l": "ل", "m": "م", "n": "ن", "o": "ۆ", "p": "پ", "q": "ق",
         "r": "ر", "s": "س", "ş": "ش", "t": "ت", "u": "و", "û": "وو", "v": "ڤ", "w": "و", "x": "خ", "y": "ی",
         "z": "ز", ".": ".", ",": "،", "?": "؟", " ": " "}


def to_arabic(latin):
    words = []
    for word in latin.lower().split():
        arabic = "".join(LATIN.get(c, "") for c in word)
        if word[0] in "aeêiîouû":
            arabic = "ئ" + arabic
        words.append(arabic)
    return " ".join(words)


def references(name):
    rows = json.loads((WHISPER / name / "references.json").read_text(encoding="utf-8"))
    return [r.get("sentence") or r.get("kurdish") for r in rows]


sorani = [r["reference"] for r in json.loads(
    (ROOT / ".scratch/omniasr-evaluation/iphone-ctc.json").read_text(encoding="utf-8"))["clips"]][:8]
hawrami = [line for line in (ROOT / ".scratch/omniasr-evaluation/samples/hawrami.txt").read_text(
    encoding="utf-8").splitlines() if line.strip()]
hawrami += [(ROOT / ".scratch/kurdish-dictation-day-one/host-baseline/assets/hawrami-reference.txt")
            .read_text(encoding="utf-8").strip()]
badini = ["Erê, ez guhdarî te dikim.", "Bibore, min fêm nekir. Ji kerema xwe dîsa bêje.",
          "Wexta dermanê te hat.", "Niha ez li kurê te digerim.", "Baş e, ez nakim.",
          "Hinekî li bendê be.", "Bibore, min ew nav nedît."]
hawrami_model = ROOT / "EveryKurdishVoice/LocalAssets/hawrami-base.bin"

tests = [
    ("Sorani (baseline)", sorani, sorani, WHISPER / "whisper-base-ckb/q5_1.bin", "auto"),
    ("Southern Kurdish", references("southern_kurdish"), None, WHISPER / "whisper-base-sdh/q5_1.bin", "fa"),
    ("Laki (Southern)", references("laki_kurdish"), None, WHISPER / "whisper-base-sdh/q5_1.bin", "fa"),
    ("Hawrami", hawrami, None, hawrami_model, "fa"),
    ("Badini, Arabic script", [to_arabic(s) for s in badini], badini, WHISPER / "whisper-kurmanji/q5_1.bin", "tr"),
]

report = []
for name, texts, targets, model, language in tests:
    edits = units = 0
    for n, text in enumerate(texts):
        wav = speak(text, out / f"{name.split()[0].lower()}-{n}.wav")
        heard = transcribe(model, language, wav)
        target = (targets or texts)[n]
        e, u = cer(target, heard)
        edits, units = edits + e, units + u
        report.append(dict(test=name, spoken=text, target=target, heard=heard, cer=round(e / max(u, 1), 3)))
        print(f"{name} | {e}/{u} | {text} -> {heard}", flush=True)
    print(f"== {name}: CER {edits / max(units, 1):.1%} over {len(texts)} sentences", flush=True)
    report.append(dict(test=name, total_cer=round(edits / max(units, 1), 3), sentences=len(texts)))
(out / "roundtrip.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
