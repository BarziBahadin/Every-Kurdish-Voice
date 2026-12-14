"""Round-trip check of every Sorani reply phrase: Vekol speaks it, the live Sorani model
(the app's own recogniser, INT8, greedy, 320 ms chunks) types it back.

A phrase PASSES when its character error rate, spaces ignored, averaged over 3 takes
(the voice varies a little each time), is at most 15%, AND its key words (a reminder's hour,
a phone number's digits, a date's day and month) are heard in at least 2 of the 3 takes (more takes: optional 4th argument).

Usage, from the repo root:
  xcrun swiftc ios/EveryKurdishVoice/SpokenText.swift ios/EveryKurdishVoice/KurdishText.swift .scratch/tts/tests/phrases/main.swift -o <tmp>/phrases
  <tmp>/phrases > <tmp>/phrases.jsonl
  .scratch/live-sorani/local/venv/bin/python -I .scratch/tts/phrase_check.py <vekol dir> <tmp>/phrases.jsonl <out.json>
"""
import json
import re
import subprocess
import sys
import tempfile
import unicodedata
from pathlib import Path

import numpy as np
import onnxruntime
import soundfile

ROOT = Path.cwd()
sys.path.insert(0, str(ROOT / ".scratch/live-sorani"))
import kaldi_native_fbank as knf  # noqa: E402
from mac_check import fbank_opts, session  # noqa: E402

PASS, SPEED = 0.15, 0.9
TAKES = int(sys.argv[4]) if len(sys.argv) > 4 else 3
vekol, phrases, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
config = json.loads((vekol / "model.onnx.json").read_text(encoding="utf-8"))
ids = config["phoneme_id_map"]
voice = onnxruntime.InferenceSession(str(vekol / "model.onnx"))
asr = ROOT / ".scratch/live-sorani/local/onnx"
enc, dec, joi = (session(asr / f"{n}.int8.onnx") for n in ("encoder", "decoder", "joiner"))
meta = enc.get_modelmeta().custom_metadata_map
T, shift = int(meta["T"]), int(meta["decode_chunk_len"])
ctx = int(dec.get_modelmeta().custom_metadata_map["context_size"])
tokens = dict(line.rsplit(" ", 1)[::-1] for line in (asr / "tokens.txt").read_text().splitlines())


def speak(text):
    """The voice text is already decomposed and cleaned by SpokenText.normalised."""
    sequence = ids["^"] + ids["_"]
    for c in text:
        if c in ids:
            sequence += ids[c] + ids["_"]
    sequence += ids["$"]
    audio = voice.run(None, {"input": np.array([sequence], dtype=np.int64),
                             "input_lengths": np.array([len(sequence)], dtype=np.int64),
                             "scales": np.array([0.667, 1 / SPEED, 0.8], dtype=np.float32),
                             "sid": np.array([0], dtype=np.int64)})[0].squeeze()
    with tempfile.TemporaryDirectory() as tmp:
        a, b = Path(tmp) / "a.wav", Path(tmp) / "b.wav"
        soundfile.write(a, audio, config["audio"]["sample_rate"])
        subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(a), str(b)], check=True)
        return soundfile.read(b, dtype="float32")[0]


def hear(audio):
    fb = knf.OnlineFbank(fbank_opts())
    fb.accept_waveform(16000, audio.tolist())
    fb.accept_waveform(16000, [0.0] * 8000)
    fb.input_finished()
    states = {i.name: np.zeros([s if isinstance(s, int) else 1 for s in i.shape],
                               dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
    hyp = [0] * ctx
    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
    done = 0
    while fb.num_frames_ready - done >= T:
        x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
        outs = enc.run(None, {"x": x, **states})
        states = dict(zip(states, outs[1:]))
        done += shift
        for frame in outs[0][0]:
            tok = int(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0].argmax())
            if tok != 0:
                hyp.append(tok)
                dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
    return "".join(tokens[str(t)] for t in hyp[ctx:]).replace("▁", " ").strip()


def letters(text):
    text = unicodedata.normalize("NFC", text).replace("ي", "ی").replace("ك", "ک")
    return re.sub(r"[^\w]", "", text)


def cer(reference, hypothesis):
    a, b = letters(reference), letters(hypothesis)
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        previous, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            previous, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, previous + (x != y))
    return row[-1] / max(len(a), 1)


results = []
for line in phrases.read_text(encoding="utf-8").splitlines():
    p = json.loads(line)
    takes = [hear(speak(p["voice"])) for _ in range(TAKES)]
    score = sum(cer(p["heard"], t) for t in takes) / TAKES
    def found(key, take):  # "a|b": either spelling counts
        return any(letters(k) in letters(take) for k in key.split("|"))
    missing = sorted({k for k in p["keys"] if sum(found(k, t) for t in takes) * 3 < 2 * TAKES})
    ok = score <= PASS and not missing
    results.append({"id": p["id"], "heard": p["heard"], "takes": takes, "cer": round(score, 3),
                    "missing_keys": missing, "pass": ok})
    print(f"{'PASS' if ok else 'FAIL'} {score:5.1%}  {p['id']}: {p['heard']}" + (f"  MISSING {missing}" if missing else "")
          + "".join(f"\n             -> {t}" for t in takes), flush=True)
passed = sum(r["pass"] for r in results)
print(f"== {passed}/{len(results)} phrases pass")
out.write_text(json.dumps({"pass_rule": f"CER (no spaces) <= {PASS:.0%}, mean of {TAKES} takes; key words in 2 of {TAKES} takes", "passed": passed,
                           "total": len(results), "phrases": results}, ensure_ascii=False, indent=1), encoding="utf-8")
