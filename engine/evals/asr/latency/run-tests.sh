#!/bin/zsh
# Compiles LatencyBench.swift with its tests for the Mac and runs them.
set -e
root=${0:A:h:h:h:h:h}
out=$(mktemp -d)
swiftc -o "$out/tests" "$root/ios/EveryKurdishVoice/LatencyBench.swift" "${0:A:h}/main.swift"
"$out/tests"
