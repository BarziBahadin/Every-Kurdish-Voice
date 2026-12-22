#!/bin/zsh
# Compiles VoiceCommands.swift with its tests for the Mac and runs them; then type-checks the iPhone-only code.
set -e
root=${0:A:h:h:h:h}; app=$root/ios/EveryKurdishVoice
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
shared=($app/{VoiceCommand,VoiceCommands,Assistant,Calling,Reminders,SpokenTime,CommandMatcher,WakeWord,KurdishText,Theme,DesignA}.swift $root/.scratch/reminders/MacTheme.swift)
"${0:A:h:h}/limited.sh" 2048 300 swiftc -o "$out/tests" $shared "${0:A:h}/main.swift" 2> >(grep -E "error|VoiceCommands.*warning" >&2)
"$out/tests" "$out"
# 17.0 is the app's deployment target: it proves the AlarmKit availability checks are right.
for ios in 27.0 17.0; do
  swiftc -typecheck -sdk $(xcrun --sdk iphoneos --show-sdk-path) -target arm64-apple-ios$ios -module-cache-path "$out/cache" \
    $shared $app/VoiceCommandScreens.swift
  echo "iPhone type-check passed (iOS $ios)"
done
