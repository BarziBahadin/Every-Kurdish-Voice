#!/usr/bin/env python3
"""Our own live Kurdish model: one streaming Zipformer (icefall Zipformer1) that steps every
160 ms, for all four varieties, from an Apache-2.0 base. Exports INT8 ONNX for the app's
sherpa-onnx (encoder.onnx, decoder.onnx, joiner.onnx, tokens.txt).

Base: desh2608/icefall-asr-librispeech-pruned-transducer-stateless7-streaming-small (Apache-2.0,
20.7M). Its encoder is reused; the 500-piece vocabulary is new, so the output layers start fresh.
Data (all CC BY 4.0; Common Voice, CC0, joins when attached as a Kaggle dataset):
  Sorani   FLEURS ckb_iq train            (+ Common Voice ckb)
  Kurmanji FLEURS-Kobani train            (+ Common Voice kmr)
  Southern DOLMA-speech southern_kurdish train
  Hawrami  DOLMA-speech hawrami train + hawrami_speech train
Every public test clip is kept out (holdout.json, built on the Mac from .scratch/test-audio):
its sentences always, its speakers when that leaves at least half of a variety's hours.
Training audio gets noise (coloured or babble, 0-20 dB) and phone-line (300-3400 Hz, mu-law) copies.

Free Kaggle GPU only. Resumable: each session trains until --hours, then picks the best
checkpoint, exports, and saves ckpt160.pt. Attach this notebook's previous output as input
and rerun to continue. No k2: the transducer loss is plain PyTorch (ekv_finetune.rnnt_loss).

  python ekv_train160.py --work /kaggle/working      # Kaggle
  python ekv_train160.py --smoke --work DIR ...       # Mac CPU check on local files, random init
"""
import argparse
import importlib.util
import io
import json
import math
import posixpath
import random
import shutil
import sys
import time
import types
import urllib.request
from pathlib import Path

import numpy as np

from ekv_finetune import (FLEURS, cer_wer, fbank, fetch, find_wav, load_audio, log, read_tsv, rnnt_loss,
                          set_batch_count, setup_data, train_norm)

ICEFALL = ("https://raw.githubusercontent.com/k2-fsa/icefall/3f848bb6d0acc970c9b294a30ca0a04a7c9c78d1"
           "/egs/librispeech/ASR/pruned_transducer_stateless7_streaming")
ICEFALL_FILES = ["zipformer.py", "scaling.py", "scaling_converter.py", "decoder.py", "joiner.py",
                 "encoder_interface.py", "export-onnx.py"]
BASE = ("https://huggingface.co/desh2608/icefall-asr-librispeech-pruned-transducer-stateless7-streaming-small"
        "/resolve/be162ecc09bade73063a671fad9d18220149d25b/exp/pretrained.pt")
BASE_SHA = "3222015e7c994de8bc9fd7f03414d6e34e9f81345380d6ee247f55457ac1ff67"
HF = "https://huggingface.co/datasets"
PARQUETS = {  # source: (variety, [(url, sha256)], text column)
    "kobani": ("kurmanji", [(f"{HF}/aranemini/northern-kurdish-fleurs/resolve/72303a2912c7baf988d09f4c9c32945c8c4b1e94/data/train-0000{i}-of-00005.parquet", s) for i, s in enumerate([
        "fb65b1f3a34f0540fe9d0295e616fcad0a9b56a7becf3cf08bd18b31380dc52f",
        "08310c2230e34e7426c793ecc5270c5c00868b695a679d45cc09ef7a32880815",
        "21e75ba8548911a33f841396cb6cbf8801e6169596399d6d5cb5b823dde55c1d",
        "cade88fb95b066552f61f0d86f5981ada6a1cdb5ff9abbe17fa287b4d9ae716b",
        "9019d9da8113dad05867acb8c5a1e39b783b61c0fd0038814d57b00942306332"])], "kurdish"),
    "kobani_dev": ("kurmanji", [(f"{HF}/aranemini/northern-kurdish-fleurs/resolve/72303a2912c7baf988d09f4c9c32945c8c4b1e94/data/validation-00000-of-00001.parquet",
                                 "a90970a7ca678e910c10d76e6db8d6918021da5d772b45fc61bce3683fe2f522")], "kurdish"),
    "dolma_southern": ("southern", [(f"{HF}/razhan/DOLMA-speech/resolve/43d6ebcb40d354dc2e152355b61f8882584ae19b/southern_kurdish/train-00000-of-00001.parquet",
                                     "37fd8b46db2377b61e91d9fdaf2759016d82dcb5dce48cfd7392b2d563c97145")], "sentence"),
    "dolma_hawrami": ("hawrami", [(f"{HF}/razhan/DOLMA-speech/resolve/43d6ebcb40d354dc2e152355b61f8882584ae19b/hawrami/train-00000-of-00001.parquet",
                                   "ce757a48fb4237f4b7ab2c206ca60e671d3f4eaf66a18cfd5e3562554145142d")], "sentence"),
    "hawrami_speech": ("hawrami", [(f"{HF}/razhan/hawrami_speech/resolve/33d28293c85208e1f0927d7f69bc2f2eace34f96/data/train-00000-of-00001.parquet",
                                    "d0da6774c12172d9a9be19734f4481109c7202e1f11ddf5aaa2396b1430a7f71")], "sentence"),
}
# Which test sets' speakers each source must avoid (razhan's SPEAKER_n labels may be shared).
HOLDOUT_SPEAKERS = {"kobani": ["kobani"], "dolma_southern": ["dolma_southern"],
                    "dolma_hawrami": ["dolma_hawrami", "hawrami_speech"],
                    "hawrami_speech": ["dolma_hawrami", "hawrami_speech"]}
