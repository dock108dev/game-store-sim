#!/bin/bash
# Run an ordinary WebKit shop on a disposable hosted Simulator.
set -euo pipefail
: "${RUNNER_TEMP:?Requires an isolated CI runner}"
out="$RUNNER_TEMP/Simulator"
simctl() { python3 "$GITHUB_WORKSPACE/encounter/scripts/duo/simctl.py" "$@"; }
mkdir -p "$out/evidence"
device="$(PYTHONPATH="$GITHUB_WORKSPACE/encounter/scripts/duo" python3 -c '
import json, sys, platform, os, re
from simctl import run
registry = json.loads(run("list","devices","available","-j",capture=True, timeout=120))
phones = [(runtime, d["name"], d["udid"]) for runtime, ds in registry["devices"].items()
          if ".iOS-" in runtime for d in ds if d["name"].startswith("iPhone")]
if os.getenv("REPLAY_ACCEPTANCE") == "1":
    phones = [p for p in phones if p[0].endswith(".iOS-26-2") and p[1]=="iPhone 17"]
    if (not phones or platform.machine()!="arm64" or platform.mac_ver()[0].split(".")[0]!="15"
            or any(os.getenv("SIMCTL_CHILD_REPLAY_"+k)!="1" for k in ["INLINE_UNIFORMS","STANDARD_DENSITY"])):
        sys.exit("Acceptance requires macOS 15 ARM, iPhone 17 / iOS 26.2, 1x and ordinary uniforms")
if not phones:
    sys.exit("No installed iPhone simulator")
def priority(phone):
    runtime, name, _ = phone
    version = tuple(map(int, re.match(r"(\d+)-(\d+)",runtime.split("iOS-")[-1]).groups()))
    # Exercise a different WebKit generation on the Intel comparison host.
    series = 18 if platform.machine() == "x86_64" else 26
    return ("Duo" in name, version[0] == series, version, name in ("iPhone 17", "iPhone 16"), name)
runtime, name, uid = max(phones, key=priority)
print(runtime, name, file=sys.stderr)
with open(sys.argv[1], "w") as stream:
    print(runtime, name, platform.machine(), platform.mac_ver()[0], os.getenv("GITHUB_SHA"), file=stream)
print(uid)
' "$out/evidence/host.log")"
mkdir -p "$out/Sources" "$out/web"
echo "$device" > "$out/device"
cp encounter/scripts/duo/Duo.swift "$out/Sources/"
cp encounter/scripts/duo/uniforms.js "$out/Sources/SimulatorUniforms.txt"
cp encounter/scripts/duo/project.yml "$out"
cp -R "$RUNNER_TEMP/shop/ReplayJunction/Images.xcassets" "$out/Sources/"
"$RUNNER_TEMP/godot/Godot.app/Contents/MacOS/Godot" --headless --path encounter \
    --export-release "Shop Web" "$out/web/index.html"
cd "$out"
# Use the universal binary. Homebrew may compile from source on hosted Macs.
curl -fsSL --retry 2 --retry-all-errors --max-time 90 -o xcodegen.zip \
    https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
echo '85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  xcodegen.zip' | shasum -a 256 -c -
ditto -x -k xcodegen.zip "$RUNNER_TEMP"
export PATH="$RUNNER_TEMP/xcodegen/bin:$PATH"
xcodegen --version
xcodegen generate
bundle=org.example.replayjunction.smoke
xcodebuild -quiet -project Duo.xcodeproj -scheme Duo -configuration Release \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$out/DD" \
    DUO_BUNDLE_ID="$bundle" build
app="$out/DD/Build/Products/Release-iphonesimulator/Duo.app"
python3 "$GITHUB_WORKSPACE/encounter/scripts/check_simulator_package.py" "$app" web "$bundle"
if [[ ${1:-functional} == functional ]]; then
    mkdir pack-check
    "$RUNNER_TEMP/godot/Godot.app/Contents/MacOS/Godot" --headless --main-pack "$app/web/index.pck" \
        --script "$GITHUB_WORKSPACE/encounter/scripts/check_ios_pack.gd" -- "$out/pack-check" --web 2>&1 | tee pack.log
    grep -q 'Verified Web shop manifest' pack.log
    if grep -q 'ERROR:' pack.log; then exit 1; fi
fi
cmp Sources/SimulatorUniforms.txt "$app/SimulatorUniforms.txt"
shasum -a 256 "$app/Duo" "$app/SimulatorUniforms.txt" "$app"/web/index.{html,js,pck,wasm}
ditto -c -k --keepParent "$app" "$out/ReplayJunction-simulator.zip"
xcrun lipo -archs "$app/Duo"
export SIMCTL_CHILD_OS_ACTIVITY_DT_MODE=YES
simctl install "$device" "$app"
echo "installed=true" >> "$GITHUB_OUTPUT"
suite=${1:-functional}
observe() {
    local log=$1
    shift
    simctl launch --terminate-running-process --stderr="$out/$log" "$device" "$bundle" "$@" || return 1
    for ((i=0; i<135; ++i)); do
        if grep -q 'Replay Junction display ready' "$log"; then
            sleep 8
            grep 'Replay Junction' "$log"
            if grep -q 'Replay Junction stopped' "$log"; then return 1; fi
            if [[ $suite != timing ]]; then simctl io "$device" screenshot "$out/opening.png" || return 1; fi
            return 0
        fi
        if grep -q 'Replay Junction stopped' "$log"; then break; fi
        sleep 1
    done
    grep -E 'Replay Junction|gpuProcessExited|WebContent process|GPU process' "$log" || tail -12 "$log"
    return 1
}
if ! observe launch.log; then
    # Preserve the first failure and distinguish a cold host or audio fault
    # from a persistent graphics problem. Never count the retry as a pass.
    touch "$out/launch-failed"
    echo "::error::Cold Simulator launch failed. Rechecking the same app."
    observe retry.log || observe quiet.log --silent-diagnostic || true
    exit 1
fi

# Do not render the idle 3D shop through the next import and build.
simctl terminate "$device" "$bundle"
