#!/usr/bin/env python3
"""Fine-tune the live Sorani model (Amin-khattab/sorani-zipformer2-streaming @ 020d828)
on FLEURS ckb_iq train, then export encoder/decoder/joiner.onnx + tokens.txt for the app.

Built for one free Kaggle GPU session (T4 or P100, 12 h, ~20 GB disk). No k2: the
transducer loss is plain PyTorch. Everything is downloaded inside Kaggle, at pinned
revisions with SHA-256 checks.

  python ekv_finetune.py                 # Kaggle: download, baseline, train, pick, export
  python ekv_finetune.py --smoke ...     # Mac CPU check on local files, a few steps

Resumable: a checkpoint is written every 30 min and after every epoch to
<work>/ckpt.pt. Rerun the same command to continue.
"""
import argparse
import copy
import csv
import hashlib
import json
import math
import random
import shutil
import sys
import tarfile
import time
import unicodedata
import urllib.request
from pathlib import Path

import numpy as np

ICEFALL = "https://raw.githubusercontent.com/k2-fsa/icefall/3f848bb6d0acc970c9b294a30ca0a04a7c9c78d1/egs/librispeech/ASR"
ICEFALL_FILES = {"zipformer.py": "zipformer", "scaling.py": "zipformer", "subsampling.py": "zipformer",
                 "decoder.py": "zipformer", "joiner.py": "zipformer", "scaling_converter.py": "zipformer",
                 "encoder_interface.py": "transducer_stateless"}
MODEL = "https://huggingface.co/Amin-khattab/sorani-zipformer2-streaming/resolve/020d828b902b324af758747154b0fc84a581ca2a"
MODEL_FILES = {"model.pt": "c3f06a8b855c39d25f2484e4c820c67831ffdf6c7e258949224e64129722aa3d",
               "bpe.model": "dece9c8486c7b0fe229f083a689c2e4b7670f900561eb925d96a88b98b4d633c",
               "tokens.txt": "b3b662dbe1dc7ffced7971b5c7fd8ca6d1f3049df1fbe6ed8833610b4f7cdfe0"}
FLEURS = "https://huggingface.co/datasets/google/fleurs/resolve/70bb2e84b976b7e960aa89f1c648e09c59f894dd/data/ckb_iq"
FLEURS_AUDIO = {"train": "60a8dc4e6988684cf7e34b9b8fc4f708601fea8ca031308d91699b47f9950a03",
                "dev": "8de33e65ae9b312e8fdef7ac2d2c2264af98707e7231f1c8623c9b48db77b89b",
                "test": "d50774dd1cb81bbbf366d1cfc53d703c64711daaaeeaf138bdf616f688f4a71f"}
# The project's 20-clip Sorani benchmark (FLEURS dev), for comparison with earlier numbers.
DEV20 = {"10037088208308542843.wav", "10049193449524811295.wav", "1006257020025016188.wav",
         "10085290006127436183.wav", "10115893706155520802.wav", "10125128839187938498.wav",
         "10165862780633339738.wav", "10180290925808316196.wav", "10232254025180866330.wav",
         "10279386839598218883.wav", "10376614085066511744.wav", "10390181302185271050.wav",
         "10425939101716113131.wav", "10450536555716330640.wav", "10465916883616513627.wav",
         "10597422955130323492.wav", "10708002182179586505.wav", "10770431064633698069.wav",
         "10808024318094128413.wav", "10874470591371837692.wav"}


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


# ---------------------------------------------------------------- downloads

def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def fetch(url, dest, digest=None):
    dest = Path(dest)
    if dest.exists() and (digest is None or sha256(dest) == digest):
        return dest
    dest.parent.mkdir(parents=True, exist_ok=True)
    log("download", url)
    tmp = dest.with_suffix(dest.suffix + ".part")
    with urllib.request.urlopen(url) as r, open(tmp, "wb") as f:
        shutil.copyfileobj(r, f, 1 << 20)
    if digest and sha256(tmp) != digest:
        raise SystemExit(f"checksum mismatch for {url}")
    tmp.rename(dest)
    return dest


