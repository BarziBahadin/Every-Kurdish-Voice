#!/bin/zsh
# Compiles LanguageSettings.swift (with Reminders.swift for Dialect) and its tests for the Mac, and runs them.
set -e
root=${0:A:h:h:h}
out=$(mktemp -d)
swiftc -parse-as-library -o "$out/tests" "$root/ios/EveryKurdishVoice/LanguageSettings.swift" "$root/ios/EveryKurdishVoice"/{Reminders,SpokenTime,CommandMatcher,WakeWord,VoiceCommand,VoiceCommands,Assistant,Calling}.swift "$root/ios/EveryKurdishVoice/KurdishText.swift" "$root/ios/EveryKurdishVoice/Theme.swift" "$root/ios/EveryKurdishVoice/DesignA.swift" "$root/.scratch/reminders/MacTheme.swift" "${0:A:h}/LanguageSettingsTests.swift"
"$out/tests"
