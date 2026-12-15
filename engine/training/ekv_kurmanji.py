#!/usr/bin/env python3
"""Fine-tune the app's Kurmanji model (samil24/whisper-small-kurmanji-v10, Apache-2.0) on more Common Voice.

Data: the open Common Voice 15 Kurmanji copy on Hugging Face (fsicoli/common_voice_15_0, CC-0), fetched inside
the session and not kept in the output. The base has very likely seen part of Common Voice, so:
  - dev = speakers found only in "other" (no validated clips), never trained on; it picks the best step;
  - CV's own dev and test clips and sentences stay out;
  - at most --speaker-minutes per speaker (10 speakers hold 34 of the 62 validated hours);
  - half the examples join several clips of one speaker, because the app hears long speech, not single prompts.
The real check is WOWA Ankara (30 speakers) on the Mac. It is not used here.
If no step beats the starting model on dev, nothing is exported.
"""
import argparse, csv, io, json, math, random, tarfile, time, urllib.request
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

SR = 16000
CV = "https://huggingface.co/datasets/fsicoli/common_voice_15_0/resolve/09f19a8a98229c26c2c6eaf5cb6419636cc1497d/"
BASE, BASE_REV = "samil24/whisper-small-kurmanji-v10", "01ca81023ffb9b2d9133a00129c76fa4f5c4e409"
T0 = time.time()


def log(*a):
    print(f"[{(time.time() - T0) / 60:6.1f} min]", *a, flush=True)


# ---------------------------------------------------------------- text and scoring

def norm(text):
    """Same rules as engine/evals/asr/score.py, plus lower case (the model writes capitals)."""
    import unicodedata
    text = unicodedata.normalize("NFC", text).lower()
    return " ".join("".join(c for c in text if unicodedata.category(c)[0] != "P" and unicodedata.category(c) != "Cf").split())


def distance(a, b):
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        new = [i]
        for j, y in enumerate(b, 1):
            new.append(min(new[j - 1] + 1, row[j] + 1, row[j - 1] + (x != y)))
        row = new
    return row[-1]


def latin(text):
    return bool(text.strip()) and all(ord(c) < 0x250 or not c.isalpha() for c in text)


# ---------------------------------------------------------------- data

def fetch(path, dest):
    if not dest.exists():
        tmp = dest.with_suffix(".part")
        with urllib.request.urlopen(CV + path) as r, open(tmp, "wb") as f:
            while chunk := r.read(1 << 22):
                f.write(chunk)
        tmp.rename(dest)
    return dest


def read_tsv(path):
    return list(csv.DictReader(open(path, encoding="utf-8"), delimiter="\t", quoting=csv.QUOTE_NONE))


def choose(splits, minutes, dur, seed=0):
    """Pick train and dev rows. Returns (train, dev); no speaker, clip or sentence is in both."""
    held = splits["dev"] + splits["test"]
    held_clips, held_text = {r["path"] for r in held}, {norm(r["sentence"]) for r in held}
    known = {r["client_id"] for r in splits["validated"]}
    ok = lambda r: latin(r["sentence"]) and 1.0 <= dur.get(r["path"], 0) <= 20
    dev = [r for r in splits["other"] if r["client_id"] not in known and r["down_votes"] == "0" and ok(r)]
    dev_text = {norm(r["sentence"]) for r in dev}
    rows = [r for r in splits["validated"] if ok(r)] + [r for r in splits["other"]
            if r["client_id"] in known and r["down_votes"] == "0" and ok(r)]
    random.Random(seed).shuffle(rows)
    used, seen, train = defaultdict(float), set(), []
    for r in rows:
        t = norm(r["sentence"])
        if r["path"] in held_clips or r["path"] in seen or t in held_text or t in dev_text:
            continue
        if used[r["client_id"]] >= minutes * 60:
            continue
        used[r["client_id"]] += dur[r["path"]]; seen.add(r["path"]); train.append(r)
    return train, dev