STUB_K2 = '''import torch
def _l(x): return torch.logaddexp(torch.zeros_like(x), x - 4.0) - 0.08 * x - 0.035
def _r(x): return torch.logaddexp(torch.zeros_like(x), x - 1.0) - 0.08 * x - 0.313261687
swoosh_l_forward = swoosh_l = _l
swoosh_r_forward = swoosh_r = _r
def swoosh_l_forward_and_deriv(x): return _l(x), torch.sigmoid(x - 4.0) - 0.08
def swoosh_r_forward_and_deriv(x): return _r(x), torch.sigmoid(x - 1.0) - 0.08
'''
STUB_UTILS = '''import torch
def torch_autocast(device_type="cuda", **kwargs):
    return torch.amp.autocast(device_type=device_type, **kwargs)
def make_pad_mask(lengths, max_len=0):
    max_len = max(max_len, int(lengths.max()))
    return torch.arange(max_len, device=lengths.device).expand(lengths.size(0), max_len) >= lengths.unsqueeze(-1)
'''


def setup_code(icefall_dir):
    d = Path(icefall_dir)
    for name, folder in ICEFALL_FILES.items():
        if not (d / name).exists() or (d / name).stat().st_size < 200:  # GitHub serves symlinks as one-line paths
            fetch(f"{ICEFALL}/{folder}/{name}", d / name)
    (d / "k2.py").write_text(STUB_K2)
    (d / "icefall").mkdir(exist_ok=True)
    (d / "icefall" / "__init__.py").write_text("")
    (d / "icefall" / "utils.py").write_text(STUB_UTILS)
    sys.path.insert(0, str(d))


def setup_data(data_dir, splits):
    d = Path(data_dir)
    for split in splits:
        tsv = fetch(f"{FLEURS}/{split}.tsv", d / f"{split}.tsv")
        if not (d / split).is_dir():
            tar = fetch(f"{FLEURS}/audio/{split}.tar.gz", d / f"{split}.tar.gz", FLEURS_AUDIO[split])
            log("extract", tar.name)
            with tarfile.open(tar) as t:
                t.extractall(d)
            tar.unlink()  # keep disk use low
        assert tsv.exists()


# ---------------------------------------------------------------- text

PUNCT_EXTRA = "«»“”„‟\"'"


def score_norm(text):
    """The project's scoring rules (evals/asr/score.py): NFC, no punctuation, single spaces."""
    text = unicodedata.normalize("NFC", text)
    return " ".join("".join(c for c in text if not unicodedata.category(c).startswith("P")).split())


def train_norm(text):
    """Training targets: scoring rules plus Arabic ي/ى/ك to Kurdish ی/ک, as the tokenizer expects."""
    text = text.replace("ي", "ی").replace("ى", "ی").replace("ك", "ک").replace("ـ", "")
    text = "".join(c for c in text if c not in "\u200e\u200f\u202a\u202b\u202c\u202d\u202e\ufeff")  # invisible direction marks
    text = "".join(c for c in text if c not in PUNCT_EXTRA)
    return score_norm(text)


def edit_distance(a, b):
    prev = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        cur = [i]
        for j, y in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x != y)))
        prev = cur
    return prev[-1]


def cer_wer(pairs):
    pairs = [(score_norm(r), score_norm(h)) for r, h in pairs]
    ce = sum(edit_distance(r, h) for r, h in pairs)
    cn = sum(len(r) for r, _ in pairs)
    we = sum(edit_distance(r.split(), h.split()) for r, h in pairs)
    wn = sum(len(r.split()) for r, _ in pairs)
    return ce / max(cn, 1), we / max(wn, 1)


def read_tsv(path):
    """FLEURS TSV: id, file, raw transcription, normalized, words, num_samples, gender."""
    with open(path, newline="", encoding="utf-8") as f:
        return [{"file": r[1], "raw": r[2]} for r in csv.reader(f, delimiter="\t", quoting=csv.QUOTE_NONE)]


# ---------------------------------------------------------------- features

def fbank_opts():
    import kaldi_native_fbank as knf
    o = knf.FbankOptions()
    o.frame_opts.samp_freq = 16000
    o.frame_opts.dither = 0
    o.frame_opts.snip_edges = False
    o.mel_opts.num_bins = 80
    o.mel_opts.high_freq = -400
    return o


def fbank(audio, tail=False):
    import kaldi_native_fbank as knf
    fb = knf.OnlineFbank(fbank_opts())
    fb.accept_waveform(16000, audio.tolist())
    if tail:
        fb.accept_waveform(16000, [0.0] * 8000)  # 0.5 s, as the app flushes
    fb.input_finished()
    return np.stack([fb.get_frame(i) for i in range(fb.num_frames_ready)]).astype(np.float32)


def load_audio(path):
    import soundfile as sf
    audio, sr = sf.read(path, dtype="float32", always_2d=True)
    assert sr == 16000, (path, sr)
    return audio.mean(1)


