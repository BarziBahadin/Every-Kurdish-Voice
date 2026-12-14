#!/bin/zsh
set -e
root=${0:A:h:h:h}; app=$root/ios/EveryKurdishVoice; out=$(mktemp -d)
swiftc -o $out/t $app/LiveModel.swift $app/LatencyBench.swift ${0:A:h}/main.swift
$out/t
