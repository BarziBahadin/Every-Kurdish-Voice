#!/usr/bin/env python3
"""Does the live Sorani model hear «برادەر», and what does always-on listening cost on the Mac?

1. Synthesizes Sorani sentences with the Vekol voice (both speakers), resamples to 16 kHz.
2. Streams them through the live Sorani model (INT8, 320 ms chunks, greedy), as the app does,
   and runs the same wake-word check as WakeWord.swift on every partial text.
3. Runs the check over the 20 FLEURS predictions (no «برادەر» in them) to count false wakes.
4. Times CPU per second of audio: model always on, versus an energy gate that skips quiet audio.

Usage: venv/bin/python -I wake_check.py <live onnx dir> <vekol dir> <fleurs clips dir> <out.json>
"""
import json, sys, time, unicodedata
from pathlib import Path
import numpy as np, onnxruntime as ort, soundfile as sf

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "live-sorani"))
import mac_check as mc  # noqa: E402  (same fbank and sessions as the accuracy check)
import kaldi_native_fbank as knf  # noqa: E402

WAKE = ["برادەر", "برادەرە"]

def normalize(t):
    for a, b in {"ي": "ی", "ى": "ی", "ك": "ک", "ة": "ە", "‌": "", "‍": ""}.items():
        t = t.replace(a, b)
    return t

def dist(a, b):
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        prev, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            prev, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, prev + (x != y))
    return row[-1]

def wake(text, final=False):
    """Index of the first word after the wake word, or None. Mirrors WakeWord.swift.
    Live text can show «برادەر» before «ەکەم» ("my friend") arrives, so a wake word that is
    still the last word only counts once the utterance is final."""
    words = [w.strip(".,!?،؟") for w in normalize(text).split()]
    for i, w in enumerate(words):
        nxt = words[i + 1] if i + 1 < len(words) else ""
        hit = None
        if (w in WAKE) if w.startswith(WAKE[0]) else (len(w) >= 5 and min(dist(w, k) for k in WAKE) <= 1):
            hit = i + 1
        elif len(w + nxt) >= 5 and nxt and min(dist(w + nxt, k) for k in WAKE) <= 1:  # «برا دەر»
            hit = i + 2
        elif w.startswith(WAKE[0]) and len(w) - len(WAKE[0]) >= 3 and w[len(WAKE[0])] not in "ەیمتاێ":
            return i  # «برادەربیرم»: glued to the next word, which is not an ending like «ەکەم»
        if hit is not None and (hit < len(words) or final):
            return hit
    return None

SENTENCES = [
    "برادەر، پەیوەندی بە دایکم بکە.",
    "برادەر، کاتژمێر چەندە؟",
    "برادەر، بیرم بخەرەوە سەعات پێنج دەرمانەکەم بخۆم.",
    "ئەمڕۆ هەوا زۆر خۆشە و دەچینە بازاڕ.",            # no wake word
    "برادەرەکەم دوێنێ هاتە ماڵمان.",                  # "my friend": must not wake
]

def synth(sess, text, sid):
    ids = {l.rsplit(" ", 1)[0] if not l.startswith("  ") else " ": int(l.rsplit(" ", 1)[1])
           for l in (Path(sys.argv[2]) / "tokens.txt").read_text().splitlines() if l.strip()}
    seq = [1]
    for ch in unicodedata.normalize("NFD", text):  # Vekol was trained on decomposed ئ
        if ch in ids:
            seq += [ids[ch], 0]
    seq += [2]
    wav = sess.run(None, {"input": np.array([seq], np.int64), "input_lengths": np.array([len(seq)], np.int64),
                          "scales": np.array([0.667, 1.0, 0.8], np.float32), "sid": np.array([sid], np.int64)})[0]
    wav = wav.reshape(-1).astype(np.float32)
    x16 = np.arange(0, len(wav) / 22050, 1 / 16000)
    audio = np.interp(x16, np.arange(len(wav)) / 22050, wav).astype(np.float32)
    return np.concatenate([np.zeros(8000, np.float32), audio, np.zeros(16000, np.float32)])

