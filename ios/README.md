# iPhone app

Swift and SwiftUI. How it works: [architecture](../docs/architecture.md). How to install it with its models: [How to run](../README.md#how-to-run).

## What's here

| Path | What it is |
|---|---|
| `EveryKurdishVoice/` | The app ([file list](../docs/architecture.md#main-code-files)) |
| `EveryKurdishVoice/LocalAssets/` | Runtimes and the Hawrami model. Not in Git: get them from [Google Drive](https://drive.google.com/drive/folders/1u89209gPYvIdlmsh09krjLevxtMxlnyZ). |
| `EveryKurdishVoice/Localizable.xcstrings` | Interface text in every language |
| `EveryKurdishVoice/Spelling.json` | Word lists for spelling and dialect detection |
| `ListeningWidget/` | The Lock Screen card shown while listening |
| `tools/` | The app icon maker |

## Build configurations

| Configuration | Use |
|---|---|
| Debug | Daily work. Adds test sounds and timing logs. |
| Entry | The competition build: no speech synthesis, so no GPL code. |

Check that the code compiles, without a phone:

```bash
xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Entry -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## Rules

- Test on a real iPhone, with Kurdish speech.
- Never add a network call.
- Calls, reminders and deletions wait for a yes.
- Never commit anything in `LocalAssets/`.
- Never publish a screenshot that shows real contacts or family photos.

Checks to run: [Testing](../docs/testing.md).
