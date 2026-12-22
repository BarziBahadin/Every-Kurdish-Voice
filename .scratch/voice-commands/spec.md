# Voice commands: fixed actions by spoken words

**Status: the first 100 built on 17 December 2026, 214 commands since 22 December. The new ones have not been tried on an iPhone.** Idea from the owner.

## Decided by the owner

- Commands are written in code only. The family can't add their own.
- 100 commands (all kept). Since 22 December: 214, because the owner asked for more. Commands that the tests show getting mixed up are reworded or removed.
- Several ways to say each one, and mistakes are allowed, like keyboard autocorrect.
- All dialects at once: Sorani, Kurmanji, Badini, Southern, Hawrami.
- They work after the button and after «برادەر».
- Only calls, messages and deleting ask for «بەڵێ» first. The rest happens at once. Since 22 December, "I took my medicine" asks too, unless «ئێستا» or «تازە» is said (manager).
- When the app isn't sure, it shows the 3 closest commands.
- The app writes a message; the person taps Send.
- Permissions are asked the first time each one is used.

## Open

- Who checks the wording? Nobody is named. All of it is a draft: see `words-to-check.md`. Southern Kurdish has examples for 80 commands and Hawrami for 31.

## Why requests miss today

Calls, reminders and answers look for exact letters in the text. The speech models get about 1 letter in 8 wrong, so one wrong letter can break a request. Only the wake word allows mistakes. This is from reading the code; the miss rate has not been measured yet.

## Matcher (`CommandMatcher.swift`)

1. Clean the text (one spelling for ي/ی, ك/ک, ڕ/ر, ۆ/و and so on).
2. Find the commands and wordings that share the most three-letter pieces with it, then compare those letter by letter, so more wordings hardly cost time. Polite words such as «تکایە» cost nothing. Letters the models often mix up cost less than other mistakes. Learn those pairs from our own scored test results.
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
| 14 | I took my medicine | دەرمانەکەم خوارد | Done inside our app | yes, unless «ئێستا» or «تازە» is said (2026-12-22) |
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

## Added on 22 December 2026

Commands 101 to 214. Asked for by the owner: more commands, and many more ways to say each one. All wording is a draft.

### More messages

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 101 | Say how are you? | بڵێ چۆنی | Opens the message ready; the person taps Send | yes |
| 102 | Ask when are you coming? | بپرسە کەی دێیت | Opens the message ready; the person taps Send | yes |
| 103 | Say come to me | بڵێ وەرە بۆ لام | Opens the message ready; the person taps Send | yes |
| 104 | Say I miss you | بڵێ بیرت دەکەم | Opens the message ready; the person taps Send | yes |
| 105 | Say happy Eid | بڵێ جەژنت پیرۆز بێت | Opens the message ready; the person taps Send | yes |
| 106 | Say happy Newroz | بڵێ نەورۆزت پیرۆز بێت | Opens the message ready; the person taps Send | yes |
| 107 | Say happy birthday | بڵێ لەدایکبوونت پیرۆز بێت | Opens the message ready; the person taps Send | yes |
| 108 | Send condolences | بڵێ سەرەخۆشیت لێ دەکەم | Opens the message ready; the person taps Send | yes |
| 109 | Say get well soon | بڵێ زوو چاک ببیتەوە | Opens the message ready; the person taps Send | yes |
| 110 | Say I'm at home | بڵێ لە ماڵەوەم | Opens the message ready; the person taps Send | yes |
| 111 | Say I can't talk now | بڵێ ئێستا ناتوانم قسە بکەم | Opens the message ready; the person taps Send | yes |
| 112 | Say I'll call you later | بڵێ دواتر تەلەفۆنت بۆ دەکەم | Opens the message ready; the person taps Send | yes |
| 113 | Say come and pick me up | بڵێ وەرە بەدوامدا | Opens the message ready; the person taps Send | yes |
| 114 | Say bring water | بڵێ ئاو بهێنە | Opens the message ready; the person taps Send | yes |

