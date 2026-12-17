# Voice commands: fixed actions by spoken words

**Status: built, 17 December 2026; not yet tried with real speech.** Idea from the owner.

## Decided by the owner

- Commands are written in code only. The family can't add their own.
- 100 commands (owner: "Keep all 100"). Commands that the tests show getting mixed up are reworded or removed.
- Several ways to say each one, and mistakes are allowed, like keyboard autocorrect.
- All dialects at once: Sorani, Kurmanji, Badini, Southern, Hawrami.
- They work after the button and after «برادەر».
- Only calls, messages and deleting ask for «بەڵێ» first. The rest happens at once.
- When the app isn't sure, it shows the 3 closest commands.
- The app writes a message; the person taps Send.
- Permissions are asked the first time each one is used.

## Open

- Who checks the wording? Nobody is named. All of it is a draft: see `words-to-check.md`. Southern Kurdish has examples for 55 commands and Hawrami for 31.

## Why requests miss today

Calls, reminders and answers look for exact letters in the text. The speech models get about 1 letter in 8 wrong, so one wrong letter can break a request. Only the wake word allows mistakes. This is from reading the code; the miss rate has not been measured yet.

## Matcher (`CommandMatcher.swift`)

1. Clean the text (one spelling for ي/ی, ك/ک, ڕ/ر, ۆ/و and so on).
2. Compare it with every way of saying every command. Letters the models often mix up cost less than other mistakes. Learn those pairs from our own scored test results.
3. Act only if the best command is close **and** clearly ahead of the second. If not, show the closest three as buttons. Calls and messages need a closer match.
4. Long speech is dictation, not a command, so it stays as text.

Test on the Mac with real model mistakes, and with ordinary sentences that must **not** trigger anything. Then on the iPhone.

## The list

Chosen by judgement for older people, not from usage data. The Sorani wording is a draft for the owner to correct. The other dialects get drafts next and need native speakers.

### Asked for by the owner

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 1 | Open WhatsApp | واتساپ بکەرەوە | Opens another app, if it is installed |  |
| 2 | Open the camera | کامێرا بکەرەوە | Our own camera screen; asks permission once |  |
| 3 | Take me home (Maps) | بمبە بۆ ماڵەوە | Opens Apple Maps; Maps needs internet |  |
| 4 | Set a timer for 10 minutes | تایمەر بۆ ١٠ خولەک دابنێ | iPhone alarm (AlarmKit); asks permission once |  |
| 5 | Send “I’m fine” to my son | بە کوڕەکەم بڵێ من باشم | Opens the message ready; the person taps Send | yes |

### Family and messages

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 6 | Send “Call me” | بڵێ با پەیوەندیم پێوە بکات | Opens the message ready; the person taps Send | yes |
| 7 | Send “I’m on my way” | بڵێ وا لە ڕێگام | Opens the message ready; the person taps Send | yes |
| 8 | Send “Where are you?” | بپرسە لە کوێی | Opens the message ready; the person taps Send | yes |
| 9 | Send “I need you” | بڵێ پێویستم پێتە | Opens the message ready; the person taps Send | yes |
| 10 | Send my location | شوێنەکەم بنێرە | Opens the message ready; the person taps Send | yes |
| 11 | Call again | دووبارە پەیوەندی بکەرەوە | Opens another app, if it is installed | yes |
| 12 | Video call | پەیوەندی ڤیدیۆیی بکە | Opens another app, if it is installed | yes |
| 13 | Show my family photos | وێنەی خێزانەکەم پیشان بدە | Done inside our app |  |

### Medicine and alarms

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 14 | I took my medicine | دەرمانەکەم خوارد | Done inside our app |  |
| 15 | Did I take my medicine? | دەرمانم خواردووە؟ | Done inside our app |  |
| 16 | Wake me at 7 | سەعات ٧ هەڵمبستێنە | iPhone alarm (AlarmKit); asks permission once |  |
| 17 | Stop the timer | تایمەرەکە بوەستێنە | iPhone alarm (AlarmKit); asks permission once |  |
| 18 | How long is left? | چەندی ماوە؟ | iPhone alarm (AlarmKit); asks permission once |  |
| 19 | What do I have today? | ئەمڕۆ چیم هەیە؟ | Done inside our app |  |

