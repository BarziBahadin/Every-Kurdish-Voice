# Every Kurdish Voice: entry guide

**An iPhone app that turns spoken Kurdish into text, fully offline, built for older people.** Speech is recognised on the phone itself: no server, no upload, and it works in airplane mode. It covers Sorani, Kurmanji (including Badini), Southern Kurdish and Hawrami.

Built for the AI Olympiad 2026 speech challenge (Kurdistan Region). Numbers: [RESULTS.md](RESULTS.md). Licences and credits: [LICENSES.md](LICENSES.md).

## What to tap

1. **First launch:** a setup screen for a family member. Pick the interface language (Sorani is preselected) and tap **Start**. The same choices are in **Settings** (gear icon) later.
2. **Main screen:** tap the **round red button** and speak Kurdish. You don't need to tap Stop: the app stops by itself after **3 seconds of quiet**, because older speakers pause.
3. **Result:** the text appears in large type under the dialect's name. **Edit**, **Copy** and **Share** are under it. The app suggests spelling fixes and turns Arabic ي / ك into Kurdish ی / ک.
4. **Live text (Sorani):** in Settings, choose **Sorani · live text** to see words appear while you speak.

## Try saying

| Say (Sorani) | Meaning | What happens |
|---|---|---|
| بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم | Remind me at 5 to take my medicine | The app repeats it back; say «بەڵێ» and a reminder is set |
| بیرخستنەوەکانم چین | What are my reminders? | Lists them in Kurdish |
| پەیوەندی بە کوڕەکەمەوە بکە | Call my son | Asks «…بکەم؟»; say «بەڵێ» and iOS opens the call |
| سەعات چەندە | What time is it? | Answers with the time, in Kurdish text |
| گڵۆپەکە داگیرسێنە | Turn on the torch | Turns on the torch |

Kurmanji and Badini work too («Bîne bîra min saet 5 dermanê xwe vexwim»). Every action is repeated back and waits for a spoken yes before anything happens.

## What to expect

- **Offline and private:** models run on the phone's CPU and GPU. Recordings aren't uploaded or kept. The history of what was said stays on the phone and can be deleted.
- **Speed:** on an iPhone 17 Pro Max, live Sorani text keeps up at about 0.12× real time, and the final text is ready about 45 ms after the audio ends. Other varieties take about 1–2 s per sentence after you stop.
- **Accuracy:** good enough to read but not perfect. Expect to fix some words, especially in Kurmanji and Southern Kurdish. See [RESULTS.md](RESULTS.md).
- **Not finished:** live text is Sorani only; the wake word «برادەر» with the phone locked isn't tested on the phone yet; there are no spoken replies in this entry. Full list: [What doesn't work yet](RESULTS.md#what-doesnt-work-yet).

## The entry build

Build the app with the **Entry** configuration (Xcode: Product › Scheme › Edit Scheme › Run › Build Configuration › Entry):

```bash
xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Entry -destination 'generic/platform=iOS' build
```

- No text-to-speech: it links the sherpa-onnx `no-tts` library, and `Speaker.swift` is left out (`EXCLUDED_SOURCE_FILE_NAMES`).
- Replies are shown as text only; the "Read reply" button is hidden (`#if !ENTRY`).
- `.scratch/entry-build/check.sh` proves it from the linker map: no espeak-ng, no TTS objects, no Speaker.
