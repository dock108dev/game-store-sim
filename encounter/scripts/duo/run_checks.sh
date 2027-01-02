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
mkdir -p evidence
# A single display needs no override. For a folded Duo set
# REPLAY_SIM_DISPLAY=primary after checking simctl io <device> enumerate.
display=${REPLAY_SIM_DISPLAY:-}

# Preserve partial results even if an install, comparison or late check fails.
# Raw WebKit stderr can contain local paths. Keep only synthetic trial events.
retain_trace() {
    local log
    for log in "$out"/*.log; do
        [[ -f "$log" ]] || continue
        grep -E '^RJ |Duo\[[^]]+\] (RJ |Replay Junction )|gpuProcessExited' "$log" |
            grep -vE '/Users/|/private/|file://|localStorage' > "evidence/${log##*/}" || true
    done
}
trap retain_trace EXIT

# The Simulator's own log, on the selected device only. Keep process/timestamp
# and graphics events, never browser profiles, file paths or network payloads.
observe_graphics() {
    PYTHONPATH="$scripts/duo" python3 - "$device" "$1" <<'PYLOG'
from simctl import run
import sys

predicate = ('process IN {"com.apple.WebKit.WebContent","com.apple.WebKit.GPU","Duo"} AND ('
             + " OR ".join(f'eventMessage CONTAINS[c] "{key}"' for key in
                           ("GPU", "WebGL", "Metal", "unresponsive", "GraphicsContext", "WebContent")) + ")")
log = run("spawn", sys.argv[1], "log", "show", "--start", sys.argv[2], "--style", "compact",
          "--info", "--predicate", predicate, timeout=45, capture=True)
for line in log.splitlines():
    if any(text in line.lower() for text in ("http", "file:", "/users/", "/private/", "/var/", "localstorage", "cookie", "credential")):
        continue
    print(line)
PYLOG
}

build_probe() {
    # The display host and diagnostic driver stay fixed. The WebGL adapter
    # ships with the game, so measure the actual version in each app.
    local adapter=${4:-"$scripts/duo/uniforms.js"}
    cp "$adapter" Sources/SimulatorUniforms.txt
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
    cmp "$adapter" "$app/SimulatorUniforms.txt"
    shasum -a 256 "$app/SimulatorUniforms.txt"
    simctl install "$device" "$app"
}

# A completed 3D probe must not keep running during another build. The
# layout test alone needs to remain active for the foreground check below.
trial() {
    local result=0 start
    start=$(date '+%Y-%m-%d %H:%M:%S')
    observe_trial "$@" || result=$?
    if [[ $1 != layout ]]; then simctl terminate "$device" "$bundle" || result=1; fi
    case "$1" in
        isolated|week|original-reload|reload)
            # Query the completed interval without scheduling any extra
            # processes on the device during first paint.
            observe_graphics "$start" > "evidence/$1.graphics.log" ||
                echo "::warning::Graphics log unavailable for $1" ;;
    esac
    # Snapshotting and copying frames can take seconds after PASS.
    # Fail on late script or renderer errors from the same launch.
    if [[ $1 != layout && -f "$1.log" ]] && trial_fault "$1" "$1.log"; then
        echo "::error::Fault recorded in $1.log"
        result=1
    fi
    printf '%s %s status=%d\n' "$(date -u +%FT%TZ)" "$1" "$result" >> evidence/trials.log
    return "$result"
}

trial_fault() {
    local label=$1 log=$2
    local pattern='RJ (STOP |FAIL |PROFILE FAILED|ERROR )|Replay Junction stopped: (Display|Web process)'
    # Recovery deliberately loses the unpaid renderer and verifies the
    # resulting hold and retry. Only the audio probes expect the silent path.
    if [[ $label != recovery ]]; then
        pattern+='|gpuProcessExited|Replay Junction stopped: Renderer unavailable|RJ context lost '
    fi
    if [[ $label != denied-* ]]; then pattern+='|Replay Junction stopped: Audio unavailable'; fi
    grep -qE "$pattern" "$log"
}

