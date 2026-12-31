#!/bin/bash
# Test-only builds. Never install into the owner's app or package these
# diagnostics in the playable target. Invoke after simulator_smoke.sh.
set -euo pipefail
: "${RUNNER_TEMP:?Requires a disposable CI runner}"
out="$RUNNER_TEMP/Simulator"
device=$(cat "$out/device")
scripts="$PWD/encounter/scripts"
godot="$RUNNER_TEMP/godot/Godot.app/Contents/MacOS/Godot"
export PATH="$RUNNER_TEMP/xcodegen/bin:$PATH"
export SIMCTL_CHILD_OS_ACTIVITY_DT_MODE=YES
simctl() { python3 "$scripts/duo/simctl.py" "$@"; }
cd "$out"
cp "$scripts/duo/Probe.swift" Sources/
mv web playable
mkdir frames

build_probe() {
    bundle="org.example.replayjunction.$1"
    if [[ -d web ]]; then mv web "$(mktemp -d "$out/prior.XXXXXX")/web"; fi
    cp -R "$2" web
    if [[ -n ${3:-} ]]; then cp "$3" web/probe.js; fi
    xcodegen generate
    xcodebuild -quiet -project Duo.xcodeproj -scheme Duo -configuration Release \
        -destination "generic/platform=iOS Simulator" -derivedDataPath "$out/DD-$1" \
        SWIFT_ACTIVE_COMPILATION_CONDITIONS=REPLAY_CHECKS DUO_BUNDLE_ID="$bundle" build
    app="$out/DD-$1/Build/Products/Release-iphonesimulator/Duo.app"
    diff -qr web "$app/web"
    simctl install "$device" "$app"
}

trial() {
    local label=$1 expected=$2 seconds=$3
    shift 3
    local log="$out/$label.log"
    if [[ ${SIMCTL_CHILD_REPLAY_INLINE_UNIFORMS:-0} == 1 ]]; then
        seconds=$((seconds + 60))
    fi
    echo "Running $label"
    simctl launch --terminate-running-process --stderr="$log" "$device" "$bundle" "$@" || return 1
    local samples=0 observed
    for ((i=0; i<seconds; ++i)); do
        if ((i > 0 && i % 30 == 0)); then simctl check "$device" || return 1; fi
        if [[ $label == *-busy ]]; then
            observed=$(grep -c 'RJ PROFILE SAMPLE ' "$log" || true)
            if ((observed > samples)); then
                samples=$observed
                # Host-wide per-process samples on the isolated runner. Never log arguments.
                ps -axo pid,rss,comm | awk -v sample="$samples" '
                    /\/(Duo|com.apple.WebKit.WebContent|com.apple.WebKit.GPU)$/ {
                        n = split($0, parts, "/")
                        print "RSS KiB sample", sample, parts[n], "pid", $1, "KiB", $2
                    }' || return 1
            fi
        fi
        if grep -qE 'RJ (STOP |FAIL |PROFILE FAILED)|Replay Junction stopped: (Display|Web process)' "$log"; then break; fi
        if [[ $label != recovery ]] && grep -q 'Replay Junction stopped: Renderer unavailable' "$log"; then break; fi
        if grep -q 'RJ ERROR ' "$log"; then break; fi
        if grep -Fq "RJ $expected" "$log"; then
            grep -E 'RJ |Replay Junction|gpuProcessExited' "$log"
            case "$label" in
                surface|ordinary|uniform) ;;
                *)
                    if [[ ${SIMCTL_CHILD_REPLAY_INLINE_UNIFORMS:-0} == 1 ]] &&
                        ! grep -q 'RJ ordinary uniform draw verified' "$log"; then
                        echo "::error::Missing converted draw in $label"
                        return 1
                    fi ;;
            esac
            case "$label" in
                normal-1|morning|storage|layout|cup-sale|week|sale|advance|reload|singles|tray)
                    simctl io "$device" screenshot "$out/frames/$label.png" || return 1 ;;
            esac
            return 0
        fi
        if [[ $label == cup && ! -e "$out/frames/race.png" ]] && grep -q 'RJ CUP running' "$log"; then
            simctl io "$device" screenshot "$out/frames/race.png" || return 1
        fi
        if [[ $label == cup && ! -e "$out/frames/progress.png" ]] && grep -q 'RJ CUP progress' "$log"; then
            simctl io "$device" screenshot "$out/frames/progress.png" || return 1
        fi
        if [[ $label == cup-sale && ! -e "$out/frames/scanned.png" ]] && grep -q 'RJ CUP Kit unpaid' "$log"; then
            simctl io "$device" screenshot "$out/frames/scanned.png" || return 1
        fi
        sleep 1
    done
    if ! simctl check "$device"; then
        echo "::error::Simulator lost during $label"
    elif [[ ! -s "$log" ]]; then
        echo "::error::No host output during $label"
    fi
    grep -E 'RJ |Replay Junction|gpuProcessExited' "$log" || true
    echo "::error::No verified $label result"
    return 1
}