### Prayer and dates

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 20 | When is the next prayer? | بانگی داهاتوو کەیە؟ | Done inside our app |  |
| 21 | How long until prayer? | چەند ماوە بۆ بانگ؟ | Done inside our app |  |
| 22 | Where is the qibla? | قیبلە لە کوێیە؟ | Asks location permission once |  |
| 23 | What is tomorrow? | سبەی چ ڕۆژێکە؟ | Done inside our app |  |
| 24 | How long until Newroz? | چەند ماوە بۆ نەورۆز؟ | Done inside our app |  |
| 25 | When is Ramadan? | ڕەمەزان کەیە؟ | Done inside our app |  |
| 26 | When is Eid? | جەژن کەیە؟ | Done inside our app |  |

### Notes and shopping

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 27 | Write a note | تێبینییەک بنووسە | Done inside our app |  |
| 28 | Show my notes | تێبینییەکانم پیشان بدە | Done inside our app |  |
| 29 | Delete the last note | دوایین تێبینی بسڕەوە | Done inside our app | yes |
| 30 | Add bread to my list | نان بخەرە لیستەکەم | Done inside our app |  |
| 31 | What is on my list? | چی لە لیستەکەمدایە؟ | Done inside our app |  |
| 32 | Clear my list | لیستەکەم بسڕەوە | Done inside our app | yes |

### Places

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 33 | Nearest pharmacy | نزیکترین دەرمانخانە | Opens Apple Maps; Maps needs internet |  |
| 34 | Nearest hospital | نزیکترین نەخۆشخانە | Opens Apple Maps; Maps needs internet |  |
| 35 | Nearest mosque | نزیکترین مزگەوت | Opens Apple Maps; Maps needs internet |  |
| 36 | Nearest shop | نزیکترین دوکان | Opens Apple Maps; Maps needs internet |  |
| 37 | Nearest petrol station | نزیکترین بەنزینخانە | Opens Apple Maps; Maps needs internet |  |
| 38 | Where am I? | من لە کوێم؟ | Opens Apple Maps; Maps needs internet |  |

### Other apps

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 39 | Open YouTube | یوتیوب بکەرەوە | Opens another app, if it is installed |  |
| 40 | Open Facebook | فەیسبووک بکەرەوە | Opens another app, if it is installed |  |
| 41 | Open Messenger | مەسنجەر بکەرەوە | Opens another app, if it is installed |  |
| 42 | Open Viber | ڤایبەر بکەرەوە | Opens another app, if it is installed |  |
| 43 | Open Instagram | ئینستاگرام بکەرەوە | Opens another app, if it is installed |  |
| 44 | Open TikTok | تیکتۆک بکەرەوە | Opens another app, if it is installed |  |

### The phone and this app

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 45 | Take a selfie | وێنەی خۆم بگرە | Our own camera screen; asks permission once |  |
| 46 | Is the phone charging? | مۆبایلەکە شەحن دەبێت؟ | Done inside our app |  |
| 47 | Is there internet? | ئینتەرنێت هەیە؟ | Done inside our app |  |
| 48 | How much space is left? | چەند بۆشایی ماوە؟ | Done inside our app |  |
| 49 | Make the text bigger | نووسینەکە گەورەتر بکە | Done inside our app |  |
| 50 | Make the text smaller | نووسینەکە بچووکتر بکە | Done inside our app |  |
| 51 | Dark screen | شاشەکە ڕەش بکە | Done inside our app |  |
| 52 | Light screen | شاشەکە سپی بکە | Done inside our app |  |
| 53 | Copy what I said | قسەکەم کۆپی بکە | Done inside our app |  |
| 54 | Share what I said | قسەکەم بنێرە | Done inside our app | yes |
| 55 | Show history | مێژوو پیشان بدە | Done inside our app |  |

### More messages

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 56 | Send “Good morning” | بڵێ بەیانیت باش | Opens the message ready; the person taps Send | yes |
| 57 | Send “Good night” | بڵێ شەوت باش | Opens the message ready; the person taps Send | yes |
| 58 | Send “Thank you” | بڵێ سوپاس | Opens the message ready; the person taps Send | yes |
| 59 | Send “I arrived” | بڵێ گەیشتم | Opens the message ready; the person taps Send | yes |
| 60 | Send “I’m late” | بڵێ دوا دەکەوم | Opens the message ready; the person taps Send | yes |
| 61 | Send “Come for dinner” | بڵێ وەرە بۆ نانی ئێوارە | Opens the message ready; the person taps Send | yes |
| 62 | Send “Bring bread” | بڵێ نان بهێنە | Opens the message ready; the person taps Send | yes |
| 63 | Send “Bring my medicine” | بڵێ دەرمانەکەم بهێنە | Opens the message ready; the person taps Send | yes |
| 64 | Send “I’m at the doctor” | بڵێ لای دکتۆرم | Opens the message ready; the person taps Send | yes |
| 65 | Send “I’m not well” | بڵێ باش نیم | Opens the message ready; the person taps Send | yes |

