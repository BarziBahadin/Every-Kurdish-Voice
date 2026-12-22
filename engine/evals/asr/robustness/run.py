# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Robustness test: score the live Sorani model (INT8, greedy, 320 ms chunks, as in the app)
on 50 FLEURS ckb test clips, clean and degraded. One process, one thread.

Usage, from the main checkout's root (needs .scratch/live-sorani and .scratch/test-audio):
  .scratch/live-sorani/local/venv/bin/python -I <this file> <out dir>
"""
import csv
import json
import sys
import time
from pathlib import Path

import kaldi_native_fbank as knf
import numpy as np
import onnxruntime as ort
import soundfile as sf

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent))
import degrade  # noqa: E402
from score import normalize, score  # noqa: E402

ROOT = Path.cwd()
AUDIO = ROOT / ".scratch/test-audio/fleurs-ckb/extracted/test"
TSV = ROOT / ".scratch/test-audio/fleurs-ckb/test.tsv"
MODEL = ROOT / ".scratch/live-sorani/local/onnx"
SR = 16000
VERSIONS = {
    "clean": lambda x, i: x,
    "street noise 10 dB": lambda x, i: degrade.add_noise(x, degrade.street_noise(len(x), SR, i), 10),
    "street noise 5 dB": lambda x, i: degrade.add_noise(x, degrade.street_noise(len(x), SR, i), 5),
    "phone line (8 kHz)": lambda x, i: degrade.phone_band(x, SR),
    "phone line + noise 10 dB": lambda x, i: degrade.phone_band(VERSIONS["street noise 10 dB"](x, i), SR),
    "phone line + noise 5 dB": lambda x, i: degrade.phone_band(VERSIONS["street noise 5 dB"](x, i), SR),
}


def session(name):
    options = ort.SessionOptions()
    options.intra_op_num_threads = 1
    options.inter_op_num_threads = 1
    return ort.InferenceSession(str(MODEL / f"{name}.int8.onnx"), options, providers=["CPUExecutionProvider"])


enc, dec, joi = session("encoder"), session("decoder"), session("joiner")
meta = enc.get_modelmeta().custom_metadata_map
T, SHIFT = int(meta["T"]), int(meta["decode_chunk_len"])
CTX = int(dec.get_modelmeta().custom_metadata_map["context_size"])
TOKENS = dict(line.rsplit(" ", 1)[::-1] for line in (MODEL / "tokens.txt").read_text().splitlines())


def recognise(audio):
    options = knf.FbankOptions()
    options.frame_opts.samp_freq, options.frame_opts.dither, options.frame_opts.snip_edges = SR, 0, False
    options.mel_opts.num_bins, options.mel_opts.high_freq = 80, -400
    fb = knf.OnlineFbank(options)
    fb.accept_waveform(SR, np.clip(audio, -1, 1).tolist())
    fb.accept_waveform(SR, [0.0] * 8000)  # 0.5 s tail, as the app does
    fb.input_finished()
    states = {i.name: np.zeros([s if isinstance(s, int) else 1 for s in i.shape],
                               dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
    hyp = [0] * CTX
    dout = dec.run(None, {"y": np.array([hyp[-CTX:]], dtype=np.int64)})[0]
    done = 0
    while fb.num_frames_ready - done >= T:
        x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
        outs = enc.run(None, {"x": x, **states})
        states = dict(zip(states, outs[1:]))
        done += SHIFT
        for frame in outs[0][0]:
            token = int(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0].argmax())
            if token != 0:
                hyp.append(token)
                dout = dec.run(None, {"y": np.array([hyp[-CTX:]], dtype=np.int64)})[0]
    return "".join(TOKENS[str(t)] for t in hyp[CTX:]).replace("▁", " ").strip()


def main(out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    rows = [(r[0], r[1], r[2]) for r in csv.reader(TSV.open(encoding="utf-8"), delimiter="\t", quoting=csv.QUOTE_NONE)]
    clips = degrade.pick_clips(rows, 50)
    summary = []
    for name, make in VERSIONS.items():
        results, start = [], time.perf_counter()
        for i, (sentence, file, reference) in enumerate(clips):
            audio, sr = sf.read(AUDIO / file, dtype="float32")
            assert sr == SR, file
            results.append({"id": sentence, "file": file, "reference": reference, "prediction": recognise(make(audio, i))})
        pairs = [(normalize(c["reference"]), normalize(c["prediction"])) for c in results]
        cer, wer = score(pairs), score([(r.split(), h.split()) for r, h in pairs])
        summary.append({"version": name, "cer": cer["rate"], "wer": wer["rate"], "seconds": round(time.perf_counter() - start)})
        (out / f"{name.replace(' ', '-').replace('(', '').replace(')', '').replace('+', 'plus')}.json").write_text(
            json.dumps({"model": "Amin-khattab/sorani-zipformer2-streaming@020d828 ONNX int8, greedy",
                        "set": "FLEURS ckb_iq test, first clip of each of the first 50 sentences",
                        "version": name, "clips": results}, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"{name}: CER {cer['rate']:.2%}  WER {wer['rate']:.2%}  ({summary[-1]['seconds']} s)", flush=True)
    (out / "summary.json").write_text(json.dumps(summary, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main(sys.argv[1])
