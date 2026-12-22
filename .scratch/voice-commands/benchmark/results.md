# Voice command benchmark

The current numbers are under [Now](#now-214-commands-new-wordings-and-the-help-fix); the rest is the first run, `main` at `ba185dc`, 22 December 2026. How it works and its limits: [README](README.md).

**These are written sentences with real kinds of model mistakes, not recordings of people.** No native speaker has checked them. Southern and Hawrami have about one short sentence per command, so their numbers are rough.

## The first run, in short

- **The app knows its own sentences, not people's.** Its example sentences work 96–100% of the time. Asked in other words, the right command runs 9–23% of the time when spelled correctly, and 3–14% when misheard.
- **Sorani is not clearly the best.** It beats Kurmanji by 8 points and Badini in Latin letters by 7. It is level with Badini in Arabic letters. Southern scores higher and Hawrami about the same, but those differences may be chance.
- **The new commands rarely run by accident:** 1 of 602 ordinary whole sentences. The older parts are the risk: calls, Help, reminders or answers acted on 9 of 100 Sorani and 11 of 209 Kurmanji sentences.

Of the 1,164 clean sentences, 166 ran the right command, 103 showed it as a button, 84 showed only wrong buttons, 134 did something wrong and 677 found nothing.

## Now: 214 commands, new wordings and the Help fix

`main`, app code `d2ea066`, 22 December 2026. Same 1,164 sentences and seed as the runs below.

| All 1,164 clean sentences | Before (`ba185dc`) | Now |
|---|---:|---:|
| Right command first time | 166 (14%) | 368 (32%) |
| Wrong action at once | 134 (12%) | 65 (6%) |

- **Better in five of the six groups.** Sorani went from 16% to 39%, Kurmanji from 9% to 35%.
- **Hawrami got slightly worse:** from 19% to 15%, and from 8% to 3% when misheard. It has only 81 short sentences, so this may partly be chance.
- **Ordinary talk:** Help asks more easily again since the safety fix, on purpose, so it reacts to a few more sentences than at `619288d` (Kurmanji 4 of 209 instead of 1).
- The script missed 25 of the 214 commands in its check of the app's own sentences. That is fixed; it didn't change the numbers for people's own words.

#### Clean sentences

Spelled correctly.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| Sentences tried | 348 | 275 | 179 | 179 | 102 | 81 |
| Words per sentence, average | 5.2 | 6.5 | 5.9 | 6.1 | 4.3 | 3.9 |
| **Right command first time** | 39.4% | 35.3% | 30.7% | 16.8% | 36.3% | 14.8% |
| 95% range | 34–45% | 30–41% | 24–37% | 12–23% | 27–46% | 8–22% |
| Right command among the 3 shown | 12.6% | 12.4% | 11.7% | 9.5% | 9.8% | 18.5% |
| Buttons shown, none right | 8.6% | 4.7% | 7.8% | 10.6% | 7.8% | 3.7% |
| Wrong action at once | 8.0% | 6.5% | 3.9% | 3.9% | 2.0% | 3.7% |
| … of which calls, Help, reminders or fixed answers | 4.6% | 3.3% | 1.7% | 2.2% | 0.0% | 0.0% |
| Nothing found | 31.3% | 41.1% | 45.8% | 59.2% | 44.1% | 59.3% |

#### Misheard sentences

The same sentences, 3 times each, with the speech models' kinds of letter mistakes.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| Sentences tried | 1044 | 825 | 537 | 537 | 306 | 243 |
| **Right command first time** | 23.6% | 12.7% | 17.5% | 6.1% | 22.9% | 2.9% |
| 95% range | 20–28% | 10–16% | 13–22% | 4–9% | 17–30% | 1–5% |
| Right command among the 3 shown | 10.4% | 9.0% | 7.3% | 4.7% | 10.8% | 7.8% |
| Buttons shown, none right | 6.9% | 2.7% | 4.5% | 5.2% | 4.9% | 2.5% |
| Wrong action at once | 4.8% | 2.5% | 2.4% | 1.9% | 1.6% | 0.4% |
| … of which calls, Help, reminders or fixed answers | 2.1% | 1.3% | 1.3% | 0.7% | 0.0% | 0.0% |
| Nothing found | 54.3% | 73.1% | 68.3% | 82.1% | 59.8% | 86.4% |

#### Check: the catalogue's own example sentences

From `words-to-check.md`. These should nearly all work; the app was built on them.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| Sentences tried | 214 | 214 | 214 | 0 | 80 | 31 |
| Right command first time | 98.6% | 98.6% | 97.2% | – | 97.5% | 93.5% |

#### False triggers on ordinary speech

Real transcripts in which nobody asked the app for anything. Misheard here is what the model really wrote.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| **Whole sentences, clean** | 100 | 209 | no text | 13 | 160 | 120 |
| – a command ran | 1 (1.0%) | 1 (0.5%) | – | 0 (0.0%) | 1 (0.6%) | 0 (0.0%) |
| – calls, Help, reminders or answers acted | 2 (2.0%) | 4 (1.9%) | – | 0 (0.0%) | 1 (0.6%) | 0 (0.0%) |
| – buttons shown | 1 (1.0%) | 1 (0.5%) | – | 0 (0.0%) | 1 (0.6%) | 1 (0.8%) |
| **Whole sentences, misheard** | 100 | 209 | no text | 13 | 160 | 120 |
| – a command ran | 1 (1.0%) | 1 (0.5%) | – | 0 (0.0%) | 1 (0.6%) | 1 (0.8%) |
| – calls, Help, reminders or answers acted | 2 (2.0%) | 5 (2.4%) | – | 0 (0.0%) | 1 (0.6%) | 1 (0.8%) |
| – buttons shown | 1 (1.0%) | 1 (0.5%) | – | 0 (0.0%) | 2 (1.2%) | 1 (0.8%) |
| **Pieces of 2–5 words, clean** | 373 | 772 | no text | 26 | 341 | 204 |
| – a command ran | 5 (1.3%) | 4 (0.5%) | – | 0 (0.0%) | 4 (1.2%) | 2 (1.0%) |
| – calls, Help, reminders or answers acted | 2 (0.5%) | 5 (0.6%) | – | 0 (0.0%) | 2 (0.6%) | 0 (0.0%) |
| – buttons shown | 25 (6.7%) | 14 (1.8%) | – | 0 (0.0%) | 18 (5.3%) | 6 (2.9%) |
| **Pieces of 2–5 words, misheard** | 381 | 771 | no text | 24 | 356 | 199 |
| – a command ran | 6 (1.6%) | 3 (0.4%) | – | 0 (0.0%) | 4 (1.1%) | 2 (1.0%) |
| – calls, Help, reminders or answers acted | 2 (0.5%) | 5 (0.6%) | – | 0 (0.0%) | 1 (0.3%) | 1 (0.5%) |
| – buttons shown | 17 (4.5%) | 9 (1.2%) | – | 0 (0.0%) | 18 (5.1%) | 9 (4.5%) |

## After calls, Help and answers need a real request

Run once at `619288d`, 22 December 2026, same sentences and seed. Everything outside this section is the older run at `ba185dc`.

| | Before | After |
|---|---:|---:|
| Wrong actions, 1,164 clean sentences | 134 | 67 |
| … of which calls, Help, reminders or fixed answers | 106 | 39 |
| Older parts acted on ordinary whole sentences: Sorani, of 100 | 9 | 1 |
| Kurmanji, of 209 | 11 | 1 |
| Southern, of 160 | 1 | 0 |
| Hawrami, of 120 | 1 | 0 |
| Right command first time, clean | 166 | 166 |

Slightly worse: misheard Badini in Arabic letters fell from 8.6% to 8.4% right first time, and a few more sentences show only wrong buttons. Most sentences that lost a wrong action now find nothing (677 before, 733 after).

## Main kinds of failure

1. **Extra or polite words.** «بێ زەحمەت کامێرای مۆبایلەکە بکەرەوە» ("please open the phone's camera") finds nothing.
2. **Other everyday words.** "Where is", "I want to" or "find me" said in a way that isn't in the word lists: «بانکی نزیک چکۆن», "park li ku ye".
3. **Older code takes the sentence first.** This is 106 of the 134 wrong actions, 46 of them calls. All 13 ways of asking to open WhatsApp became a call, because "WhatsApp" counts as a call word.
4. **A similar command wins,** such as writing blood pressure down instead of showing it.

## Numbers

App code last changed in ba185dc, 22 December 2026. Seed 2212.

### Clean sentences

Spelled correctly.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| Sentences tried | 348 | 275 | 179 | 179 | 102 | 81 |
| Words per sentence, average | 5.2 | 6.5 | 5.9 | 6.1 | 4.3 | 3.9 |
| **Right command first time** | 16.4% | 8.7% | 16.8% | 9.5% | 22.5% | 18.5% |
| 95% range | 12–21% | 6–12% | 11–23% | 6–14% | 15–32% | 10–27% |
| Right command among the 3 shown | 6.6% | 8.0% | 10.1% | 6.7% | 17.6% | 12.3% |
| Buttons shown, none right | 7.5% | 2.9% | 6.1% | 10.6% | 9.8% | 12.3% |
| Wrong action at once | 12.6% | 16.4% | 8.4% | 8.4% | 5.9% | 11.1% |
| … of which calls, Help, reminders or fixed answers | 10.3% | 14.5% | 6.7% | 3.9% | 4.9% | 7.4% |
| Nothing found | 56.9% | 64.0% | 58.7% | 64.8% | 44.1% | 45.7% |

### Misheard sentences

The same sentences, 3 times each, with the speech models' kinds of letter mistakes.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| Sentences tried | 1044 | 825 | 537 | 537 | 306 | 243 |
| **Right command first time** | 9.0% | 2.9% | 8.6% | 2.6% | 14.1% | 7.8% |
| 95% range | 6–12% | 1–5% | 5–12% | 1–5% | 9–20% | 4–12% |
| Right command among the 3 shown | 5.4% | 5.0% | 8.2% | 3.4% | 15.7% | 5.3% |
| Buttons shown, none right | 5.6% | 2.1% | 4.3% | 3.4% | 4.2% | 1.6% |
| Wrong action at once | 7.3% | 7.2% | 5.4% | 5.0% | 4.6% | 3.7% |
| … of which calls, Help, reminders or fixed answers | 5.9% | 6.2% | 4.7% | 2.4% | 3.9% | 2.1% |
| Nothing found | 72.8% | 82.9% | 73.6% | 85.7% | 61.4% | 81.5% |

### Check: the catalogue's own example sentences

From `words-to-check.md`. These should nearly all work; the app was built on them.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| Sentences tried | 100 | 100 | 100 | 0 | 55 | 31 |
| Right command first time | 100.0% | 100.0% | 99.0% | – | 96.4% | 100.0% |

### False triggers on ordinary speech

Real transcripts in which nobody asked the app for anything. Misheard here is what the model really wrote.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| **Whole sentences, clean** | 100 | 209 | no text | 13 | 160 | 120 |
| – a command ran | 0 (0.0%) | 0 (0.0%) | – | 0 (0.0%) | 0 (0.0%) | 1 (0.8%) |
| – calls, Help, reminders or answers acted | 9 (9.0%) | 11 (5.3%) | – | 0 (0.0%) | 1 (0.6%) | 1 (0.8%) |
| – buttons shown | 0 (0.0%) | 0 (0.0%) | – | 0 (0.0%) | 3 (1.9%) | 2 (1.7%) |
| **Whole sentences, misheard** | 100 | 209 | no text | 13 | 160 | 120 |
| – a command ran | 0 (0.0%) | 0 (0.0%) | – | 0 (0.0%) | 0 (0.0%) | 1 (0.8%) |
| – calls, Help, reminders or answers acted | 9 (9.0%) | 12 (5.7%) | – | 0 (0.0%) | 1 (0.6%) | 2 (1.7%) |
| – buttons shown | 0 (0.0%) | 0 (0.0%) | – | 0 (0.0%) | 4 (2.5%) | 0 (0.0%) |
| **Pieces of 2–5 words, clean** | 373 | 772 | no text | 26 | 341 | 204 |
| – a command ran | 0 (0.0%) | 1 (0.1%) | – | 0 (0.0%) | 2 (0.6%) | 1 (0.5%) |
| – calls, Help, reminders or answers acted | 6 (1.6%) | 7 (0.9%) | – | 0 (0.0%) | 3 (0.9%) | 1 (0.5%) |
| – buttons shown | 16 (4.3%) | 5 (0.6%) | – | 0 (0.0%) | 14 (4.1%) | 9 (4.4%) |
| **Pieces of 2–5 words, misheard** | 381 | 771 | no text | 24 | 356 | 199 |
| – a command ran | 1 (0.3%) | 0 (0.0%) | – | 0 (0.0%) | 0 (0.0%) | 1 (0.5%) |
| – calls, Help, reminders or answers acted | 7 (1.8%) | 9 (1.2%) | – | 0 (0.0%) | 1 (0.3%) | 2 (1.0%) |
| – buttons shown | 12 (3.1%) | 4 (0.5%) | – | 0 (0.0%) | 15 (4.2%) | 4 (2.0%) |

Commands that ran:

- Sorani, piece, misheard: «گەورەی خەڵکەوە» → biggerText
- Kurmanji, piece, clean: «yê din bibe» → goTo
- Southern, piece, clean: «دووس بەورێ» → biggerText
- Southern, piece, clean: «دەس بچوو» → smallerText
- Hawrami, whole, clean: «من بە خوایتا سپارنوو خواتا چەنی» → goTo
- Hawrami, piece, clean: «من بە خوایتا سپارنوو خواتا» → goTo
- Hawrami, whole, misheard: «من بە خوایتا سارنۆ قواتا چەنی» → goTo
- Hawrami, piece, misheard: «من بە» → goTo

The older parts that acted: help 39, call 22, answer 10, کاتی بانگ 7, سەعات چەندە؟ 4.

### Time

On this Mac, optimised build, clean sentences, one at a time. Other work on the Mac makes it slower.

| | Sorani | Kurmanji | Badini, Arabic letters | Badini, Latin letters | Southern | Hawrami |
|---|---:|---:|---:|---:|---:|---:|
| Matching, median | 5.9 ms | 6.1 ms | 4.3 ms | 4.9 ms | 2.3 ms | 3.1 ms |
| Matching, slowest | 30.2 ms | 30.3 ms | 17.6 ms | 19.4 ms | 18.8 ms | 17.9 ms |
| The whole decision, median | 14.2 ms | 15.2 ms | 12.5 ms | 13.0 ms | 9.4 ms | 9.6 ms |
| The whole decision, slowest | 49.1 ms | 40.7 ms | 42.8 ms | 35.3 ms | 30.9 ms | 29.6 ms |

### Is Sorani the best?

Right first time, Sorani minus the other dialect, on the commands both have. In brackets the 95% range: if it includes 0, the difference may be chance.

| Compared with | Commands | Clean | Misheard |
|---|---:|---:|---:|
| Kurmanji | 100 | +8 points (+3 to +12) | +6 points (+3 to +9) |
| Badini, Arabic letters | 100 | +0 points (-6 to +5) | +0 points (-3 to +4) |
| Badini, Latin letters | 100 | +7 points (+2 to +13) | +6 points (+3 to +10) |
| Southern | 100 | -6 points (-15 to +2) | -5 points (-11 to +1) |
| Hawrami | 80 | -2 points (-12 to +8) | +2 points (-3 to +7) |

### 20 useful failures

Chosen by rule, all from clean sentences: up to 10 wrong actions, then the commands missed most often; one per command, dialects in turn.

| Dialect | Said | Expected | What happened |
|---|---|---|---|
| Kurmanji | Tu dikarî çi bikî | showCommands | did older: answer «Ez dikarim saet, dîrok, roj, demên …» |
| Sorani | بیرم بهێنەوە ئەمڕۆ چ ئیشێکم لەسەرە | today | did older: reminder |
| Badini, Latin letters | Ji nuke demî bo min hesab bike | stopwatch | did wakeMe |
| Badini, Arabic letters | بنڤیسە ئەز ئەڤ شەڤە درەنگ دزڤڕم | sendLate | did writePressure |
| Southern | شاشەگە سیە بکە | darkScreen | did older: شاشەکە ڕووناکتر بکە |
| Hawrami | شۆت بنویسە دلێ لیستەکەیم | addToList | did writeNote |
| Sorani | زەختم لەم ڕۆژانەدا چەند بووە | showPressure | did writePressure |
| Badini, Latin letters | Min beve bo mala me | goHome | did goTo |
| Badini, Arabic letters | من بەری نوکە چ گۆتبوو نیشا من بدە | showHistory | did goTo |
| Southern | ئەوە وەتم کل بکە | shareText | did copyText |
| Kurmanji | Ez vî tiştê hûr nabînim, bi kamerayê mezin bike | magnify | nothing |
| Hawrami | بانکی نزیک چکۆن | nearBank | nothing |
| Sorani | عیادەیەکی دکتۆر لەم نزیکانە هەیە | nearDoctor | nothing |
| Kurmanji | Ez dixwazim bimeşim, park li ku ye | nearPark | nothing |
| Badini, Arabic letters | ئەز یێ برسیمە ل کیڤە خوارنێ بخۆم | nearRestaurant | nothing |
| Southern | دوکان نزیک ها لە کوو | nearShop | nothing |
| Hawrami | ئیسە چ وەرزێوەن | season | nothing |
| Sorani | بە کوڕەکەم بڵێ ئەمشەو نان لای ئێمە بخوات | sendDinner | showed sendWhereAreYou |
| Kurmanji | Notên min ji min re bixwîne | showNotes | nothing |
| Badini, Arabic letters | پیت گەلەک د مەزنن پیچەکێ بچویک بکە | smallerText | nothing |
