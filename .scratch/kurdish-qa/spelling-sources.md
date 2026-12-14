# Central Kurdish (Sorani, ckb) spelling and Unicode: sources for checking app text

Researched 2026-12-14. Every claim cites the source it was checked against. "Unverified" means no owning source was found.

## Sources used

- **CLDR ckb**: `common/main/ckb.xml`, main branch, read 2026-12-14. https://github.com/unicode-org/cldr/blob/main/common/main/ckb.xml
- **Unicode NamesList**: https://www.unicode.org/Public/UCD/latest/ucd/NamesList.txt
- **Unicode Core Spec ch. 9** (Arabic, §9.2.6 Kurdish): https://www.unicode.org/versions/Unicode16.0.0/core-spec/chapter-9/
- **AsoSoft normaliser** (Mahmudi et al. 2019): https://github.com/AsoSoft/AsoSoft-Library/blob/master/Normalize.cs
- **KLPT** (Sina Ahmadi), normaliser map and Sorani lexicon: https://github.com/sinaahmadi/klpt/blob/master/klpt/data/preprocess_map.json and `klpt/data/lexicon_ckb_arab.json`
- **Ahmadi 2019**, "A Rule-based Kurdish Text Transliteration System": https://arxiv.org/abs/1811.10278
- **r12a**, Central Kurdish orthography notes (W3C i18n): https://r12a.github.io/scripts/arab/ckb
- **Windows Central Kurdish keyboard**: https://kbdlayout.info/kbdkurd
- **Usage checks** (2026-12-14): rudaw.net/sorani home page, kurdistan24.net/ckb home page, and ckb.wikipedia.org search hit counts.

No online style guide from the Kurdish Academy or the KRG Ministry of Education was found. Their rules are **unverified**.

## Rules to apply

1. **Yeh is ی U+06CC.** Never use ي U+064A or ى U+0649. CLDR ckb lists ی in its main letter set and ي/ى only as "auxiliary" (exemplarCharacters). AsoSoft (`"ى|ي" → "ی"`) and KLPT both rewrite them. r12a marks U+064A as incorrect.
2. **Kaf is ک U+06A9.** Never use ك U+0643. CLDR puts ك in the auxiliary set only. AsoSoft and KLPT both map `ك → ک`.
3. **The vowel e/æ is ە U+06D5, in every position.**
   - Never write ه U+0647 + ZWNJ (the older font-era convention).
   - Never use a final ه or ة for the vowel.
   - AsoSoft converts `ه + ZWNJ → ە` and final `ه → ە`. KLPT does the same for `ه‌` and `ة`.
   - The Windows layout puts ە on the E key.
4. **Consonant /h/ is ه U+0647** (recommended; the sources disagree, see below).
   - AsoSoft maps non-final ھ → ه. KLPT maps `ھ(\S)` → `ه`.
   - The Windows layout has ه on H and no ھ key.
   - Rudaw has 304 ه and 0 ھ in its visible text.
   - Word-final /h/ is rare. The two normalisers disagree on it: AsoSoft writes `هـ` (ه + tatweel), KLPT writes `ھ`. Avoid word-final /h/ in app strings where possible.
5. **Use the Kurdish letters ڕ U+0695, ڵ U+06B5, ێ U+06CE, ۆ U+06C6, ڤ U+06A4.**
   - Unicode NamesList annotates each as Kurdish, and all are in CLDR ckb's main set.
   - Never build them from a base letter plus harakat (e.g. `ر` + kasra, `ی` + fatha). AsoSoft has explicit repair rules for these font-conversion errors.
6. **Word-initial r is always ڕ.** AsoSoft (`NormalizeKurdish3`) and KLPT's standardizer (`' ر' → ' ڕ'`) both enforce this. Mid-word, ڕ vs ر depends on the word and has to be checked per word, e.g. ئەمڕۆ (CLDR, KLPT).
7. **Long u /uː/ is وو. Single و is short u or w.** Sources: Unicode §9.2.6 ("waw+waw digraph" for [uː]) and r12a.
   - Exception: at the start of a word before a consonant, AsoSoft and KLPT reduce وو to و (KLPT rule `' وو' → ' و'`).
8. **Use no ZWNJ (U+200C) in display strings.**
   - AsoSoft removes ZWNJ before spaces or punctuation and after non-joining letters.
   - KLPT deletes all ZWNJ.
   - Ahmadi 2019 and Wikipedia's "Kurdish typography" call its use non-standard, mostly left over from old font conversions.
   - Every legitimate case (the vowel ە) has its own code point.
9. **Digits are Arabic-Indic ٠١٢٣٤٥٦٧٨٩ (U+0660–0669), not Persian ۰–۹ (U+06F0–06F9).**
   - CLDR ckb sets `<defaultNumberingSystem>arab</defaultNumberingSystem>`, and `arab` is the U+0660 range.
   - The Windows layout types U+0660–0669 on its number row.
   - r12a says its earlier claim of the Persian range was wrong.
   - KLPT's "Arabic" numerals target the U+0660 range.
   - Persian ٤٥٦ look different, so mixing the two sets is visible to readers.
