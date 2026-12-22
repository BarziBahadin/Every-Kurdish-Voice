# Calling by voice

"پەیوەندی بە دایکم بکە" (call my mum) → find the contact → ask "پەیوەندی بە دایکم بکەم؟" → on "بەڵێ" / "erê" open `tel:`. iOS then shows its own call prompt too.

Code: [`EveryKurdishVoice/Calling.swift`](../../ios/EveryKurdishVoice/Calling.swift). `CallMatcher` is the pure Kurdish matching; `Calling` reads Contacts and dials.

## Check

```bash
swiftc ios/EveryKurdishVoice/{Calling,KurdishText}.swift .scratch/calling/main.swift -o /tmp/calling-check && /tmp/calling-check
```

2026-12-14: all 156 checks pass on the Mac (round 4: 12 for the user profile: gender filters wife/husband, «خێزان» / «هاوسەر» / hevser follow the gender) (round 1: 24; round 2: 62 for ring, WhatsApp, nicknames, numbers, yes/no; round 3: 44 for family roles and help, including 15 whole conversations); `Calling.swift` type-checks for iOS 16.4. Not yet run on the iPhone.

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

- Since 2026-12-22 a yes is at most 4 words, starts with a yes word, and holds only words that belong to saying yes («بەڵێ پەیوەندی بکە»، «بەڵێ دایکم» when Mum is asked about). «بکە» and "e" alone are no yes. Anything else drops the question and is a new request.
- Without «برادەر», only «بەڵێ», «ئەرێ», "erê", "belê" and their spellings are a yes (`roomAnswer`). The full list below is for the button and after «برادەر».
- Yes: بەڵێ، ئا، ئەرێ، ها، باشە، تەواو، erê، belê، ê، temam …
- No or cancel: نا، نەخێر، نە، مەکە، بەسە، بیوەستێنە، na، nexêr، neke، betal …
- Both in one reply ("بەڵێ نا") counts as no. Silence, an empty transcript or anything unclear cancels: it never dials on a doubt. A reply after 60 s is treated as a new request.

## Family roles (set up once by the family)

During setup the family member links each family word to a contact, so "call my son" never guesses. `FamilyBook` is stored on the phone only, in `Application Support/family.json`: file-protected and excluded from backup, like History. Since 2026-12-14 it no longer lives in UserDefaults, which goes into backups; an old UserDefaults copy is moved over once.

- Roles: `Role.allCases` (mother, father, son, daughter, sister, brother, grandchild, neighbour, grandfather, grandmother, uncle, maternalUncle, aunt, wife, husband). `role.title` is the Sorani label for the screen.
- API for the setup screen: `await calling.contacts()` lists contacts to pick from. Change a copy of `calling.book` (`link(person, as: .son)`, `unlink(person, from: .son)`, `emergency = person`), then call `calling.save(book)`, which is false when nothing was saved (since 2026-12-22).
- Two people under one role (two daughters) is fine: the user is asked "کامیان؟".
- A linked role is used first and needs no Contacts permission. Unlinked roles fall back to matching contact names.

## Help

«یارمەتی», «فریام کەون», «هاوار» (Sorani); "alîkarî", "hawar", "hewar" (Kurmanji); «هاریکاری», «ئالیکاری», «هاوار» (Badini).

- With an emergency contact: "پەیوەندی بە ڕێبین بکەم؟ یان بڵێ ١١٢." One «بەڵێ» calls the contact; «١١٢», «یەک یەک دوو» or «سەد و دوازدە» calls 112.
- With no emergency contact: "پەیوەندی بە ١١٢ بکەم؟", and «بەڵێ» calls 112.
- «نا», silence or an unclear reply calls no one. «یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم» ("help me call my son") is a normal call to the son.
- iOS still shows its own call prompt.

Since 2026-12-22 (155 cries and 138 ordinary sentences are in `main.swift`; a wrong question costs a «نەخێر», so doubt asks):

- Help is checked before commands, reminders and answers, whatever question is open. New words: «هاوکاری», «کەوتووم», «ئیسعاف», "ez ketim", "ambulans", «ئەز کەتم», "can't get up / breathe", "Mum has fallen".
- A second clear Help sentence while the Help question is open calls at once. Not for negations, reported words, talk about help, the same recording heard twice, or after 60 s. Tapping the button isn't a sentence: after a tap, the first sentence still asks.
- Locked phone: "unlock first" is said with the question, and a yes after unlocking still works within the 60 s.
- A call or chat that won't open says «پەیوەندی نەکرا.».
- «پەیوەندی بە هاوار بکە» calls a contact named Hawar if there is one; otherwise it is Help.

