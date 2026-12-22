#!/bin/zsh
# What the iPhone really heard, through the matcher and the reminder parser.
set -e
root=${0:A:h:h:h:h}; app=$root/ios/EveryKurdishVoice
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
swiftc -O -o "$out/t" $app/{VoiceCommand,VoiceCommandCatalog,CommandMatcher,Routing,SpokenTime,WakeWord,VoiceCommands,Assistant,Calling,Reminders,KurdishText,Theme,DesignA}.swift \
  $root/.scratch/reminders/MacTheme.swift "${0:A:h}/main.swift" 2> >(grep error >&2)
"$out/t" "$root"
