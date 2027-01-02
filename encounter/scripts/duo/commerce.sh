# Same display, different persistent app identities. Never use --fresh-start on a cold continuation.
build_probe commerce-opening playable "$scripts/duo/opening.js"
echo failed > evidence/01.result
echo failed > evidence/02.result
if trial commerce-stocked 'PASS stocked' 120 && trial commerce-charged 'PASS charged' 120; then
    echo passed > evidence/01.result
    if trial commerce-reconciled 'PASS reconciled Alex #1 $95' 120; then
        echo passed > evidence/02.result
    else
        failed=1
    fi
else
    failed=1
fi
python3 "$scripts/export_services.py" "$out/commerce" --commerce --godot "$godot"
cat "$scripts/duo/checkout.js" "$scripts/duo/commerce.js" > "$out/commerce-cold.js"
for route in orders catalog rent; do
    case "$route" in
        orders) row=04 ;;
        catalog) row=05 ;;
        rent) row=07 ;;
    esac
    echo failed > "evidence/$row.result"
    build_probe "commerce-$route" "$out/commerce/$route"
    if trial "commerce-$route" "PASS services $route " 240; then
        build_probe "commerce-$route" playable "$out/commerce-cold.js"
        if trial "commerce-cold-$route" "PASS cold $route " 120; then
            echo passed > "evidence/$row.result"
            continue
        fi
    fi
    failed=1
done
