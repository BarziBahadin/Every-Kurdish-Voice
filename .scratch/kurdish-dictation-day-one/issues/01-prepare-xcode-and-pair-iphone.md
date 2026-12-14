# 01 Prepare Xcode and pair the test iPhone

Status: ready-for-human

Blocked by: None.

Provide a Mac with full Xcode and pair the confirmed iPhone 17 Pro Max with the Apple account used for development signing.

- [x] Full Xcode is installed or its existing path is supplied, and the iOS build tools are available.
- [ ] The user has signed in to Xcode, connected the phone with a data cable, and accepted trust and Developer Mode prompts when requested.
- [ ] Xcode sees the phone and its exact iOS version/build can be recorded.

## Comments

- 11 December 2026. Command Line Tools are active, `xcodebuild` requires full Xcode, and the USB preflight did not see an iPhone. The phone model is already confirmed by the user.
- 12 December 2026. Xcode 27.2 (27B52) and the iPhoneOS 27.2 SDK are active. Xcode showed no physical iPhone in the run destinations. Pairing and the exact iOS build remain open.
