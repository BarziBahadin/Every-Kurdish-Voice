#!/usr/bin/env python3
"""Decode the 20 FLEURS Sorani dev clips with the converted ONNX files, in 320 ms
streaming chunks with greedy search (the same loop sherpa-onnx runs), and write
results JSON for evals/asr/score.py.

Usage: local/venv/bin/python -I mac_check.py local/onnx {fp32|int8} out.json [beam]
beam > 1 uses modified beam search (at most one symbol per frame), as sherpa-onnx's
modified_beam_search does.
"""
import json
import sys
import time
from pathlib import Path

import kaldi_native_fbank as knf
import numpy as np
import onnxruntime as ort
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
CLIPS = ROOT / "omniasr-evaluation" / "local" / "sorani-dev"
REFS = json.loads((ROOT / "omniasr-evaluation" / "sorani-dev.json").read_text())


def fbank_opts():
    o = knf.FbankOptions()
    o.frame_opts.samp_freq = 16000
    o.frame_opts.dither = 0
    o.frame_opts.snip_edges = False
    o.mel_opts.num_bins = 80
    o.mel_opts.high_freq = -400
    return o


def session(path):
    so = ort.SessionOptions(); so.intra_op_num_threads = 2
    return ort.InferenceSession(str(path), so, providers=["CPUExecutionProvider"])


def log_softmax(x):
    x = x - x.max(-1, keepdims=True)
    return x - np.log(np.exp(x).sum(-1, keepdims=True))


def beam_step(frame, hyps, dec, joi, ctx, beam):
    """hyps: list of (tokens, logp). One encoder frame of modified beam search."""
    ys = np.array([h[0][-ctx:] for h in hyps], dtype=np.int64)
    dout = dec.run(None, {"y": ys})[0]
    enc = np.repeat(frame[None], len(hyps), 0)
    lp = log_softmax(joi.run(None, {"encoder_out": enc, "decoder_out": dout})[0])
    total = lp + np.array([h[1] for h in hyps])[:, None]
    flat = total.ravel()
    best = np.argpartition(-flat, beam)[:beam] if flat.size > beam else np.arange(flat.size)
    merged = {}
    for k in best:
        i, tok = divmod(int(k), lp.shape[1])
        toks = hyps[i][0] if tok == 0 else hyps[i][0] + [tok]
        key = tuple(toks)
        merged[key] = np.logaddexp(merged[key], flat[k]) if key in merged else flat[k]
    return [(list(k), v) for k, v in merged.items()]


def main(model_dir, kind, out, beam="1"):
    beam = int(beam)
    d = Path(model_dir)
    sfx = ".int8.onnx" if kind == "int8" else ".onnx"
    enc, dec, joi = (session(d / f"{n}{sfx}") for n in ("encoder", "decoder", "joiner"))
    meta = enc.get_modelmeta().custom_metadata_map
    T, shift = int(meta["T"]), int(meta["decode_chunk_len"])
    tokens = dict(line.rsplit(" ", 1)[::-1] for line in (d / "tokens.txt").read_text().splitlines())
    ctx = int(dec.get_modelmeta().custom_metadata_map["context_size"])
    results = []
    for clip in REFS["clips"] if "clips" in REFS else REFS["results"]:
        audio, sr = sf.read(CLIPS / clip["file"], dtype="float32")
        assert sr == 16000
        fb = knf.OnlineFbank(fbank_opts())
        fb.accept_waveform(16000, audio.tolist())
        fb.accept_waveform(16000, [0.0] * 8000)  # 0.5 s tail, as the app does
        fb.input_finished()
        states = {i.name: np.zeros([s if isinstance(s, int) else 1 for s in i.shape],
                                   dtype=np.int64 if "int64" in i.type else np.float32)
                  for i in enc.get_inputs()[1:]}
        hyp = [0] * ctx
        hyps = [(list(hyp), 0.0)]
        dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
        t0, done = time.perf_counter(), 0
        while fb.num_frames_ready - done >= T:
            x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
            outs = enc.run(None, {"x": x, **states})
            states = {k: v for k, v in zip(states, outs[1:])}
            done += shift
            for frame in outs[0][0]:
                if beam > 1:
                    hyps = beam_step(frame, hyps, dec, joi, ctx, beam)
                    continue
                tok = int(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0].argmax())
                if tok != 0:
                    hyp.append(tok)
                    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
        if beam > 1:
            hyp = max(hyps, key=lambda h: h[1])[0]
        text = "".join(tokens[str(t)] for t in hyp[ctx:]).replace("▁", " ").strip()
        secs = time.perf_counter() - t0
        results.append({"id": clip["id"], "file": clip["file"], "reference": clip["reference"],
                        "prediction": text, "seconds": round(secs, 3), "rtf": round(secs / (len(audio) / 16000), 3)})
        print(f"{clip['file']}  rtf {results[-1]['rtf']}\n  ref: {clip['reference']}\n  hyp: {text}")
    Path(out).write_text(json.dumps({"model": f"Amin-khattab/sorani-zipformer2-streaming@020d828 ONNX {kind}, beam {beam}",
                                     "device": "M1 Mac, CPU, 2 threads", "clips": results},
                                    ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:5])