### More places

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 115 | Nearest dentist | نزیکترین پزیشکی ددان | Opens Apple Maps; Maps needs internet |  |
| 116 | Nearest glasses shop | نزیکترین چاویلکەفرۆش | Opens Apple Maps; Maps needs internet |  |
| 117 | Nearest police station | نزیکترین بنکەی پۆلیس | Opens Apple Maps; Maps needs internet |  |
| 118 | Nearest teahouse | نزیکترین چایخانە | Opens Apple Maps; Maps needs internet |  |
| 119 | Nearest hotel | نزیکترین هوتێل | Opens Apple Maps; Maps needs internet |  |
| 120 | Nearest toilet | نزیکترین تەوالێت | Opens Apple Maps; Maps needs internet |  |
| 121 | Nearest bus station | نزیکترین گەراج | Opens Apple Maps; Maps needs internet |  |
| 122 | Nearest butcher | نزیکترین قەسابخانە | Opens Apple Maps; Maps needs internet |  |
| 123 | Nearest greengrocer | نزیکترین سەوزەفرۆش | Opens Apple Maps; Maps needs internet |  |
| 124 | Nearest mechanic | نزیکترین فیتەر | Opens Apple Maps; Maps needs internet |  |
| 125 | Nearest barber | نزیکترین سەرتاشخانە | Opens Apple Maps; Maps needs internet |  |
| 126 | Nearest money changer | نزیکترین سەڕاف | Opens Apple Maps; Maps needs internet |  |
| 127 | My car is here | ئۆتۆمبێلەکەم لێرە دانا | Done inside our app; asks location permission once |  |
| 128 | Where is my car? | ئۆتۆمبێلەکەم لە کوێیە؟ | Opens Apple Maps; Maps needs internet |  |
| 129 | This is my home | ئێرە وەک ماڵەکەم پاشەکەوت بکە | Done inside our app; asks location permission once | yes |

### More apps

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 130 | How is the weather? | کەشوهەوا چۆنە؟ | Opens the Weather app. Our app is offline, and says so |  |
| 131 | Open the calendar | ڕۆژژمێر بکەرەوە | Opens another app, if it is installed |  |
| 132 | Open Photos | ئەلبوومی وێنەکان بکەرەوە | Opens another app, if it is installed |  |
| 133 | Open Music | بەرنامەی گۆرانی بکەرەوە | Opens another app, if it is installed |  |
| 134 | Open Messages | نامەکان بکەرەوە | Opens another app, if it is installed |  |
| 135 | Open email | ئیمەیڵ بکەرەوە | Opens another app, if it is installed |  |
| 136 | Open Google Maps | گووگڵ ماپ بکەرەوە | Opens another app, if it is installed |  |
| 137 | Open Google Translate | وەرگێڕی گووگڵ بکەرەوە | Opens another app, if it is installed |  |
| 138 | Open the internet | ئینتەرنێت بکەرەوە | Opens the phone's browser |  |

### More help with the phone

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 139 | How loud is the sound? | دەنگەکە بەرز بکەرەوە | Says how loud it is and which button to press: no app may change it |  |
| 140 | Keep the screen on | با شاشەکە هەڵکراو بمێنێتەوە | Until our app is closed |  |
| 141 | Let the screen turn off | با شاشەکە خۆی بکوژێتەوە | Done inside our app |  |
| 142 | Normal text size | نووسینەکە ئاسایی بکەرەوە | Done inside our app |  |
| 143 | Open the settings | ڕێکخستنەکان بکەرەوە | Done inside our app |  |

### Dates

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 144 | What day is the day after tomorrow? | دووسبەی چ ڕۆژێکە؟ | Done inside our app |  |
| 145 | What day is 15 March? | ١٥ی ئازار چ ڕۆژێکە؟ | Done inside our app |  |
| 146 | Is it day or night? | ئێستا شەوە یان ڕۆژە؟ | Done inside our app |  |
| 147 | How long until New Year? | چەند ماوە بۆ سەری ساڵ؟ | Done inside our app |  |
| 148 | Save my daughter's birthday, 15 March | لەدایکبوونی کچەکەم بنووسە ١٥ی ئازار | Done inside our app |  |
| 149 | Whose birthday is next? | لەدایکبوونەکان پیشان بدە | Done inside our app |  |

