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
- **Speed:** on an iPhone 17 Pro Max, live Sorani text (160 ms model) runs at 0.19× real time and the final text is ready 54 ms after the audio ends. The first word takes about 0.39 s to appear (0.33 s when speech starts after a short quiet) (median; target 0.3 s). Other varieties take about 1 s per sentence after you stop.
- **Accuracy (character error):** Sorani 12.31% (320 ms model), Kurmanji 13.2% (22.8% on one speaker the model never heard), Southern 13.7% on speakers the model never heard, Hawrami 18.4%. Good enough to read, but expect to fix some words, most in Hawrami. Details: [RESULTS.md](RESULTS.md).
- **Sorani 160 ms (the live model on the phone):** the same fine-tuned model in 160 ms steps. It shows words sooner (394 ms against 569 ms) but makes a few more mistakes: 12.86% character error against 12.03% for 320 ms on the same scorer. A 160 ms fine-tune to win that back is running on Kaggle; result pending.
- **Kurdish only:** the app never shows another language's letters, even when the speech is unclear.
- **Easy to read:** a calm deep teal and gold design with large type and contrast checked for older eyes.
- **Not finished:** live text is Sorani only; the wake word «برادەر» with the phone locked isn't tested on the phone yet; there are no spoken replies in this entry. Full list: [What doesn't work yet](RESULTS.md#what-doesnt-work-yet).

## The entry build

Build the app with the **Entry** configuration (Xcode: Product › Scheme › Edit Scheme › Run › Build Configuration › Entry):

```bash
xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Entry -destination 'generic/platform=iOS' build
```

- No text-to-speech: it links the sherpa-onnx `no-tts` library, and `Speaker.swift` is left out (`EXCLUDED_SOURCE_FILE_NAMES`).
- Replies are shown as text only; the "Read reply" button is hidden (`#if !ENTRY`).
- `.scratch/entry-build/check.sh` proves it from the linker map: no espeak-ng, no TTS objects, no Speaker.
