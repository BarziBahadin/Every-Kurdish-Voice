# Hawrami comparison sample

In Every Kurdish Voice, select **Hawrami Whisper** and tap **Transcribe comparison sample**. The iPhone 17 Pro Max simulator produced `سەعات دوانزە خەریکە تەمامیۊ`, matching the Mac Whisper baseline. The original sample also passed on the simulator. [Simulator transcript](simulator-result.json)

The 2.76-second recording is from DOLMA-speech by Razhan Hameed and coauthors, Hawrami `test` row 968 at revision `43d6ebcb40d354dc2e152355b61f8882584ae19b`. The audio was converted from MP3 to 16 kHz mono PCM WAV. The dataset reference is `سەعات دوانزە خەریکە تەمامیو.`. [Audio](../../ios/EveryKurdishVoice/hawrami-comparison.wav) · [Reference transcript](samples/hawrami.txt) · [Sample manifest](samples/manifest.json) · [DOLMA-speech](https://huggingface.co/datasets/razhan/DOLMA-speech) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

## Run the exact Meta model on an Apple Silicon Mac

Use Python 3.11, `uv`, and about 8 GB of free disk space for the environment and model. The download is 6.1 GiB. These commands start in the repository root and use `local/` for the environment, cache and weights.

```sh
cd .scratch/omniasr-evaluation
UV_CACHE_DIR="$PWD/local/uv-cache" uv venv --python 3.11 local/venv
UV_CACHE_DIR="$PWD/local/uv-cache" uv pip install --python local/venv/bin/python \
  'omnilingual-asr==0.2.0' 'fairseq2==0.6.0' 'torch==2.8.0' 'torchaudio==2.8.0' \
  'pyarrow==19.0.1' 'pandas==2.2.3' 'soundfile==0.13.1'
ln -s python3.11/site-packages/_soundfile_data/libsndfile_arm64.dylib local/venv/lib/libsndfile.1.dylib

base=https://huggingface.co/facebook/omniASR-LLM-300M/resolve/bf1698a8f6979db673a8bb5f059d03b82d5c7376
curl --fail --location "$base/omniASR_tokenizer.model" -o local/omniASR_tokenizer.model
curl --fail --location --continue-at - "$base/omniASR-LLM-300M.pt" -o local/omniASR-LLM-300M.pt

DYLD_LIBRARY_PATH="$PWD/local/venv/lib" local/venv/bin/python run_sample.py
```

The script verifies SHA-256 for both Meta files and the WAV, runs locally using fairseq2, and reports the prediction, timings and raw character edits. It leaves the language prompt unset because the shipped language ID list has no `hac_Arab` entry. A single test clip checks that inference and comparison work. It gives no estimate of general Hawrami accuracy. [Pinned Meta release](https://huggingface.co/facebook/omniASR-LLM-300M/tree/bf1698a8f6979db673a8bb5f059d03b82d5c7376) · [Meta inference reference](https://github.com/facebookresearch/omnilingual-asr/blob/main/src/omnilingual_asr/models/inference/README.md)

The original Meta checkpoint completed on this Mac’s GPU in **38.27 seconds** for the 2.76-second clip, with **20.95 seconds** for model loading. BF16 with a single beam and no language prompt produced `ساعات دوانزە خەریکە تەمام یەو`, four raw character edits from the dataset reference. To reproduce, use the same command with `PYTORCH_ENABLE_MPS_FALLBACK=1` set and append `--device mps --beam-size 1`. [Mac result](mac-result.json)

## iPhone setup for Meta OmniASR

The signed iPhone build uses **Sorani · Meta CTC**. The Mac studio still uses the original LLM checkpoint. These two models have different tokenizers, graph layouts and decoding algorithms.

1. Build the signed app with Xcode. For a new checkout use the iOS framework and headers from the [Microsoft ONNX Runtime 1.24.4 NuGet package](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.4). Extract `runtimes/ios/native/onnxruntime.xcframework.zip` into `EveryKurdishVoice/LocalAssets`, copy `build/native/include` there as `ONNXRuntimeHeaders`, and concatenate `LICENSE` and `ThirdPartyNotices.txt` as `onnxruntime-LICENSE.txt`.
2. Download `model.onnx` and `model.onnx.data` from the pinned [CTC 300M v2 FP16 export](https://huggingface.co/EmreAkgul/omniASR-CTC-300M-v2-ONNX/tree/6c1096d65763f1d268a7ed61fe8874596f0a4eb8/fp16). Reserve 678,460,613 bytes plus space for iOS and the app. From that folder run `shasum -a 256 -c /path/to/ctc-fp16-sha256.txt`. [Checksums](ctc-fp16-sha256.txt)
3. Copy both files into **Files → On My iPhone → Every Kurdish Voice → OmniASR-CTC**. Close and reopen the app after changing weights. Choose **Sorani · Meta CTC**. The model runs locally and the app reuses its session until exit. The two sample buttons still use Hawrami recordings.
4. For the public benchmark, copy the 20 WAVs from `local/sorani-dev` to `Documents/sorani-dev` in the app container. Also copy `10874470591371837692.wav` as `Documents/sorani-fixture.wav`. In airplane mode with Wi-Fi off, launch Debug with `--transcribe-sorani-fixture --batch` for the full set or omit `--batch` for one clip. Capture the paired console prediction and timing lines. Use `--week-two-recovery --meta` for the CTC interruption, silence, cancellation, retry and length checks. Omit `--meta` to check Hawrami Whisper. These runs use files and never start the microphone. [Results](../../docs/archive/week-two-review.md)

The app bundles a 10,288-entry JSON array generated by decoding each single token ID in order with SentencePiece from the export's [tokenizer.model](https://huggingface.co/EmreAkgul/omniASR-CTC-300M-v2-ONNX/blob/6c1096d65763f1d268a7ed61fe8874596f0a4eb8/tokenizer.model). The CTC decoder collapses adjacent duplicates before dropping blank ID 0. The [old four-file LLM export](https://huggingface.co/EmreAkgul/omniASR-LLM-300M-ONNX/tree/ba1a7987bc2d9a29e4bd7003d3cee6d83ea12474/fp16) remains in `Documents/OmniASR` for rollback with its previous app build. The CTC app ignores it.

## Earlier simulator checks with the LLM export

- Xcode built the simulator and unsigned device targets. The simulator passed the original and comparison Whisper samples and displayed the missing-files message for OmniASR when its directory was empty.
- The actual v1 FP16 encoder ran in the simulator. A controlled decoder fixture verified the token-cache loop and right-to-left text display. Both real FP16 model graphs and both weight files were verified and staged in the simulator.
- The full iOS OmniASR run hit the simulator’s test timeout on the 8 GB development Mac, including when rerun by itself with reduced ONNX Runtime memory settings. The [subsequent phone test](iphone-result.json) returned text.

## Sorani development benchmark

Use the Python 3.11 Mac setup above. The 20 development clips use the original Meta v1 checkpoint on Apple Silicon with BF16, one beam and no language prompt. Each clip starts a fresh process and has a 300-second limit. Run the following from `.scratch/omniasr-evaluation` on a prepared Mac.

```sh
base=https://huggingface.co/datasets/google/fleurs/resolve/70bb2e84b976b7e960aa89f1c648e09c59f894dd/data/ckb_iq
curl -fsSL "$base/dev.tsv" -o local/dev.tsv
curl -fsSL --range 0-16777215 --max-filesize 16777216 "$base/audio/dev.tar.gz" -o local/dev-prefix.tar.gz
env DYLD_LIBRARY_PATH="$PWD/local/venv/lib" PYTORCH_ENABLE_MPS_FALLBACK=1 HF_HUB_OFFLINE=1 \
  local/venv/bin/python -u sorani_dev.py
```

Only the initial acquisition needs a connection. The runner verifies both input hashes and reads complete WAV entries from the first 16 MiB. It selects the first 20 distinct eligible prompts in archive order, excludes the three previously inspected test prompts and converts the samples to mono PCM16 at 16 kHz. References come from the original text column. The source labels all selected recordings male and provides no speaker IDs. Independent fluent review is pending.

The runner saves current progress under `local/sorani-cold-progress.json` and writes `sorani-dev.json` at completion. Wall time includes interpreter startup, file verification, loading, decoding, exit and scoring. Inference time measures the transcription call alone. An empty transcript counts as all deletions. Process failures count toward the failure total and have no score. Preserve the existing results before repeating a run if you need to compare timings.

[Google FLEURS by Conneau et al., Sorani development files](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd/data/ckb_iq) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

## Sorani speed and memory trials

From this directory on the prepared M1 Mac, run `local/venv/bin/python -u sorani_timing.py`. The runner checks each WAV against its Day 8 checksum, then runs three trials for each clip and format. It uses the 5.46-, 10.20- and 21.96-second development recordings and the original local checkpoint. It rotates clip order each round and reverses the format order in round two. Each trial starts a fresh decoder process. The raw output in `sorani-timing.json` includes model load, transcription, elapsed time, the macOS peak memory footprint and transcript equality with the original development run. Copy that file before a rerun to preserve earlier measurements.