# Record only evidence walks and the ordinary Day 8 sale. Recording never
# runs in a timed profile, and failures cannot be hidden by a valid movie.
record_trial() {
    local name=$1 recorder status=0
    shift
    local log="evidence/$name-recording.log" movie="$out/frames/$name.mp4"
    echo "Trial $1 revision ${GITHUB_SHA:-local}" > "$log" || return 1
    python3 -c 'import time; print("Recorder requested at", time.time_ns()//1000000)' >> "$log" || return 1
    xcrun simctl io "$device" recordVideo ${display:+--display="$display"} --codec=h264 "$movie" 2> "$name.recorder" &
    recorder=$!
    trial "$@" || status=1
    kill -INT "$recorder" || status=1
    wait "$recorder" || status=1
    grep '^Recording ' "$name.recorder" >> "$log" || status=1
    if [[ ! -s "$movie" ]] || ! grep -q 'Recording started' "$log"; then
        echo "::error::Missing recording for $name"
        status=1
    fi
    return "$status"
}

observe_trial() {
    local label=$1 expected=$2 seconds=$3
    shift 3
    local log="$out/$label.log"
    if [[ ${SIMCTL_CHILD_REPLAY_INLINE_UNIFORMS:-0} == 1 ]]; then
        seconds=$((seconds + 60))
    fi
    echo "Running $label"
    printf '%s %s launch\n' "$(date -u +%FT%TZ)" "$label" >> evidence/trials.log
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
                    }' | tee -a "evidence/$label.rss.log" || return 1
            fi
        fi
        if trial_fault "$label" "$log"; then
            # Let the native watchdog record the lost context too. Never
            # allow a late success or an automatic relaunch to erase a fault.
            if grep -q 'gpuProcessExited' "$log"; then
                local tick
                for ((tick=0; tick<15; ++tick)); do
                    if grep -q 'Replay Junction stopped:' "$log"; then break; fi
                    sleep 1
                done
            fi
            break
        fi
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
                services-*|commerce-*|normal-1|morning|storage|cup-sale|week|sale|advance|original-reload|reload|singles|tray)
                    simctl io "$device" screenshot ${display:+--display="$display"} "$out/frames/$label.png" || return 1 ;;
            esac
            if [[ $label == cup || $label == cup-sale || $label == sale || $label == layout ]]; then
                local container stage stages
                container=$(simctl get_app_container "$device" "$bundle" data) || return 1
                case "$label" in
                    cup) stages=(race progress) ;;
                    cup-sale) stages=(scanned) ;;
                    sale) stages=(walking waiting unpaid) ;;
                    layout) stages=(landscape portrait) ;;
                esac
                for stage in "${stages[@]}"; do
                    grep -Fq "RJ captured $stage bytes=" "$log" || return 1
                    cp "$container/tmp/$stage.png" "$out/frames/$stage.png" || return 1
                done
            fi
            return 0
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
        done
    fi
fi

case "${1:-}" in
    commerce|services|visual)
        source "$scripts/duo/$1.sh"
        exit "$failed" ;;
esac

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
            echo "21d1fae80a48c9bd0f50d79ca959f9932ffe4d4cbcb27df79eda4c51e40c1c7b  $fixture" | shasum -a 256 -c -
        fi
        for mode in earned busy; do
            name="$version-$mode"
            python3 "$directory/profile_web.py" "$fixture" "$out/$name" --godot "$godot" --mode "$mode"
            build_probe "$name" "$out/$name" "" "$directory/duo/uniforms.js"
            if trial "$name" 'PROFILE COMPLETE' 900 --fresh-start; then
                python3 "$scripts/profile_result.py" "$name.log" "$mode" "$version" || failed=1
            else
                failed=1
            fi
        done
    done
    exit "$failed"
fi

