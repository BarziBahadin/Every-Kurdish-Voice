#!/bin/zsh
# Compiles History.swift and the stores "Delete all my data" empties, with their tests, for the Mac and runs them.
set -e
root=${0:A:h:h:h}
out=$(mktemp -d)
swiftc -parse-as-library -o "$out/tests" "$root"/ios/EveryKurdishVoice/{History,VoiceCommand,VoiceCommands,Assistant,Calling,Reminders,SpokenTime,CommandMatcher,WakeWord,KurdishText,Theme,DesignA}.swift \
  "$root/.scratch/reminders/MacTheme.swift" "${0:A:h}/HistoryTests.swift" 2> >(grep error >&2)
"$out/tests"