def decode(data):
    import soundfile as sf
    audio, rate = sf.read(io.BytesIO(data), dtype="float32", always_2d=True)
    audio = audio.mean(1)
    if rate != SR:
        import torch, torchaudio
        audio = torchaudio.functional.resample(torch.from_numpy(audio), rate, SR).numpy()
    return (np.clip(audio, -1, 1) * 32767).astype(np.int16)


def load_audio(tars, wanted):
    """{clip name: int16 audio} for the wanted clips."""
    out, bad = {}, 0
    with ThreadPoolExecutor(4) as pool:
        for tar in tars:
            jobs = []
            with tarfile.open(tar) as t:
                for m in t:
                    name = Path(m.name).name
                    if m.isfile() and name in wanted and name not in out:
                        jobs.append((name, pool.submit(decode, t.extractfile(m).read())))
            for name, job in jobs:
                try:
                    out[name] = job.result()
                except Exception:
                    bad += 1
            log(tar.name, len(out), "clips decoded,", bad, "failed")
    return out


def join_by_speaker(rows, audio, rng, share, lo=8, hi=26):
    """Examples as lists of rows: `share` of the clips are joined into lo to hi second pieces of one speaker."""
    by = defaultdict(list)
    for r in rows:
        by[r["client_id"]].append(r)
    out = []
    for rs in by.values():
        rng.shuffle(rs)
        i = 0
        while i < len(rs):
            group, total, goal = [rs[i]], len(audio[rs[i]["path"]]) / SR, rng.uniform(lo, hi)
            i += 1
            if rng.random() < share:
                while i < len(rs) and total + len(audio[rs[i]["path"]]) / SR + 0.5 <= goal:
                    total += len(audio[rs[i]["path"]]) / SR + 0.5
                    group.append(rs[i]); i += 1
            out.append(group)
    rng.shuffle(out)
    return out


def render(group, audio, rng=None):
    parts = []
    for r in group:
        if parts:
            parts.append(np.zeros(int(SR * (rng.uniform(0.05, 0.5) if rng else 0.25)), np.float32))
        parts.append(audio[r["path"]].astype(np.float32) / 32768)
    x = np.concatenate(parts)
    if rng:
        if rng.random() < 0.3:  # speed and pitch, 0.9x to 1.1x
            n = int(len(x) / rng.uniform(0.9, 1.1))
            x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x).astype(np.float32)
        if rng.random() < 0.4:  # white or brown-ish noise, 5 to 25 dB
            noise = np.random.default_rng(rng.getrandbits(32)).standard_normal(len(x)).astype(np.float32)
            if rng.random() < 0.5:
                noise = np.convolve(noise, np.ones(16, np.float32) / 16, "same")
            gain = math.sqrt((np.mean(x ** 2) + 1e-9) / (np.mean(noise ** 2) * 10 ** (rng.uniform(5, 25) / 10)))
            x = x + gain * noise
        x = x * rng.uniform(0.5, 1.0) / max(1e-3, float(np.abs(x).max()))
    return x[:30 * SR], " ".join(r["sentence"].strip() for r in group)


