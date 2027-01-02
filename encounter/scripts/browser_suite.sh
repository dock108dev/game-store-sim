#!/bin/bash
# Run on an isolated Mac display with a fresh evidence path.
set -euo pipefail
scripts=$(cd "$(dirname "$0")" && pwd)
suite=$1
out=$2
engine=$3
chrome=$4
previous=${5:-}
mkdir -p "$out/web"
"$engine" --headless --path "$scripts/.." --editor --import --quit
"$engine" --headless --path "$scripts/.." --export-release "Shop Web" "$out/web/index.html"
shasum -a 256 "$out/web/index.pck"
flags=(--chromium "$chrome")
if [[ ${RJ_HEADLESS:-0} != 1 ]]; then flags+=(--headed); fi
failed=0
run() {
    local row=$1
    shift
    if "$@" 2>&1 | tee "$out/$row.log"; then
        echo passed > "$out/$row.result"
    else
        echo failed > "$out/$row.result"
        failed=1
    fi
}
case "$suite" in
    smoke)
        python3 -u "$scripts/check_opening.py" "$out/web" "$out/smoke" "${flags[@]}" --record | tee "$out/smoke.log" ;;
    commerce|services)
        options=()
        if [[ $suite == commerce ]]; then options+=(--commerce); fi
        python3 -u "$scripts/check_web_services.py" "$out/web" "$out/$suite" --godot "$engine" "${flags[@]}" ${options[@]+"${options[@]}"} ;;
    visual)
        python3 -u "$scripts/check_visual.py" "$out/visual" --godot "$engine" --web "$out/web" "${flags[@]}" ;;
    recovery)
        python3 -u "$scripts/check_web_startup.py" "$out/web" "${flags[@]}" || failed=1
        run 08 python3 -u "$scripts/check_web_recovery.py" "$out/web" "$out/recovery" --godot "$engine" "${flags[@]}"
        mkdir "$out/baseline"
        "$engine" --headless --path "${previous:?supply the base encounter directory}" --editor --import --quit
        "$engine" --headless --path "$previous" --export-release "Shop Web" "$out/baseline/index.html"
        run 09 python3 -u "$scripts/check_web_upgrade.py" "$out/baseline" "$out/web" "$out/upgrade" --engine "$engine" "${flags[@]}" --capture ;;
    gameplay)
        python3 "$scripts/export_week.py" "$out/variants" --matrix --godot "$engine"
        replay() {
            python3 -u "$scripts/check_week_web.py" "$out/variants/$1" "$out/$1" "${flags[@]}" "${@:2}"
        }
        run 03 replay week --ordinary "$out/web" --motion
        if [[ $failed == 0 ]]; then
            for variant in original-reload reload; do
                replay "$variant" --variant "$variant" --compare "$out/week/week.json" 2>&1 | tee "$out/$variant.log" || failed=1
            done
        fi
        if [[ $failed == 0 ]]; then echo passed; else echo failed; fi > "$out/06.result"
        for variant in refusal singles tray; do replay "$variant" || failed=1; done
        python3 -u "$scripts/check_week_web.py" "$out/variants/refusal" "$out/dpr" "${flags[@]}" --dpr 2 --viewport 382 644 || failed=1
        run 18 python3 -u "$scripts/check_web_cup.py" "$out/web" "${fixture:?supply pre-cup.json}" "$out/cup" "${flags[@]}" --capture ;;
    *) echo "Unknown suite: $suite" >&2; exit 2 ;;
esac
exit "$failed"
