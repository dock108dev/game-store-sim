# Sourced by run_checks.sh on a disposable hosted Simulator only.
# Confirm WebKit requested the installed assets, including after rollback.
check_upgrade_assets() {
    local label=$1 source=$2 installed name bytes
    installed=$(simctl get_app_container "$device" "$bundle" app) || return 1
    for name in index.html index.pck; do
        cmp "$source/$name" "$installed/web/$name" || return 1
        bytes=$(wc -c < "$source/$name" | tr -d ' ') || return 1
        if ! grep -Fq "RJ asset $name bytes=$bytes" "$out/$label.log"; then
            echo "::error::No delivery of $name to WebKit in $label"
            return 1
        fi
        shasum -a 256 "$installed/web/$name" || return 1
    done
}

clone_prior() {
    # Close the whole device to include WebKit databases, siblings and the
    # matching prior app in one snapshot. Never copy live SQLite files.
    PYTHONPATH="$scripts/duo" python3 - "$device" <<'PY'
import sys
import time
import uuid
from simctl import run, state

device = sys.argv[1]
if state(device) == "Booted":
    run("shutdown", device, timeout=120, capture=True)
deadline = time.monotonic() + 60
while state(device) != "Shutdown":
    if time.monotonic() >= deadline:
        raise SystemExit("Expected a closed Simulator before rollback snapshot")
    time.sleep(1)
clone = run("clone", device, "Replay Junction rollback", timeout=240, capture=True).strip()
print(str(uuid.UUID(clone)).upper())
PY
}

# The first launch uses the previous app. Its strict reader rejects fields
# added by a newer writer, so start from that same revision's unpaid queue.
python3 "$GITHUB_WORKSPACE/previous/encounter/scripts/simulator_upgrade.py" "$out/upgrade.js" --godot "$godot"
build_probe upgrade "$RUNNER_TEMP/baseline-web" "$out/upgrade.js" \
    "$GITHUB_WORKSPACE/previous/encounter/scripts/duo/uniforms.js"
# The candidate build reuses the Xcode product path. Keep the exact old
# binary and probe with the closed-device snapshot for a complete restore.
ditto "$app" "$out/Prior.app"
echo failed > evidence/09.result
if trial prior 'PASS 1' 80; then
    check_upgrade_assets prior "$RUNNER_TEMP/baseline-web" || failed=1
    if ! rollback=$(clone_prior); then
        echo "::error::Could not snapshot pre-upgrade Simulator"
        failed=1
        rollback=""
    fi
    build_probe upgrade playable "$out/upgrade.js"
    for n in 2 3 4 5 6; do
        if ! trial "upgrade-$n" "PASS $n" 90; then failed=1; break; fi
        if [[ $n == 2 ]]; then check_upgrade_assets upgrade-2 playable || failed=1; fi
    done
    if [[ -n "$rollback" ]]; then
        # The original device retains all forward progress. The clone must
        # reopen its original unpaid scan and charge once on the old build.
        original_device=$device
        # A booted clone can still deny the first launch in SBMainWorkspace.
        # Avoid two active devices and register the archived app on the clone
        # without uninstalling or replacing its WebKit data. The stage marker
        # below must come from the original unpaid shop, never a new seed.
        simctl shutdown "$original_device" || failed=1
        device=$rollback
        if simctl install "$device" "$out/Prior.app" &&
           simctl get_app_container "$device" "$bundle" data &&
           trial rollback 'PASS 2 cash=7500 sold=0' 120 &&
           check_upgrade_assets rollback "$RUNNER_TEMP/baseline-web" &&
           trial rollback-sale 'PASS 3 cash=9500 sold=1' 120; then
            echo "Rollback reopened the original unpaid basket and completed one sale"
        else
            failed=1
        fi
        simctl shutdown "$device" || failed=1
        device=$original_device
        simctl ready "$device" || failed=1
    fi
else
    failed=1
fi

if [[ $failed == 0 ]]; then echo passed > evidence/09.result; fi

python3 "$scripts/simulator_upgrade.py" "$out/storage.js" --godot "$godot" --storage
build_probe storage playable "$out/storage.js"
if trial storage 'PASS storage one $20 receipt' 180; then
    for n in 1 2 3; do
        if ! trial "storage-$n" "PASS storage reopen $n" 120; then failed=1; break; fi
    done
else
    failed=1
fi

python3 "$scripts/simulator_upgrade.py" "$out/split.js" --godot "$godot" --split
build_probe split playable "$out/split.js"
if trial split 'PASS split refunded' 210; then
    trial split-cold 'PASS refunded shop reopened' 120 || failed=1
else
    failed=1
fi
