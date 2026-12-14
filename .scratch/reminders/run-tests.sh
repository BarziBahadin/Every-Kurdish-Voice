#!/bin/zsh
# Compiles Reminders.swift with the parser tests for the Mac and runs them. Pure logic; no phone needed.
set -e
root=${0:A:h:h:h}
out=$(mktemp -d)
swiftc -parse-as-library -o "$out/tests" "$root/ios/EveryKurdishVoice/Reminders.swift" "$root/ios/EveryKurdishVoice/KurdishText.swift" "${0:A:h}/MacTheme.swift" "${0:A:h}/ReminderParserTests.swift"
"$out/tests"
