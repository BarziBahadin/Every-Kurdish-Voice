#!/bin/zsh
# Which code gets which sentence, with the real words and matcher.
set -e
root=${0:A:h:h:h:h}; app=$root/ios/EveryKurdishVoice
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
swiftc -o "$out/t" $app/{VoiceCommand,VoiceCommands,VoiceCommandCatalog,CommandMatcher,Routing,SpokenTime,WakeWord,Assistant,Calling,Reminders,KurdishText,Theme,DesignA}.swift \
  $root/.scratch/reminders/MacTheme.swift "${0:A:h}/main.swift" 2> >(grep error >&2)
"$out/t"