### Health notes

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 66 | Write down my blood pressure | پەستانی خوێنم بنووسە | Done inside our app |  |
| 67 | Show my blood pressure | پەستانی خوێنم پیشان بدە | Done inside our app |  |
| 68 | Write down my sugar | شەکرەکەم بنووسە | Done inside our app |  |
| 69 | Show my sugar | شەکرەکەم پیشان بدە | Done inside our app |  |
| 70 | I drank water | ئاوم خواردەوە | Done inside our app |  |
| 71 | How much water did I drink? | چەند ئاوم خواردووەتەوە؟ | Done inside our app |  |
| 72 | When is my doctor’s visit? | کەی دکتۆرم هەیە؟ | Done inside our app |  |

### More time

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 73 | What was yesterday? | دوێنێ چ ڕۆژێک بوو؟ | Done inside our app |  |
| 74 | What month is it? | چ مانگێکە؟ | Done inside our app |  |
| 75 | What season is it? | چ وەرزێکە؟ | Done inside our app |  |
| 76 | When is sunrise? | کەی خۆر هەڵدێت؟ | Done inside our app |  |
| 77 | When is sunset? | کەی خۆر ئاوا دەبێت؟ | Done inside our app |  |
| 78 | What time is it in Germany? | لە ئەڵمانیا سەعات چەندە؟ | Done inside our app |  |
| 79 | How old am I? | تەمەنم چەندە؟ | Done inside our app |  |
| 80 | How long until Friday? | چەند ماوە بۆ هەینی؟ | Done inside our app |  |
| 81 | Start counting time | کاتژمێر بژمێرە | Done inside our app |  |

### More places

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 82 | Nearest bakery | نزیکترین نانەواخانە | Opens Apple Maps; Maps needs internet |  |
| 83 | Nearest bank | نزیکترین بانک | Opens Apple Maps; Maps needs internet |  |
| 84 | Nearest doctor | نزیکترین دکتۆر | Opens Apple Maps; Maps needs internet |  |
| 85 | Nearest restaurant | نزیکترین چێشتخانە | Opens Apple Maps; Maps needs internet |  |
| 86 | Nearest park | نزیکترین پارک | Opens Apple Maps; Maps needs internet |  |
| 87 | Take me to a place by name | بمبە بۆ هەولێر | Opens Apple Maps; Maps needs internet |  |

### More apps

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 88 | Open Telegram | تێلێگرام بکەرەوە | Opens another app, if it is installed |  |
| 89 | Open Snapchat | سناپچات بکەرەوە | Opens another app, if it is installed |  |
| 90 | Search on Google | لە گووگڵ بگەڕێ | Opens another app, if it is installed |  |
| 91 | Search on YouTube | لە یوتیوب بگەڕێ | Opens another app, if it is installed |  |

### More help with the phone

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 92 | Use the camera to enlarge things | شتەکەم بۆ گەورە بکە | Our own camera screen; asks permission once |  |
| 93 | Find my phone: play a loud sound | مۆبایلەکەم لە کوێیە؟ | Done inside our app |  |
| 94 | Show big numbers to dial | ژمارەکان پیشان بدە | Done inside our app |  |
| 95 | Show emergency numbers | ژمارەکانی فریاکەوتن پیشان بدە | Done inside our app |  |
| 96 | Listen again | دووبارە گوێ بگرە | Done inside our app |  |
| 97 | Change the dialect | شێوەزار بگۆڕە | Done inside our app |  |
| 98 | Change dollars to dinars at a saved rate | دۆلار بکە بە دینار | Done inside our app |  |
| 99 | Show all commands | هەموو فەرمانەکان پیشان بدە | Done inside our app |  |
| 100 | Undo the last thing | پاشگەز بەرەوە | Done inside our app |  |

## What iPhone doesn't allow

- Sending a message without a tap on Send.
- Turning Wi-Fi, Bluetooth or airplane mode on or off, or changing the ring volume.
- Opening another app while the phone is locked: it must be unlocked first.

Our app stays offline. Maps, WhatsApp and the others use the internet themselves.
