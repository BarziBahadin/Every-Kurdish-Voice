#!/bin/zsh
# Compiles Reminders.swift with its tests for the Mac and runs them. Pure logic with a pretend phone; no iPhone needed.
set -e
root=${0:A:h:h:h}; app=$root/ios/EveryKurdishVoice
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
swiftc -parse-as-library -o "$out/tests" $app/{Reminders,SpokenTime,CommandMatcher,WakeWord,VoiceCommand,VoiceCommands,Assistant,Calling,KurdishText,Theme,DesignA}.swift \
  "${0:A:h}"/{MacTheme,TimeTests,GeneratorTests,ConversationTests,DeliveryTests,ReminderParserTests}.swift 2> >(grep error >&2)
"$out/tests"
