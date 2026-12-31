#!/bin/bash
# Compare the very same shop outside WebKit, on a disposable Intel Simulator.
# Godot Standard 4.6.2 ships only x86_64 objects in its Simulator archive.
set -euo pipefail
: "${RUNNER_TEMP:?Requires a disposable CI runner}"
[[ $(uname -m) == x86_64 ]]
out="$RUNNER_TEMP/Simulator"
simctl() { python3 "$GITHUB_WORKSPACE/encounter/scripts/duo/simctl.py" "$@"; }
device=$(cat "$out/device")
bundle=org.example.replayjunction.nativecontrol
cd "$RUNNER_TEMP/shop"
# The exported scheme lists only generic destinations until its ARM
# device architecture defaults have been replaced at build time.
xcodebuild -quiet -project ReplayJunction.xcodeproj -scheme ReplayJunction \
    -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$out/native" ARCHS=x86_64 VALID_ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO \
    CODE_SIGN_IDENTITY=- PRODUCT_BUNDLE_IDENTIFIER="$bundle" build
app="$out/native/Build/Products/Debug-iphonesimulator/ReplayJunction.app"
xcrun lipo "$app/ReplayJunction" -verify_arch x86_64
cmp ReplayJunction.pck "$app/ReplayJunction.pck"
PYTHONPATH="$GITHUB_WORKSPACE/encounter/scripts" python3 - "$app" "$bundle" <<'PY'
from pathlib import Path
import sys
from export_ios import check_built_app
check_built_app(Path(sys.argv[1]), sys.argv[2])
PY
simctl install "$device" "$app"
simctl launch --stdout="$out/native.log" --stderr="$out/native.err" "$device" "$bundle"
# Require the actual shop to have initialized its own six-copy business.
data=$(simctl get_app_container "$device" "$bundle" data)
for ((n=0;n<60;n++)); do
    save="$(find "$data" -name shop-floor.json -print -quit)"
    if [[ -n "$save" ]]; then break; fi
    sleep 1
done
sleep 4
simctl io "$device" screenshot "$out/native.png"
grep -E 'Godot Engine|OpenGL|Rendering|Vulkan|ERROR' "$out"/native.{log,err} | head -40 || true
python3 - "$save" <<'PY'
from pathlib import Path
import json, sys
data = json.loads(Path(sys.argv[1]).read_text())
assert data["day"] == 1 and data["cash"] == 7500 and len(data["items"]) == 6
assert all(item["location"] == "box" for item in data["items"].values())
print("Native Simulator wrote the sealed delivery")
PY
simctl terminate "$device" "$bundle"
ditto -c -k --keepParent "$app" "$out/ReplayJunction-native-Intel.zip"