VARIETIES = ("sorani", "kurmanji", "southern", "hawrami")
ARCH = dict(num_features=80, output_downsampling_factor=2, zipformer_downsampling_factors=(1, 2, 4, 8, 2),
            encoder_dims=(256,) * 5, attention_dim=(192,) * 5, encoder_unmasked_dims=(192,) * 5, nhead=(8,) * 5,
            feedforward_dim=(768,) * 5, cnn_module_kernels=(31,) * 5, num_encoder_layers=(2,) * 5,
            short_chunk_size=50,
            decode_chunk_size=8,   # 8 encoder frames at 50 Hz = 160 ms; ONNX T = 16 + 7 feature frames
            num_left_chunks=8)     # 8 x 8 = 64 frames (1.28 s) of history, as the base had at 320 ms
VOCAB = 500
MAX_SECONDS = 20.0

STUB_UTILS = '''import logging, torch
def torch_autocast(device_type="cuda", **kwargs):
    return torch.amp.autocast(device_type=device_type, **kwargs)
def make_pad_mask(lengths, max_len=0):
    max_len = max(max_len, int(lengths.max()))
    return torch.arange(max_len, device=lengths.device).expand(lengths.size(0), max_len) >= lengths.unsqueeze(-1)
def subsequent_chunk_mask(size, chunk_size, num_left_chunks=-1, device=torch.device("cpu")):
    ret = torch.zeros(size, size, device=device, dtype=torch.bool)
    for i in range(size):
        start = 0 if num_left_chunks < 0 else max((i // chunk_size - num_left_chunks) * chunk_size, 0)
        ret[i, start:min((i // chunk_size + 1) * chunk_size, size)] = True
    return ret
def get_onnx_export_kwargs():
    import inspect
    return {"dynamo": False} if "dynamo" in inspect.signature(torch.onnx.export).parameters else {}
def num_tokens(*a, **k): raise NotImplementedError
def setup_logger(*a, **k): pass
def str2bool(v): return str(v).lower() in ("1", "true", "yes")
'''


# ---------------------------------------------------------------- code

def setup_code(d):
    d = Path(d)
    for name in ICEFALL_FILES:
        url = f"{ICEFALL}/{name}"
        for _ in range(4):  # GitHub serves a symlink as a one-line relative path
            p = fetch(url, d / name)
            text = p.read_text()
            if len(text) > 200:
                break
            url = posixpath.normpath(posixpath.join(posixpath.dirname(url), text.strip())).replace("https:/", "https://")
            p.unlink()
    for mod, src in {"k2": "", "train": "add_model_arguments = get_params = get_transducer_model = None\n",
                     "icefall/__init__": "", "icefall/utils": STUB_UTILS,
                     "icefall/checkpoint": "average_checkpoints = average_checkpoints_with_averaged_model = "
                                           "find_checkpoints = load_checkpoint = None\n"}.items():
        (d / f"{mod}.py").parent.mkdir(exist_ok=True)
        (d / f"{mod}.py").write_text(src)
    sys.path.insert(0, str(d))


def build_model():
    import torch
    from torch import nn
    from decoder import Decoder
    from joiner import Joiner
    from zipformer import Zipformer

    class Transducer(nn.Module):
        def __init__(self):
            super().__init__()
            self.delay_penalty = 0.0
            self.encoder = Zipformer(**ARCH)
            self.decoder = Decoder(vocab_size=VOCAB, decoder_dim=512, blank_id=0, context_size=2)
            self.joiner = Joiner(encoder_dim=ARCH["encoder_dims"][-1], decoder_dim=512, joiner_dim=512, vocab_size=VOCAB)

        def forward(self, feats, feat_lens, targets, target_lens):
            enc, enc_lens = self.encoder(feats, feat_lens)
            enc = self.joiner.encoder_proj(enc)
            blank = torch.zeros_like(targets[:, :1])
            dec = self.joiner.decoder_proj(self.decoder(torch.cat([blank, targets], 1), need_pad=True))
            logits = self.joiner(enc[:, :, None, :], dec[:, None, :, :], project_input=False)
            return rnnt_loss(logits.float(), targets, enc_lens, target_lens, self.delay_penalty).mean()

    return Transducer()


def load_base(model, path):
    """Copy the base encoder only (it must match completely). The decoder and joiner start fresh:
    the base's 500 tokens are English pieces, ours are Kurdish, so their weights mean nothing here."""
    import torch
    base = torch.load(path, map_location="cpu", weights_only=False)["model"]
    own = model.state_dict()
    enc = [k for k in own if k.startswith("encoder.")]
    missing = [k for k in enc if k not in base or base[k].shape != own[k].shape]
    assert not missing, f"base encoder does not match: {missing[:5]}"
    take = {k: base[k] for k in enc}
    model.load_state_dict(take, strict=False)
    log(f"base: {len(take)} tensors loaded ({len(enc)} encoder); new: {sorted(set(own) - set(take))}")


