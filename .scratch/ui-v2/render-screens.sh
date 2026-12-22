#!/bin/zsh
# Mac pictures of the app's real main screens: Sorani and Kurmanji, light, dark, largest text and a small iPhone.
# Run from the repo root: .scratch/ui-v2/render-screens.sh [folder] [button size step, -2 to 3] [text size step, -2 to 0]  → PNGs in .scratch/ui-v3/app/, made-up names only.
set -e
build=$(mktemp -d); trap 'rm -rf $build' EXIT
app=ios/EveryKurdishVoice
out=${1:-.scratch/ui-v3/app}
xcrun xcstringstool compile $app/Localizable.xcstrings --output-directory $build >/dev/null
# A command-line tool finds Bundle.main resources (the .lproj folders) next to its executable.
swiftc $app/DesignA.swift $app/Theme.swift .scratch/ui-v2/screens/main.swift -o $build/render 2> >(grep error: >&2)
mkdir -p $out
$build/render $out $2 $3
