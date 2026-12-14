#!/usr/bin/env python3
"""Decode the 20 FLEURS Sorani dev clips with the converted ONNX files, in 320 ms
streaming chunks with greedy search (the same loop sherpa-onnx runs), and write
results JSON for evals/asr/score.py.

Usage: local/venv/bin/python -I mac_check.py local/onnx {fp32|int8} out.json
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


def main(model_dir, kind, out):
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
        dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
        t0, done = time.perf_counter(), 0
        while fb.num_frames_ready - done >= T:
            x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
            outs = enc.run(None, {"x": x, **states})
            states = {k: v for k, v in zip(states, outs[1:])}
            done += shift
            for frame in outs[0][0]:
                tok = int(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0].argmax())
                if tok != 0:
                    hyp.append(tok)
                    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
        text = "".join(tokens[str(t)] for t in hyp[ctx:]).replace("▁", " ").strip()
        secs = time.perf_counter() - t0
        results.append({"id": clip["id"], "file": clip["file"], "reference": clip["reference"],
                        "prediction": text, "seconds": round(secs, 3), "rtf": round(secs / (len(audio) / 16000), 3)})
        print(f"{clip['file']}  rtf {results[-1]['rtf']}\n  ref: {clip['reference']}\n  hyp: {text}")
    Path(out).write_text(json.dumps({"model": f"Amin-khattab/sorani-zipformer2-streaming@020d828 ONNX {kind}",
                                     "device": "M1 Mac, CPU, 2 threads", "clips": results},
                                    ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:4])
