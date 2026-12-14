#!/bin/zsh
# Freezes the competition entry (WBS 2.6): records SHA-256 checksums of every model file the Entry build
# uses in docs/entry/CHECKSUMS.txt, commits that file, tags the commit, and prints it. Never pushes.
#   engine/tools/freeze-entry.sh <tag> <documents-dir>
# <documents-dir> is a copy of the app's Documents folder with the models the phone uses (see SUBMIT-CHECKLIST.md).
# Test: engine/tools/freeze-entry.test.sh
set -euo pipefail
die() { echo "freeze-entry: $1" >&2; exit 1; }
(( $# == 2 )) || die "usage: freeze-entry.sh <tag> <documents-dir>"
tag=$1 docs=${2:A}
root=${0:A:h:h:h}
cd $root

# The Entry build's models: 3 bundled in the app, 8 or 9 the app reads from Documents. No voices: Speaker is compiled out.
bundled=(ios/EveryKurdishVoice/LocalAssets/hawrami-base.bin ios/EveryKurdishVoice/Spelling.json
    ios/EveryKurdishVoice/omniasr-ctc-v2-token-pieces.json)
phone=(kurmanji-q5_1.bin southern-q5_1.bin OmniASR-CTC/model.onnx OmniASR-CTC/model.onnx.data)
# Live Sorani: streaming/model.json names the files (e.g. the fine-tuned model); without it, today's default names.
live=$docs/streaming/model.json
if [[ -f $live ]]; then
    phone+=(streaming/model.json)
    for key in encoder decoder joiner tokens; do
        name=$(plutil -extract $key raw -o - $live 2>/dev/null) || die "model.json has no $key"
        phone+=(streaming/$name)
    done
else
    phone+=(streaming/encoder.onnx streaming/decoder.onnx streaming/joiner.onnx streaming/tokens.txt)
fi

git rev-parse -q --verify "refs/tags/$tag" >/dev/null && die "tag $tag already exists"
[[ -z $(git status --porcelain --untracked-files=no) ]] || die "commit or set aside your changes first"
[[ -e $docs/tts ]] && die "$docs/tts holds voices; the entry has none"
for f in $bundled; do [[ -f $f ]] || die "missing $f"; done
for f in $phone; do [[ -f $docs/$f ]] || die "missing $docs/$f"; done

out=docs/entry/CHECKSUMS.txt
mkdir -p docs/entry
{
    echo "# SHA-256 of every model file in the Every Kurdish Voice entry (tag $tag). Check: shasum -a 256 -c"
    echo "# Paths under Documents/ are the app's Documents folder on the iPhone."
    for f in $bundled; do echo "$(shasum -a 256 < $f | cut -d' ' -f1)  $f"; done
    for f in $phone; do echo "$(shasum -a 256 < $docs/$f | cut -d' ' -f1)  Documents/$f"; done
} > $out
git add $out
git commit -qm "Entry freeze $tag: model checksums" -- $out
git tag -a "$tag" -m "Every Kurdish Voice entry $tag"
echo "Tagged $tag at $(git rev-parse HEAD). Not pushed."
