# Roadmap

Updated 22 December 2026. This page is the single plan. Finished work is in the [task list](wbs.md), choices are in the [decision log](../brain/decisions.md), and the [first roadmap](archive/roadmap-2026-12-14.md) is in the archive.

<a id="phase-2--live-sorani-with-our-own-model-19-dec--8-jan"></a><a id="phase-4--assistant-february-onward"></a>

## Where we are

- **The iPhone app works offline.** It writes Sorani, Kurmanji, Southern Kurdish and Hawrami. Sorani appears while the person speaks; the others appear after Stop.
- **It does more than write.** It has [214 voice commands](../.scratch/voice-commands/spec.md), calls, reminders and quick answers.
- **It knows its own sentences, not people's.** Its own command sentences work 94–99% of the time, but only 15–39% of everyday wordings do ([benchmark](../.scratch/voice-commands/benchmark/results.md): written sentences, not recordings). That is 32% overall, up from 14% before the new wordings of 22 December.
- **New on 22 December:** a calmer design, sliders for text and button size, a new app icon, reminders that warn when the phone would hide or mute them, acting on corrected text, misheard numbers and reminders, a family reset, and Search Google after a tap. The timer, the sliders and refusing a call were checked by hand on the iPhone; the rest was not.
- **The faults from the audit are fixed in the iPhone code.** The [audit of 22 December](audit-2026-12-22.md) found problems with Help, calls, reminders, «برادەر» and privacy. Steps 1 to 7 below fixed them, and three reviews followed.
- **It isn't ready to rely on yet.** On 22 December, all Mac tests pass and the iPhone app builds. A first phone run of an earlier build that day passed (live words, commands, Stop), but Help, placing a call, «برادەر» with a TV and battery are not checked on the phone. One gap is known and left for now: a cry for help beside "remind me" only sets a reminder.
- **Android is close behind.** It has the audit fixes, the new design, the sliders and 213 commands, and has had one short trial on a real phone. It still needs the iPhone's newest rules for calls, Help and reminders; one of its tests fails on purpose until then.
- **The competition version is frozen** as tag `entry-v1`. Work since then is not part of it.

How accurate and fast it is: [Results](entry/RESULTS.md).

## What is open

**Next: check it on the iPhone,** with the [phone list](testing.md#check-on-the-iphone): live words after a fresh start, reminders that ring while «برادەر» listens, correcting text, real spoken commands, an hour of waiting for «برادەر», peak memory and a call from a locked phone.

The owner approved this plan on 22 December. Each step has a brief with its own tests.

| Step | Brief | Goal | Status |
|---|---|---|---|
| 1. Safety | [Help and calls](../.scratch/finish-app/issues/01-safe-help-and-calls.md) | Every Help sentence opens the call question, and ordinary sentences never place a call | Code done, phone check open |
| 2. Speech model | [Right model](../.scratch/finish-app/issues/02-right-speech-model.md) | Sorani speakers see live words after a fresh start | Code done, phone check open |
| 3. Reminders | [Reminders](../.scratch/finish-app/issues/03-reminders.md) | The time that is set is the time the person said; if unsure, the app asks | Code done, phone check open |
| 4. Documents and CI | [Documents](../.scratch/finish-app/issues/04-documents-and-ci.md) | The pages are true, and GitHub runs the logic tests | Done |
| 5. Easier to use | [Home and hints](../.scratch/finish-app/issues/05-easier-to-use.md) | One tap goes home, and the app says what it understands | Code done, phone check open |
| 6. «برادەر» | [Wake word](../.scratch/finish-app/issues/06-wake-word.md) | It answers with a TV on | Code done, phone check open |
| 7. Privacy | [Privacy and storage](../.scratch/finish-app/issues/07-privacy-and-storage.md) | One button deletes everything, and damaged files are kept | Code done, phone check open |
| 8. Android | [Android](../.scratch/finish-app/issues/08-android.md) | It matches the iPhone app | In progress |

**Paused half-way:** "Did you mean?" (up to three nearest commands as buttons when the app doesn't understand), four small command faults, more ways to say who to call, and the newest rules on Android.

**Also in progress: everyday wordings.** Add more ways to ask for each command, Hawrami first. The [benchmark](../.scratch/voice-commands/benchmark/README.md) measures it; its sentences must never be copied into the app.

**Also open:** spoken replies are not in `main`, and the Southern and Hawrami screens still show Sorani words. The full list is in the [audit](audit-2026-12-22.md#still-open).

**Later:** live text for the other three dialects, a first word within 300 ms (now 394 ms), and fewer errors in natural Kurmanji and older voices. All three need training on free compute.

## Decisions only you can make

| Question | Recommendation |
|---|---|
| Keep the live Sorani model, which has no licence, in the public Drive folder? | Remove it, or get permission |
| Which licence for our own code? | Apache-2.0, if the team agrees |
| Record 30 commands in your voice? | Yes; the live model is now the default, so it can start |
| Who can check the [new Kurdish texts](../.scratch/voice-commands/words-to-check.md#added-on-22-december-2026)? | One native speaker for each |
| Pay for an Apple developer membership? | No, while nothing may cost money. Until then the app must be reinstalled every 7 days, and reminders can't break through Focus |
| Which Android phone can we test on? | Any recent one, for [15 minutes](testing.md#check-on-an-android-phone) |
