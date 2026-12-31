#!/bin/bash
# Test-only builds. Never install into the owner's app or package these
# diagnostics in the playable target. Invoke after simulator_smoke.sh.
set -euo pipefail
: "${RUNNER_TEMP:?Requires a disposable CI runner}"
out="$RUNNER_TEMP/Simulator"
device=$(cat "$out/device")
scripts="$PWD/encounter/scripts"
godot="$RUNNER_TEMP/godot/Godot.app/Contents/MacOS/Godot"
cd "$out"
cp "$scripts/duo/Probe.swift" Sources/
mv web playable

build_probe() {
    bundle="org.example.replayjunction.$1"
    if [[ -d web ]]; then mv web "$(mktemp -d "$out/prior.XXXXXX")/web"; fi
    cp -R "$2" web
    if [[ -n ${3:-} ]]; then cp "$3" web/probe.js; fi
    xcodegen generate
    xcodebuild -quiet -project Duo.xcodeproj -scheme Duo -configuration Release \
        -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$out/DD-$1" \
        SWIFT_ACTIVE_COMPILATION_CONDITIONS=REPLAY_CHECKS DUO_BUNDLE_ID="$bundle" build
    app="$out/DD-$1/Build/Products/Release-iphonesimulator/Duo.app"
    diff -qr web "$app/web"
    xcrun simctl install "$device" "$app"
}

trial() {
    local label=$1 expected=$2 seconds=$3
    shift 3
    local log="$out/$label.log"
    echo "Running $label"
    xcrun simctl launch --terminate-running-process --stderr="$log" "$device" "$bundle" "$@"
    for ((i=0; i<seconds; ++i)); do
        if grep -qE 'RJ (STOP |FAIL |PROFILE FAILED)|Replay Junction stopped: (Display|Renderer|Web process)' "$log"; then break; fi
        if grep -Fq "RJ $expected" "$log"; then
            grep -E 'RJ |Replay Junction' "$log"
            return 0
        fi
        sleep 1
    done
    tail -35 "$log"
    echo "::error::No verified $label result"
    return 1
}

build_probe startup playable "$scripts/duo/startup.js"
for n in 1 2 3 4 5; do trial "normal-$n" 'PASS normal' 55 --fresh-start; done
for n in 1 2 3 4 5; do
    trial "denied-$n" 'PASS fallback' 80 --fresh-start --deny-audio
    grep -q 'Replay Junction stopped: Audio unavailable' "denied-$n.log"
done
python3 "$scripts/simulator_upgrade.py" "$out/upgrade.js" --godot "$godot"
build_probe upgrade "$RUNNER_TEMP/baseline-web" "$out/upgrade.js"
trial prior 'PASS 1' 80
build_probe upgrade playable "$out/upgrade.js"
for n in 2 3 4 5 6; do trial "upgrade-$n" "PASS $n" 90; done
python3 "$scripts/export_week.py" "$out/week" --godot "$godot" --skip-idle-draws
build_probe week "$out/week"
trial week 'PASS Day 8' 600
