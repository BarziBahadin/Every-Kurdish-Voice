#!/bin/zsh
# Phone check for the Lock Screen Stop button. Usage: zsh stop-check.sh <derived data folder>. The phone must be unlocked.
dd=${1:?derived data folder}; root=${0:A:h:h:h}; app=$dd/Build/Products/Debug-iphoneos/EveryKurdishVoice.app
env="$(git -C $root rev-parse --path-format=absolute --git-common-dir)/../.env.local"; [[ -f $env ]] && source $env
id=${EKV_DEVICE:?put EKV_DEVICE=<id> in .env.local in the main checkout; find it with: xcrun devicectl list devices}
xcodebuild -project $root/ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Debug -destination "id=$id" -derivedDataPath $dd -allowProvisioningUpdates build 2>&1 | grep -E 'error:|BUILD (SUCCEEDED|FAILED)'
[[ ${pipestatus[1]} == 0 ]] || exit 1
zsh ${0:A:h}/check-app-intents.sh $app
xcrun devicectl device install app --device $id $app 2>&1 | grep -iE 'installed|error'
for n in 1 2; do timeout 45 xcrun devicectl device process launch --device $id --console --terminate-existing com.barzy.everykurdishvoice -- --stop-check 2>&1 | grep -E 'EKV_STOP|Locked|unlocked|rror'; done
