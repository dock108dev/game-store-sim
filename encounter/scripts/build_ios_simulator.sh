#!/bin/bash
# Build an experimental Apple silicon Simulator app in a fresh, local export.
set -euo pipefail

if [[ $# != 3 ]]; then
    echo "Usage: $0 NEW_OUTPUT_DIRECTORY SIMULATOR_UDID BUNDLE_ID" >&2
    exit 2
fi
scripts="$(cd "$(dirname "$0")" && pwd)"
device=$2
xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
if not any(d["udid"] == sys.argv[1] for runtime, group in devices.items()
           if ".iOS-" in runtime for d in group):
    sys.exit("Choose an available iOS simulator from xcrun simctl list devices available.")
' "$device"

command -v xcodegen >/dev/null || { echo "Install XcodeGen first (see BUILD.md)." >&2; exit 1; }
out=$(python3 -c 'import pathlib,sys; print(pathlib.Path(sys.argv[1]).resolve())' "$1")
# Reuse the shop export's checks and app icon catalog. Build the WebKit host
# separately so the generated device Xcode project retains its signing settings.
python3 "$scripts/export_ios.py" "$out" --bundle "$3"
mkdir -p "$out/Simulator/Sources" "$out/Simulator/web"
/Applications/Godot.app/Contents/MacOS/Godot --headless --path "$scripts/.." \
    --export-release "Shop Web" "$out/Simulator/web/index.html"
cd "$out/Simulator"
for file in index.html index.js index.wasm index.pck; do test -s "web/$file"; done
cp "$scripts/duo/Duo.swift" Sources/
cp -R ../ReplayJunction/Images.xcassets Sources/
cp "$scripts/duo/project.yml" .
xcodegen generate
xcodebuild -project Duo.xcodeproj -scheme Duo -configuration Release \
    -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$PWD/DD" \
    DUO_BUNDLE_ID="$3" build
app="$PWD/DD/Build/Products/Release-iphonesimulator/Duo.app"
xcrun vtool -show-build "$app/Duo" | grep 'platform IOSSIMULATOR'
cmp web/index.pck "$app/web/index.pck"
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = "$3"
test "$(plutil -extract UIApplicationSceneManifest.UIApplicationSupportsMultipleScenes raw "$app/Info.plist")" = "false"
echo "Built $app"
