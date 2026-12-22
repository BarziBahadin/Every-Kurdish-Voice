# Privacy

Updated 22 December 2026. This describes the iPhone app. On Android, Search Google opens the phone's browser instead of a page inside the app.

**Speech is turned into text on the phone. The app has no server, no account, no advertising and no tracking.**

| What | What the app does with it |
|---|---|
| Your voice | Recorded only while the app is listening. The temporary recording is deleted after it becomes text. One left behind because the app closed is deleted at the next start. |
| The text | The last 500 entries are kept in History on the phone, outside iCloud backup. If you correct a sentence, the corrected one replaces the misheard one. You can delete one or all of them. |
| Camera | Used only for "open the camera", selfie and magnifier. Asked the first time. Photos go to the iPhone's Photos app. |
| Location | Used only when you ask for qibla, the way home, where you are, to send your place, or to save your home or where the car is parked. Asked the first time. Home and the car's place are saved on the phone; you can delete home in Settings. The last place found is kept in memory only, for prayer times. |
| Alarms | Used only for the timer and the wake-up alarm. Asked the first time. |
| Notes, shopping list, health notes, debts, spending, birthdays, where things are, your own number and address | Saved only on the phone and left out of iCloud backup. You can delete one health note, or your birth year, in Settings → Health notes, or by saying «شەکرەکەم بسڕەوە» and then «بەڵێ». The same words delete the newest debt («قەرزەکە بسڕەوە»), spending, birthday, thing, number or address. Only you can send health notes, a list or a note: the app asks, then the iPhone's share sheet opens. |
| Contacts | Used only to find the people you call or link to family words, and their photos. The app never fills in your family from Contacts by itself. The names and numbers you link are saved on the phone, outside iCloud backup. Photos are read from Contacts to show on the home screen; they are not saved in the app. |
| Google | When the app doesn't understand, it offers **Search Google**. Only after a tap does it open Google's results inside the app. Google then gets the words on the screen, never your voice, and its own privacy rules apply. This needs internet. |
| Reminders | Kept on the phone as iPhone notifications. The app reads the phone's notification settings only to warn you when a reminder would be hidden or silent. The reminder's words can show on the Lock Screen; to hide them, change **Show Previews** in iPhone Settings → Notifications. |

## Delete all my data

**Settings → Delete all my data** asks once, then deletes everything the app keeps about the person. If something can't be deleted, the screen shows it. This is every place where the app stores something:

| Where | What is in it | Deleted? |
|---|---|:---:|
| `history.json` | What was said, and when | Yes |
| `family.json` | Family, emergency contact, name, gender | Yes |
| `commands.json` | Notes, lists, blood pressure, sugar, medicine, water, weight, temperature, pain, sleep, steps, pulse, blood group, questions for the doctor, birth year, debts, spending, birthdays, where things are, own number, address, home, where the car is, dollar and euro rates, times of the timer, alarm and stopwatch | Yes |
| Copies ending in `.damaged-…` | A damaged file that the app kept aside | Yes |
| `familyBook` in the app's preferences | The family list of app versions before 14 December 2026 | Yes |
| iPhone notifications | Reminders still waiting, and reminders already shown | Yes |
| iPhone alarms | The timer and the wake-up alarm | Yes |
| Temporary folder | Recordings (`.wav`) left behind when the app closed | Yes |
| Memory | The text on the screen, the last reply, the last riddle, the last number called, the last place, the reminder you last tapped | Yes |
| Preferences: language, dialects you said no to, speech model, text size, button size, colours, listening, WhatsApp, which setup steps are done | Settings | No: they stay |
| Preferences: voice level | One number for how loud the voice is; no sound | No: it is a setting with its own delete button |
| Documents | Speech models, and test clips a developer copied in | No: nothing about the person |
| Lock Screen card | Only "listening", "not listening now", "understood" or "microphone not working", never words | Nothing to delete |

The app can't delete what is outside it: contacts, photos in the Photos app, text you copied or shared, messages, and calls in the Phone app's list.

Deleting one health note doesn't delete the sentence you said from History. Delete that in History.

## When a file is damaged or the phone is full

A damaged file is never overwritten: it is kept aside, and the setup screen says when it was the family list. A file that can't be read because the phone hasn't been unlocked since it started is left alone and read later. When something can't be saved, the app shows and says it.

## On a locked phone

Someone else may be holding the phone, so the app asks to unlock it first for anything private.

**It never reads out** notes, lists, saved reminders (even when one is named), any health note, debts, spending, birthdays, where things are, your number or address, your family's names and numbers, the doctor's visit, or an answer it gave while the phone was unlocked. It also doesn't open calls, messages, maps, the camera, History or other apps.

**It still does this:**

- Sets a new reminder, and writes down a note, a reading, a debt, water or a dose of medicine. It repeats a new reminder, note or reading so you can check it. For a dose it says only "written down".
- Answers "how much water today?" and "how old am I?".
- Reads the emergency contact's name and number when asked for the emergency numbers.
- Asks "call … again?" with the last name or number called. The call itself waits for unlocking.
- Says when a new reminder already exists.
- Deletes **all** reminders after a «بەڵێ», and says how many there are, but not what they are. It also empties the shopping list without reading it.

## When something does leave the app

- **You share or copy text.** It goes where you send it.
- **You ask to send a message or your place.** After «بەڵێ», the app fills in the message in Messages (or WhatsApp, if you turned that on). Nothing is sent until you tap Send. A sent place is a Google Maps link.
- **You tap Search Google** when the app doesn't understand. Google gets the words on the screen.
- **You ask for a map, a search or another app.** Your place, the place name or the search words go to Apple Maps, Google or YouTube, under their own rules.
- **You make a call.** The iPhone's phone app, or WhatsApp if you turned that on, handles it under its own rules.

## Listening

The iPhone shows an orange dot whenever the microphone is on. If you start listening for «برادەر», the microphone stays on, even with the phone locked, until you stop it. It pauses during a phone call. If you tap Speak, listening for «برادەر» starts again by itself afterwards. A Lock Screen card shows whether it is listening and has a Stop button.

## Our tests and training

We used public recordings, credited in [LICENSES.md](entry/LICENSES.md). We didn't collect recordings from users. Pictures in this project show made-up family names or no contacts.
