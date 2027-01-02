# Sourced by run_checks.sh after the disposable Simulator is ready.
# Reinstall on the same identity for trade → refund → repair. Only the
# diagnostic starts a new shop. Reopen with the untouched playable package.
python3 "$scripts/export_services.py" "$out/services" --godot "$godot"
cat "$scripts/duo/checkout.js" "$scripts/duo/services.js" > "$out/services-cold.js"

for services_group in trade flight staff booking; do
    services_routes=("$services_group")
    if [[ $services_group == trade ]]; then services_routes+=(refund repair); fi
    for services_route in "${services_routes[@]}"; do
        case "$services_route" in
            trade) services_rows=() ;;
            refund) services_rows=(10 14) ;;
            repair) services_rows=(20) ;;
            flight) services_rows=(17) ;;
            staff) services_rows=(19) ;;
            booking) services_rows=(booking) ;;
        esac
        if [[ $services_route != trade ]]; then
            for services_row in "${services_rows[@]}"; do echo failed > "evidence/$services_row.result"; done
        fi
        build_probe "services-$services_group" "$out/services/$services_route"
        if ! trial "services-$services_route" "PASS services $services_route " 360; then
            failed=1
            break
        fi
        if [[ $services_route == trade ]]; then continue; fi
        build_probe "services-$services_group" playable "$out/services-cold.js"
        if ! trial "services-cold-$services_route" "PASS cold $services_route " 120; then
            failed=1
            break
        fi
        for services_row in "${services_rows[@]}"; do echo passed > "evidence/$services_row.result"; done
    done
done
