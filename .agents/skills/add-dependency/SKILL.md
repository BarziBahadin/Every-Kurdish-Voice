---
name: add-dependency
description: Add or upgrade a library, runtime or model file in the Every Kurdish Voice app (sherpa-onnx, ONNX Runtime, whisper.cpp, model weights). Use when the user says "add the library", "upgrade the runtime", "download the model" or a build needs a new framework.
---

# Add a dependency

1. **Check it's needed.** Prefer what's already linked: whisper.cpp, ONNX Runtime, AVFoundation. Never add a library for a few lines.
2. **Check the licence.** Apache-2.0, MIT, CC BY or CC0 only. No non-commercial (NC) or no-derivatives (ND) terms, because the product may be commercial. A runtime licence never clears a model's weights.
3. **Check version compatibility before downloading.** Prebuilt libraries are compiled against a specific runtime. Example: sherpa-onnx 1.13.4 needs ONNX Runtime API 27, and the app had 1.24 (API 24), which would have crashed at start. Read the library's build script for the runtime version, and compare `ORT_API_VERSION` in `LocalAssets/ONNXRuntimeHeaders/onnxruntime_c_api.h`. A newer runtime supports older API versions, but not the other way round.
4. **Ask before downloading.** Show a table with the file name, source URL and size, and wait for a yes. Prefer the official publisher (Microsoft NuGet for ONNX Runtime) over third-party repacks, because licence records stay simple.
5. **Download into `.scratch/<feature>/local/`** (git-ignored). Check hashes against any earlier record.
6. **Back up before replacing.** Move the old copy into `.scratch/<feature>/local/<name>-<version>-backup/`. `LocalAssets/` is not in Git, so this backup is the only way back.
7. **Install** into `ios/EveryKurdishVoice/LocalAssets/`. Static libraries go in the Frameworks build phase only. Dynamic frameworks (whisper) are also embedded.
8. **Compile before writing code against it.** It must build with no signing:
   ```bash
   xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Debug -destination 'generic/platform=iOS' -derivedDataPath <scratchpad>/dd CODE_SIGNING_ALLOWED=NO build
   ```
9. **Record it:** licence text in `LocalAssets/`, a row in `docs/handoff/Notices.md`, and a line in `brain/decisions.md` saying why.

## Before you finish

- The app builds for a device. Never build for or start a simulator.
- Existing models still run on the owner's iPhone (Hawrami sample, Sorani if installed).
- No weights or large binaries are staged in Git (`git status`).

## Mistakes to avoid

- 2026-12-14 · Downloaded sherpa-onnx before checking which ONNX Runtime it was built against. Check step 3 first.
