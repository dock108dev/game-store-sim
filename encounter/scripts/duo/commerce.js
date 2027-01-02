// Ordinary release, same profile after terminating the diagnostic.
window.shopReady = async () => {
    const {check, keys, until} = window.checkout;
    const read = () => JSON.parse(localStorage.getItem("replay-junction.shop-floor.v1"));
    try {
        await until(() => window.rjOwner && !document.getElementById("status"), "startup");
        check(!window.replayWeek, "expected release");
        const d = read();
        let label;
        if (d.day === 1) {
            label = "rent";
            check(d.seed === 7 && d.cash === 9500 && d.receipts.length === 1 &&
                d.receipts[0].lines[0].id === "1" && !d.items["1"] && !d.rent, "replay sale");
        } else {
            if (d.day === 3) {
                label = "orders";
                check(d.cash === 3700 && ["fury","gx","pad"].every((name,n) =>
                    d.items[7+n].product === name && d.items[7+n].location === "backroom"), "prepaid order");
            } else {
                label = "catalog";
                check(d.day === 23 && d.cash === 18400 && d.spent === 1600 &&
                    [7,8].every(id => d.items[id].product === "pad" && d.items[id].available_day === 24),
                    "repeat order");
            }
            await keys("e");
            await until(() => read().carried === "1", "next pickup");
            check(read().cash === d.cash, "duplicate payment");
        }
        report("PASS cold " + label + " day " + d.day + " cash " + d.cash);
    } catch (error) { report("FAIL cold " + error.message); }
};
