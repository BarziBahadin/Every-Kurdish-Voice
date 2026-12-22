#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Mac stand-in for the app's --latency-bench: the same INT8 Sorani Zipformer, fed in real time
in 10 ms blocks, decoded in the same chunks with greedy search (the loop of
.scratch/live-sorani/mac_check.py), via ONNX Runtime instead of sherpa-onnx (no Mac build).
Writes raw timings (monotonic ns) as JSON; report.swift turns them into metrics with LatencyBench.swift.

Usage: <venv>/bin/python -I mac_bench.py <onnx dir> <clips dir> <threads> <out.json>
"""
import json, resource, sys, time
from pathlib import Path
import kaldi_native_fbank as knf
import numpy as np
import onnxruntime as ort
import soundfile as sf

model, clips, threads, out = Path(sys.argv[1]), Path(sys.argv[2]), int(sys.argv[3]), Path(sys.argv[4])
names = [l.split("\t")[0] for l in Path(__file__).with_name("clips.tsv").read_text(encoding="utf-8").splitlines()[1:]]


def session(name):
    so = ort.SessionOptions(); so.intra_op_num_threads = threads; so.inter_op_num_threads = 1
    return ort.InferenceSession(str(model / name), so, providers=["CPUExecutionProvider"])


enc, dec, joi = (session(f"{n}.int8.onnx") for n in ("encoder", "decoder", "joiner"))
meta = enc.get_modelmeta().custom_metadata_map
T, shift = int(meta["T"]), int(meta["decode_chunk_len"])
ctx = int(dec.get_modelmeta().custom_metadata_map["context_size"])
tokens = dict(l.rsplit(" ", 1)[::-1] for l in (model / "tokens.txt").read_text().splitlines())
opts = knf.FbankOptions()
opts.frame_opts.samp_freq = 16000; opts.frame_opts.dither = 0; opts.frame_opts.snip_edges = False
opts.mel_opts.num_bins = 80; opts.mel_opts.high_freq = -400

results = []
for name in names:
    audio, _ = sf.read(clips / name, dtype="float32")
    fb = knf.OnlineFbank(opts)
    states = {i.name: np.zeros([s if isinstance(s, int) else 1 for s in i.shape],
                               dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
    hyp = [0] * ctx
    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
    done, busy, first, chunks = 0, 0, None, []

    def decode():
        global states, dout, done, hyp
        while fb.num_frames_ready - done >= T:
            x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
            outs = enc.run(None, {"x": x, **states})
            states = dict(zip(states, outs[1:]))
            done += shift
            chunks.append(None)  # time filled in below, once this chunk's tokens are decoded
            for frame in outs[0][0]:
                tok = int(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0].argmax())
                if tok:
                    hyp.append(tok)
                    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]

    start = time.monotonic_ns()
    for offset in range(0, len(audio), 160):
        end = min(offset + 160, len(audio))
        due = start + end * 62_500
        now = time.monotonic_ns()
        if due > now: time.sleep((due - now) / 1e9)
        t = time.monotonic_ns()
        fb.accept_waveform(16000, audio[offset:end].tolist())
        decode()
        chunks = [c if c is not None else time.monotonic_ns() for c in chunks]
        busy += time.monotonic_ns() - t
        if first is None and len(hyp) > ctx: first = time.monotonic_ns()
    input_end = time.monotonic_ns()
    fb.accept_waveform(16000, [0.0] * 8000)  # the app's 0.5 s tail
    fb.input_finished()
    decode()
    final = time.monotonic_ns()
    chunks = [c if c is not None else final for c in chunks]  # chunks decoded while finishing
    busy += final - input_end
    text = "".join(tokens[str(t)] for t in hyp[ctx:]).replace("▁", " ").strip()
    results.append({"file": name, "feedStartNs": start, "firstTextNs": first, "inputEndNs": input_end,
                    "finalNs": final, "busyNs": busy, "chunkNs": chunks, "peakBytes": resource.getrusage(resource.RUSAGE_SELF).ru_maxrss,
                    "text": text})
    print(name, "first", None if first is None else (first - start) // 1_000_000, "ms from feed start", flush=True)
out.write_text(json.dumps({"device": f"M1 Mac (8 GB), ONNX Runtime CPU, {threads} thread(s)", "threads": threads,
                           "clips": results}, ensure_ascii=False, indent=1))
