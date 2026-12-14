#!/bin/sh
# Runs the spoken-text tests on the Mac: ./.scratch/tts/tests/run.sh (from the repo root).
set -e
out="${TMPDIR:-/tmp}/ekv-spoken-text-tests"
xcrun swiftc -swift-version 5 ios/EveryKurdishVoice/SpokenText.swift ios/EveryKurdishVoice/KurdishText.swift .scratch/tts/tests/main.swift -o "$out"
"$out"
