#!/bin/bash
# Mac checks for CommandMatcher. ./run-tests.sh = rules, timing and recall; ./run-tests.sh bench = simulated
# letter errors on the real command list (needs VoiceCommandCatalog.swift); bench tune = try other limits too.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="$here/../../../ios/EveryKurdishVoice"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
sources=("$app/VoiceCommand.swift" "$app/KurdishText.swift" "$app/Calling.swift" "$app/CommandMatcher.swift" "$here/corrupt.swift")
if [ "${1:-}" = bench ]; then
  swiftc -O "${sources[@]}" "$app/VoiceCommandCatalog.swift" "$here/bench/main.swift" -o "$out/run"
  "$out/run" "$here" "${@:2}"
else
  swiftc -O "${sources[@]}" "$here/main.swift" -o "$out/run"
  "$out/run" "$here"
fi
