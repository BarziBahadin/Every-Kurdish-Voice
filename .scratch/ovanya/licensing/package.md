# Private preview licensing audit

13 December 2026 · Audit scope is the frozen Every Kurdish Voice 0.1.0 (1) package, its upstream model and data chain, and candidate inputs. Rights and competition eligibility are tracked independently of file integrity.

## Verified inventory

All 187 entries in the [frozen SHA-256 inventory](../../kurdish-dictation/handoff-local/EveryKurdishVoice-0.1.0-1/SHA256SUMS) matched on 13 December. The sole regular file outside the manifest is the manifest itself. Nine framework symlinks resolve to existing targets inside the package. The manifest covers regular-file contents. Inspect link targets again if producing an archive.

| Package material | Evidence and open action |
| --- | --- |
| Four weight families | The pinned model links and conversions are in the [handoff notices](../../../docs/handoff/Notices.md). Covers the Hawrami GGML weight, Kurmanji and Southern Q5_1 weights, and both Sorani ONNX files. Verify original-to-converted lineage and training data per family. Keep each on hold for competition pending Q10 and the package-distribution decision. |
| Sorani decoder vocabulary | The 10,288-piece JSON is generated from the matching export's SentencePiece tokenizer. The JSON has a verified package hash. Capture the original tokenizer hash and independent Meta source revision and attach the export's terms to the derivative. |
| ONNX Runtime | Microsoft 1.24.4 from [NuGet](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.4). Inventory covers 43 framework files and 12 separately copied headers. Keep the shipped MIT licence and third-party notices. All 43 framework files and 12 copied headers match the cached iOS NuGet archive byte for byte. The notice file includes both upstream texts verbatim. Archive signature validation and a component-level check against the shipped configuration remain open. |
| Whisper runtime | [whisper.cpp v1.7.5](https://github.com/ggml-org/whisper.cpp/tree/v1.7.5), MIT. The 103 framework entries include headers, library slices, metadata and debug symbols. Preserve copyright and licence. Reconstruct the build configuration and attest which bundled third-party components it includes, including GGML notice coverage. |
| Bundled audio | The two DOLMA Hawrami test clips use CC BY 4.0 with creator, source and conversion recorded. Use this attribution for local fixture preparation and retain it with any authorized copy. Link clips to test rows 0 and 968 and preserve the frozen WAV hashes. [Attribution](../../../ios/EveryKurdishVoice/SampleAttribution.txt) |
| First-party package material | App code and build settings, both icon PNGs and their asset metadata, source and signing configuration, and three handoff documents are in the inventory. The Apache and MIT texts accompany third-party material. Obtain team ownership and distribution approval for first-party work, including the artwork and the chosen source licence. The snapshot has no root project licence. [Organizer ownership summary](../../../docs/design.md#organiser-participant-q-and-a-reviewed-on-11-december) |
| Evaluation and training material outside the package | Evaluation WAVs, raw transcripts, training corpora, alternate checkpoints, noise and call recordings have separate rights. Review original source and transformations before reuse. Keep actual call and street-noise sources open until specific files and permissions exist. [Evaluation sources](../../../docs/handoff/Notices.md#audio-and-evaluation-sources) |
| Local-only tools and deliverables outside the package | Browser studio, Mac research environments, design previews, backend examples, handbook and slide visuals are outside the frozen preview. Review their dependencies, asset authorship, font and media terms if selected for a future handoff. |

The Kobani attribution in the app presents CC BY 4.0 without qualification. The handoff records a paper assertion and an open release-terms check. Resolve that discrepancy in the next authorized package revision using pinned dataset evidence. The frozen copy remains available for comparison.

## Decisions needed

- Obtain Q10 in writing from the organizer or an updated participant FAQ. Cover upstream Whisper and OmniASR pretraining, fine-tune corpora, derived weights, and whether judge access can use a prepared iPhone.
- Apply Q11's additional categories, including conditional CC BY-SA for applicable tools or data. Confirm the scope for model components independently. Exclude non-commercial and unresolved material from the proposed release.
- For every selected corpus, pin release and split, retain the source licence and attribution, and record usable duration, speaker counts and overlap. Missing speaker identities remain unknown. For any proposed new acquisition, verify consent or published use terms first.
- Confirm ownership, registered contributors, repository and exact revision, judge access, distribution route, and weight handoff with the authorized team contact. [Draft questions](../../../docs/release-status.md#decision-for-the-team)
