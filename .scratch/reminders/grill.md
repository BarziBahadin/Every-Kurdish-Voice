# Self-grill: reminders · 14 Dec 2026

> Updated 22 Dec 2026 (issue 03): items 9 and 17 are now built. See [the new rules](README.md#22-dec-2026-times-people-can-trust).

`grilling` skill, run on myself (the manager said decide alone). Each line: risk → decision. ✅ = fixed with a test in this round; 📝 = noted, not built.

## How older people phrase it

1. Repeating the trigger («بیرم بخەرەوە، بیرم بخەرەوە سەعات ٥…») → take every trigger, not just the first. ✅
2. Politeness and address words («تکایە», «گیان», «کوڕم», «ji kerema xwe», «هیڤیە») → keep them out of the title. ✅
3. Only a part of the day, no hour («ئێوارە بیرم بخەرەوە…», «نیوەڕۆ», «شەو») → default hours: morning 8, noon 12, evening 18, night 21. The confirmation says the time, so a wrong guess is caught. ✅
4. "In an hour and a half" («دوای سەعاتێک و نیو», «دوو سەعات و نیوی تر») → «و نیو» adds half a unit. ✅
5. A dot in the time («١٠.٣٠») → read as «١٠:٣٠». ✅
6. Numbers in the title («دوو حەب بخۆم») stay in the title. ✅ (test only)
7. Medicine "for a week" or "for 10 days" («بۆ ماوەی حەوت ڕۆژ», «بۆ ماوەی هەفتەیەک», «heta 5 rojan») → daily, ending after N days. ✅
8. "Every two days" («هەموو دوو ڕۆژ جارێک») can't be a calendar repeat → don't guess; open the editor with no time. ✅
9. "Three times a day" («سێ جار لە ڕۆژێکدا») → without the times, the editor opens. With them («٨ی بەیانی و ٨ی ئێوارە»), all are set with one yes. ✅ (22 Dec)
10. Prayer names («نوێژی بەیانی») → stay in the title; no time is guessed, because prayer times change daily. Already done.

## How it can go wrong

11. **Wrong day, midnight:** «ئەمشەو سەعات ١٢» or «٢ی شەو» gave no date (today 00:00 is already past). Night hours before 5 belong to the next calendar day. ✅
12. **Wrong day, after midnight:** «سبەی سەعات ٩» said at 00:30 means the same morning (the person hasn't slept). Before 04:00, «سبەی» is today. ✅
13. **AM/PM, twelve:** «سەعات ١٢» said at 13:00 picked midnight. Twelve with no part of the day means noon. ✅
14. **AM/PM, early hours:** «سەعات ٥» at 04:00 picks 05:00. 📝 Kept, because "soonest" is right most of the day and the confirmation repeats the time.
15. **A repeat that never stops:** daily reminders run forever. → "for N days" schedules N one-off notifications (at most 30) instead of an endless repeat, and the confirmation says «بۆ ٧ ڕۆژ». ✅ Endless daily or weekly repeats stay possible, and the confirmation says «هەموو ڕۆژێک», so the person knows. Cancelling by voice works (`ReminderCommand`).
16. **Duplicates:** saying the same reminder twice made two. → same title, same repeat and same time means "you already have this reminder" (or «Ev bîranîn jixwe heye», or «ئەڤ بیرئینانە یا هەی»), with nothing scheduled. ✅
17. **iOS limit:** iOS keeps at most 64 pending notifications. → a reminder that doesn't fit is refused, and the app says so. The 30-per-reminder cap keeps several medicine courses possible. ✅ (22 Dec)
18. **Daily "from tomorrow"** («لە سبەینێوە ڕۆژانە سەعات ٨») would fire today if 08:00 hasn't passed, because a daily calendar trigger ignores the start day. → the app asks instead of guessing. ✅ (22 Dec)
19. **Weekday ambiguity:** «یەکشەممەی داهاتوو» said on Saturday gives tomorrow, not the Sunday after. 📝 The confirmation names the day.
20. **Stale copies when editing:** updating a "for N days" reminder must remove its old one-off notifications. Cancel and update now remove every notification whose ID starts with the reminder's ID. ✅ (not testable on the Mac)