class Streamer:
    """160 ms chunk greedy decoding, as sherpa-onnx in the app (one symbol per frame)."""

    def __init__(self, model, device):
        self.m, self.device = model, device
        self.T = ARCH["decode_chunk_size"] * 2 + 7
        self.shift = ARCH["decode_chunk_size"] * 2

    def __call__(self, feats):
        import torch
        m, dev = self.m, self.device
        states = m.encoder.get_init_state(dev)
        hyp = [0, 0]
        y = lambda: m.joiner.decoder_proj(m.decoder(torch.tensor([hyp[-2:]], device=dev), need_pad=False).squeeze(1))
        dec = y()
        x = torch.from_numpy(feats).to(dev)
        done = 0
        while x.size(0) - done >= self.T:
            out, _, states = m.encoder.streaming_forward(x[done:done + self.T][None], torch.tensor([self.T], device=dev), states)
            for frame in m.joiner.encoder_proj(out)[0]:
                tok = int(m.joiner(frame[None], dec, project_input=False).argmax(-1))
                if tok:
                    hyp.append(tok)
                    dec = y()
            done += self.shift
        return hyp[2:]


# ---------------------------------------------------------------- data

def holdout_key(text):
    import hashlib
    return hashlib.sha1(train_norm(text).encode()).hexdigest()[:12]