### Religious days

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 150 | When is Eid al-Fitr? | جەژنی ڕەمەزان کەیە؟ | Done inside our app |  |
| 151 | When is Eid al-Adha? | جەژنی قوربان کەیە؟ | Done inside our app |  |
| 152 | When is the Prophet's birthday? | مەولوود کەیە؟ | Done inside our app |  |
| 153 | When is Ashura? | عاشورا کەیە؟ | Done inside our app |  |
| 154 | When is the Day of Arafah? | ڕۆژی عەرەفە کەیە؟ | Done inside our app |  |
| 155 | When is the Islamic new year? | سەری ساڵی کۆچی کەیە؟ | Done inside our app |  |
| 156 | When is iftar? | کەی کاتی بەربانگە؟ | Done inside our app |  |
| 157 | When does suhoor end? | پارشێو تا کەیە؟ | Done inside our app |  |

### Timers and alarms

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 158 | Add 5 minutes to the timer | ٥ خولەک زیاد بکە بۆ تایمەرەکە | iPhone alarm (AlarmKit); asks permission once |  |
| 159 | When is my wake-up alarm? | زەنگی هەستانم بۆ کەیە؟ | Done inside our app |  |
| 160 | Cancel my wake-up alarm | زەنگی هەستان لابە | iPhone alarm (AlarmKit) | yes |

### Sums, units and money

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 161 | What is 10 percent of 200? | لە سەدا ١٠ی ٢٠٠ دەکاتە چەند؟ | Done inside our app |  |
| 162 | 20 percent off 50 thousand | لە سەدا ٢٠ داشکاندن لە ٥٠ هەزار چەندە؟ | Done inside our app |  |
| 163 | Split 100 thousand between 4 people | ١٠٠ هەزار بەسەر ٤ کەس دابەش بکە | Done inside our app |  |
| 164 | How much zakat on 10 million? | زەکاتی ١٠ ملیۆن چەندە؟ | Done inside our app |  |
| 165 | How many kilometres is 5 miles? | ٥ میل چەند کیلۆمەترە؟ | Done inside our app |  |
| 166 | How many kilos is 10 pounds? | ١٠ پاوند چەند کیلۆیە؟ | Done inside our app |  |
| 167 | How many degrees is 100 Fahrenheit? | ١٠٠ فەهرەنهایت چەند سیلیزییە؟ | Done inside our app |  |
| 168 | How many grams is 3 mithqal? | ٣ مسقاڵ چەند گرامە؟ | Done inside our app |  |
| 169 | How many square metres is 2 donum? | ٢ دۆنم چەند مەترە؟ | Done inside our app |  |
| 170 | Change euros to dinars | سەد یۆرۆ بکە بە دینار | Done inside our app |  |

### Health notes

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 171 | Write down my weight | کێشم بنووسە ٧٠ کیلۆ | Done inside our app |  |
| 172 | Show my weight | کێشم پیشان بدە | Done inside our app |  |
| 173 | Write down my temperature | پلەی گەرمیم بنووسە ٣٧ | Done inside our app |  |
| 174 | Show my temperature | پلەی گەرمیم پیشان بدە | Done inside our app |  |
| 175 | Write down my pain | ئازارەکەم بنووسە ئەژنۆم | Done inside our app |  |
| 176 | Show my pain notes | ئازارەکانم پیشان بدە | Done inside our app |  |
| 177 | Write down my sleep | خەوم بنووسە ٦ سەعات | Done inside our app |  |
| 178 | Show my sleep | خەوم پیشان بدە | Done inside our app |  |
| 179 | Write down my steps | هەنگاوەکانم بنووسە ٣ هەزار | Done inside our app |  |
| 180 | Show my steps | هەنگاوەکانم پیشان بدە | Done inside our app |  |
| 181 | Write down my pulse | لێدانی دڵم بنووسە ٧٢ | Done inside our app |  |
| 182 | Show my pulse | لێدانی دڵم پیشان بدە | Done inside our app |  |
| 183 | Write down a question for the doctor | پرسیارێک بۆ دکتۆر بنووسە چەند بڕۆم | Done inside our app |  |
| 184 | Show my questions for the doctor | پرسیارەکانی دکتۆر پیشان بدە | Done inside our app |  |
| 185 | Write down my blood group | گرووپی خوێنم بنووسە ئۆ پۆزەتیڤ | Done inside our app |  |
| 186 | What is my blood group? | گرووپی خوێنم چییە؟ | Done inside our app |  |
| 187 | Show my health notes | تۆمارەکانی تەندروستیم پیشان بدە | Done inside our app |  |
| 188 | Send my health notes | تۆمارەکانی تەندروستیم بنێرە | Opens the share sheet | yes |

