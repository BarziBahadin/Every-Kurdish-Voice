# Calling by voice

"پەیوەندی بە دایکم بکە" (call my mum) → find the contact → ask "پەیوەندی بە دایکم بکەم؟" → on "بەڵێ" / "erê" open `tel:`. iOS then shows its own call prompt too.

Code: [`EveryKurdishVoice/Calling.swift`](../../EveryKurdishVoice/Calling.swift). `CallMatcher` is the pure Kurdish matching; `Calling` reads Contacts and dials.

## Check

```bash
swiftc EveryKurdishVoice/Calling.swift .scratch/calling/main.swift -o /tmp/calling-check && /tmp/calling-check
```

2026-12-14: all 86 checks pass on the Mac (round 1: 24, round 2: 62 more: ring, WhatsApp, nicknames, numbers, yes/no); `Calling.swift` type-checks for iOS 16.4. Not yet run on the iPhone.

## Kurdish examples (all in [main.swift](main.swift))

| Said | Variety | Finds |
| --- | --- | --- |
| پەیوەندی بە دایکم بکە | Sorani | mum |
| پەیوەندی بە دایکمەوە بکە | Sorani | mum |
| برادەر تەلەفۆن بۆ دایکم بکە | Sorani, wake word | mum |
| telefonî dayika min bike · gazî diya min bike | Kurmanji | mum |
| تەلەفۆن بۆ باوکم بکە · zengî bavê min lêxe · تەلەفۆنێ بۆ بابێ من بکە | Sorani · Kurmanji · Badini | dad |
| پەیوەندی بە کوڕەکەمەوە بکە · telefonî kurê min bike | Sorani · Kurmanji | son |
| پەیوەندی بە کچەکەم بکە · telefonî keça min bike | | daughter |
| پەیوەندی بە خوشکەکەم بکە · telefonî xwişka min bike | | sister |
| پەیوەندی بە براکەم بکە · telefonî birayê min bike | | brother |
| پەیوەندی بە نەوەکەم بکە · پەیوەندی بە دراوسێکەم بکە | | grandchild · neighbour (owner asked) |
| پەیوەندی بە ئازاد ئەحمەد بکە | | that one Azad |
| پەیوەندی بە ئازاد بکە | | two Azads → "کامیان؟" then the user says the full name |
| پەیوەندی بە برادەرەکەم بکە | | nothing: برادەر (wake word) is not برا |
| برادەر کاتژمێر چەندە | | not a call |
| زەنگ لە کوڕەکەم بدە · بانگی دایکم بکە · lêxe bavê min | ring | son · mum · dad |
| لە واتساپ پەیوەندی بە دایکمەوە بکە · bi whatsappê telefonî keça min bike | WhatsApp | opens the WhatsApp chat (no public call link; call is one tap there) |
| پەیوەندی بە کاکەم بکە · پەیوەندی بە دادەم بکە | nicknames | contact saved as «کاکە …» / «دادە …» first |
| باپیر · نەنە · مامە / apo · خاڵۆ · ژنەکەم / jina min | more family | grandpa · grandma · uncle · uncle · wife |
| پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە · سفر حەوت پێنج سفر … | numbers | dials that number (7+ digits, digit by digit) |

## Yes, no, cancel

- Yes: بەڵێ، ئا، ئەرێ، ها، باشە، تەواو، erê، belê، ê، temam …
- No or cancel: نا، نەخێر، نە، مەکە، بەسە، بیوەستێنە، na، nexêr، neke، betal …
- Both in one reply ("بەڵێ نا") counts as no. Silence, an empty transcript or anything unclear cancels: it never dials on a doubt. A reply after 60 s is treated as a new request.

## How a contact is found

1. A family word in the sentence (any dialect form, with endings like م, ەکەم, کەم, ەوە, ê, a) matches contacts whose name or nickname holds any form of the same word, including English labels like "Mum", "Baba" that a family helper may have saved.
2. Otherwise the contact's first name, said with any of those endings. If the whole name was said, only that person.
3. One hit: confirm. Several: "کامیان؟" plus up to five names. None: "ئەو کەسەم نەدۆزییەوە."

## Hook-up the manager needs to do

- Add `Calling.swift` to the app target in `project.pbxproj`.
- `Info.plist`: `NSContactsUsageDescription` = `بۆ ئەوەی کاتێک دەڵێیت «پەیوەندی بە دایکم بکە» کەسەکە بدۆزمەوە.` (Sorani: to find the person when you say "call my mum"). No other key: `tel:` needs none.
- `EveryKurdishVoiceApp.swift`: `@StateObject private var calling = Calling()`; give `Dictation` a `weak var calling: Calling?` next to `reminders`. Where it does `await reminders?.receive(text)`, ask calling first: `if await calling?.receive(text) != true { await reminders?.receive(text) }`. Show `calling.message` like `reminders.message`, and while `calling.confirming` show the same "Record yes, بەڵێ or erê" hint. Call `calling.clear()` wherever `reminders.clear()` runs.

## Known limits

- Contact names saved in Latin letters ("Azad") don't match a name spoken in Arabic script. Family labels in English do (Mum, Dad…).
- Uses the contact's first phone number.
- WhatsApp: numbers starting with 0 are taken as Iraqi (+964). Other countries need the + saved in Contacts.
- Numbers only digit by digit, not "حەوت سەد و پەنجا".
- Hawrami and Southern Kurdish forms are a few guesses (دالگ, باوە); need checking by a speaker.
- iOS never lets an app place a call without its own prompt, so the user confirms twice. Locked-screen calling isn't possible from `tel:`.
