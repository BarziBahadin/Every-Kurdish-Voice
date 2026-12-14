# Day 1 local Kurdish transcription

**Verified 12 December 2026.** An Apple M1 Mac transcribed one real Hawrami clip locally using CPU inference with network access disabled in the model libraries. Both runs returned the same Hawrami text. The prediction differed from the dataset reference in spelling, punctuation and spacing. The recording decoded to 3.60 seconds. The two observed processing times were 1.91 s and 13.88 s, excluding model load. The timings varied on this single clip and are preliminary. The test establishes local inference for this example. Independent speaker coverage, streaming and iPhone performance still need measurement. [First run](hawrami-result.json) · [Repeat run](hawrami-repeat.json)

## Exact inputs

- **Primary** `razhan/whisper-base-hawrami-transcription` at `39c8550d6e1ec29b48c0b9f7c8cdaad346f44874`. The publisher labels the checkpoint Apache-2.0. This run used the model's bundled Persian decoder prompt with task `transcribe`, as selected by its fine-tuned generation configuration. The requested output on this input is Hawrami text. [Pinned model card](https://huggingface.co/razhan/whisper-base-hawrami-transcription/blob/39c8550d6e1ec29b48c0b9f7c8cdaad346f44874/README.md)
- **Reference** Razhan Hameed et al., DOLMA-speech, CC BY 4.0. Hugging Face viewer snapshot `43d6ebcb40d354dc2e152355b61f8882584ae19b`, `hawrami/test`, row `0`, sample ID `5381`, `voice_10007.mp3`. The source recording was decoded to mono 16 kHz, 16-bit PCM using `miniaudio` 1.61 in a temporary directory. The original sample and the human reference come from the dataset release. The model was trained on DOLMA Hawrami and speaker independence has not been verified for this sample. [Dataset card and attribution](https://huggingface.co/datasets/razhan/DOLMA-speech) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- **Fallback** `razhan/whisper-base-sdh` at `e2f5fb42ffe637f58544d20a37132f8677b05095`, labelled Apache-2.0. Metadata verified. Its target is Southern Kurdish, so run it against its own matching reference clip. [Pinned fallback model card](https://huggingface.co/razhan/whisper-base-sdh/blob/e2f5fb42ffe637f58544d20a37132f8677b05095/README.md)

Model and audio download files stay in this directory's ignored `assets/` folder. [Input checksums](checksums.sha256)

## Repeat the run

From this directory, use the recorded local files and the existing Command Line Tools Python interpreter. The benchmark uses PyTorch 2.8.0, Transformers 4.57.3, NumPy 2.0.2 and two CPU threads.

```sh
shasum -a 256 -c checksums.sha256
HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1 \
  /Library/Developer/CommandLineTools/usr/bin/python3 transcribe.py \
  assets/hawrami-39c8550 assets/hawrami.wav assets/hawrami-reference.txt
```

The reported duration, processing time and real-time factor come from the local PCM clip and decoder run. Record the archived reference, prediction and device details beside future measurements. Evaluate fresh, independently reviewed clips before selecting a competition or pilot checkpoint.