failed=0
if [[ ${SIMCTL_CHILD_REPLAY_INLINE_UNIFORMS:-0} == 1 && ${1:-} == functional ]]; then
    mkdir rebind
    {
        echo '<!doctype html><meta name="viewport" content="width=device-width, initial-scale=1">'
        echo '<style>body{margin:0}canvas{display:block;width:100vw;height:100vh}</style>'
        echo '<canvas id="canvas" width="64" height="64"></canvas>'
        echo '<script>const useBlock = true; window.rebind = true;'
        cat "$scripts/duo/surface_ubo.js"
        echo '</script>'
    } > rebind/index.html
    build_probe rebind "$out/rebind"
    trial rebind 'PASS uniform block' 75 --fresh-start || failed=1
    simctl terminate "$device" "$bundle" || true
fi
# After a failed ordinary launch, isolate WebKit's WebGL 2 and snapshot
# path from Godot, WebAssembly, storage and audio on the same Simulator.
if [[ -e "$out/launch-failed" ]]; then
    mkdir surface
    cat > surface/index.html <<'HTML'
<!doctype html><meta name="viewport" content="width=device-width, initial-scale=1">
<style>body{margin:0}canvas{display:block;width:100vw;height:100vh}</style>
<canvas id="canvas" width="64" height="64"></canvas>
<script>
const canvas = document.getElementById("canvas");
report("surface document loaded");
const gl = canvas.getContext("webgl2");
if (!gl) {
    report("FAIL no WebGL 2 context");
} else {
    report("surface " + JSON.stringify([gl.getParameter(gl.RENDERER),
        gl.drawingBufferWidth, gl.drawingBufferHeight, gl.getContextAttributes()]));
    function draw() {
        if (gl.isContextLost()) return report("FAIL surface context lost");
        gl.disable(gl.SCISSOR_TEST);
        gl.clearColor(0, 0, 0, 1);
        gl.clear(gl.COLOR_BUFFER_BIT);
        gl.enable(gl.SCISSOR_TEST);
        gl.scissor(0, 0, 32, 64);
        gl.clearColor(1, 1, 1, 1);
        gl.clear(gl.COLOR_BUFFER_BIT);
        requestAnimationFrame(draw);
    }
    draw();
    window.shopReady = () => report("PASS surface");
}
</script>
HTML
    build_probe surface "$out/surface"
    trial surface 'PASS surface' 75 --fresh-start || failed=1
    simctl terminate "$device" "$bundle" || true
    if [[ ${1:-} == functional ]]; then
        for test in ordinary uniform; do
            mkdir "$test"
            if [[ $test == uniform ]]; then
                declare_block=true
                expected="uniform block"
            else
                declare_block=false
                expected="ordinary uniform"
            fi
            {
                sed '/^<script>/,$d' surface/index.html
                echo "<script>const useBlock = $declare_block;"
                cat "$scripts/duo/surface_ubo.js"
                echo '</script>'
            } > "$test/index.html"
            build_probe "$test" "$out/$test"
            trial "$test" "PASS $expected" 75 --fresh-start || failed=1
            simctl terminate "$device" "$bundle" || true
        done
    fi
fi

if [[ ${1:-} == timing ]]; then
    versions=(previous current)
    if [[ ${REPLAY_BASELINE:-0} == 1 ]]; then
        echo "Baseline only. This run cannot qualify the candidate."
        versions=(previous)
    fi
    for version in "${versions[@]}"; do
        directory="$scripts"
        if [[ $version == previous ]]; then
            directory="$GITHUB_WORKSPACE/previous/encounter/scripts"
            cp "$scripts"/{profile_web.py,profile_web.gd,export_diagnostic.py,profile_entry.gd,profile_shop.gd} "$directory/"
        fi
        # Use one earned checkpoint for both revisions.
        if [[ $version == previous ]]; then
            "$godot" --headless --path "$directory/.." --script res://first_person/test_growth.gd > growth.log
            fixture="$(sed -n 's/^Output //p' growth.log)/pre-cup.json"
            shasum -a 256 "$fixture"
        fi
        for mode in earned busy; do
            name="$version-$mode"
            python3 "$directory/profile_web.py" "$fixture" "$out/$name" --godot "$godot" --mode "$mode"
            build_probe "$name" "$out/$name"
            trial "$name" 'PROFILE COMPLETE' 900 --fresh-start || failed=1
            simctl terminate "$device" "$bundle" || true
        done
    done
    exit "$failed"
fi

if [[ ${1:-} == gameplay ]]; then
    # Use the same installed app and persistent data store on both launches.
    "$godot" --headless --path "$scripts/.." --script res://first_person/test_growth.gd > "$out/cup-growth.log"
    fixture="$(sed -n 's/^Output //p' "$out/cup-growth.log")/pre-cup.json"
    shasum -a 256 "$fixture"
    python3 - "$scripts/duo/cup.js" "$fixture" "$out/cup.js" <<'PYCUP'