10. **Decimal separator is ٫ U+066B; thousands separator is ٬ U+066C.** CLDR ckb inherits these from root `<symbols numberSystem="arab">`. AsoSoft also treats U+066B and U+066C as decimal and thousands separators.
11. **AM/PM (CLDR ckb): ب.ن / د.ن.**

## Word spellings

| Word | Standard spelling | Source |
|---|---|---|
| hour / o'clock | **کاتژمێر** (with ێ). Never کاتژمیر. سەعات is the colloquial loanword. | CLDR ckb `field hour` (draft unconfirmed); Rudaw and Kurdistan24 use کاتژمێر; ckb.wikipedia: 1066 hits vs 0 for کاتژمیر. سەعات is in the KLPT lexicon. |
| morning | بەیانی | KLPT lexicon |
| today | ئەمڕۆ | CLDR ckb `field day`, relative 0; KLPT lexicon; Rudaw |
| evening | ئێوارە | KLPT lexicon |
| Sun–Sat | یەکشەممە، دووشەممە، سێشەممە، چوارشەممە، پێنجشەممە، **هەینی**، شەممە | CLDR ckb (wide day names). Rudaw uses all seven. KLPT has دووشەممە, سێشەممە, پێنجشەممە, هەینی, شەممە. For the ه in هەینی, see the next section. |
| Jan | کانوونی دووەم | CLDR; KLPT; Rudaw |
| Feb–Jun | شوبات، ئازار، نیسان، ئایار، حوزەیران | CLDR; KLPT has all except ئایار (ckb.wikipedia uses ئایار) |
| Jul | **تەممووز** (double م) | KLPT; Rudaw; ckb.wikipedia (2010 hits). CLDR writes تەمووز. |
| Aug, Sep | ئاب، ئەیلوول | CLDR; KLPT; Rudaw; ckb.wikipedia: 1334 hits vs 115 for ئەیلول |
| Oct, Nov | تشرینی یەکەم، تشرینی دووەم | CLDR; Rudaw |
| Dec | **کانوونی یەکەم** (double و) | KLPT; Rudaw; ckb.wikipedia: 30241 hits vs 240 for کانونی. CLDR writes کانونی یەکەم. |
| battery | پاتری (more common) / باتری | Only weak evidence: ckb.wikipedia has 67 hits for پاتری vs 26 for باتری. **Unverified**: no dictionary or standard found. |
| mobile | مۆبایل | Kurdistan24 (9 uses); ckb.wikipedia: 407 hits |
| telephone | تەلەفۆن | KLPT lexicon; ckb.wikipedia: 6503 hits |
| reminder | بیرخستنەوە | **Weak**: 4 ckb.wikipedia hits; not in the KLPT lexicon. Spelling follows the regular verb بیرخستنەوە. Treat it as **unverified** and have a native speaker check it. |
| yes / no | بەڵێ / نەخێر | بەڵێ in the KLPT lexicon; نەخێر used by Rudaw |

## Where sources disagree

- **CLDR ckb is internally inconsistent on December.** Month 1 is کانوونی دووەم, but month 12 is کانونی یەکەم with a single و. KLPT, Rudaw and ckb.wikipedia write کانوونی for both. CLDR also has تەمووز where the others have تەممووز.
  - Recommendation: do not pass CLDR month names through as-is (e.g. from iOS `DateFormatter` with locale ckb). Use our own table with کانوونی یەکەم and تەممووز.
  - Worth checking on the iPhone whether iOS ships these CLDR strings.
- **Which heh for /h/.**
  - CLDR ckb lists ھ U+06BE only as auxiliary, yet uses it in 30 strings, including ھەینی. It uses ه U+0647 in 56 strings.
  - ckb.wikipedia mostly uses ھ.
  - Rudaw, the Windows layout, AsoSoft and KLPT use ه.
  - r12a reports "no clear rules", and its notes on the KRG keyboard contradict each other. The KRG keyboard standard itself was not found online (**unverified**).
  - Recommendation: write ه U+0647 in app strings, and make any text checker treat ھ and ه as the same letter.
  - Consequence: never use iOS-formatted Friday (ھەینی) side by side with hand-written هەینی.
- **CLDR ckb quality.** Many ckb fields are `draft="unconfirmed"`, and one has a typo: "ساڵێ پێسوو" for "last year" (should be ساڵی پێشوو). Treat CLDR ckb as one input, not the authority.
- **Digits in real use.** Standards say ٠–٩, but Rudaw's visible text uses ASCII digits (e.g. "7ـی کانوونی یەکەم"). For older readers, ٠–٩ matches the standard and the keyboard. ASCII digits are a defensible alternative. Pick one and never mix them.
- **Word-final /h/** (AsoSoft `هـ` vs KLPT `ھ`): unresolved. Avoid it.
