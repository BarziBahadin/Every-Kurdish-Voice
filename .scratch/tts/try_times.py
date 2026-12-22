import json, re, subprocess, sys, unicodedata
from pathlib import Path
import numpy as np, onnxruntime, soundfile
V = Path("/private/tmp/claude-501/s/272217305123/scratchpad/x/vekol-src")
W = Path(__file__).resolve().parents[1] / "offline-whisper/local"
O = Path("/private/tmp/claude-501/s/272217305123/scratchpad/times")
cfg = json.loads((V / "model.onnx.json").read_text()); ids = cfg["phoneme_id_map"]
sess = onnxruntime.InferenceSession(str(V / "model.onnx"))
def speak(text, path, ls):
    seq = ids["^"] + ids["_"]
    for c in unicodedata.normalize("NFD", text):
        if c in ids: seq += ids[c] + ids["_"]
    seq += ids["$"]
    a = sess.run(None, {"input": np.array([seq], dtype=np.int64), "input_lengths": np.array([len(seq)], dtype=np.int64),
        "scales": np.array([0.667, ls, 0.8], dtype=np.float32), "sid": np.array([0], dtype=np.int64)})[0].squeeze()
    soundfile.write(path, a, 22050)
    w = str(path) + ".16k.wav"
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(path), w], check=True)
    return subprocess.run([str(W / "build/bin/whisper-cli"), "-m", str(W / "whisper-base-ckb/q5_1.bin"), "-t", "4", "-bs", "1", "-bo", "1",
        "-nt", "-np", "-l", "auto", "-f", w], capture_output=True, text=True, errors="replace").stdout.strip()
def clean(t): return re.sub(r"[^\w]", "", unicodedata.normalize("NFC", t))  # ignore spaces: recogniser spacing is noisy
def cer(a, b):
    a, b = clean(a), clean(b); row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        p, row[0] = row[0], i
        for j, y in enumerate(b, 1): p, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, p + (x != y))
    return row[-1], len(a)
variants = json.loads(sys.argv[1])
for ls in (1.0, 1.15):
    for name, texts in variants.items():
        e = u = 0
        for n, t in enumerate(texts):
            h = speak(t, O / f"{name}-{n}-{ls}.wav", ls); de, du = cer(t, h); e += de; u += du
            if ls == 1.0 and n < 2: print(f"  {name}: {t} -> {h}")
        print(f"{name} speed={ls}: CER {e/u:.1%}", flush=True)
