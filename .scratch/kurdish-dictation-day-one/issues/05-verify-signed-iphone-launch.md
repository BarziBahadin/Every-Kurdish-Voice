# 05 Verify a signed iPhone launch

Status: ready-for-agent

Blocked by: [Prepare Xcode and pair the test iPhone](01-prepare-xcode-and-pair-iphone.md) for the signed-device run.

Run the simplest signed native build that the team can open on the iPhone 17 Pro Max. Record the observed offline launch and install route.

- [ ] Record exact Mac, Xcode, iPhone and iOS versions and the signing method.
- [ ] Install the build through the authorised account. The installed app opens in airplane mode outside the debugger, or the exact blocking error and owner are recorded.
- [ ] Record the build and its result separately from any Kurdish recognition result.

## Comments

- 12 December 2026. Created and opened the [EveryKurdishVoice Xcode project](../../../ios/EveryKurdishVoice.xcodeproj). An unsigned arm64 build succeeded with the iPhoneOS 27.2 SDK. Xcode reported the app running on the existing 26.3.1 iPhone 17 Pro Max simulator while the newer runtime was downloading. The physical iPhone install still needs a paired device and a signing team. The current screen verifies app launch. [SwiftUI entry point](../../../ios/EveryKurdishVoice/EveryKurdishVoiceApp.swift)
- 12 December 2026, Day 2. The simulator transcribes the bundled Hawrami sample. The iPhone 17 Pro Max record for iOS 26.3.1 (23D8133) has `hardwareProperties.reality = simulated`. The user signed in and the Personal Team is selected. Physical-phone provisioning is still pending. [Day 2 evidence](../../kurdish-dictation-day-two/README.md)
