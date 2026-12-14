"""Run one short Kurdish clip against a local Whisper checkpoint on the Mac."""

import argparse
import json
from pathlib import Path
from time import perf_counter
import wave


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", type=Path, help="Directory containing local safetensors and processor files")
    parser.add_argument("audio", type=Path, help="Mono 16 kHz, 16-bit PCM WAV under 30 seconds")
    parser.add_argument("reference", type=Path, help="UTF-8 reference transcript")
    args = parser.parse_args()

    if not (args.model / "model.safetensors").is_file():
        parser.error("the local model directory must contain model.safetensors")
    reference = args.reference.read_text(encoding="utf-8").strip()
    if not reference:
        parser.error("the reference transcript is empty")
    with wave.open(str(args.audio), "rb") as audio:
        if (audio.getnchannels(), audio.getframerate(), audio.getsampwidth()) != (1, 16000, 2):
            parser.error("expected mono 16 kHz, 16-bit PCM WAV")
        frames = audio.getnframes()
        if not 0 < frames < 30 * 16000:
            parser.error("expected a non-empty audio clip shorter than 30 seconds")
        pcm = audio.readframes(frames)

    import numpy as np
    import torch
    import transformers
    from transformers import AutoModelForSpeechSeq2Seq, AutoProcessor

    samples = np.frombuffer(pcm, dtype="<i2").astype(np.float32) / 32768
    torch.set_num_threads(2)
    processor = AutoProcessor.from_pretrained(args.model, local_files_only=True)
    model = AutoModelForSpeechSeq2Seq.from_pretrained(
        args.model, local_files_only=True, use_safetensors=True
    ).eval()
    started = perf_counter()
    features = processor(samples, sampling_rate=16000, return_attention_mask=True, return_tensors="pt")
    with torch.inference_mode():
        tokens = model.generate(**features)
    prediction = processor.batch_decode(tokens, skip_special_tokens=True)[0].strip()
    elapsed = perf_counter() - started
    duration = frames / 16000
    print(json.dumps({
        "reference": reference,
        "prediction": prediction,
        "literal_match": reference == prediction,
        "audio_seconds": round(duration, 3),
        "processing_seconds_excluding_load": round(elapsed, 3),
        "processing_rtf": round(elapsed / duration, 3),
        "device": "cpu",
        "threads": torch.get_num_threads(),
        "torch": torch.__version__,
        "transformers": transformers.__version__,
    }, ensure_ascii=False, indent=2))
    return 0 if prediction else 1


if __name__ == "__main__":
    raise SystemExit(main())
