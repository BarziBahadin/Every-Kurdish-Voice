#!/bin/zsh
# Mac pictures of the app's other screens (setup, Settings, family, reminders, History…), from the app's own SwiftUI files.
# These screens use iOS lists and forms, so this builds a small Mac Catalyst app: real UIKit, no simulator.
# Run from the repo root: .scratch/ui-v3/render-other-screens.sh [folder] [name filter]. STEP=3 draws the largest buttons (-2 to 3), TEXT=-2 the smallest text, SMALL=1 an iPhone SE. Needs LocalAssets (headers only, no model runs).
# Made-up names only: the app gets an empty home folder of its own, and never asks for Contacts.
set -e
app=ios/EveryKurdishVoice
out=${1:-.scratch/ui-v3/app-other}
build=$(mktemp -d); trap 'rm -rf $build' EXIT
sdk=$(xcrun --sdk macosx --show-sdk-path); support=$sdk/System/iOSSupport
bundle=$build/Render.app/Contents
mkdir -p $bundle/MacOS $bundle/Resources $build/src $build/home/Library/Preferences "$build/home/Library/Application Support" $out
# The app's texts, and the Lock Screen card's own ones.
python3 -c 'import json, sys
a, b = (json.load(open(f)) for f in sys.argv[1:3]); a["strings"] = b["strings"] | a["strings"]
json.dump(a, open(sys.argv[3], "w"))' $app/Localizable.xcstrings ios/ListeningWidget/Localizable.xcstrings $build/Localizable.xcstrings
xcrun xcstringstool compile $build/Localizable.xcstrings --output-directory $bundle/Resources >/dev/null
cp .scratch/ui-v3/other-screens/Info.plist $bundle/Info.plist
cp $app/*.swift $build/src/
# Only the Lock Screen card: the Mac has no Dynamic Island.
{ echo 'import AppIntents\nimport SwiftUI'; sed -n '/^struct ListeningCard/,/^}/p' ios/ListeningWidget/ListeningWidget.swift } > $build/src/ListeningCard.swift
# The screens are private to their file, and the app has its own @main.
sed -i '' -E 's/^(private|fileprivate) //; s/^@main$//; s/private static func applyInterface/static func applyInterface/' $build/src/EveryKurdishVoiceApp.swift
# Alarms don't exist on the Mac either; no screen shows them.
perl -0pi -e 's/(private enum PhoneAlarm \{).*?\n\}\n/$1\n    static func isRinging(_ id: UUID) -> Bool { false }\n    static func cancelAll() -> Bool { true }\n    static func schedule(_ id: UUID, at date: Date, title: String) async -> VoiceCommands.Scheduled { .unsupported }\n}\n/s;
  s/return AlarmManager\S+ == \.notDetermined/return false/; s/if PhoneAlarm\.isRinging\(id\) \{ try .*//; s/^import AlarmKit$//m' $build/src/VoiceCommandScreens.swift
# The speech libraries have no Catalyst build. Nothing here calls them, so their symbols stay unresolved.
# A class must exist, though: an empty stand-in for the Objective-C one.
echo '#import "OmniASRBridge.h"\n@implementation OmniASRBridge\n@end' > $build/bridge.m
clang -w -fmodules -target arm64-apple-ios26.0-macabi -isysroot $sdk -iframework $support/System/Library/Frameworks -I $app -c $build/bridge.m -o $build/bridge.o
swiftc -target arm64-apple-ios26.0-macabi -sdk $sdk -swift-version 5 -suppress-warnings -Onone -D DEBUG -Xfrontend -disable-availability-checking \
  -Fsystem $support/System/Library/Frameworks -I $support/usr/lib/swift -L $support/usr/lib/swift -L $support/usr/lib \
  -F $app/LocalAssets/whisper.xcframework/ios-arm64 -I $app/LocalAssets/sherpa-onnx.xcframework/ios-arm64/Headers \
  -import-objc-header $app/OmniASRBridge.h -Xfrontend -disable-autolink-framework -Xfrontend whisper \
  -Xlinker -undefined -Xlinker dynamic_lookup \
  $build/src/*.swift .scratch/ui-v3/other-screens/main.swift $build/bridge.o -o $bundle/MacOS/Render > $build/log 2>&1 || { grep -E "swift:[0-9:]+ error:|Undefined|ld:|symbol" $build/log || tail -20 $build/log; exit 1 }
codesign -s - -f $build/Render.app 2>/dev/null || { echo "render: not signed"; exit 1 }
# Once per language: the app sets its own language for iOS too, and it takes effect at the next launch.
for language in ckb ku; do
  HOME=$build/home CFFIXED_USER_HOME=$build/home $bundle/MacOS/Render ${out:a} "$2" -AppleLanguages "($language, en)" > $build/log 2>&1 ||
    { tail -20 $build/log; echo "render: stopped with $?"; exit 1 }
done
grep wrote $build/log
