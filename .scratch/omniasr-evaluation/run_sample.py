"""Transcribe a local recording or evaluate the bundled Hawrami clip with Meta OmniASR."""

import argparse
import hashlib
import json
from pathlib import Path
import sys
from time import perf_counter


ROOT = Path(__file__).resolve().parent
REVISION = "bf1698a8f6979db673a8bb5f059d03b82d5c7376"
CHECKPOINT = "omniASR-LLM-300M.pt"
TOKENIZER = "omniASR_tokenizer.model"
CHECKPOINT_SHA = "8adcc03f99c8024de99e92fa15fd1b691faf0faf3ed46ebd524c7a2642f2c1cf"
TOKENIZER_SHA = "b954cc166b0c9e0271b953fa226fa27ca706a25b7029e84579fe2c60a2b451fe"


def verify(path: Path, expected: str) -> None:
    with path.open("rb") as file:
        digest = hashlib.file_digest(file, "sha256").hexdigest()
    if digest != expected:
        raise SystemExit(f"SHA-256 mismatch for {path}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", choices=("cpu", "mps"), default="cpu")
    parser.add_argument("--beam-size", type=int, choices=range(1, 6), default=5)
    parser.add_argument("--audio", type=Path, help="Transcribe a local WAV without reference scoring")
    parser.add_argument("--dtype", choices=("bfloat16", "float16"), default="bfloat16")
    args = parser.parse_args()
    checkpoint = ROOT / "local" / CHECKPOINT
    tokenizer = ROOT / "local" / TOKENIZER
    if not checkpoint.is_file() or checkpoint.stat().st_size != 6_510_586_312:
        raise SystemExit(f"The 6,510,586,312-byte checkpoint is missing or incomplete at {checkpoint}")

    audio = args.audio
    if audio is None:
        manifest = json.loads((ROOT / "samples/manifest.json").read_text(encoding="utf-8"))
        audio = (ROOT / "samples" / manifest["audio"]).resolve()
        verify(audio, manifest["sha256"])
    elif not audio.is_file():
        parser.error("Audio file missing")
    print("Verifying local model files…", file=sys.stderr)
    verify(checkpoint, CHECKPOINT_SHA)
    verify(tokenizer, TOKENIZER_SHA)

    import editdistance
    import torch
    from fairseq2.assets.card import AssetCard
    from fairseq2.assets.store import get_asset_store
    from fairseq2.data.tokenizers.hub import load_tokenizer
    from fairseq2.models.hub import load_model
    from omnilingual_asr.models.inference.pipeline import ASRInferencePipeline
    from omnilingual_asr.models.wav2vec2_llama.config import Wav2Vec2LlamaBeamSearchConfig

    card = get_asset_store().retrieve_card("omniASR_LLM_300M")
    local_model = AssetCard(card.name, {"checkpoint": checkpoint.as_uri(), "restrict": True}, base=card)
    card = get_asset_store().retrieve_card("omniASR_tokenizer_v1")
    local_tokenizer = AssetCard(card.name, {"tokenizer": tokenizer.as_uri()}, base=card)

    device = torch.device(args.device)
    dtype = getattr(torch, args.dtype)
    torch.set_num_threads(4)
    start = perf_counter()
    print("Loading OmniASR…", file=sys.stderr)
    model = load_model(local_model, device=device, dtype=dtype, mmap=True, progress=False)
    pipeline = ASRInferencePipeline(
        None, model=model, tokenizer=load_tokenizer(local_tokenizer), device=device, dtype=dtype,
        beam_search_config=Wav2Vec2LlamaBeamSearchConfig(nbest=args.beam_size),
    )
    load_seconds = perf_counter() - start
    print("Transcribing audio…", file=sys.stderr)
    start = perf_counter()
    (prediction,) = pipeline.transcribe([audio], batch_size=1)
    seconds = perf_counter() - start
    if args.audio is not None:
        print(json.dumps({
            "prediction": prediction.strip(),
            "load_ms": round(load_seconds * 1000),
            "inference_ms": round(seconds * 1000),
        }, ensure_ascii=False))
        return
    reference = (ROOT / "samples" / manifest["transcript"]).read_text(encoding="utf-8").strip()
    edits = editdistance.eval(reference, prediction.strip())
    print(json.dumps({
        "model": "facebook/omniASR-LLM-300M",
        "revision": REVISION,
        "device": str(device),
        "dtype": str(dtype),
        "beam_size": args.beam_size,
        "language_prompt": None,
        "sample_sha256": manifest["sha256"],
        "audio_seconds": manifest["duration_seconds"],
        "load_seconds": round(load_seconds, 3),
        "inference_seconds": round(seconds, 3),
        "reference": reference,
        "prediction": prediction,
        "raw_character_edits": edits,
        "raw_reference_characters": len(reference),
    }, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