def to16k(data):
    import soundfile as sf
    audio, sr = sf.read(io.BytesIO(data), dtype="float32", always_2d=True)
    audio = audio.mean(1)
    if sr != 16000:  # band-limited FFT resample; clips are short
        n = round(len(audio) * 16000 / sr)
        spec = np.fft.rfft(audio)[: n // 2 + 1]
        audio = np.fft.irfft(spec, n) * (n / len(audio))
    return (np.clip(audio, -1, 1) * 32767).astype(np.int16)


def _decode_row(args):
    data, text, speaker, source, variety = args
    try:
        return {"audio": to16k(data), "text": text, "speaker": speaker, "source": source, "variety": variety}
    except Exception as e:  # a broken file is skipped, never fatal
        return {"error": f"{source}: {e}"}


def load_parquets(work, holdout, smoke_local=None):
    import pyarrow.parquet as pq
    from multiprocessing import Pool
    rows = []
    for source, (variety, files, col) in PARQUETS.items():
        paths = smoke_local.get(source, []) if smoke_local is not None else \
            [fetch(url, work / "data" / source / url.rsplit("/", 1)[1], sha) for url, sha in files]
        for p in paths:
            t = pq.read_table(p, columns=["audio", col, "speaker_id"])
            if smoke_local is not None:
                t = t.slice(0, 24)
            jobs = [(r["audio"]["bytes"], r[col], str(r["speaker_id"]), source, variety) for r in t.to_pylist()]
            with Pool(4) as pool:
                for r in pool.imap(_decode_row, jobs, chunksize=16):
                    if "error" in r:
                        log("skip", r["error"])
                    else:
                        rows.append(r)
            log(f"{source}: {sum(r['source'] == source for r in rows)} clips so far")
    return rows


def split_rows(rows, holdout, seed=0):
    """Drop held-out sentences always; held-out speakers when at least half the hours remain.
    Southern and Hawrami have no dev split: hold out whole train speakers as dev."""
    bad_sentences = {s for h in holdout.values() for s in h["sentences"]}
    train, dev, report = [], [], {}
    rng = random.Random(seed)
    for source in sorted({r["source"] for r in rows}):
        rs = [r for r in rows if r["source"] == source and holdout_key(r["text"]) not in bad_sentences]
        dropped_text = sum(r["source"] == source for r in rows) - len(rs)
        if source == "kobani_dev":
            dev += rng.sample(rs, min(200, len(rs)))
            continue
        bad = {s for name in HOLDOUT_SPEAKERS.get(source, []) for s in holdout.get(name, {}).get("speakers", [])}
        hours = lambda xs: sum(len(r["audio"]) for r in xs) / 16000 / 3600
        clean = [r for r in rs if r["speaker"] not in bad]
        separated = hours(clean) >= 0.5 * hours(rs)
        if separated:
            rs = clean
        if source in ("dolma_southern", "dolma_hawrami"):
            speakers = sorted({r["speaker"] for r in rs} - bad)
            rng.shuffle(speakers)
            dev_spk, n = set(), 0
            for s in speakers:  # whole speakers until about 150 clips
                if n >= 150:
                    break
                dev_spk.add(s); n += sum(r["speaker"] == s for r in rs)
            dev += [r for r in rs if r["speaker"] in dev_spk][:150]
            rs = [r for r in rs if r["speaker"] not in dev_spk]
        train += rs
        report[source] = {"train_hours": round(hours(rs), 2), "dropped_test_sentences": dropped_text,
                          "test_speakers_removed": separated, "test_speakers_in_train": 0 if separated else
                          len({r["speaker"] for r in rs} & bad)}
        log(source, report[source])
    return train, dev, report


def fleurs_rows(ddir, split, root_split, holdout):
    bad = set(holdout["fleurs_ckb"]["sentences"])
    out = []
    for r in read_tsv(ddir / f"{split}.tsv"):
        if holdout_key(r["raw"]) in bad:
            continue
        try:
            p = find_wav(ddir, root_split, r["file"])
        except FileNotFoundError:  # only the smoke test lacks files
            continue
        out.append({"audio": (load_audio(p) * 32767).astype(np.int16), "text": r["raw"], "speaker": "",
                    "source": "fleurs_ckb", "variety": "sorani", "file": r["file"]})
    return out


def cv_rows(cv_root, holdout):
    """Common Voice ckb/kmr from an attached Kaggle dataset: validated clips whose speakers are not in
    CV's own dev/test, so CV's test stays usable as an independent check later."""
    import csv
    rows = []
    for lang, variety in (("ckb", "sorani"), ("kmr", "kurmanji")):
        tsvs = list(Path(cv_root).rglob(f"{lang}/validated.tsv"))
        if not tsvs:
            continue
        d = tsvs[0].parent
        read = lambda n: list(csv.DictReader(open(d / n, encoding="utf-8"), delimiter="\t", quoting=csv.QUOTE_NONE)) \
            if (d / n).exists() else []
        held = {r["client_id"] for n in ("dev.tsv", "test.tsv") for r in read(n)}
        for r in read("validated.tsv"):
            if r["client_id"] in held:
                continue
            try:
                audio = to16k((d / "clips" / r["path"]).read_bytes())
            except Exception:
                continue
            rows.append({"audio": audio, "text": r["sentence"], "speaker": r["client_id"], "source": f"cv_{lang}",
                         "variety": variety})
        log(f"Common Voice {lang}: {sum(r['source'] == f'cv_{lang}' for r in rows)} clips")
    return rows


KOSAR = "https://huggingface.co/datasets/aranemini/kosar/resolve/c868db6443d9efcccb8ca6dec264d0edb8c3babc/data/train-{:05d}-of-00261.parquet"


def _pick(columns, names):
    return next((c for c in names if c in columns), None)


def kosar_rows(work, hours, holdout):
    """KOSAR Sorani (CC BY 4.0, gated): the owner accepts its terms on Hugging Face and adds an
    HF_TOKEN Kaggle secret. Shards are read in order and deleted until `hours` is reached."""
    import pyarrow.parquet as pq
    from kaggle_secrets import UserSecretsClient
    token = UserSecretsClient().get_secret("HF_TOKEN")
    bad = {s for h in holdout.values() for s in h["sentences"]}
    rows, total = [], 0.0
    for i in range(261):
        if total >= hours * 3600:
            break
        dest = work / "data" / "kosar" / f"{i:05d}.parquet"
        dest.parent.mkdir(parents=True, exist_ok=True)
        req = urllib.request.Request(KOSAR.format(i), headers={"Authorization": f"Bearer {token}"})
        with urllib.request.urlopen(req) as r, open(dest, "wb") as f:
            shutil.copyfileobj(r, f, 1 << 20)
        t = pq.read_table(dest)
        text = _pick(t.column_names, ["sentence", "text", "transcription", "transcript", "normalized_text"])
        spk = _pick(t.column_names, ["speaker_id", "client_id", "speaker"])
        assert text and "audio" in t.column_names, t.column_names
        for r in t.to_pylist():
            if holdout_key(r[text]) in bad:
                continue
            try:
                audio = to16k(r["audio"]["bytes"])
            except Exception:
                continue
            rows.append({"audio": audio, "text": r[text], "speaker": str(r.get(spk, "")), "source": "kosar",
                         "variety": "sorani"})
            total += len(audio) / 16000
        dest.unlink()
        log(f"KOSAR shard {i}: {total / 3600:.1f} h so far")
    return rows


def zainab_rows(root, holdout):
    """Zainab Sorani corpus (Mendeley 75vzr9vpg4 v1, CC BY 4.0), uploaded by the owner as a Kaggle
    dataset (Mendeley blocks scripted downloads). Transcripts in zainabsorani_corpus.xlsx; audio files
    matched by file name. Archives (.zip/.rar) are extracted with 7z if Kaggle didn't."""
    import subprocess
    import pandas as pd
    xlsx = next(Path(root).rglob("zainabsorani_corpus.xlsx"), None)
    if xlsx is None:
        return []
    out = Path("/kaggle/tmp/zainab") if Path("/kaggle").exists() else Path(root) / "extracted"
    for arc in sorted(Path(root).rglob("*")):
        if arc.suffix in (".rar", ".zip") and not (out / arc.stem).exists():
            (out / arc.stem).mkdir(parents=True, exist_ok=True)
            subprocess.run(["7z", "x", "-y", f"-o{out / arc.stem}", str(arc)], check=True, capture_output=True)
    audio = {p.stem: p for base in (Path(root), out) for p in base.rglob("*") if p.suffix.lower() in (".wav", ".mp3", ".flac", ".m4a", ".ogg")}
    sheet = pd.read_excel(xlsx, dtype=str).fillna("")
    name_col = max(sheet.columns, key=lambda c: sum(Path(v).stem in audio for v in sheet[c]))
    text_col = max((c for c in sheet.columns if c != name_col),
                   key=lambda c: sum(any("\u0600" <= ch <= "\u06ff" for ch in v) for v in sheet[c]))
    bad = {s for h in holdout.values() for s in h["sentences"]}
    rows = []
    for name, text in zip(sheet[name_col], sheet[text_col]):
        p = audio.get(Path(name).stem)
        if p is None or not text.strip() or holdout_key(text) in bad:
            continue
        try:
            rows.append({"audio": to16k(p.read_bytes()), "text": text, "speaker": "", "source": "zainab",
                         "variety": "sorani"})
        except Exception:
            continue
    log(f"Zainab: {len(rows)} clips matched (name column {name_col!r}, text column {text_col!r})")
    return rows


def train_tokenizer(texts, prefix):
    import sentencepiece as spm
    corpus = Path(str(prefix) + ".txt")
    corpus.write_text("\n".join(texts), encoding="utf-8")
    spm.SentencePieceTrainer.train(input=str(corpus), model_prefix=str(prefix), model_type="unigram",
                                   vocab_size=VOCAB, character_coverage=1.0, input_sentence_size=100_000_000,
                                   user_defined_symbols=["<blk>", "<sos/eos>"], unk_id=2, bos_id=-1, eos_id=-1)
    sp = spm.SentencePieceProcessor(model_file=str(prefix) + ".model")
    assert sp.piece_to_id("<blk>") == 0
    return sp


# ---------------------------------------------------------------- augmentation

def colored_noise(n, rng, kind):
    spec = np.fft.rfft(np.random.default_rng(rng.randrange(1 << 32)).standard_normal(n))
    f = np.maximum(np.arange(len(spec)), 1)
    spec = spec / {"white": 1, "pink": np.sqrt(f), "brown": f}[kind]
    noise = np.fft.irfft(spec, n)
    return noise / (np.std(noise) + 1e-9)


def phone_line(audio, rng):
    """Narrow-band phone call: 300-3400 Hz and 8-bit mu-law, as on a G.711 line."""
    spec = np.fft.rfft(audio)
    hz = np.fft.rfftfreq(len(audio), 1 / 16000)
    spec[(hz < 300) | (hz > 3400)] = 0
    x = np.clip(np.fft.irfft(spec, len(audio)), -1, 1)
    mu = np.sign(x) * np.log1p(255 * np.abs(x)) / np.log(256)
    mu = np.round(mu * 127) / 127
    return np.sign(mu) * ((256 ** np.abs(mu)) - 1) / 255


def augment(audio, rng, pool):
    """audio float32 at 16 kHz. 40%: noise at 0-20 dB (coloured, or babble of 3 other clips). 25%: phone line."""
    if rng.random() < 0.4:
        n = len(audio)
        if rng.random() < 0.5:
            noise = np.zeros(n)
            for _ in range(3):
                other = pool[rng.randrange(len(pool))]["audio"].astype(np.float32) / 32768
                if len(other) >= n:
                    s = rng.randrange(len(other) - n + 1); noise += other[s:s + n]
                else:
                    noise[:len(other)] += other
        else:
            noise = colored_noise(n, rng, rng.choice(["white", "pink", "brown"]))
        snr = rng.uniform(0, 20)
        p_sig, p_noise = np.mean(audio ** 2) + 1e-9, np.mean(noise ** 2) + 1e-9
        audio = audio + noise * np.sqrt(p_sig / (p_noise * 10 ** (snr / 10)))
    if rng.random() < 0.25:
        audio = phone_line(audio, rng)
    peak = np.abs(audio).max()
    return (audio / peak * 0.9 if peak > 1 else audio).astype(np.float32)


class TrainSet:
    def __init__(self, items, augment_on=True):
        self.items, self.augment_on = items, augment_on

    def __len__(self):
        return len(self.items)

    def __getitem__(self, i):
        it = self.items[i]
        audio = it["audio"].astype(np.float32) / 32768
        if self.augment_on:
            audio = augment(audio, random.Random(), self.items)
        return fbank(audio), it["tokens"]


def collate(batch):
    import torch
    T = max(len(f) for f, _ in batch)
    U = max(len(t) for _, t in batch)
    feats = torch.zeros(len(batch), T, 80)
    targets = torch.zeros(len(batch), U, dtype=torch.int64)
    for i, (f, t) in enumerate(batch):
        f = torch.from_numpy(f)
        for _ in range(2):  # SpecAugment: 2 frequency masks, 2 time masks of at most 10%
            w = random.randint(0, 27); s = random.randint(0, 80 - w); f[:, s:s + w] = 0
        for _ in range(2):
            w = random.randint(0, max(1, len(f) // 10)); s = random.randint(0, max(0, len(f) - w)); f[s:s + w] = 0
        feats[i, :len(f)] = f
        targets[i, :len(t)] = torch.tensor(t)
    return feats, torch.tensor([len(f) for f, _ in batch]), targets, torch.tensor([len(t) for _, t in batch])


def batches(items, max_frames, rng):
    """Index groups of similar length; at most max_frames padded feature frames (100 per second) each."""
    order = sorted(range(len(items)), key=lambda i: len(items[i]["audio"]))
    groups, cur, longest = [], [], 0
    for i in order:
        n = len(items[i]["audio"]) // 160
        if cur and max(longest, n) * (len(cur) + 1) > max_frames:
            groups.append(cur); cur, longest = [], 0
        cur.append(i); longest = max(longest, n)
    if cur:
        groups.append(cur)
    rng.shuffle(groups)
    return groups


# ---------------------------------------------------------------- evaluation and export

def evaluate(model, dev, sp, device):
    import torch
    model.eval()
    stream, out = Streamer(model, device), []
    with torch.no_grad():
        for it in dev:
            text = sp.decode(stream(it["eval_feats"]))
            out.append({"variety": it["variety"], "source": it["source"], "speaker": it["speaker"],
                        "reference": it["text"], "prediction": text})
    model.train()
    res = {}
    for v in VARIETIES:
        sub = [(o["reference"], o["prediction"]) for o in out if o["variety"] == v]
        if sub:
            cer, wer = cer_wer(sub)
            res[v] = {"cer": round(cer, 4), "wer": round(wer, 4), "n": len(sub)}
    res["mean_cer"] = round(float(np.mean([res[v]["cer"] for v in VARIETIES if v in res])), 4)
    return res, out


def export_onnx(model, out_dir, sp):
    """icefall's own export-onnx.py functions (metadata as sherpa-onnx expects), then INT8.
    Call last: the export replaces Zipformer.forward with streaming_forward for the class."""
    import copy
    import torch
    from onnxruntime.quantization import QuantType, quantize_dynamic
    from scaling_converter import convert_scaled_to_non_scaled
    spec = importlib.util.spec_from_file_location("icefall_export", Path(sys.modules["zipformer"].__file__).with_name("export-onnx.py"))
    ex = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(ex)
    m = copy.deepcopy(model).to("cpu").eval()
    convert_scaled_to_non_scaled(m, inplace=True)
    out_dir.mkdir(parents=True, exist_ok=True)
    ex.export_encoder_model_onnx(ex.OnnxEncoder(m.encoder, m.joiner.encoder_proj), out_dir / "encoder.onnx", 13)
    ex.export_decoder_model_onnx(ex.OnnxDecoder(m.decoder, m.joiner.decoder_proj), out_dir / "decoder.onnx", 13)
    ex.export_joiner_model_onnx(ex.OnnxJoiner(m.joiner.output_linear), out_dir / "joiner.onnx", 13)
    for name, ops in (("encoder", ["MatMul"]), ("decoder", ["MatMul", "Gather"]), ("joiner", ["MatMul"])):
        quantize_dynamic(model_input=out_dir / f"{name}.onnx", model_output=out_dir / f"{name}.int8.onnx",
                         op_types_to_quantize=ops, weight_type=QuantType.QInt8)
    (out_dir / "tokens.txt").write_text("".join(f"{sp.id_to_piece(i)} {i}\n" for i in range(sp.get_piece_size())),
                                        encoding="utf-8")


def onnx_check(onnx_dir, items, sp):
    """Decode with the exported INT8 files through ONNX Runtime, as the app does."""
    import onnxruntime as ort
    d = Path(onnx_dir)
    s = lambda n: ort.InferenceSession(str(d / f"{n}.int8.onnx"), providers=["CPUExecutionProvider"])
    enc, dec, joi = s("encoder"), s("decoder"), s("joiner")
    md = enc.get_modelmeta().custom_metadata_map
    T, shift = int(md["T"]), int(md["decode_chunk_len"])
    assert (T, shift) == (23, 16), md  # 160 ms
    out = []
    for it in items:
        feats = it["eval_feats"]
        states = {i.name: np.zeros([x if isinstance(x, int) else 1 for x in i.shape],
                                   dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
        hyp = [0, 0]
        dout = dec.run(None, {"y": np.array([hyp[-2:]], dtype=np.int64)})[0]
        done = 0
        while len(feats) - done >= T:
            o = enc.run(None, {"x": feats[done:done + T][None], **states})
            states = dict(zip(states, o[1:]))
            done += shift
            for frame in o[0][0]:
                tok = int(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0].argmax())
                if tok:
                    hyp.append(tok)
                    dout = dec.run(None, {"y": np.array([hyp[-2:]], dtype=np.int64)})[0]
        out.append((it["text"], sp.decode(hyp[2:])))
    return cer_wer(out)


# ---------------------------------------------------------------- main

def find_previous(name):
    """This notebook's earlier output, attached as a Kaggle input to resume."""
    hits = sorted(Path("/kaggle/input").rglob(name)) if Path("/kaggle/input").exists() else []
    return hits[0] if hits else None


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--work", default="/kaggle/working")
    p.add_argument("--epochs", type=int, default=30, help="total over all sessions")
    p.add_argument("--lr", type=float, default=1.5e-3)
    p.add_argument("--max-frames", type=int, default=14000, help="padded feature frames per batch (100/s); 40000 ran out of T4 memory in the loss")
    p.add_argument("--delay-penalty", type=float, default=0.015, help="icefall's value for low-latency streaming")
    p.add_argument("--select", default="sorani", help="variety whose dev CER picks the best checkpoint, or 'mean'")
    p.add_argument("--kosar-hours", type=float, default=0, help="KOSAR Sorani hours to add (0 = off; needs HF_TOKEN secret)")
    p.add_argument("--zainab-dir", default="/kaggle/input", help="searched for the owner's Zainab upload")
    p.add_argument("--hours", type=float, default=5.0, help="stop training after this, leaving time to export")
    p.add_argument("--cv-dir", default="/kaggle/input", help="searched for Common Voice */ckb|kmr/validated.tsv")
    p.add_argument("--smoke", action="store_true", help="Mac CPU check: local files, random init, no downloads")
    p.add_argument("--icefall-dir")
    p.add_argument("--fleurs-dir", help="local FLEURS ckb files (smoke)")
    p.add_argument("--test-audio", help="local .scratch/test-audio, standing in for train parquets (smoke)")
    p.add_argument("--holdout", default="holdout.json")
    a = p.parse_args()
    t_start = time.time()
    random.seed(0)
    work = Path(a.work)
    work.mkdir(parents=True, exist_ok=True)
    setup_code(a.icefall_dir or work / "icefall")
    import torch
    torch.manual_seed(0)
    device = torch.device("cuda" if torch.cuda.is_available() and not a.smoke else "cpu")
    log("device", device, torch.cuda.get_device_name(0) if device.type == "cuda" else "")
    holdout = json.loads(Path(a.holdout).read_text())

    # Data. Smoke: 20 local FLEURS dev clips as Sorani, slices of the local test parquets as the rest.
    if a.smoke:
        ta = Path(a.test_audio)
        local = {"kobani": [ta / "fleurs-kobani/test-00000-of-00002.parquet"],
                 "kobani_dev": [ta / "fleurs-kobani/test-00001-of-00002.parquet"],
                 "dolma_southern": [ta / "dolma-speech/southern_kurdish_test-00000-of-00001.parquet"],
                 "dolma_hawrami": [ta / "dolma-speech/hawrami_test-00000-of-00001.parquet"],
                 "hawrami_speech": [ta / "hawrami-speech/test-00000-of-00001.parquet"]}
        rows = load_parquets(work, holdout, local)
        holdout = {k: {"speakers": [], "sentences": []} for k in holdout}  # the stand-ins are test clips
        ddir = Path(a.fleurs_dir)
        fl = fleurs_rows(ddir, "dev", "dev", holdout)
        fl_train, fl_dev = fl[:14], fl[14:]
    else:
        rows = load_parquets(work, holdout)
        ddir = work / "fleurs"
        setup_data(ddir, ["train", "dev"])
        fl_train, fl_dev = fleurs_rows(ddir, "train", "train", holdout), fleurs_rows(ddir, "dev", "dev", holdout)
    train, dev, report = split_rows(rows, holdout)
    cv = [] if a.smoke else cv_rows(a.cv_dir, holdout)
    extra = []
    for name, load in (("Zainab", lambda: zainab_rows(a.zainab_dir, holdout)),
                       ("KOSAR", lambda: kosar_rows(work, a.kosar_hours, holdout) if a.kosar_hours else [])):
        if a.smoke:
            break
        try:  # optional data: a failure is logged, never fatal
            extra += load()
        except Exception as e:
            log(f"{name} skipped: {type(e).__name__}: {e}")
    train += fl_train + cv + extra
    dev += fl_dev[:150]
    report["fleurs_ckb"] = {"train_hours": round(sum(len(r["audio"]) for r in fl_train) / 16000 / 3600, 2)}
    report["common_voice"] = {"clips": len(cv)}
    for s in ("zainab", "kosar"):
        report[s] = {"train_hours": round(sum(len(r["audio"]) for r in extra if r["source"] == s) / 16000 / 3600, 2)}
    del rows

    # Tokenizer: kept from the first session so checkpoints stay compatible.
    bpe = work / "bpe.model"
    prev = find_previous("bpe.model")
    if not bpe.exists() and prev:
        shutil.copy(prev, bpe)
    if bpe.exists():
        import sentencepiece as spm
        sp = spm.SentencePieceProcessor(model_file=str(bpe))
    else:
        sp = train_tokenizer([train_norm(r["text"]) for r in train], work / "bpe")
    for r in train:
        r["tokens"] = sp.encode(train_norm(r["text"]))
    n0 = len(train)
    train = [r for r in train if r["tokens"] and len(r["audio"]) <= MAX_SECONDS * 16000
             and ((len(r["audio"]) // 160 - 7) // 2 + 1) // 2 >= len(r["tokens"])]
    log(f"train: {len(train)} clips ({n0 - len(train)} too long or too fast), "
        f"{sum(len(r['audio']) for r in train) / 16000 / 3600:.1f} h; dev {len(dev)} clips")
    for v in VARIETIES:
        log(f"  {v}: {sum(len(r['audio']) for r in train if r['variety'] == v) / 16000 / 3600:.1f} h train, "
            f"{sum(r['variety'] == v for r in dev)} dev")
    if a.smoke:  # 12 clips: one per variety, then the first 8
        dev = [next(d for d in dev if d["variety"] == v) for v in VARIETIES] + dev[:8]
    for r in dev:
        r["eval_feats"] = fbank(r["audio"].astype(np.float32) / 32768, tail=True)

    model = build_model().to(device)
    model.delay_penalty = a.delay_penalty
    set_batch_count(model, 100_000)  # the base is long past icefall's warm-up schedules
    results = {"base": "desh2608 stateless7-streaming-small @be162ec (Apache-2.0)", "step_ms": 160,
               "data": report, "sessions": [], "epochs": []}
    ckpt = work / "ckpt160.pt"
    if not ckpt.exists() and find_previous("ckpt160.pt"):
        shutil.copy(find_previous("ckpt160.pt"), ckpt)
        for name in ("best160.pt", "results160.json"):
            if find_previous(name):
                shutil.copy(find_previous(name), work / name)
    opt = torch.optim.AdamW(model.parameters(), lr=a.lr, weight_decay=1e-6)
    scaler = torch.amp.GradScaler("cuda", enabled=device.type == "cuda")
    rng = random.Random(0)
    steps_per_epoch = len(batches(train, a.max_frames, random.Random(0)))
    total = steps_per_epoch * a.epochs
    warmup = min(1000, total // 10 + 1)
    sched = torch.optim.lr_scheduler.LambdaLR(
        opt, lambda s: min(1.0, (s + 1) / warmup) * max(0.02, 0.5 * (1 + math.cos(math.pi * min(1.0, s / total)))))
    epoch, step_in_epoch, best = 0, 0, None
    if ckpt.exists():
        c = torch.load(ckpt, map_location=device, weights_only=False)
        model.load_state_dict(c["model"]); opt.load_state_dict(c["opt"]); sched.load_state_dict(c["sched"])
        scaler.load_state_dict(c["scaler"])
        epoch, step_in_epoch, best, results = c["epoch"], c["step"], c["best"], c["results"]
        rng.setstate(c["rng"])
        log(f"resumed at epoch {epoch + 1}, step {step_in_epoch}; best {best}")
    else:
        if not a.smoke:
            load_base(model, fetch(BASE, work / "base" / "pretrained.pt", BASE_SHA))
        best = {"score": 9.9, "select": a.select, "epoch": 0}
    results["sessions"].append({"started": time.strftime("%Y-%m-%d %H:%M"), "epoch": epoch, "step": step_in_epoch})

    def save():
        torch.save({"model": model.state_dict(), "opt": opt.state_dict(), "sched": sched.state_dict(),
                    "scaler": scaler.state_dict(), "epoch": epoch, "step": step_in_epoch, "best": best,
                    "results": results, "rng": rng.getstate()}, ckpt)

    loader_kw = dict(collate_fn=collate, num_workers=0 if a.smoke else 4, persistent_workers=False)
    model.train()
    last_save, out_of_time = time.time(), False
    while epoch < a.epochs and not out_of_time:
        state = rng.getstate()
        groups = batches(train, a.max_frames, rng)
        if a.smoke:
            groups = groups[:2]
        loader = torch.utils.data.DataLoader(TrainSet(train), batch_sampler=groups[step_in_epoch:], **loader_kw)
        losses = []
        for feats, lens, targets, tlens in loader:
            feats, lens, targets, tlens = feats.to(device), lens.to(device), targets.to(device), tlens.to(device)
            with torch.autocast(device.type, dtype=torch.float16, enabled=device.type == "cuda"):
                loss = model(feats, lens, targets, tlens)
            opt.zero_grad(set_to_none=True)
            scaler.scale(loss).backward()
            scaler.unscale_(opt)
            torch.nn.utils.clip_grad_norm_(model.parameters(), 5.0)
            scaler.step(opt); scaler.update(); sched.step()
            losses.append(loss.item())
            step_in_epoch += 1
            if step_in_epoch % 100 == 0:
                log(f"epoch {epoch + 1} step {step_in_epoch}/{len(groups)} loss {np.mean(losses[-100:]):.3f} "
                    f"lr {sched.get_last_lr()[0]:.2e}")
            if time.time() - last_save > 1800:
                rng_now = rng.getstate(); rng.setstate(state)  # a resume rebuilds this epoch's order
                save(); rng.setstate(rng_now); last_save = time.time()
            if time.time() - t_start > a.hours * 3600:
                out_of_time = True
                rng.setstate(state)
                log("time limit reached: saving to resume next session")
                break
        if out_of_time:
            break
        epoch, step_in_epoch = epoch + 1, 0
        m, _ = evaluate(model, dev, sp, device)
        results["epochs"].append({"epoch": epoch, "loss": float(np.mean(losses)) if losses else None, "dev": m})
        log(f"epoch {epoch} dev {m}")
        score = m["mean_cer"] if a.select == "mean" else m[a.select]["cer"]
        if score < best["score"]:
            best = {"score": score, "select": a.select, "epoch": epoch}
            torch.save(model.state_dict(), work / "best160.pt")
        save(); last_save = time.time()
    save()

    # Export the best model so far; every session leaves a usable app model.
    if (work / "best160.pt").exists():
        model.load_state_dict(torch.load(work / "best160.pt", map_location=device))
    final, preds = evaluate(model, dev, sp, device)
    results["best"] = {**best, "dev": final}
    log("best so far", results["best"])
    out = work / "ekv-live160"
    export_onnx(model, out, sp)
    results["best"]["onnx_int8_dev"] = onnx_check(out, dev[:40], sp)
    log("ONNX int8 check on 40 dev clips (CER, WER)", results["best"]["onnx_int8_dev"])
    (work / "results160.json").write_text(json.dumps(results, ensure_ascii=False, indent=1))
    (out / "results.json").write_text(json.dumps({**results, "dev_predictions": preds}, ensure_ascii=False, indent=1))
    for f in out.glob("*.onnx"):
        if not f.name.endswith(".int8.onnx"):
            f.unlink()
    for f in out.glob("*.int8.onnx"):
        f.rename(out / f.name.replace(".int8", ""))  # the app reads encoder.onnx, decoder.onnx, joiner.onnx
    shutil.make_archive(str(work / "ekv-live160"), "zip", out)
    shutil.rmtree(work / "data", ignore_errors=True)
    shutil.rmtree(work / "fleurs", ignore_errors=True)
    log(f"DONE. epoch {epoch}/{a.epochs}; mean dev CER {final['mean_cer']:.2%}. Rerun with this output attached to continue.")


if __name__ == "__main__":
    main()