def find_wav(root, split, name):
    for p in (Path(root) / split / name, Path(root) / name):
        if p.exists():
            return p
    raise FileNotFoundError(name)


# ---------------------------------------------------------------- model

def build_from_jit(jit_path, chunk=None):
    import torch
    from decoder import Decoder
    from joiner import Joiner
    from subsampling import Conv2dSubsampling
    from zipformer import Zipformer2
    jit = torch.jit.load(str(jit_path), map_location="cpu").eval()
    g = jit.encoder.encoder._c.getattr
    cfg = dict(downsampling_factor=g("downsampling_factor"), num_encoder_layers=g("num_encoder_layers"),
               encoder_dim=g("encoder_dim"), encoder_unmasked_dim=g("encoder_unmasked_dim"),
               query_head_dim=g("query_head_dim"), value_head_dim=g("value_head_dim"), num_heads=g("num_heads"),
               cnn_module_kernel=g("cnn_module_kernel"), chunk_size=(chunk,) if chunk else g("chunk_size"),
               left_context_frames=g("left_context_frames"), vocab_size=jit.decoder.vocab_size,
               blank_id=jit.decoder.blank_id, context_size=jit.decoder.context_size)
    model = Transducer(cfg)
    sd = jit.state_dict()
    for mod, prefix in ((model.encoder, "encoder.encoder."), (model.encoder_embed, "encoder.encoder_embed."),
                        (model.decoder, "decoder."), (model.joiner, "joiner.")):
        part = {k[len(prefix):]: v for k, v in sd.items() if k.startswith(prefix)}
        mod.load_state_dict(part, strict=True)
    return model, cfg


def Transducer(cfg):
    import torch
    from torch import nn
    from decoder import Decoder
    from joiner import Joiner
    from subsampling import Conv2dSubsampling
    from zipformer import Zipformer2
    from icefall.utils import make_pad_mask

    class _Transducer(nn.Module):
        def __init__(self):
            super().__init__()
            self.cfg = cfg
            self.encoder = Zipformer2(
                output_downsampling_factor=2, downsampling_factor=cfg["downsampling_factor"],
                num_encoder_layers=cfg["num_encoder_layers"], encoder_dim=cfg["encoder_dim"],
                encoder_unmasked_dim=cfg["encoder_unmasked_dim"], query_head_dim=cfg["query_head_dim"],
                pos_head_dim=4, value_head_dim=cfg["value_head_dim"], pos_dim=48, num_heads=cfg["num_heads"],
                feedforward_dim=(512, 768, 1024, 1536, 1024, 768), cnn_module_kernel=cfg["cnn_module_kernel"],
                dropout=0.1, warmup_batches=4000.0, causal=True,
                chunk_size=cfg["chunk_size"], left_context_frames=cfg["left_context_frames"])
            self.encoder_embed = Conv2dSubsampling(in_channels=80, out_channels=cfg["encoder_dim"][0], dropout=0.1)
            self.decoder = Decoder(vocab_size=cfg["vocab_size"], decoder_dim=512, blank_id=cfg["blank_id"],
                                   context_size=cfg["context_size"])
            self.joiner = Joiner(encoder_dim=max(cfg["encoder_dim"]), decoder_dim=512, joiner_dim=512,
                                 vocab_size=cfg["vocab_size"])

        def forward(self, feats, feat_lens, targets, target_lens):
            """Mean transducer loss per utterance. feats (N,T,80); targets (N,U) padded with 0."""
            x, x_lens = self.encoder_embed(feats, feat_lens)
            mask = make_pad_mask(x_lens, x.size(1))
            enc, enc_lens = self.encoder(x.permute(1, 0, 2), x_lens, mask)
            enc = self.joiner.encoder_proj(enc.permute(1, 0, 2))
            blank = torch.zeros_like(targets[:, :1])
            dec = self.joiner.decoder_proj(self.decoder(torch.cat([blank, targets], 1), need_pad=True))
            logits = self.joiner(enc[:, :, None, :], dec[:, None, :, :], project_input=False)
            return rnnt_loss(logits.float(), targets, enc_lens, target_lens).mean()

    return _Transducer()


