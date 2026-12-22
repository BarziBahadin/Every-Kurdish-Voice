#!/bin/zsh
# Runs a command and stops it when one of its processes takes too much memory or processor time:
# a test file that the compiler can't digest must fail, not freeze an 8 GB Mac.
# Usage: limited.sh <megabytes> <processor seconds> <command...>
megabytes=$1 seconds=$2; shift 2
"$@" & main=$!
trap 'kill $main 2>/dev/null' INT TERM
tree() { echo $1; for child in $(pgrep -P $1); do tree $child; done }
while kill -0 $main 2>/dev/null; do
  all=($(tree $main))
  # Memory as Activity Monitor counts it, with what is compressed: `ps` leaves that out.
  used=$(top -l 1 -stats mem ${=all/#/-pid } 2>/dev/null | awk '/^[0-9]+[KMG][+-]?$/ { n = $1 + 0; if ($1 ~ /G/) n *= 1024; if ($1 ~ /K/) n /= 1024; if (n > max) max = n } END { print int(max) }')
  time=$(ps -o time= -p ${(j:,:)all} 2>/dev/null | awk -F: '{ t = 0; for (i = 1; i <= NF; i++) t = t * 60 + $i; if (t > max) max = t } END { print int(max) }')
  if (( used > megabytes || time > seconds )); then
    kill $(tree $main) 2>/dev/null
    echo "error: stopped at $used MB and $time s: ${*[1,3]}… Split large top-level test code into functions." >&2
    wait $main 2>/dev/null
    exit 1
  fi
  (( used > ${peak:=0} )) && peak=$used
  (( time > ${longest:=0} )) && longest=$time
  sleep 1
done
wait $main; result=$?
[[ -n $LIMITED_REPORT ]] && echo "peak $peak MB, $longest s of processor time" >&2
exit $result
