# Original model files and tokenizer evidence

13 December 2026. Compared local source files against publisher objects. Converted package hashes are in the [frozen inventory](../../kurdish-dictation/handoff-local/EveryKurdishVoice-0.1.0-1/SHA256SUMS). Permissions and training lineage are tracked separately.

### razhan/whisper-base-hawrami-transcription

[Publisher revision](https://huggingface.co/razhan/whisper-base-hawrami-transcription/tree/39c8550d6e1ec29b48c0b9f7c8cdaad346f44874)

| File | Local SHA-256 | Publisher object comparison |
| --- | --- | --- |
| `model.safetensors` | `ac3c42bca44acafec093f4ea0c1ed3bbfa7238314bfaebd1c88b270d5c2d48cf` | LFS SHA-256 matches |
| `vocab.json` | `8f680bba319e01a653d2e8a5dbc17a9157179e0576e6ce74ce0c06356c6e24f9` | Git blob ID matches |
| `merges.txt` | `2df2990a395e35e8dfbc7511e08c12d56018d8d04691e0133e5d63b21e154dc6` | Git blob ID matches |
| `added_tokens.json` | `9715fd2243b6f06a5858b5e32950d2853f73dd5bc201aafcf76f5082a2d8acd1` | Git blob ID matches |

### samil24/whisper-small-kurmanji-v10

[Publisher revision](https://huggingface.co/samil24/whisper-small-kurmanji-v10/tree/01ca81023ffb9b2d9133a00129c76fa4f5c4e409)

| File | Local SHA-256 | Publisher object comparison |
| --- | --- | --- |
| `model.safetensors` | `8f58ed2ac39875705b4e2e2972a18b6d364c67e85b9c3411de7f77628d2023b3` | LFS SHA-256 matches |
| `vocab.json` | `50d6a919f0a0601d56a04eb583c780d18553aa388254ba3158eb6a00f13e2c1a` | Git blob ID matches |
| `added_tokens.json` | `9715fd2243b6f06a5858b5e32950d2853f73dd5bc201aafcf76f5082a2d8acd1` | Git blob ID matches |

### razhan/whisper-small-me

[Publisher revision](https://huggingface.co/razhan/whisper-small-me/tree/29f66d85243f5ca2a52ba17b1045dcf5a24112c8)

| File | Local SHA-256 | Publisher object comparison |
| --- | --- | --- |
| `model.safetensors` | `3ddc7dcd90f10eb7014846972f5918df8166efdecb4b8b8726653325057cae25` | LFS SHA-256 matches |
| `vocab.json` | `8f680bba319e01a653d2e8a5dbc17a9157179e0576e6ce74ce0c06356c6e24f9` | Git blob ID matches |
| `added_tokens.json` | `9715fd2243b6f06a5858b5e32950d2853f73dd5bc201aafcf76f5082a2d8acd1` | Git blob ID matches |

### EmreAkgul/omniASR-CTC-300M-v2-ONNX

[Publisher revision](https://huggingface.co/EmreAkgul/omniASR-CTC-300M-v2-ONNX/tree/6c1096d65763f1d268a7ed61fe8874596f0a4eb8)

| File | Local SHA-256 | Publisher object comparison |
| --- | --- | --- |
| `fp16/model.onnx` | `efa1da092da0ecd5266ef6bf163464e0b7b1af8ed27f718ab1ea670795d30c51` | LFS SHA-256 matches |
| `fp16/model.onnx.data` | `c01358133474008cfb70cb20ff923895660ff351e73be24c5ec5b3a53421bd8d` | LFS SHA-256 matches |
| `tokenizer.model` | `8aa11a1092142ef472537476ef6e76541123e2f0d789b79f3ebd119008240b1e` | LFS SHA-256 matches |
| `config.json` | `5481affeb6c7e740d6ccd629a900b3678c15f46dcfeb948b112756859a759322` | Git blob ID matches |

## Lineage and remaining permissions

- **Hawrami.** The final checkpoint names an intermediate Hawrami model. The intermediate release reviewed here declares Apache-2.0, names OpenAI Whisper Base, and identifies the Hawrami subset of DOLMA-speech. Neither declaration pins the exact parent revision loaded during training. OpenAI pretraining eligibility and the exact fine-tuning splits remain open. [Intermediate release](https://huggingface.co/razhan/whisper-base-hawrami/tree/4d46eb63f9539d7c8c1012776d64ff32bf46e2bd)
- **Southern and Kurmanji.** The source files above match the publisher releases. Both declare OpenAI Whisper Small as parent. The saved card metadata supplies no training dataset field for either. Obtain the training manifests, original base revisions and tokenizer/conversion provenance before proposing distribution. [Model notices](../../../docs/handoff/Notices.md)
- **Sorani CTC.** The verified export config identifies Meta's source checkpoint by URL and SHA-256 `8ce340ada22435d189908a8af67e3bb04899b6f2f5329d036248b9c3e38d2b50`. This is the exporter’s declared digest. The original Meta checkpoint was not independently hashed in this review. Every one of the 10,288 shipped JSON entries matches the decoded string for the same ID in the pinned SentencePiece file, including special tokens. Meta corpus provenance and Q10 remain open. [Export config](https://huggingface.co/EmreAkgul/omniASR-CTC-300M-v2-ONNX/blob/6c1096d65763f1d268a7ed61fe8874596f0a4eb8/config.json)
