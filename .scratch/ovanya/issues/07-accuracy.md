# 07 · Protect the weakest variety and both scripts

Status: ready-for-agent

[Ovanya plan](../spec.md) · P0 · Evaluation · Start manifest review now, score after 03 and 06

1. Split by speaker before selection. Compare speaker IDs, normalized prompts, source IDs and audio fingerprints across splits and known training sources. Treat unknown speaker or training provenance as unresolved. Keep previous demos, tuning clips and their speakers out of the independent set.
2. For Sorani, Kurmanji, Southern Kurdish and Hawrami, aim for ≥20 fluent-reviewed development clips each and a sealed release set of ≥100 clips from ≥10 independent speakers each. Represent Badini, Bakur and Rojava separately within Kurmanji. Review the [five Sorani cases](../../../docs/sorani-benchmark.md#five-clips-for-a-fluent-sorani-reviewer) and DOLMA 4101 and 11243 against audio. Preserve original references and log any justified corrections.
3. Use Arabic-based text for Sorani, Southern Kurdish and Hawrami, Latin for Kurmanji. Preserve letters, diacritics, digits, names and embedded English. Check for unintended translation, script changes and clipped endings. Report raw and normalized CER and WER, failure counts and group sizes using the [reporting rules](../../../docs/archive/release-status.md#reporting-rules-for-the-pilot).
4. On fresh matched development clips compare the existing phone models, the floating-point stream and INT8. Rank by worst CER first, then mean CER. Inspect the weakest variety's ten largest errors before changing the model. Correct data issues before tuning. Keep the release set sealed until a candidate is frozen.

**Decision rule.** Internal target is no increase in worst or mean CER versus the matched on-phone baseline, at most one percentage point deterioration per variety and at most one point per variety from quantization. Require zero wrong-script or unintended-translation cases on a named regression list. Report actual counts and uncertainty. Replace the internal threshold if organizers confirm a stricter floor. Missing comparable data means unverified, never a pass.
