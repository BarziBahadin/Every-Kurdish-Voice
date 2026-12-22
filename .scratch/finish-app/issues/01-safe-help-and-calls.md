# 01 · Safe Help and calls
Status: done (merged 22 Dec 2026)

Goal: a person who asks for help always gets the call question, and nobody is called by accident.

Files: `Calling.swift`, `Routing.swift`, `VoiceCommands.swift` (`receive`, `isYes`), `DesignA.swift` (Help tile, `HomeContent`), and in `EveryKurdishVoiceApp.swift` only `speakThenDial`, `finish`, `handle` and the home/result layout for Help. Tests: `.scratch/calling/`, `.scratch/voice-commands/{routing,actions}/`.

## Do
1. **Help first.** A Help sentence opens the call question before commands, reminders and answers get it, also while another question is open. Today «یارمەتیم بکە», «هاریکاریا من بکە», «Alîkarî lazim e» do nothing, and «فریام کەون باش نیم» starts a text message.
2. **More words**, in all dialects: at least «هاوکاریم بکە», «کەوتووم», «ئیسعاف», "ez ketim", "ambulans". Avoid false alarms: «یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم» stays a call to the son; talk such as «دوێنێ کەوتم» (I fell yesterday), «نرخی دۆلار کەوتووە» and «یارمەتی دایکم دا» must not trigger. Negations don't trigger.
3. **One strict yes.** Keep the signature `CallMatcher.answer(_:) -> Bool?`; the reminders agent uses it too. True only when the reply is short (at most 4 words), starts with a real yes word, and has no "no" word. Drop «بکە» and "e" as yes words. Keep accepting «بەڵێ», «بەلێ», «بەڵێ پەیوەندی بکە», «ئەرێ», "erê", "belê". `VoiceCommands.isYes` uses the same function. A longer sentence drops the question and is handled as a new request.
   Must not place a call: «ئێستا هەوا باشە», «تەلەڤیزیۆنەکە کپ بکە», «چایەکە ئامادە بکە», «بیرم بخەرەوە سەعات پێنج دەرمانەکەم بخۆم».
4. **Honest calling.** `placeCall` checks whether the link opened, for phone calls too. If not: show and say that the call was not made. When the phone is locked, say "unlock the phone first" before asking (same check as `Device.unlocked`), Help included, and keep the question so it works after unlocking within its normal time limit.
5. **Help button always visible** on the home and result screens. With no emergency contact it asks about 112. It still asks «بەڵێ» first.

6. **Repeated Help calls at once** (owner, 22 Dec 2026). While the Help question is open, a second clear Help sentence places that same call, like «بەڵێ». Only for the Help question: Help said while "call Mum?" is open opens the Help question instead. Not for negations, and not for the same recording heard twice. The locked-phone rule in 4 still applies.

## Don't
Add 104 or 122. Never call without a yes, a tap on the yes button, or a repeated Help (below).

## Done when
Every sentence above is a passing test, old routing, calling and action tests pass, and the app builds.
