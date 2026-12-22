#!/bin/zsh
# Runs every Mac test of the app's logic that works in a fresh clone: no phone, models or audio needed.
# Used by CI (.github/workflows/ci.yml) and docs/testing.md. Usage: .github/mac-tests.sh [part/parts]
# For example 2/3 runs every third test, so three can run side by side.
cd ${0:A:h:h}
part=${${1:-1/1}%/*} parts=${${1:-1/1}#*/} n=0
[[ $part == <1-> && $parts == <1-> ]] && (( part <= parts )) || { echo "usage: $0 [part/parts], such as 2/3"; exit 2 }
out=$(mktemp -d); trap 'rm -rf $out' EXIT
failed=()
limited() {  # stops a test, and all it started, after 10 minutes: one that waits for ever must fail by name
    perl -e '$p = fork; if (!$p) { setpgrp; exec @ARGV or exit 127 }
        $SIG{ALRM} = sub { print "STOPPED after 10 minutes\n"; kill 9, -$p }; alarm 600; waitpid $p, 0; exit($? >> 8 || ($? ? 1 : 0))' "$@"
}
run() {  # run <name> <command...>: prints one line, plus the output when it fails, and keeps going
    (( n++ % parts == part - 1 )) || return 0
    # A test that prints "3 FAILED" but still exits with 0 counts as failed too.
    if limited "${@:2}" > $out/log 2>&1 && ! grep -qE '^[1-9][0-9]* FAILED' $out/log; then echo "PASS $1"; else echo "FAIL $1"; tail -40 $out/log; failed+=$1; fi
}

for script in .scratch/{history,kurdish-only,language,live-model,reminders}/run-tests.sh \
    .scratch/voice-commands/{actions,catalog,matcher,real,routing}/run-tests.sh .scratch/tts/tests/run.sh \
    engine/evals/asr/{latency,vad}/run-tests.sh engine/tools/freeze-entry.test.sh; do
    shell=zsh; [[ $(head -1 $script) == *bash ]] && shell=bash
    run $script $shell $script
done

# These have no script: the command is the first "swiftc ..." in the test's own header, so it lives in one place.
for test in .scratch/{assistant/tests,calling,dialect/tests,dialect/wiring,rtl,simple-ui/routing,ui-polish,ui-v2/check,wake-word}/main.swift; do
    command=$(grep -m1 -o 'swiftc .*' $test); command=${command% \[*\]}  # without the optional arguments, such as [heldout]
    run $test zsh -c "${command//\/tmp\//$out/}"
done

# No pass marks, only that they still run: the pictures of the screens, and how often people's own words work.
run .scratch/ui-v2/render-screens.sh .scratch/ui-v2/render-screens.sh $out/screens
run .scratch/voice-commands/benchmark/bench.py python3 .scratch/voice-commands/benchmark/bench.py

if (( $#failed )); then echo "$#failed failed: $failed"; exit 1; fi
echo "All Mac tests passed (part $part of $parts)"