def rnnt_loss(logits, targets, logit_lens, target_lens, delay_penalty=0.0):
    """Transducer loss (no pruning), blank = 0. logits (N,T,U+1,V). Returns (N,).

    alpha[t,u] = logaddexp(alpha[t-1,u] + blank[t-1,u], alpha[t,u-1] + emit[t,u-1]). The u
    recurrence inside one t is a prefix log-sum-exp, so each t step is one logcumsumexp.
    """
    import torch
    N, T, U1, _ = logits.shape
    lp = logits.log_softmax(-1)
    blank = lp[..., 0].double()                                                    # (N,T,U+1)
    emit = lp[:, :, :-1, :].gather(-1, targets[:, None, :, None].expand(N, T, U1 - 1, 1)).squeeze(-1).double()
    if delay_penalty:  # as k2's delay_penalty: reward early emissions, penalise late ones (lower latency)
        t_idx = torch.arange(T, device=logits.device, dtype=emit.dtype)
        emit = emit + delay_penalty * ((logit_lens.to(emit.dtype)[:, None] - 1) / 2 - t_idx[None, :])[:, :, None]
    zero = torch.zeros(N, 1, dtype=blank.dtype, device=blank.device)
    alphas = []
    a_prev = None
    for t in range(T):
        c = torch.cat([zero, emit[:, t].cumsum(1)], 1)                           # C[u] = sum_{j<u} emit[t,j]
        if t == 0:
            base = torch.full((N, U1), -1e30, dtype=blank.dtype, device=blank.device)
            base[:, 0] = 0
        else:
            base = a_prev + blank[:, t - 1]
        a = c + torch.logcumsumexp(base - c, 1)
        alphas.append(a)
        a_prev = a
    alpha = torch.stack(alphas, 1)                                                 # (N,T,U+1)
    n = torch.arange(N, device=logits.device)
    tl, ul = logit_lens.long() - 1, target_lens.long()
    return -(alpha[n, tl, ul] + blank[n, tl, ul]).float()


def set_batch_count(model, count):
    # icefall's schedules (dropout, bypass, balancers) read module.batch_count; the
    # released model is far past warmup, so use a large count.
    for name, m in model.named_modules():
        m.batch_count = count
        if hasattr(m, "name"):
            m.name = name


class Streamer:
    """Chunk-by-chunk greedy decoding, the same as sherpa-onnx in the app (one symbol per frame)."""

    def __init__(self, model, device):
        import torch
        self.m, self.device, self.torch = model, device, torch
        self.chunk = model.encoder.chunk_size[0]
        self.left = model.encoder.left_context_frames[0]
        self.T = self.chunk * 2 + 7 + 2 * 3

    def __call__(self, feats):
        torch = self.torch
        m, dev = self.m, self.device
        states = m.encoder.get_init_states(1, dev)
        states.append(m.encoder_embed.get_init_states(1, dev))
        states.append(torch.zeros(1, dtype=torch.int64, device=dev))
        ctx = m.cfg["context_size"]
        hyp = [0] * ctx
        dec = m.joiner.decoder_proj(m.decoder(torch.tensor([hyp[-ctx:]], device=dev), need_pad=False).squeeze(1))
        x = torch.from_numpy(feats).to(dev)
        done = 0
        while x.size(0) - done >= self.T:
            chunk = x[done:done + self.T][None]
            lens = torch.tensor([self.T], device=dev)
            e, e_lens, pad = m.encoder_embed.streaming_forward(x=chunk, x_lens=lens, cached_left_pad=states[-2])
            processed = torch.arange(self.left, device=dev).expand(1, self.left)
            processed = (states[-1].unsqueeze(1) <= processed).to(torch.int32).flip(1)
            mask = torch.cat([processed, torch.zeros(1, self.chunk, dtype=torch.int32, device=dev)], 1)
            out, _, new = m.encoder.streaming_forward(x=e.permute(1, 0, 2), x_lens=e_lens, states=states[:-2],
                                                     src_key_padding_mask=mask)
            states = new + [pad, states[-1] + e_lens]
            out = m.joiner.encoder_proj(out.permute(1, 0, 2))[0]
            for frame in out:
                tok = int(m.joiner(frame[None], dec, project_input=False).argmax(-1))
                if tok != 0:
                    hyp.append(tok)
                    dec = m.joiner.decoder_proj(
                        m.decoder(torch.tensor([hyp[-ctx:]], device=dev), need_pad=False).squeeze(1))
            done += self.chunk * 2
        return hyp[ctx:]