### Notes, lists, debts and spending

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 189 | Take bread off my list | نان لە لیستەکەم لابە | Done inside our app | yes |
| 190 | Send my list | لیستەکەم بنێرە | Opens the share sheet | yes |
| 191 | Read my last note | دوایین تێبینیم بۆ بخوێنەوە | Done inside our app |  |
| 192 | Find the note about the key | تێبینی کلیل بدۆزەرەوە | Done inside our app |  |
| 193 | Send my last note | تێبینییەکەم بنێرە | Opens the share sheet | yes |
| 194 | Delete all my notes | هەموو تێبینییەکانم بسڕەوە | Done inside our app | yes |
| 195 | Remember: the key is on the table | لەبیرت بێت کلیلەکە لەسەر مێزەکەیە | Done inside our app |  |
| 196 | Where did I put the key? | کلیلەکەم لە کوێ دانا؟ | Done inside our app |  |
| 197 | Write down a debt | قەرز بنووسە ئازاد ٥٠ هەزار | Done inside our app |  |
| 198 | Show my debts | قەرزەکان پیشان بدە | Done inside our app |  |
| 199 | Delete the last debt | دوایین قەرز بسڕەوە | Done inside our app | yes |
| 200 | Write down spending | خەرجی بنووسە ١٠ هەزار بۆ نان | Done inside our app |  |
| 201 | How much did I spend this month? | خەرجی ئەم مانگە چەندە؟ | Done inside our app |  |
| 202 | Delete the last spending | دوایین خەرجی بسڕەوە | Done inside our app | yes |

### About me and my family

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 203 | Save my own number | ژمارەی خۆم بنووسە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ | Done inside our app |  |
| 204 | What is my own number? | ژمارەی خۆم چەندە؟ | Done inside our app |  |
| 205 | Save my address | ناونیشانم بنووسە هەولێر گەڕەکی ئازادی | Done inside our app |  |
| 206 | What is my address? | ناونیشانم چییە؟ | Done inside our app |  |
| 207 | Who is in my family? | خێزانەکەم کێن؟ | Done inside our app |  |
| 208 | What is my son's number? | ژمارەی کوڕەکەم چەندە؟ | Done inside our app |  |

### Small pleasant things

| # | Command | Sorani (draft) | How | Ask «بەڵێ»? |
|---:|---|---|---|:---:|
| 209 | Tell me a proverb | پەندێکم بۆ بڵێ | Done inside our app |  |
| 210 | Tell me a riddle | مەتەڵێکم بۆ بڵێ | Done inside our app |  |
| 211 | What is the answer to the riddle? | وەڵامی مەتەڵەکە چییە؟ | Done inside our app |  |
| 212 | Tell me a story | چیرۆکێکم بۆ بگێڕەوە | Done inside our app |  |
| 213 | Roll the dice | زار هەڵبدە | Done inside our app |  |
| 214 | Toss a coin | شێر یان خەت | Done inside our app |  |

### Left out

- Weather, exchange rates, news or gold prices inside our app: they need the internet.
- Wi-Fi, Bluetooth, flight mode, silent mode and changing the volume: no iPhone app may do that.
- Anything that judges a health value, or says what to take: the app only writes down and reads back.
- Prayer texts and religious advice: nobody has checked them. Zakat is only the sum, 2.5%.
- Playing a song or a named person's photos: other apps have no documented link for it.

## What iPhone doesn't allow

- Sending a message without a tap on Send.
- Turning Wi-Fi, Bluetooth or airplane mode on or off, or changing the ring volume.
- Opening another app while the phone is locked: it must be unlocked first.

Our app stays offline. Maps, WhatsApp and the others use the internet themselves.

## How a sentence is understood (2026-12-22, Android must copy this)

- **Filler words** (please, my dear, can you, I want…, in all dialects) cost nothing: `Letters.fillers`.
- **`may`**: words that change nothing for one command. **`unless`**: words that show another command was meant.
- **`otherWays`**: a second word order or verb for a command that already exists. Not shown in the list.
- **Closer match**: messages, calls, location and deleting need a better match than the rest, also to be offered as a button. Two short words heard badly are never enough (`evidence`, `chooseEvidence`, `short`).
- When unsure, the app shows the closest commands as buttons.
