#!/bin/zsh
# Entry build check (tdd): builds the Entry configuration for the iPhone and proves, from the linker's
# map, that no text-to-speech code (espeak-ng is GPL) and no Speaker is in the app. Release is the control:
# it must still link Speaker, so the Speaker check can fail.
root=${0:A:h:h:h}
dd=${DERIVED:-$(mktemp -d)}
fail=0
build() {
    xcodebuild -project "$root/ios/EveryKurdishVoice.xcodeproj" -scheme EveryKurdishVoice -configuration $1 \
        -destination 'generic/platform=iOS' -derivedDataPath "$dd" CODE_SIGNING_ALLOWED=NO LD_GENERATE_MAP_FILE=YES \
        build 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)" | tail -5
}
linked() {  # object files linked into the app binary for a configuration
    local map=$(find "$dd/Build/Intermediates.noindex" -path "*$1-iphoneos/EveryKurdishVoice.build/*" -name "EveryKurdishVoice-LinkMap-*-arm64.txt" | head -1)
    [[ -n $map ]] && sed -n '/^# Object files:/,/^# Sections:/p' "$map"
}
expect() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi }

out=$(build Entry); echo "$out"
expect "Entry builds for the device" '[[ $out == *"BUILD SUCCEEDED"* && -d $dd/Build/Products/Entry-iphoneos/EveryKurdishVoice.app ]]'
entry=$(linked Entry)
expect "Entry has a link map" '[[ -n $entry ]]'
expect "Entry links no espeak-ng (GPL)" '! grep -qi espeak <<< "$entry"'
expect "Entry links no TTS objects (piper, vits, offline-tts)" '! grep -qiE "piper|vits|offline-tts" <<< "$entry"'
expect "Entry compiles out Speaker" '! grep -q "/Speaker.o" <<< "$entry"'
expect "Entry still links sherpa-onnx speech recognition" 'grep -q "sherpa-onnx" <<< "$entry"'

out=$(build Release); echo "$out"
release=$(linked Release)
expect "control: Release still links Speaker" 'grep -q "/Speaker.o" <<< "$release"'
exit $fail
