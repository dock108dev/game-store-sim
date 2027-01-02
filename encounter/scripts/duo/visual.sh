# Sourced by run_checks.sh on a disposable Simulator. Install the ordinary
# build over the diagnostic after each stage, preserving one data container.
python3 "$scripts/check_visual.py" "$out/visual" --godot "$godot" --export-only
cp visual/evidence/visual-build.json evidence/
cat "$scripts/duo/checkout.js" "$scripts/duo/visual_cold.js" > visual-cold.js
for row in 11 12 13 15 16; do echo blocked > "evidence/$row.result"; done
for stage in 0 1 2 3; do
    case "$stage" in
        0) rows=(11 12) ;;
        1) rows=(12 16) ;;
        2) rows=(13) ;;
        3) rows=(13 15) ;;
    esac
    for row in "${rows[@]}"; do echo failed > "evidence/$row.result"; done
    build_probe visual visual/web
    container=$(simctl get_app_container "$device" "$bundle" data)
    if [[ $stage == 3 ]]; then
        record_trial approaches "visual-$stage" "PASS visual $stage" 360 --display-trace || failed=1
    else
        trial "visual-$stage" "PASS visual $stage" 360 --display-trace || failed=1
    fi
    while read -r label; do
        grep -Fq "RJ captured $label bytes=" "visual-$stage.log" || failed=1
        cp "$container/tmp/$label.png" "$out/frames/$label.png" || failed=1
    done < <(sed -nE 's/^RJ visual ([a-z0-9-]+)$/\1/p' "visual-$stage.log")
    if (( failed )); then break; fi
    build_probe visual playable "$out/visual-cold.js"
    trial "visual-cold-$stage" "PASS visual ordinary $stage " 150 || { failed=1; break; }
    case "$stage" in
        0) echo passed > evidence/11.result ;;
        1) echo passed > evidence/12.result; echo passed > evidence/16.result ;;
        3)
            for label in opening catalog designer long gx-front arc-front zip-front curb-front signed expanded remodeled full left right left-till right-till; do
                if [[ ! -s "$out/frames/$label.png" ]]; then echo "::error::Missing visual $label"; failed=1; fi
            done
            if (( !failed )); then echo passed > evidence/13.result; echo passed > evidence/15.result; fi ;;
    esac
done
