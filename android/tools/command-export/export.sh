#!/bin/zsh
# Copies the iPhone's command words into the Android app, and what the iPhone's matcher does with them into the tests.
# ./export.sh [git ref]   The ref (or this folder's own iOS code) is only read. Then `./gradlew :core:test` shows what Android must follow.
set -e
here=${0:A:h}; root=${here:h:h:h}; core=${here:h:h}/core/src
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
if [ -n "${1:-}" ]; then
  mkdir "$out/src"
  git -C "$root" archive "$1" ios/EveryKurdishVoice .scratch/reminders/MacTheme.swift .scratch/voice-commands/matcher .scratch/voice-commands/words-to-check.md | tar -x -C "$out/src"
  root=$out/src
fi
app=$root/ios/EveryKurdishVoice; words=$root/.scratch/voice-commands
# The Mac has no battery API in this code, so `knows` would reject battery questions: pretend 50%.
perl -0pe 's/(#else\s+return )nil(\s+#endif\s+\}\s+\}\s+extension QuickAnswer\.Action)/${1}50$2/ or die "battery stub not found\n"' "$app/Assistant.swift" > "$out/Assistant.swift"
swiftc -O -wmo "$app"/{VoiceCommand,VoiceCommandCatalog,CommandMatcher,Routing,SpokenTime,WakeWord,VoiceCommands,Calling,Reminders,KurdishText,LanguageSettings,Theme,DesignA}.swift \
  "$out/Assistant.swift" "$root/.scratch/reminders/MacTheme.swift" "$words/matcher/corrupt.swift" "$here/../ios-export/extra.swift" "$here/main.swift" -o "$out/export" 2> >(grep error >&2)
hashes=()
for f in VoiceCommandCatalog CommandMatcher; do hashes+=("$f.swift=$(shasum -a 256 "$app/$f.swift" | cut -d' ' -f1)"); done
TZ=Asia/Baghdad "$out/export" "$words/words-to-check.md" "$words/matcher/confusions.tsv" "$core/main/resources/voice-commands.json" "$core/test/resources/voice-commands-ios.json" $hashes