import json
from pathlib import Path
import sys
template, fixture, target = map(Path, sys.argv[1:])
source = template.read_text(encoding='utf-8')
if source.count('__CUP__') != 1:
    raise SystemExit('Expected one earned cup fixture slot')
target.write_text(source.replace('__CUP__', json.dumps(fixture.read_text(encoding='utf-8'))), encoding='utf-8')
PYCUP
    build_probe cup playable "$out/cup.js"
    if trial cup 'PASS cup 12 racers' 300; then
        trial cup-sale 'PASS cup sale Kit' 420 || failed=1
    else
        failed=1
    fi

    week_trial() {
        local name=$1 expected=$2
        shift 2
        # Keep drawing while the native watchdog holds input. With idle
        # drawing disabled a held driver may never present a fresh frame.
        python3 "$scripts/export_week.py" "$out/$name" --godot "$godot" "$@"
        build_probe "$name" "$out/$name"
        trial "$name" "$expected" 600 || failed=1
    }
    week_trial refusal 'PASS Alex declined' --refusal
    week_trial week 'PASS Day 8'
    if grep -q 'RJ PASS Day 8' week.log; then
        build_probe week playable "$scripts/duo/day8.js"
        trial sale 'PASS Day 8 sale' 180 || failed=1
        trial advance 'PASS Day 7 advance' 120 || failed=1
    fi
    week_trial reload 'PASS Day 8' --reload
    week_trial singles 'PASS controls singles' --controls singles
    week_trial tray 'PASS controls tray' --controls tray
    exit "$failed"
fi

build_probe startup playable "$scripts/duo/startup.js"
if [[ -e "$out/launch-failed" ]]; then
    # Separate diagnostic launch. Do not instrument the startup or timing trials.
    touch "$out/before-trace"
    trial trace 'PASS normal' 85 --fresh-start --trace-gl || true
    python3 - <<'PYCRASH'
from pathlib import Path
import json
reports = Path.home() / 'Library/Logs/DiagnosticReports'
start = Path('before-trace').stat().st_mtime
for path in reports.glob('*WebKit*GPU*.ips'):
    if path.stat().st_mtime < start:
        continue
    try:
        crash = json.loads(path.read_text().split('\n', 1)[1])
        print("GPU exception", crash.get("exception", {}).get("type"), crash.get("termination", {}).get("namespace"))
        for thread in crash.get("threads", []):
            if thread.get("triggered"):
                print("GPU stack", [frame.get("symbol") for frame in thread["frames"][:16]])
    except (ValueError, IndexError, OSError, KeyError):
        print("GPU report unavailable")
PYCRASH
fi
for n in 1 2 3 4 5; do trial "normal-$n" 'PASS normal' 85 --fresh-start || failed=1; done
for n in 1 2 3 4 5; do
    trial "denied-$n" 'PASS fallback' 135 --fresh-start --deny-audio || failed=1
    grep -q 'Replay Junction stopped: Audio unavailable' "denied-$n.log" || failed=1
done
python3 "$scripts/simulator_upgrade.py" "$out/upgrade.js" --godot "$godot"
build_probe upgrade "$RUNNER_TEMP/baseline-web" "$out/upgrade.js"
if trial prior 'PASS 1' 80; then
    build_probe upgrade playable "$out/upgrade.js"
    for n in 2 3 4 5 6; do
        if ! trial "upgrade-$n" "PASS $n" 90; then failed=1; break; fi
    done
else
    failed=1
fi

python3 "$scripts/simulator_upgrade.py" "$out/storage.js" --godot "$godot" --storage
build_probe storage playable "$out/storage.js"
trial storage 'PASS storage one $20 receipt' 180 || failed=1

python3 "$scripts/simulator_upgrade.py" "$out/recovery.js" --godot "$godot" --recovery
build_probe recovery playable "$out/recovery.js"
if trial recovery 'PASS recovered charge' 210 --retry-loss; then
    grep -q 'RJ HELD display lost unpaid' recovery.log || failed=1
    grep -q 'Replay Junction stopped: Renderer unavailable' recovery.log || failed=1
    if trial paid 'PASS payment retained' 215; then
        trial morning 'PASS Day 2 cold' 90 || failed=1
    else
        failed=1
    fi
else
    failed=1
fi

python3 "$scripts/simulator_upgrade.py" "$out/layout.js" --godot "$godot" --layout
build_probe layout playable "$out/layout.js"
if trial layout 'PASS rotations' 90; then
    simctl launch "$device" com.apple.Preferences
    sleep 10
    simctl launch "$device" "$bundle"
    for ((i=0; i<30; ++i)); do
        if grep -qE 'RJ (PASS resume unpaid|FAIL )' layout.log; then break; fi
        sleep 1
    done
    grep -E 'RJ |Replay Junction|gpuProcessExited' layout.log
    grep -q 'RJ PASS resume unpaid' layout.log || failed=1
else
    failed=1
fi
exit "$failed"
