#!/bin/bash
# Run an ordinary WebKit shop on a disposable hosted Simulator.
set -euo pipefail
: "${RUNNER_TEMP:?Requires an isolated CI runner}"
out="$RUNNER_TEMP/Simulator"
device="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = [(d["name"], d["udid"]) for runtime, ds in json.load(sys.stdin)["devices"].items()
          if ".iOS-" in runtime for d in ds if d["name"].startswith("iPhone")]
if not phones:
    sys.exit("No installed iPhone simulator")
print(next((uid for name, uid in phones if "Duo" in name), phones[-1][1]))
')"
xcrun simctl list devices available | grep -F "$device"
mkdir -p "$out/Sources" "$out/web"
echo "$device" > "$out/device"
cp encounter/scripts/duo/Duo.swift "$out/Sources/"
cp encounter/scripts/duo/project.yml "$out"
cp -R "$RUNNER_TEMP/shop/ReplayJunction/Images.xcassets" "$out/Sources/"
"$RUNNER_TEMP/godot/Godot.app/Contents/MacOS/Godot" --headless --path encounter \
    --export-release "Shop Web" "$out/web/index.html"
cd "$out"
if ! command -v xcodegen >/dev/null; then HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen; fi
xcodegen generate
bundle=org.example.replayjunction.smoke
xcodebuild -quiet -project Duo.xcodeproj -scheme Duo -configuration Release \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$out/DD" \
    DUO_BUNDLE_ID="$bundle" build
app="$out/DD/Build/Products/Release-iphonesimulator/Duo.app"
python3 "$GITHUB_WORKSPACE/encounter/scripts/check_simulator_package.py" "$app" web "$bundle"
shasum -a 256 "$app/Duo" "$app"/web/index.{html,js,pck,wasm}
ditto -c -k --keepParent "$app" "$out/ReplayJunction-simulator.zip"
xcrun lipo -archs "$app/Duo"
echo "Booting selected Simulator"
python3 - "$device" <<'PYBOOT'
import subprocess, sys
subprocess.run(["xcrun", "simctl", "bootstatus", sys.argv[1], "-b"], timeout=180, check=True)
PYBOOT
export SIMCTL_CHILD_OS_ACTIVITY_DT_MODE=YES
xcrun simctl install "$device" "$app"
xcrun simctl launch --stderr="$out/launch.log" "$device" "$bundle"
for ((i=0; i<60; ++i)); do
    if grep -q 'Replay Junction display ready' launch.log; then
        sleep 8
        grep 'Replay Junction' launch.log
        if grep -q 'Replay Junction stopped' launch.log; then exit 1; fi
        if [[ ${1:-} != timing ]]; then xcrun simctl io "$device" screenshot "$out/opening.png"; fi
        exit 0
    fi
    if grep -q 'Replay Junction stopped' launch.log; then break; fi
    sleep 1
done
tail -40 launch.log
exit 1
