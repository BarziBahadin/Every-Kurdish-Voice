#!/bin/zsh
# Compiles LanguageSettings.swift (with Reminders.swift for Dialect) and its tests for the Mac, and runs them.
set -e
root=${0:A:h:h:h}
out=$(mktemp -d)
swiftc -parse-as-library -o "$out/tests" "$root/EveryKurdishVoice/LanguageSettings.swift" "$root/EveryKurdishVoice/Reminders.swift" "$root/EveryKurdishVoice/KurdishText.swift" "$root/.scratch/reminders/MacTheme.swift" "${0:A:h}/LanguageSettingsTests.swift"
"$out/tests"
