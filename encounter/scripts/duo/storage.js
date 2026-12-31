// Disposable Simulator identity only. Keep the truncated primary and the
// shop's own scanned backup intact until the visible recovery is accepted.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const phase = 'rj-storage-trial';
    const backup = __QUEUE__;
    const broken = '{"truncated":';
    const saved = () => JSON.parse(localStorage.getItem(key));
    const {check, frame, keys, until, arrive} = window.checkout;
    const fail = error => report('FAIL storage ' + error.message);
    const originalRead = Storage.prototype.getItem;
    let denied = 0;

    function reconcile(sold) {
        const d = saved();
        check(localStorage.getItem(key + '.damaged') === broken, 'missing damaged original');
        check(d.day === 1 && d.seed === 174288 && d.cash === [7500, 9500, 12100][sold] &&
              d.sold === sold && d.receipts.length === sold, 'wrong ledger');
        const start = JSON.parse(backup);
        for (const [id, item] of Object.entries(start.items)) {
            if (Number(id) > sold) {
                check(JSON.stringify(item) === JSON.stringify(d.items[id]), 'changed inventory');
                continue;
            }
            const receipt = d.receipts[Number(id) - 1];
            const line = receipt.lines[0];
            check(!d.items[id] && receipt.id === start.queue[Number(id) - 1] &&
                  receipt.total === item.price && receipt.lines.length === 1 && line.id === id &&
                  line.product === item.product && line.price === item.price && line.cost === item.cost,
                  'wrong payment');
        }
        report('STORAGE cash=' + d.cash + ' receipts=' + d.receipts.length);
    }

    async function exercise() {
        check(denied > 0, 'missing blocked read');
        await keys('e');
        Storage.prototype.getItem = originalRead;
        check(localStorage.getItem(key) === broken && localStorage.getItem(key + '.bak') === backup,
              'wrote through denied reads');
        await keys('Tab', 'Enter');
        await keys('Tab', 'Tab', 'Enter');
        check(localStorage.getItem(key) === broken, 'recovered without confirmation');
        await keys('Tab', 'Tab', 'Enter');
        reconcile(0);
        report('STORAGE denied reads, preserved damaged copy, recovered scan');

        await arrive();
        const pressure = observePressure(key, detail => report('STORAGE ' + JSON.stringify(detail)));
        try {
            await keys('e');
            // Wait for the transaction itself. Always print the final
            // diagnostics, including when no payment reached setItem.
            const deadline = performance.now() + 15000;
            while (!pressure.attempted() && performance.now() < deadline) await frame();
            pressure.verify();
            await keys('Escape');
        } finally {
            pressure.release();
        }
        await keys('Tab', 'Tab');
        reconcile(0);
        await keys('Enter');
        await until(() => saved().sold === 1, 'retry did not save');
        reconcile(1);
        localStorage.setItem(phase, '1');
        report('PASS storage one $20 receipt after quota retry');
    }

    async function reopen(trial) {
        check([1, 2, 3].includes(trial), 'unexpected trial');
        reconcile(trial === 3 ? 2 : 1);
        if (trial === 2) {
            await arrive();
            await until(() => saved().customers['day1-01'].settled, 'next customer');
            await keys('e');
            await until(() => saved().customers['day1-01'].scanned === 1, 'next scan');
            reconcile(1);
            await keys('e');
            await until(() => saved().sold === 2, 'next payment');
            reconcile(2);
        }
        localStorage.setItem(phase, String(trial + 1));
        report('PASS storage reopen ' + trial);
    }

    try {
        const trial = Number(localStorage.getItem(phase));
        if (trial) {
            window.shopReady = () => reopen(trial).catch(fail);
            return;
        }
        check(localStorage.length === 0, 'expected a fresh profile');
        localStorage.setItem(key, broken);
        localStorage.setItem(key + '.bak', backup);
        Storage.prototype.getItem = function (name) {
            if (name.startsWith(key)) {
                denied++;
                throw new DOMException('Blocked', 'SecurityError');
            }
            return originalRead.call(this, name);
        };
        window.shopReady = () => exercise().catch(fail);
    } catch (error) { fail(error); }
})();
