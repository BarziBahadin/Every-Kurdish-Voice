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
| `tools/` | Draws the first app icon. Today's icon comes from [docs/design/icons/sunrise](../docs/design/icons/sunrise) |

## What it needs

- **iOS 17.0 or later**, built with Xcode 27.2. The project file uses Xcode's recommended minimum, so another Xcode version may give another number. The `16.4` in `App.xcconfig` has no effect, because the project file overrides it.
- An iPhone. The live model has been tested only on an iPhone 17 Pro Max.

## Sign it with your own team

Our bundle ID belongs to our team, so use your own:

1. In `EveryKurdishVoice/App.xcconfig`, change `PRODUCT_BUNDLE_IDENTIFIER` to your own, such as `com.example.kurdishvoice`.
2. In Xcode, select the **ListeningWidget** target, open **Signing & Capabilities**, and set its bundle ID to the same name plus `.ListeningWidget`. iOS requires that beginning.
3. Choose your team for both targets.

Keep these changes out of commits.

## Build configurations

| Configuration | Use |
|---|---|
| Debug | Daily work. Adds test sounds and timing logs. Slower. |
| Release | Optimised, for normal use. |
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