**Help in another sense** (2026-12-22): «یارمەتیدەر», "alîkarê mamoste", "em ê alîkariya gundiyan bikin", "help me with the cooking / housework" and Help words in the middle of long talk no longer ask. «یارمەتیم بدە لە کارەکەم» still asks: it can mean "I'm at work, help". Checked with 5,900 cries that asked before, padded with extra words or given the speech models' letter mistakes: 3 no longer ask, all badly garbled.

## What counts as a call

Since 2026-12-22 a call word is not enough (`CallMatcher.isCall`). It needs a request verb within six words, or an addressed person or number when the verb is missing or misheard. "Can you" and "I want to" count. Not calls: past and reported speech, «مەکە», the phone as a thing («تەلەفۆنەکەم», "telefona min"), "zengîn", «پەیوەندییەکان», and WhatsApp without someone to call. Cost: about 1 in 10 badly misheard call sentences that used to ask "who?" now does nothing.

## How a contact is found

0. A role linked at setup (see above).
1. A family word in the sentence (any dialect form, with endings like م, ەکەم, کەم, ەوە, ê, a) matches contacts whose name or nickname holds any form of the same word, including English labels like "Mum", "Baba" that a family helper may have saved.
2. Otherwise the contact's first name, said with any of those endings. If the whole name was said, only that person.
3. One hit: confirm. Several: "کامیان؟" plus up to five names; people with the same name also show their numbers. None: "ئەو کەسەم نەدۆزییەوە."

## Hook-up the manager needs to do

- Add `Calling.swift` to the app target in `project.pbxproj`.
- `Info.plist`: `NSContactsUsageDescription` = `بۆ ئەوەی کاتێک دەڵێیت «پەیوەندی بە دایکم بکە» کەسەکە بدۆزمەوە.` (Sorani: to find the person when you say "call my mum"). No other key: `tel:` needs none.
- `EveryKurdishVoiceApp.swift`: `@StateObject private var calling = Calling()`; give `Dictation` a `weak var calling: Calling?` next to `reminders`. Where it does `await reminders?.receive(text)`, ask calling first: `if await calling?.receive(text) != true { await reminders?.receive(text) }`. Show `calling.message` like `reminders.message`, and while `calling.confirming` show the same "Record yes, بەڵێ or erê" hint. Call `calling.clear()` wherever `reminders.clear()` runs.

## Known limits

- Contact names saved in Latin letters ("Azad") don't match a name spoken in Arabic script. Family labels in English do (Mum, Dad…).
- Uses the contact's first phone number. A linked role stores the number at setup: if it changes in Contacts, link again.
- 112 is the number the manager asked for. Check whether Kurdistan Region numbers (police 104, ambulance 122) should be offered too; the matcher would need only a new number.
- WhatsApp: if WhatsApp won't open, the app says «واتساپ نەکرایەوە، پەیوەندی نەکرا.» and places no phone call (the user agreed to WhatsApp, not a call).
- WhatsApp: numbers starting with 0 are taken as Iraqi (+964). Other countries need the + saved in Contacts.
- Numbers only digit by digit, not "حەوت سەد و پەنجا".
- Hawrami and Southern Kurdish forms are a few guesses (دالگ, باوە); need checking by a speaker.
- iOS never lets an app place a call without its own prompt, so the user confirms twice. Locked-screen calling isn't possible from `tel:`.

## Review fixes (2026-12-14, `.scratch/reviews/2026-12-14-integration.md`)

Tests written first; all 144 checks pass.

- «نەخێر، ١١٢ مەکە» no longer calls 112. "No" always wins, and 112 must be the whole number said.
- A WhatsApp link that won't open no longer turns into a phone call.
- «بانگ» counts only with a person or number, so «بانگی ئێوارە» (call to prayer) isn't a call. Reminder sentences («بیرم بخەرەوە …», «bîne bîra min …») are never taken by Calling. «یارمەتی دایکم بدەم» ("help mum") is no emergency, but «فریای دایکم کەون» is.
- FamilyBook is stored in a backup-excluded file, not UserDefaults.