def evaluate(model, items, sp, device, limit=None):
    import torch
    model.eval()
    stream = Streamer(model, device)
    out = []
    with torch.no_grad():
        for it in items[:limit]:
            text = sp.decode(stream(it["eval_feats"]))
            out.append({"file": it["file"], "reference": it["raw"], "prediction": text})
    model.train()
    cer, wer = cer_wer([(o["reference"], o["prediction"]) for o in out])
    sub = [o for o in out if o["file"] in DEV20]
    cer20 = cer_wer([(o["reference"], o["prediction"]) for o in sub])[0] if sub else float("nan")
    return {"cer": cer, "wer": wer, "cer_dev20": cer20, "n": len(out)}, out


# ---------------------------------------------------------------- export

def export_onnx(model, out_dir, tokens_txt):
    import onnx
    import torch
    from torch import nn
    from scaling_converter import convert_scaled_to_non_scaled
    m = copy.deepcopy(model).cpu().eval()
    convert_scaled_to_non_scaled(m, inplace=True)
    enc, embed, dec, joiner = m.encoder, m.encoder_embed, m.decoder, m.joiner
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)

    class OnnxEncoder(nn.Module):
        def __init__(self):
            super().__init__()
            self.encoder, self.encoder_embed, self.encoder_proj = enc, embed, joiner.encoder_proj
            self.chunk, self.left = enc.chunk_size[0], enc.left_context_frames[0]

        def forward(self, x, states):
            N = x.size(0)
            T = self.chunk * 2 + 13
            x_lens = torch.tensor([T] * N, device=x.device)
            x, x_lens, pad = self.encoder_embed.streaming_forward(x=x, x_lens=x_lens, cached_left_pad=states[-2])
            mask = torch.zeros(N, self.chunk, dtype=torch.int32)
            processed = torch.arange(self.left, device=x.device).expand(N, self.left)
            processed = (states[-1].unsqueeze(1) <= processed).to(torch.int32).flip(1)
            mask = torch.cat([processed, mask], 1)
            o, _, new = self.encoder.streaming_forward(x=x.permute(1, 0, 2), x_lens=x_lens, states=states[:-2],
                                                       src_key_padding_mask=mask)
            return self.encoder_proj(o.permute(1, 0, 2)), new + [pad, (states[-1] + x_lens).to(states[-1].dtype)]

    class OnnxDecoder(nn.Module):
        def __init__(self):
            super().__init__()
            self.decoder, self.proj = dec, joiner.decoder_proj

        def forward(self, y):
            return self.proj(self.decoder(y, need_pad=False).squeeze(1))

    class OnnxJoiner(nn.Module):
        def __init__(self):
            super().__init__()
            self.output_linear = joiner.output_linear

        def forward(self, encoder_out, decoder_out):
            return self.output_linear(torch.tanh(encoder_out + decoder_out))

    def meta(path, kv):
        p = onnx.load(path)
        for k, v in kv.items():
            e = p.metadata_props.add()
            e.key, e.value = k, str(v)
        onnx.save(p, path)

    csv_ = lambda t: ",".join(map(str, t))
    w = OnnxEncoder().eval()
    enc.__class__.forward = enc.__class__.streaming_forward
    states = enc.get_init_states(1, torch.device("cpu"))
    states.append(embed.get_init_states(1, torch.device("cpu")))
    states.append(torch.zeros(1, dtype=torch.int64))
    T = w.chunk * 2 + 13
    names_in, names_out = ["x"], ["encoder_out"]
    axes = {"x": {0: "N"}, "encoder_out": {0: "N"}}
    kinds = ["cached_key", "cached_nonlin_attn", "cached_val1", "cached_val2", "cached_conv1", "cached_conv2"]
    for i in range((len(states) - 2) // 6):
        for kind, ax in zip(kinds, [1, 1, 1, 1, 0, 0]):
            n = f"{kind}_{i}"
            names_in.append(n); names_out.append(f"new_{n}")
            axes[n] = {ax: "N"}; axes[f"new_{n}"] = {ax: "N"}
    for n in ("embed_states", "processed_lens"):
        names_in.append(n); names_out.append(f"new_{n}")
        axes[n] = {0: "N"}; axes[f"new_{n}"] = {0: "N"}
    with torch.no_grad():
        torch.onnx.export(w, (torch.rand(1, T, 80), states), str(out / "encoder.onnx"), opset_version=13,
                          input_names=names_in, output_names=names_out, dynamic_axes=axes, dynamo=False)
        meta(out / "encoder.onnx", {
            "model_type": "zipformer2", "version": 1, "model_author": "k2-fsa",
            "comment": "streaming zipformer2 (Amin-khattab Sorani, fine-tuned on FLEURS)",
            "decode_chunk_len": w.chunk * 2, "T": T,
            "num_encoder_layers": csv_(enc.num_encoder_layers), "encoder_dims": csv_(enc.encoder_dim),
            "cnn_module_kernels": csv_(enc.cnn_module_kernel),
            "left_context_len": csv_(w.left // k for k in enc.downsampling_factor),
            "query_head_dims": csv_(enc.query_head_dim), "value_head_dims": csv_(enc.value_head_dim),
            "num_heads": csv_(enc.num_heads)})
        y = torch.zeros(1, dec.context_size, dtype=torch.int64)
        torch.onnx.export(OnnxDecoder().eval(), y, str(out / "decoder.onnx"), opset_version=13,
                          input_names=["y"], output_names=["decoder_out"],
                          dynamic_axes={"y": {0: "N"}, "decoder_out": {0: "N"}}, dynamo=False)
        meta(out / "decoder.onnx", {"context_size": dec.context_size, "vocab_size": dec.vocab_size})
        d = joiner.output_linear.weight.shape[1]
        torch.onnx.export(OnnxJoiner().eval(), (torch.rand(1, d), torch.rand(1, d)), str(out / "joiner.onnx"),
                          opset_version=13, input_names=["encoder_out", "decoder_out"], output_names=["logit"],
                          dynamic_axes={"encoder_out": {0: "N"}, "decoder_out": {0: "N"}, "logit": {0: "N"}},
                          dynamo=False)
        meta(out / "joiner.onnx", {"joiner_dim": d})
    from onnxruntime.quantization import QuantType, quantize_dynamic
    for n in ("encoder", "decoder", "joiner"):
        quantize_dynamic(str(out / f"{n}.onnx"), str(out / f"{n}.int8.onnx"), op_types_to_quantize=["MatMul"],
                         weight_type=QuantType.QInt8)
    shutil.copy(tokens_txt, out / "tokens.txt")


def onnx_check(onnx_dir, items, sp):
    """Decode with the exported INT8 files through ONNX Runtime, exactly as the app does."""
    import onnxruntime as ort
    d = Path(onnx_dir)
    s = lambda n: ort.InferenceSession(str(d / f"{n}.int8.onnx"), providers=["CPUExecutionProvider"])
    enc, dec, joi = s("encoder"), s("decoder"), s("joiner")
    md = enc.get_modelmeta().custom_metadata_map
    T, shift = int(md["T"]), int(md["decode_chunk_len"])
    ctx = int(dec.get_modelmeta().custom_metadata_map["context_size"])
    out = []
    for it in items:
        feats = it["eval_feats"]
        states = {i.name: np.zeros([x if isinstance(x, int) else 1 for x in i.shape],
                                   dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
        hyp = [0] * ctx
        dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
        done = 0
        while len(feats) - done >= T:
            o = enc.run(None, {"x": feats[done:done + T][None], **states})
            states = dict(zip(states, o[1:]))
            done += shift
            for frame in o[0][0]:
                tok = int(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0].argmax())
                if tok:
                    hyp.append(tok)
                    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
        out.append((it["raw"], sp.decode(hyp[ctx:])))
    return cer_wer(out)


# ---------------------------------------------------------------- training

def batches(items, max_frames, shuffle=True):
    order = sorted(items, key=lambda it: len(it["feats"]))
    groups, cur, longest = [], [], 0
    for it in order:
        n = len(it["feats"])
        if cur and max(longest, n) * (len(cur) + 1) > max_frames:
            groups.append(cur); cur, longest = [], 0
        cur.append(it); longest = max(longest, n)
    if cur:
        groups.append(cur)
    if shuffle:
        random.shuffle(groups)
    return groups


def collate(group, device, specaug):
    import torch
    T = max(len(it["feats"]) for it in group)
    U = max(len(it["tokens"]) for it in group)
    feats = torch.zeros(len(group), T, 80)
    targets = torch.zeros(len(group), U, dtype=torch.int64)
    for i, it in enumerate(group):
        f = torch.from_numpy(it["feats"])
        if specaug:
            f = f.clone()
            for _ in range(2):  # frequency masks
                w = random.randint(0, 27); s = random.randint(0, 80 - w); f[:, s:s + w] = 0
            for _ in range(2):  # time masks, at most 10% of the utterance each
                w = random.randint(0, max(1, len(f) // 10)); s = random.randint(0, max(0, len(f) - w)); f[s:s + w] = 0
        feats[i, :len(f)] = f
        targets[i, :len(it["tokens"])] = torch.tensor(it["tokens"])
    lens = torch.tensor([len(it["feats"]) for it in group])
    tlens = torch.tensor([len(it["tokens"]) for it in group])
    return feats.to(device), lens.to(device), targets.to(device), tlens.to(device)


def prepare(rows, root, split, sp, for_training):
    items, skipped = [], 0
    for r in rows:
        audio = load_audio(find_wav(root, split, r["file"]))
        item = {"file": r["file"], "raw": r["raw"]}
        if for_training:
            toks = sp.encode(train_norm(r["raw"]))
            if not toks or sp.unk_id() in toks:  # digits and Latin letters aren't in the vocabulary
                skipped += 1
                continue
            item["tokens"] = toks
            item["feats"] = fbank(audio)
        else:
            item["eval_feats"] = fbank(audio, tail=True)
        items.append(item)
    log(f"{split}: {len(items)} utterances ready, {skipped} skipped (digits or Latin)")
    return items


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--work", default="/kaggle/working")
    p.add_argument("--epochs", type=int, default=6)
    p.add_argument("--lr", type=float, default=1e-4)
    p.add_argument("--max-frames", type=int, default=24000, help="padded feature frames per batch (100/s)")
    p.add_argument("--hours", type=float, default=9.0, help="stop training after this, leaving time to export")
    p.add_argument("--smoke", action="store_true", help="Mac CPU check with local files")
    p.add_argument("--model-dir", help="use local model files instead of downloading")
    p.add_argument("--icefall-dir", help="use local icefall model source")
    p.add_argument("--data-dir", help="use local FLEURS files instead of downloading")
    p.add_argument("--chunk", type=int, help="train and export at this chunk (frames of 20 ms; 8 = 160 ms). "
                   "Default: the release's 16 (320 ms). Must be a multiple of 8")
    p.add_argument("--init", help="start from this state_dict (a previous run's best.pt) instead of the release")
    a = p.parse_args()
    t_start = time.time()
    random.seed(0)
    work = Path(a.work)
    work.mkdir(parents=True, exist_ok=True)

    setup_code(a.icefall_dir or work / "icefall")
    import sentencepiece as spm
    import torch
    torch.manual_seed(0)
    device = torch.device("cuda" if torch.cuda.is_available() and not a.smoke else "cpu")
    log("device", device, torch.cuda.get_device_name(0) if device.type == "cuda" else "")

    mdir = Path(a.model_dir or work / "model")
    if not a.model_dir:
        for name, digest in MODEL_FILES.items():
            fetch(f"{MODEL}/{name}", mdir / name, digest)
    sp = spm.SentencePieceProcessor(model_file=str(mdir / "bpe.model"))

    ddir = Path(a.data_dir or work / "fleurs")
    if not a.data_dir:
        setup_data(ddir, ["train", "dev", "test"])
    rows = {s: read_tsv(ddir / f"{s}.tsv") for s in ("train", "dev", "test")}
    if a.smoke:  # only the local 20 dev clips exist: train on 12, check on 4
        local = [r for r in rows["dev"] if (ddir / "dev" / r["file"]).exists() or (ddir / r["file"]).exists()]
        rows = {"train": local[:12], "dev": local[12:16], "test": local[16:18]}
        tr_split = ev_split = te_split = "dev"
    else:
        tr_split, ev_split, te_split = "train", "dev", "test"

    model, cfg = build_from_jit(mdir / "model.pt", a.chunk)
    if a.init:
        model.load_state_dict(torch.load(a.init, map_location="cpu"), strict=True)
        log("initialised from", a.init)
    model.to(device)
    set_batch_count(model, 100_000)
    train = prepare(rows["train"], ddir, tr_split, sp, True)
    dev = prepare(rows["dev"], ddir, ev_split, sp, False)
    test = prepare(rows["test"], ddir, te_split, sp, False)

    results = {"model": "Amin-khattab/sorani-zipformer2-streaming@020d828", "data": "FLEURS ckb_iq @70bb2e84",
               "init": a.init, "decoding": f"streaming {cfg['chunk_size'][0] * 20} ms, greedy, one symbol per frame",
               "epochs": []}
    ckpt = work / "ckpt.pt"
    opt = torch.optim.AdamW(model.parameters(), lr=a.lr, weight_decay=1e-6)
    scaler = torch.amp.GradScaler("cuda", enabled=device.type == "cuda")
    steps_per_epoch = len(batches(train, a.max_frames))
    total = steps_per_epoch * a.epochs
    warmup = min(300, total // 10 + 1)
    sched = torch.optim.lr_scheduler.LambdaLR(
        opt, lambda s: min(1.0, (s + 1) / warmup) * max(0.05, 0.5 * (1 + math.cos(math.pi * min(1.0, s / total)))))
    epoch, best = 0, None
    if ckpt.exists():
        c = torch.load(ckpt, map_location=device, weights_only=False)
        model.load_state_dict(c["model"]); opt.load_state_dict(c["opt"]); sched.load_state_dict(c["sched"])
        scaler.load_state_dict(c["scaler"]); epoch, best, results = c["epoch"], c["best"], c["results"]
        log(f"resumed after epoch {epoch}")
    else:
        base, _ = evaluate(model, dev, sp, device)
        base_test, _ = evaluate(model, test, sp, device)
        results["before"] = {"dev": base, "test": base_test}
        best = {"cer": base["cer"], "epoch": 0}
        torch.save(model.state_dict(), work / "best.pt")
        log("before fine-tuning", results["before"])

    def save(ep):
        torch.save({"model": model.state_dict(), "opt": opt.state_dict(), "sched": sched.state_dict(),
                    "scaler": scaler.state_dict(), "epoch": ep, "best": best, "results": results}, ckpt)

    last_save = time.time()
    model.train()
    out_of_time = False
    while epoch < a.epochs and not out_of_time:
        groups = batches(train, a.max_frames)
        if a.smoke:
            groups = groups[:2]
        losses = []
        for i, g in enumerate(groups):
            feats, lens, targets, tlens = collate(g, device, specaug=True)
            with torch.autocast(device.type, dtype=torch.float16, enabled=device.type == "cuda"):
                loss = model(feats, lens, targets, tlens)
            opt.zero_grad(set_to_none=True)
            scaler.scale(loss).backward()
            scaler.unscale_(opt)
            torch.nn.utils.clip_grad_norm_(model.parameters(), 5.0)
            scaler.step(opt); scaler.update(); sched.step()
            losses.append(loss.item())
            if i % 50 == 0:
                log(f"epoch {epoch + 1} step {i}/{len(groups)} loss {np.mean(losses[-50:]):.3f} lr {sched.get_last_lr()[0]:.2e}")
            if time.time() - last_save > 1800:
                save(epoch); last_save = time.time()  # mid-epoch: a resume restarts this epoch
            if time.time() - t_start > a.hours * 3600:
                out_of_time = True
                log("time limit reached, stopping training")
                break
        if out_of_time:
            break
        epoch += 1
        m, _ = evaluate(model, dev, sp, device)
        results["epochs"].append({"epoch": epoch, "loss": float(np.mean(losses)), "dev": m})
        log(f"epoch {epoch} dev {m}")
        if m["cer"] < best["cer"]:
            best = {"cer": m["cer"], "epoch": epoch}
            torch.save(model.state_dict(), work / "best.pt")
        save(epoch)
        last_save = time.time()

    model.load_state_dict(torch.load(work / "best.pt", map_location=device))
    final_dev, dev_out = evaluate(model, dev, sp, device)
    final_test, test_out = evaluate(model, test, sp, device)
    results["after"] = {"best_epoch": best["epoch"], "dev": final_dev, "test": final_test}
    log("after fine-tuning", results["after"])
    onnx_dir = work / "ekv-sorani-live"
    export_onnx(model, onnx_dir, mdir / "tokens.txt")
    results["after"]["onnx_int8_dev20"] = onnx_check(onnx_dir, [d for d in dev if d["file"] in DEV20] or dev[:4], sp)
    log("ONNX int8 check (dev20 CER, WER)", results["after"]["onnx_int8_dev20"])
    (onnx_dir / "results.json").write_text(json.dumps({**results, "dev_predictions": dev_out,
                                                         "test_predictions": test_out}, ensure_ascii=False, indent=1))
    for f in onnx_dir.glob("*.onnx"):
        if not f.name.endswith(".int8.onnx"):
            f.unlink()  # the app uses INT8; keeps the download small
    shutil.make_archive(str(work / "ekv-sorani-live"), "zip", onnx_dir)
    before, after = results.get("before", {}).get("test", {}), results["after"]["test"]
    log(f"DONE. Test CER before {before.get('cer', float('nan')):.2%} -> after {after['cer']:.2%}. "
        f"Download {work / 'ekv-sorani-live.zip'}")


if __name__ == "__main__":
    main()
