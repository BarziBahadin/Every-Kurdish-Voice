#!/bin/zsh
# Checks the built app's App Intents metadata, which Shortcuts and the Action Button read.
# Usage: zsh .scratch/simple-ui/check-app-intents.sh <path to EveryKurdishVoice.app>
app=${1:?app path}
python3 - "$app" <<'PY'
import json, sys
app = sys.argv[1]
main = json.load(open(f"{app}/Metadata.appintents/extract.actionsdata"))
widget = json.load(open(f"{app}/PlugIns/ListeningWidget.appex/Metadata.appintents/extract.actionsdata"))
fails = []
shortcuts = [s["actionIdentifier"] for s in main.get("autoShortcuts", [])]
if "StartListeningIntent" not in shortcuts: fails.append("app has no «گوێ بگرە» App Shortcut")
if widget.get("autoShortcuts"): fails.append(f"widget extension declares {len(widget['autoShortcuts'])} App Shortcuts too (a second AppShortcutsProvider)")
phrases = [p["key"] for s in main.get("autoShortcuts", []) for p in s["phraseTemplates"]]
if not any(any("؀" <= c <= "ۿ" for c in p) for p in phrases): fails.append("no Kurdish phrase")
# iOS lists LiveActivityIntent as "SessionStarting".
for name, data in (("app", main), ("widget", widget)):
    if not any("SessionStarting" in p for p in data["actions"]["StopListeningIntent"]["systemProtocols"]):
        fails.append(f"{name}: Stop is not a LiveActivityIntent, so it may run where the microphone isn't")
print("\n".join("FAIL " + f for f in fails) or "ALL PASS")
PY