# ---------------------------------------------------------------- model

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--work", default="/kaggle/working")
    p.add_argument("--cache", default="/tmp/cv")
    p.add_argument("--hours", type=float, default=5.0, help="training time, without data loading")
    p.add_argument("--lr", type=float, default=1e-5)
    p.add_argument("--batch", type=int, default=8, help="per GPU; 16 runs out of memory on a T4")
    p.add_argument("--speaker-minutes", type=float, default=45)
    p.add_argument("--eval-minutes", type=float, default=25)
    p.add_argument("--smoke", action="store_true", help="dev tar only, a few steps: checks every stage")
    a = p.parse_args()
    import torch
    from torch.utils.data import DataLoader, Dataset
    from transformers import WhisperFeatureExtractor, WhisperForConditionalGeneration, WhisperTokenizer
    assert torch.cuda.is_available(), "no GPU"
    torch.manual_seed(0)
    work, cache = Path(a.work), Path(a.cache)
    work.mkdir(exist_ok=True, parents=True); cache.mkdir(exist_ok=True, parents=True)

    splits = {n: read_tsv(fetch(f"transcript/kmr/{n}.tsv", cache / f"{n}.tsv")) for n in ("validated", "dev", "test", "other")}
    dur = {}
    for r in csv.reader(open(fetch("transcript/kmr/clip_durations.tsv", cache / "dur.tsv"), encoding="utf-8"), delimiter="\t"):
        if len(r) > 1 and r[1].isdigit():
            dur[r[0]] = int(r[1]) / 1000
    if a.smoke:
        tars, rows = [fetch("audio/kmr/dev/kmr_dev_0.tar", cache / "dev.tar")], splits["dev"]
        train, dev = rows[:400], rows[-40:]
    else:
        train, dev = choose(splits, a.speaker_minutes, dur)
        assert not {r["client_id"] for r in train} & {r["client_id"] for r in dev}
        tars = [fetch(f"audio/kmr/{n}/kmr_{n}_0.tar", cache / f"{n}.tar") for n in ("validated", "other", "train")]  # each clip sits in one tar
    audio = load_audio(tars, {r["path"] for r in train + dev})
    train, dev = [r for r in train if r["path"] in audio], [r for r in dev if r["path"] in audio]
    for name, rs in (("train", train), ("dev", dev)):
        log(name, len(rs), "clips", round(sum(len(audio[r["path"]]) for r in rs) / SR / 3600, 2), "h",
            len({r["client_id"] for r in rs}), "speakers")
    assert len(train) >= (300 if a.smoke else 18000) and len(dev) >= (30 if a.smoke else 300), "too little data"

    fe = WhisperFeatureExtractor.from_pretrained(BASE, revision=BASE_REV)
    tok = WhisperTokenizer.from_pretrained(BASE, revision=BASE_REV)
    model = WhisperForConditionalGeneration.from_pretrained(BASE, revision=BASE_REV, torch_dtype=torch.float32).cuda()
    model.config.forced_decoder_ids = model.generation_config.forced_decoder_ids = None
    model.config.apply_spec_augment = True
    model.config.mask_time_prob, model.config.mask_feature_prob = 0.05, 0.05
    # The app decodes with -l tr (Whisper has no Kurdish token), so training uses the same prompt.
    prompt = tok.convert_tokens_to_ids(["<|startoftranscript|>", "<|tr|>", "<|transcribe|>", "<|notimestamps|>"])
    eot = tok.convert_tokens_to_ids("<|endoftext|>")
    assert prompt == [50258, 50268, 50359, 50363] and eot == 50257, (prompt, eot)

    class Data(Dataset):
        def __init__(self, groups, augment):
            self.groups, self.augment = groups, augment

        def __len__(self):
            return len(self.groups)

        def __getitem__(self, i):
            x, text = render(self.groups[i], audio, random.Random(random.getrandbits(48)) if self.augment else None)
            ids = prompt + tok(text, add_special_tokens=False).input_ids[:400] + [eot]
            return fe(x, sampling_rate=SR, return_tensors="np").input_features[0], ids, text

    def collate(batch):
        feats = torch.from_numpy(np.stack([b[0] for b in batch])).float()
        n = max(len(b[1]) for b in batch) - 1
        inp, lab = torch.full((len(batch), n), eot), torch.full((len(batch), n), -100)
        for i, (_, ids, _) in enumerate(batch):
            inp[i, :len(ids) - 1] = torch.tensor(ids[:-1])
            lab[i, len(prompt) - 1:len(ids) - 1] = torch.tensor(ids[len(prompt):])  # score only the text and the end token
        return feats, inp, lab, [b[2] for b in batch]

    class Loss(torch.nn.Module):
        def __init__(self):
            super().__init__()
            self.m = model

        def forward(self, feats, inp, lab):
            with torch.autocast("cuda", dtype=torch.float16):
                logits = self.m(input_features=feats, decoder_input_ids=inp).logits
            per = torch.nn.functional.cross_entropy(logits.float().flatten(0, 1), lab.flatten(), ignore_index=-100, reduction="sum")
            return per.unsqueeze(0), (lab != -100).sum().unsqueeze(0)

    dev_sets = {"clips": [[r] for r in dev][:400], "joined": join_by_speaker(list(dev), audio, random.Random(1), 1.0)[:150]}

    @torch.no_grad()
    def evaluate():
        model.eval()
        res = {}
        for name, groups in dev_sets.items():
            edits = units = 0
            sample = None
            for feats, _, _, texts in DataLoader(Data(groups, False), batch_size=16, num_workers=2, collate_fn=collate):
                with torch.autocast("cuda", dtype=torch.float16):
                    out = model.generate(input_features=feats.cuda(), language="tr", task="transcribe", num_beams=1,
                                         do_sample=False, max_new_tokens=400)
                for ref, hyp in zip(texts, tok.batch_decode(out, skip_special_tokens=True)):
                    r, h = norm(ref), norm(hyp)
                    edits += distance(r, h); units += len(r); sample = sample or (r, h)
            res[name] = edits / units
            log(f"dev {name}: CER {edits / units:.2%} on {len(groups)} | ref: {sample[0][:90]} | hyp: {sample[1][:90]}")
        res["mean"] = sum(res.values()) / len(res)
        return res

    history = [dict(step=0, **evaluate())]
    best = history[0]["mean"]
    opt = torch.optim.AdamW(model.parameters(), lr=a.lr, betas=(0.9, 0.98), weight_decay=0.01)
    scaler = torch.amp.GradScaler("cuda")
    net = torch.nn.DataParallel(Loss())
    gpus = torch.cuda.device_count()
    log("GPUs", gpus, "batch", a.batch * gpus)
    limit, start, paused, last_eval, step, bad = a.hours * 3600, time.time(), 0.0, time.time(), 0, 0
    spent = lambda: time.time() - start - paused
    epoch, done, total, count = 0, False, 0.0, 0
    while not done:
        groups = join_by_speaker(list(train), audio, random.Random(100 + epoch), 0.5)
        log("epoch", epoch, len(groups), "examples")
        for feats, inp, lab, _ in DataLoader(Data(groups, True), batch_size=a.batch * gpus, num_workers=4, collate_fn=collate,
                                             drop_last=True, pin_memory=True,
                                             worker_init_fn=lambda w: random.seed(torch.initial_seed() % 2 ** 32)):
            model.train()
            for g in opt.param_groups:
                g["lr"] = a.lr * min(1, (step + 1) / 200) * max(0.02, 1 - spent() / limit)
            losses, tokens = net(feats.cuda(), inp.cuda(), lab.cuda())
            loss = losses.sum() / tokens.sum()
            if not torch.isfinite(loss):
                bad += 1
                opt.zero_grad(set_to_none=True)
                assert bad < 20, "loss is not finite"
                continue
            scaler.scale(loss).backward()
            scaler.unscale_(opt)
            torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            scaler.step(opt); scaler.update(); opt.zero_grad(set_to_none=True)
            step += 1; total += loss.item(); count += 1
            if step % 50 == 0 or a.smoke:
                log(f"step {step} loss {total / count:.3f} lr {opt.param_groups[0]['lr']:.1e} {spent() / step:.2f} s/step")
                total, count = 0.0, 0
            done = spent() >= limit or (a.smoke and step >= 4)
            if done or time.time() - last_eval > a.eval_minutes * 60:
                t = time.time()
                history.append(dict(step=step, epoch=epoch, **evaluate()))
                if history[-1]["mean"] < best or a.smoke:
                    best = min(best, history[-1]["mean"])
                    model.save_pretrained(work / "best"); tok.save_pretrained(work / "best"); fe.save_pretrained(work / "best")
                    log(f"saved step {step}")
                (work / "history.json").write_text(json.dumps(history, indent=1))
                last_eval = time.time(); paused += last_eval - t
            if done:
                break
        epoch += 1
    (work / "history.json").write_text(json.dumps(history, indent=1))
    log("finished. start", f"{history[0]['mean']:.2%}", "best", f"{best:.2%}", "steps", step)


if __name__ == "__main__":
    main()
