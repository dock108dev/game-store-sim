// Loaded only on cold launch of the ordinary game, after the control driver.
// Reuse the disposable profile. No writes to the game or storage from JS.
(() => {
    const {check, keys, until} = window.checkout;
    const read = () => JSON.parse(localStorage.getItem("replay-junction.shop-floor.v1"));

    async function reopen() {
        await until(() => window.rjOwner && !document.getElementById("status"), "cold startup");
        check(!window.replayWeek, "expected ordinary build");
        const d = read();
        let label;
        switch (d.day) {
            case 3:
                label = "refund";
                check(d.cash === 9400 && d.service.refunds === 1400 &&
                      d.service.credit_restored === 960 && d.service.balances.Sam === 960 &&
                      !d.items["1"] && d.service.sales["1"].price === 1900 &&
                      !d.service.sales["3"] && d.items["3"].location === "quarantine" &&
                      d.items["3"].product === "orbit", "cold refund and repricing");
                // The repair driver will resume this shop. Just visit the desk.
                await keys("Escape");
                break;
            case 7:
                label = "repair";
                const r = d.receipts[0];
                check(d.cash === 10040 && d.receipts.length === 1 && r.name === "Devon" &&
                      r.lines[0].id === "3" && r.lines[0].condition === "fair" &&
                      r.total === 840 && r.cost === 700 && !d.items["3"] &&
                      d.service.sales["3"].receipt === r.id, "cold resale");
                await keys("Escape");
                break;
            case 8:
                label = "staff";
                const w = d.books[0];
                check(!d.clerk && d.cash === 20200 && w.wages === 1200 && w.opening === 35000 &&
                      w.closing === 20200 && w.rent === 15000 && w.sales === 1400 &&
                      Object.keys(d.items).join() === "1,2,4,5,6" &&
                      Object.values(d.items).every(x => x.location === "shelf"), "cold wage and copies");
                await keys("e");
                await until(() => read().phase === "open", "open next shift");
                check(!read().clerk && read().cash === 20200, "second wage");
                break;
            case 20:
                label = "flight";
                check(d.handheld.best === 12 && d.handheld.rematch === 21 &&
                      d.items["8"].product === "turbo" && d.items["8"].location === "collection",
                      "cold record and kept cartridge");
                await keys("e");
                await until(() => read().carried === "1", "next stock pickup");
                check(read().items["8"].location === "collection", "sold kept copy");
                break;
            case 66:
                label = "booking";
                check(d.booked === 12 && d.event === "cup" && d.cash === 960 &&
                      d.demo.join() === "104,44,193,195" &&
                      d.demo.every(id => d.items[id].location === "demo"), "cold booking");
                await keys("e");
                await until(() => read().carried === "200", "first uncommitted unit");
                check(read().demo.join() === d.demo.join() && read().cash === 960, "lost gear or duplicated fee");
                break;
            default:
                throw Error("unknown service checkpoint");
        }
        report("PASS cold " + label + " day " + d.day + " cash " + d.cash);
    }
    window.shopReady = () => reopen().catch(error => report("FAIL cold " + error.message));
})();
