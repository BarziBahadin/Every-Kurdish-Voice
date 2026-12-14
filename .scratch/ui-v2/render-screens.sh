#!/bin/zsh
# Mac snapshot of the real Design A views, Sorani RTL and Kurmanji LTR, light and dark.
# Run from the repo root: .scratch/ui-v2/render-screens.sh  → PNGs in .scratch/ui-v2/screens/out/
set -e
build=$(mktemp -d)
app=ios/EveryKurdishVoice
xcrun xcstringstool compile $app/Localizable.xcstrings --output-directory $build >/dev/null
# A command-line tool finds Bundle.main resources (the .lproj folders) next to its executable.
swiftc -O $app/DesignA.swift $app/Theme.swift .scratch/ui-v2/screens/main.swift -o $build/render 2>&1 | grep error: || true
mkdir -p .scratch/ui-v2/screens/out
$build/render .scratch/ui-v2/screens/out
