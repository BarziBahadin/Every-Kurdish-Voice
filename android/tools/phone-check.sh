#!/bin/bash
# Checks on a real Android phone with the debug build, the app in Sorani: see docs/testing.md.
#   phone-check.sh start        three cold starts: first screen, speech model
#   phone-check.sh taps         does a tap on Reminders work right after going back to Home?
#   phone-check.sh shot NAME    picture of the app, into $OUT (default: a new temporary folder)
# It never taps Help or Speak, and stops when another app is in front or a finger is on the glass.
A="${ADB:-$HOME/.local/android-sdk/platform-tools/adb}"
P=org.everykurdishvoice.app

front() { "$A" shell dumpsys window | grep mCurrentFocus | grep -q "$P/" || { echo "STOP: the app is not in front"; exit 1; }; }
# Seconds since the last touch. A real finger cancels a sent tap, which looks just like an ignored one.
quiet() { "$A" shell dumpsys input | tr -d '\r' | awk 'BEGIN{v=1e9} /RecentQueue/{r=1;next} r&&/MotionEvent/{split($0,a,"age=");v=a[2]+0} r&&!/Event/{r=0} END{print int(v/1000)}'; }
# Centre of the thing that shows or says exactly $1; nothing when it isn't there.
at() {
  "$A" exec-out uiautomator dump /dev/tty 2>/dev/null | python3 -c '
import re, sys
for node in re.findall(r"<node [^>]*>", sys.stdin.read()):
    get = lambda k: (re.search(" " + k + r"=\"([^\"]*)\"", node) or ["", ""])[1]
    if sys.argv[1] in (get("text"), get("content-desc")):
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", get("bounds")))
        print((x1 + x2) // 2, (y1 + y2) // 2)
        break' "$1"
}

start() {
  for i in 1 2 3; do
    "$A" shell am force-stop $P; "$A" logcat -c; sleep 2
    echo "start $i: $("$A" shell am start -W -n $P/.MainActivity | tr -d '\r' | grep TotalTime) ms"
    for s in $(seq 60); do sleep 1; line=$("$A" logcat -d -s EkvTiming | grep "speech model loaded"); [ -n "$line" ] && break; done
    echo "  ${line:-no speech model after 60 s}"
  done
}

taps() {
  history=$(at مێژوو); reminders=$(at بیرخەرەوەکان); say=$(at "چی بڵێم؟")
  [ -n "$history" ] && [ -n "$reminders" ] && [ -n "$say" ] || { echo "STOP: open Home first, in Sorani"; exit 1; }
  for page in "$say" "$history"; do for wait in 0.7 0.8 1 1 1.5; do
    front; [ -n "$(at مێژوو)" ] || { echo "STOP: not on Home"; exit 1; }
    [ "$(quiet)" -ge 1 ] || { echo "STOP: someone is touching the phone"; exit 1; }
    "$A" shell input tap $page; sleep 1.5; front
    [ -z "$(at مێژوو)" ] || { echo "the page didn't open: tap lost on Home itself"; continue; }
    # In one go on the phone, so that the wait is exact; the app is checked again before each step.
    f="dumpsys window | grep mCurrentFocus | grep -q $P/"
    "$A" shell "$f && input keyevent 4 && sleep $wait && $f && input tap $reminders"; sleep 1.5; front
    if [ -n "$(at مێژوو)" ]; then echo "back, $wait s, Reminders: IGNORED"
    else echo "back, $wait s, Reminders: opened"; "$A" shell input keyevent 4; sleep 1.5; fi
  done; done
}

shot() { front; OUT="${OUT:-$(mktemp -d)}"; "$A" exec-out screencap -p > "$OUT/$1.png" && echo "$OUT/$1.png"; }

case "$1" in start|taps) "$1" ;; shot) shot "${2:?name}" ;; *) sed -n '2,6p' "$0"; exit 1 ;; esac
