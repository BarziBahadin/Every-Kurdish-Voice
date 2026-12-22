#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Deterministic first-word diagnosis for the live Sorani streaming model (Mac, no pacing).

For each clip, feeds audio in 10 ms blocks exactly like mac_bench.py and records, in AUDIO time
(ms of input consumed), when the first non-blank token is decoded. firstWord = that audio time
minus the speech onset (the app's RMS>220 gate). Real-time latency on a device is this plus the
compute time of the chunk (~10-30 ms), so the audio-time number is the floor the model sets.

Usage: python -I fw.py <model dir> <clips dir> <clips.tsv> <out.json> [--blank-penalty X] [--prime-ms N]
"""
import argparse, json, sys, time
from pathlib import Path
import kaldi_native_fbank as knf
import numpy as np
import onnxruntime as ort
import soundfile as sf

ap = argparse.ArgumentParser()
ap.add_argument("model"); ap.add_argument("clips"); ap.add_argument("tsv"); ap.add_argument("out")
ap.add_argument("--blank-penalty", type=float, default=0.0)
ap.add_argument("--prime-ms", type=int, default=0, help="zeros fed before the clip (stream started early)")
ap.add_argument("--limit", type=int, default=0)
ap.add_argument("--threads", type=int, default=2)
a = ap.parse_args()
model = Path(a.model)
rows = [l.split("\t") for l in Path(a.tsv).read_text(encoding="utf-8").splitlines()[1:] if l.strip()]
if a.limit: rows = rows[: a.limit]


def find(stem):
    m = sorted(model.glob(f"{stem}*.int8.onnx"))
    return str(m[0])


def session(path):
    so = ort.SessionOptions(); so.intra_op_num_threads = a.threads; so.inter_op_num_threads = 1
    return ort.InferenceSession(path, so, providers=["CPUExecutionProvider"])


enc, dec, joi = (session(find(n)) for n in ("encoder", "decoder", "joiner"))
meta = enc.get_modelmeta().custom_metadata_map
T, shift = int(meta["T"]), int(meta["decode_chunk_len"])
ctx = int(dec.get_modelmeta().custom_metadata_map["context_size"])
tokens = dict(l.rsplit(" ", 1)[::-1] for l in (model / "tokens.txt").read_text().splitlines())
opts = knf.FbankOptions()
opts.frame_opts.samp_freq = 16000; opts.frame_opts.dither = 0; opts.frame_opts.snip_edges = False
opts.mel_opts.num_bins = 80; opts.mel_opts.high_freq = -400


def onset(audio):
    s = audio * 32768.0
    for i in range(0, len(s) - 160 + 1, 160):
        if np.sqrt(np.mean(s[i:i + 160] ** 2)) > 220: return i
    return None


results = []
for row in rows:
    name = row[0]; ref = row[3] if len(row) > 3 else ""
    audio, sr = sf.read(Path(a.clips) / name, dtype="float32")
    assert sr == 16000
    prime = np.zeros(a.prime_ms * 16, dtype=np.float32)
    full = np.concatenate([prime, audio])
    on = onset(audio)
    fb = knf.OnlineFbank(opts)
    states = {i.name: np.zeros([s if isinstance(s, int) else 1 for s in i.shape],
                               dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
    hyp = [0] * ctx
    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
    done = 0; chunks = []; first = None; enc_ms = []

    def decode(fed):
        global states, dout, done, hyp, first
        while fb.num_frames_ready - done >= T:
            x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
            t0 = time.perf_counter()
            outs = enc.run(None, {"x": x, **states})
            states = dict(zip(states, outs[1:])); done += shift
            emitted = []
            for fi, frame in enumerate(outs[0][0]):
                logits = joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0][0]
                if a.blank_penalty: logits = logits.copy(); logits[0] -= a.blank_penalty
                tok = int(logits.argmax())
                if tok:
                    hyp.append(tok); emitted.append((fi, tokens[str(tok)]))
                    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
            enc_ms.append((time.perf_counter() - t0) * 1000)
            at = fed / 16 - a.prime_ms  # ms of clip audio consumed when this chunk could run
            chunks.append({"atMs": round(at, 1), "frames": len(outs[0][0]), "emitted": emitted})
            if first is None and len(hyp) > ctx: first = at

    for off in range(0, len(full), 160):
        end = min(off + 160, len(full))
        fb.accept_waveform(16000, full[off:end].tolist())
        decode(end)
    fb.accept_waveform(16000, [0.0] * 8000); fb.input_finished(); decode(len(full) + 8000)
    text = "".join(tokens[str(t)] for t in hyp[ctx:]).replace("▁", " ").strip()
    onms = None if on is None else on / 16
    fw = None if first is None or onms is None else round(first - onms + np.median(enc_ms))
    results.append({"file": name, "onsetMs": onms, "firstAudioMs": first, "firstWordMs": fw,
                    "chunkMs": round(float(np.median(enc_ms)), 1), "text": text, "ref": ref,
                    "chunks": chunks[:20]})
    print(f"{name} onset {onms} first {first} fw {fw} | {text[:40]}", flush=True)

fws = [r["firstWordMs"] for r in results if r["firstWordMs"] is not None]
s = sorted(fws)
summary = {"median": s[len(s) // 2] if len(s) % 2 else (s[len(s)//2-1] + s[len(s)//2]) / 2,
           "p95": s[min(len(s) - 1, int(round(0.95 * (len(s) - 1))))], "max": s[-1], "n": len(s), "none": len(results) - len(s)}
print("SUMMARY", json.dumps(summary))
Path(a.out).write_text(json.dumps({"args": vars(a), "summary": summary, "clips": results}, ensure_ascii=False, indent=1))
