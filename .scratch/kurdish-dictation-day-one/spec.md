# Day 1 inputs and acceptance checks

Status as of 12 December 2026: [the local Hawrami transcription is verified](host-baseline/README.md). The user asked to continue without waiting for Xcode, so the signed iPhone run is deferred. Competition repository and judge access remain open. The Mac preflight recorded macOS 27.2.1 (26B131), about 31 GiB free and Command Line Tools selected at the time of the check. The confirmed phone is the iPhone 17 Pro Max.

## What the team provides

| Input | Needed for | What to provide |
| --- | --- | --- |
| Mac and phone | Signed iPhone launch | Install full Xcode, or provide the location of an already-installed copy. Sign in to Xcode with a personal Apple Account or an authorised team account, connect the iPhone with a data cable, then accept the device trust and Developer Mode prompts when requested. Send the exact iOS version/build or let the agent read it after pairing. [Xcode downloads](https://developer.apple.com/xcode/resources) · [Apple device setup](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices) |
| Model package | Kurdish host run | Share the local path or accessible link for Barham's best checkpoint. Include its exact revision, weights, tokenizer/config, inference command or script, and known terms for weights and training data. If a team package is unavailable, say so and choose a public checkpoint using the research shortlist. [Existing candidates](../kurdish-dictation/research-models-data.md) |
| Audio and transcript | Verify the host run | Share one short real Kurdish clip with a matching human reference, variety, and permission to use it. A known-good team sample or a suitable public example works. WAV is convenient. Record the speaker with a non-identifying key if available. More speakers, conditions and varieties can follow on Day 2. |
| Competition workspace | Verify handoff access | Share the private competition repo URL and grant access through GitHub. Include the latest participant update if available, the allowed hands-on judge route and access window, plus the name of the person authorised to submit. The connected GitHub search found no matching installed repository by the project or competition name. |
| Team availability | Day 1 work split | Confirm who covers iOS/signing, models and data, transcript review, and competition contact, and when they are available. One person can cover several roles. |

Use local sign-in and normal access invitations for Apple and GitHub. File paths and repository URLs are enough for the chat handoff. A personal Apple Account can support a local device test. A training GPU, a large recording set, a paid account for the local test and Matplotlib setup can wait. Matplotlib 3.9.4 imported successfully in the Mac's `python3`.

## Remaining execution

The Mac run used an exact public checkpoint and reference clip and saved the command, prediction and hashes. Expand with independent Kurdish clips when reviewers have them. Verify private repo access and document the judge route when the team supplies it. Resume the signed build and pairing check on the iPhone when requested.

Day 1 ends with a signed launch or an exact iPhone blocker, a reproducible Kurdish host result or its exact missing input, and the recorded repo and judge-access status. The phone and host checks can proceed independently once authorised. [Daily plan](../../docs/archive/daily-prompt-plan.md)

## Local issues

- [Prepare Xcode and pair the test iPhone](issues/01-prepare-xcode-and-pair-iphone.md)
- [Confirm private repo and judge access](issues/02-confirm-private-repo-and-judge-access.md)
- [Provide a reproducible Kurdish checkpoint](issues/03-provide-kurdish-checkpoint.md)
- [Provide one Kurdish clip and reference](issues/04-provide-kurdish-reference-clip.md)
- [Verify a signed iPhone launch](issues/05-verify-signed-iphone-launch.md)
- [Run and record the Kurdish host baseline](issues/06-run-kurdish-host-baseline.md)