def stream(models, audio):
    """Decode in 10 ms feeds like the app. Returns final text, partial texts with time, CPU seconds."""
    enc, dec, joi, T, shift, tokens, ctx = models
    fb = knf.OnlineFbank(mc.fbank_opts())
    states = {i.name: np.zeros([s if isinstance(s, int) else 1 for s in i.shape],
                               dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
    hyp = [0] * ctx
    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], np.int64)})[0]
    done, partials, cpu = 0, [], 0.0
    for start in range(0, len(audio), 160):
        t0 = time.process_time()
        fb.accept_waveform(16000, audio[start:start + 160].tolist())
        while fb.num_frames_ready - done >= T:
            x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
            outs = enc.run(None, {"x": x, **states})
            states = dict(zip(states, outs[1:]))
            done += shift
            for frame in outs[0][0]:
                tok = int(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0].argmax())
                if tok:
                    hyp.append(tok)
                    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], np.int64)})[0]
            text = "".join(tokens[str(t)] for t in hyp[ctx:]).replace("▁", " ").strip()
            partials.append((round((start + 160) / 16000, 2), text))
        cpu += time.process_time() - t0
    return (partials[-1][1] if partials else ""), partials, cpu

def gate_cost(audio):
    """CPU for a 10 ms RMS energy gate: the only work done while nobody speaks."""
    t0 = time.process_time()
    frames = audio[: len(audio) // 160 * 160].reshape(-1, 160)
    for f in frames:
        _ = float(np.sqrt(np.mean(f * f))) > 0.01
    return time.process_time() - t0

def main(onnx_dir, vekol_dir, clips_dir, out):
    d = Path(onnx_dir)
    enc, dec, joi = (mc.session(d / f"{n}.int8.onnx") for n in ("encoder", "decoder", "joiner"))
    meta = enc.get_modelmeta().custom_metadata_map
    tokens = dict(l.rsplit(" ", 1)[::-1] for l in (d / "tokens.txt").read_text().splitlines())
    models = (enc, dec, joi, int(meta["T"]), int(meta["decode_chunk_len"]), tokens,
              int(dec.get_modelmeta().custom_metadata_map["context_size"]))
    tts = ort.InferenceSession(str(Path(vekol_dir) / "model.onnx"))
    report = {"synthetic": [], "fleurs_false_wakes": [], "cost": {}}
    for text in SENTENCES:
        for sid in (0, 1):
            audio = synth(tts, text, sid)
            final, partials, cpu = stream(models, audio)
            first = next(((t, p) for t, p in partials if wake(p) is not None), None) or \
                (wake(final, final=True) is not None and (partials[-1][0], final) or None)
            report["synthetic"].append({"said": text, "voice": sid, "heard": final,
                                        "wake": first is not None, "wake_at_s": first[0] if first else None,
                                        "audio_s": round(len(audio) / 16000, 2), "cpu_s": round(cpu, 3)})
            print(sid, "said:", text, "\n   heard:", final, "\n   wake:", first[0] if first else None)
    # False wakes on real Sorani speech (FLEURS dev predictions from the same model).
    preds = json.loads((HERE.parent / "live-sorani" / "mac-int8.json").read_text())["clips"]
    report["fleurs_false_wakes"] = [c["prediction"] for c in preds if wake(c["prediction"], final=True) is not None]
    # Cost: one FLEURS clip with 10 s of silence around it, decoded always-on vs gated.
    clip, _ = sf.read(Path(clips_dir) / preds[0]["file"], dtype="float32")
    quiet = np.zeros(160000, np.float32)
    audio = np.concatenate([quiet, clip, quiet])
    _, _, always = stream(models, audio)
    _, _, speech_only = stream(models, clip)
    gate = gate_cost(audio)
    secs = len(audio) / 16000
    report["cost"] = {"audio_s": round(secs, 1), "speech_s": round(len(clip) / 16000, 1),
                      "always_on_cpu_s": round(always, 2), "always_on_rtf": round(always / secs, 3),
                      "gated_cpu_s": round(speech_only + gate, 2), "gated_rtf": round((speech_only + gate) / secs, 3),
                      "gate_only_rtf": round(gate / secs, 5), "device": "M1 Mac, CPU, 2 threads, Python"}
    print(json.dumps(report["cost"], indent=1), "\nfalse wakes on FLEURS:", len(report["fleurs_false_wakes"]))
    Path(out).write_text(json.dumps(report, ensure_ascii=False, indent=1))

if __name__ == "__main__":
    main(*sys.argv[1:5])