if [[ ${1:-} == gameplay ]]; then
    # Export once. The six HTML launch arguments use byte-identical game
    # data, continuous rendering and independent Simulator identities.
    python3 "$scripts/export_week.py" "$out/variants" --godot "$godot" --matrix
    # Same Web bytes and launcher flags, before the week and following
    # the sale/advance pair. The isolated control stops at a visible shop
    # and cannot count towards the three required, complete traces.
    build_probe isolated "$out/variants/original-reload"
    trial isolated 'READY ' 135 --display-trace --trace-gl || failed=1
    week_trial() {
        build_probe "$1" "$out/variants/$1"
        trial "$1" "$2" 600 --display-trace --trace-gl || failed=1
    }
    isolated_failed=$failed
    failed=0
    echo failed > evidence/03.result
    echo failed > evidence/06.result
    week_trial week 'PASS Day 8'
    if [[ $failed == 0 ]]; then
        echo passed > evidence/03.result
    fi
    if grep -q 'RJ PASS Day 8' week.log; then
        build_probe week playable "$scripts/duo/day8.js"
        record_trial sale sale 'PASS Day 8 sale Ellis $44, till $205' 180 --display-trace || failed=1
        trial advance 'PASS Day 7 advance to Day 8, till $185' 120 --display-trace || failed=1
    else
        failed=1
    fi
    week_trial original-reload 'PASS Day 8'
    week_trial reload 'PASS Day 8'
    python3 "$scripts/week_result.py" week.log original-reload.log reload.log 2>&1 |
        tee evidence/comparison.log || failed=1
    if [[ $failed == 0 ]]; then echo passed > evidence/06.result; fi
    if ((isolated_failed)); then failed=1; fi
    week_trial refusal 'PASS Alex declined'
    week_trial singles 'PASS controls singles'
    week_trial tray 'PASS controls tray'

    # Use the same installed app and persistent data store on both launches.
    "$godot" --headless --path "$scripts/.." --script res://first_person/test_growth.gd > "$out/cup-growth.log"
    fixture="$(sed -n 's/^Output //p' "$out/cup-growth.log")/pre-cup.json"
    echo "21d1fae80a48c9bd0f50d79ca959f9932ffe4d4cbcb27df79eda4c51e40c1c7b  $fixture" | shasum -a 256 -c -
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
    echo failed > evidence/18.result
    if trial cup 'PASS cup 12 racers' 300; then
        if trial cup-sale 'PASS cup sale Kit' 420; then
            echo passed > evidence/18.result
        else
            failed=1
        fi
    else
        failed=1
    fi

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
# Keep independent evidence for each journey even after an earlier failure.
startup_failed=$failed
failed=0
source "$scripts/duo/check_storage.sh"
storage_failed=$failed
failed=0

python3 "$scripts/simulator_upgrade.py" "$out/recovery.js" --godot "$godot" --recovery
build_probe recovery playable "$out/recovery.js"
echo failed > evidence/08.result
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

if [[ $failed == 0 ]]; then echo passed > evidence/08.result; fi
if ((startup_failed || storage_failed)); then failed=1; fi

python3 "$scripts/simulator_upgrade.py" "$out/layout.js" --godot "$godot" --layout
build_probe layout playable "$out/layout.js"
if trial layout 'PASS rotations' 90 --display-trace; then
    simctl launch "$device" com.apple.Preferences
    sleep 10
    simctl launch "$device" "$bundle"
    for ((i=0; i<120; ++i)); do
        if grep -qE 'RJ (PASS resumed second sale|FAIL |ERROR )' layout.log; then break; fi
        sleep 1
    done
    grep -E 'RJ |Replay Junction|gpuProcessExited' layout.log
    grep -q 'RJ PASS resume unpaid' layout.log || failed=1
    grep -q 'RJ PASS resumed charge' layout.log || failed=1
    grep -q 'RJ PASS resumed second sale' layout.log || failed=1
    if grep -qE 'RJ (FAIL |ERROR )|Replay Junction stopped:' layout.log; then failed=1; fi
    simctl terminate "$device" "$bundle" || failed=1
else
    failed=1
fi
exit "$failed"
