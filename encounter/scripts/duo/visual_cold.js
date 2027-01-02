// Cold launch the ordinary game over the same storage after each diagnostic.
// No setup or fixture injection here. Recheck persisted identities, then act.
(() => {
    const {check, keys, until, arrive} = window.checkout;
    const read = () => JSON.parse(localStorage.getItem("replay-junction.shop-floor.v1"));
    async function complete() {
        await until(() => window.rjOwner && !document.getElementById("status"), "startup");
        check(!window.visual, "expected the playable release");
        const stage = Number(localStorage["rj-visual-stage"]) - 1;
        let d = read();
        if (stage === 0) {
            check(d.cash === 33500 && d.design.window === "zip" && d.design.model === "halo" &&
                d.design.finishes["0"] === "jade" && d.plan["0"].join() === "1,0,1" &&
                d.hold.unit === "7" && d.items["1"].slot === 0 && d.items["1"].price === 1900 &&
                d.settings.sign === "The Wonderful World of Games and Toys", "changed layout or reservation");
            await keys("Escape");
            report("PASS visual ordinary 0 Halo, jade, $335, #7 reserved, #1 $19");
        } else if (stage === 1) {
            check(d.cash === 8300 && !d.items["7"] && d.receipts.length === 1 &&
                d.receipts[0].name === "Blair" && d.receipts[0].total === 800 &&
                d.receipts[0].lines[0].id === "7" && d.receipts[0].lines[0].condition === "worn",
                "lost worn copy receipt");
            await keys("Escape");
            report("PASS visual ordinary 1 Blair #7 $8");
        } else if (stage === 2) {
            check(d.day === 63 && d.settings.sign === "Pixel Plaza" && d.cash === 39060 && d.items["124"].slot === 10 &&
                d.upgrades.join() === "rack,signs,expand,remodel" && d.lease_day === 70,
                "lost lease, occupancy or rent date");
            await keys("Escape");
            report("PASS visual ordinary 2 Day 63, $390.60, #124 in 10");
        } else {
            check(stage === 3, "unknown launch");
            await arrive();
            d = read();
            check(d.day === 1 && d.design.window === "zip" && d.settings.sign === "Replay Junction" &&
                d.upgrades.includes("expand") && d.upgrades.includes("remodel") &&
                d.cash === 237400 && d.queue.length === 3 && !d.receipts.length &&
                Object.keys(d.items).length === 32 && d.customers[d.queue[0]].basket.join() === "1",
                "changed storefront, queue, stock or money");
            await keys("e");
            await until(() => read().customers[d.queue[0]].scanned === 1, "Alex scan");
            check(read().cash === d.cash && !read().receipts.length, "unpaid");
            await keys("e");
            await until(() => read().receipts.length === 1, "Alex charge");
            const paid = read();
            check(paid.cash === 239400 && !paid.items["1"] && Object.keys(paid.items).length === 31 &&
                paid.receipts[0].lines[0].id === "1" && paid.receipts[0].name === "Alex" &&
                paid.receipts[0].total === 2000, "wrong transaction");
            report("PASS visual ordinary 3 Alex #1 $20, 31 left");
        }
    }
    window.shopReady = () => complete().catch(error => report("FAIL visual ordinary " + error.message));
})();
