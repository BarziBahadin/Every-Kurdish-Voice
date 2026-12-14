#!/bin/zsh
# Compiles History.swift with its tests for the Mac and runs them.
set -e
root=${0:A:h:h:h}
out=$(mktemp -d)
swiftc -parse-as-library -o "$out/tests" "$root/ios/EveryKurdishVoice/History.swift" "${0:A:h}/HistoryTests.swift"
"$out/tests"
