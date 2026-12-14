#!/bin/zsh
set -e
root=${0:A:h:h:h}; app=$root/ios/EveryKurdishVoice; out=$(mktemp -d)
swiftc -o $out/t $app/KurdishText.swift $app/InterfaceLanguage.swift ${0:A:h}/main.swift
$out/t $app/omniasr-ctc-v2-token-pieces.json
