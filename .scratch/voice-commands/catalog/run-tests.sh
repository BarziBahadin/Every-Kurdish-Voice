#!/bin/zsh
# Compiles the command catalogue with the app's own matching code for the Mac and checks it. No phone needed.
set -e
here=${0:A:h}
root=${here:h:h:h}
app=$root/ios/EveryKurdishVoice
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
# The Mac has no battery API in this code, so `knows` would reject battery questions: pretend 50%.
perl -0pe 's/(#else\s+return )nil(\s+#endif\s+\}\s+\}\s+extension QuickAnswer\.Action)/${1}50$2/ or die "battery stub not found\n"' "$app/Assistant.swift" > "$out/Assistant.swift"
swiftc -O "$app"/{VoiceCommand,VoiceCommands,VoiceCommandCatalog,CommandMatcher,Routing,SpokenTime,WakeWord,Calling,Reminders,KurdishText,LanguageSettings,Theme,DesignA}.swift \
    "$out/Assistant.swift" "$root/.scratch/reminders/MacTheme.swift" "$here/../matcher/corrupt.swift" "$here/main.swift" -o "$out/check"
"$out/check" "$here/../words-to-check.md" "$here/../matcher/confusions.tsv"
