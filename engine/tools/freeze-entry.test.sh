#!/bin/zsh
# Tiny test for freeze-entry.sh: a throwaway git repo with fake model files. Never touches the real repo.
script=${0:A:h}/freeze-entry.sh
fail=0
expect() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi }
setup() {
    t=$(mktemp -d); repo=$t/repo; docs=$t/Documents
    mkdir -p $repo/engine/tools $repo/ios/EveryKurdishVoice/LocalAssets $repo/docs/entry \
        $docs/streaming $docs/OmniASR-CTC
    cp $script $repo/engine/tools/
    cd $repo && git init -q && git config user.email t@t && git config user.name t
    echo bundled > ios/EveryKurdishVoice/LocalAssets/hawrami-base.bin
    echo '{}' > ios/EveryKurdishVoice/Spelling.json
    echo '{}' > ios/EveryKurdishVoice/omniasr-ctc-v2-token-pieces.json
    git add -A && git commit -qm init
    for f in streaming/encoder.onnx streaming/decoder.onnx streaming/joiner.onnx streaming/tokens.txt \
        kurmanji-q5_1.bin southern-q5_1.bin OmniASR-CTC/model.onnx OmniASR-CTC/model.onnx.data; do echo $f > $docs/$f; done
}

setup
out=$(zsh engine/tools/freeze-entry.sh entry-test $docs 2>&1); code=$?
expect "succeeds" '(( code == 0 ))'
expect "creates the tag" 'git rev-parse -q --verify refs/tags/entry-test >/dev/null'
expect "prints the tagged commit" '[[ $out == *$(git rev-parse entry-test^{commit})* ]]'
expect "CHECKSUMS.txt is in the tagged commit" 'git cat-file -e entry-test:docs/entry/CHECKSUMS.txt 2>/dev/null'
sums=$(git show entry-test:docs/entry/CHECKSUMS.txt 2>/dev/null)
expect "lists all 11 files" '(( $(grep -cE "^[0-9a-f]{64}  " <<< "$sums") == 11 ))'
expect "right SHA-256 for a phone model" 'grep -q "$(shasum -a 256 < $docs/kurmanji-q5_1.bin | cut -d" " -f1)  Documents/kurmanji-q5_1.bin" <<< "$sums"'
expect "right SHA-256 for a bundled model" 'grep -q "$(shasum -a 256 < ios/EveryKurdishVoice/LocalAssets/hawrami-base.bin | cut -d" " -f1)  ios/EveryKurdishVoice/LocalAssets/hawrami-base.bin" <<< "$sums"'
expect "refuses an existing tag" '! zsh engine/tools/freeze-entry.sh entry-test $docs >/dev/null 2>&1'

setup; rm $docs/streaming/{encoder,decoder,joiner}.onnx
echo '{"name": "ft", "encoder": "encoder-ft.int8.onnx", "decoder": "decoder-ft.int8.onnx", "joiner": "joiner-ft.int8.onnx", "tokens": "tokens.txt", "chunkMs": 320}' > $docs/streaming/model.json
for f in encoder-ft.int8.onnx decoder-ft.int8.onnx joiner-ft.int8.onnx; do echo $f > $docs/streaming/$f; done
expect "follows model.json to the live model it names" 'zsh engine/tools/freeze-entry.sh t5 $docs >/dev/null 2>&1'
sums=$(git show t5:docs/entry/CHECKSUMS.txt 2>/dev/null)
expect "checksums model.json and its encoder" 'grep -q "  Documents/streaming/model.json" <<< "$sums" && grep -q "  Documents/streaming/encoder-ft.int8.onnx" <<< "$sums"'
expect "lists 12 files with model.json" '(( $(grep -cE "^[0-9a-f]{64}  " <<< "$sums") == 12 ))'

setup; rm $docs/joiner.onnx 2>/dev/null; rm $docs/streaming/joiner.onnx
expect "refuses a missing model, and tags nothing" '! zsh engine/tools/freeze-entry.sh t2 $docs >/dev/null 2>&1 && ! git rev-parse -q --verify refs/tags/t2 >/dev/null'

setup; mkdir -p $docs/tts/sorani; echo v > $docs/tts/sorani/model.onnx
expect "refuses voices (the entry has none)" '! zsh engine/tools/freeze-entry.sh t3 $docs >/dev/null 2>&1'

setup; echo dirty >> ios/EveryKurdishVoice/Spelling.json
expect "refuses uncommitted changes" '! zsh engine/tools/freeze-entry.sh t4 $docs >/dev/null 2>&1'
exit $fail
