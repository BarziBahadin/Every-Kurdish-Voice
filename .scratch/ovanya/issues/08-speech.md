# 08 · Measure real speech and Kurdish-English mixing

Status: ready-for-agent

[Ovanya plan](../spec.md) · P0 · Data and language review · Begin with approved public metadata

1. Tag consent and licence, region, speaker ID, age group if volunteered, microphone or telephone source, noise, code-switches and reference reviewer. Never infer age from sound or region from a sentence. Record unknown values and overlap. Use only eligible public material.
2. As an internal coverage target, seek ≥20 recordings and ≥5 speakers per condition where available for older adults, spontaneous speech, real telephone speech, real street noise and Kurdish-English mixing. Include Sorani-English first. Where possible stratify by variety and report missing cells. Keep human review independent of model predictions.
3. Add a controlled development comparison using the same clean speech with cleared street noise at 20, 10 and 5 dB SNR, and separately an 8 kHz bandwidth simulation returned to the input rate. Label these synthetic stress cases. They cannot fill the genuine call or street-speech requirements.
4. Annotate English spans, names, dates, times and numbers before scoring. Compare mixed-script CER, WER, English words retained in order, incorrect translations and exact matching of key names and numbers. Include long pauses and time expressions like the medicine reminder. Evaluate transcription only.

**Done when** group counts, CER, WER and failure rates are published for all represented conditions. Aim for ≥90% English reference-word retention and ≥95% exact number/time matches on reviewed development prompts, no worse group CER than the matched baseline by more than one percentage point. These are proposed internal goals. Missing groups stay open. Do not record, solicit donations or use private calls to close gaps.
