#!/bin/zsh
# Copies the iOS command words, and what iOS does with ~2,000 Kurdish sentences, into the Android project.
# Run it on the Mac after any change to the Swift files below; then `./gradlew :core:test` shows what Android must follow.
set -e
here=${0:A:h}; root=${here:h:h:h}; app=$root/ios/EveryKurdishVoice; core=${here:h:h}/core/src; words=$root/.scratch/voice-commands
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
# The Mac has no battery API in this code, so `knows` would reject battery questions: pretend 50%.
perl -0pe 's/(#else\s+return )nil(\s+#endif\s+\}\s+\}\s+extension QuickAnswer\.Action)/${1}50$2/ or die "battery stub not found\n"' "$app/Assistant.swift" > "$out/Assistant.swift"
swiftc -O "$app"/{VoiceCommand,VoiceCommandCatalog,CommandMatcher,Routing,SpokenTime,WakeWord,VoiceCommands,Calling,Reminders,KurdishText,LanguageSettings,Theme,DesignA}.swift \
  "$out/Assistant.swift" "$root/.scratch/reminders/MacTheme.swift" "$words/matcher/corrupt.swift" "$here"/{extra,main}.swift -o "$out/export" 2> >(grep error >&2)
hashes=()
for f in VoiceCommandCatalog CommandMatcher SpokenTime Routing VoiceCommands Calling Reminders WakeWord Assistant; do hashes+=("$f.swift=$(shasum -a 256 "$app/$f.swift" | cut -d' ' -f1)"); done
TZ=Asia/Baghdad "$out/export" "$words/words-to-check.md" "$words/matcher/confusions.tsv" "$core/main/resources/commands.json" "$core/test/resources/ios-results.json" $hashes
