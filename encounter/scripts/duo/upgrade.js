// Test-only document-start script for a fresh Simulator identity. A separate
// application launch must reach the native visibility check for each result.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const marker = 'rj-upgrade-trial';
    const fixture = __QUEUE__;
    const initial = JSON.parse(fixture);
    const read = () => JSON.parse(localStorage.getItem(key));
    const fail = error => console.log('RJ FAIL ' + error.message);
    const check = (ok, text) => { if (!ok) throw new Error(text); };

    function reconcile(sold, scanned) {
        const d = read();
        check(d.settings.mute === true, 'Saved mute lost');
        check(d.day === 1 && d.seed === initial.seed, 'Wrong shop');
        check(d.cash === [7500, 9500, 12100][sold], 'Wrong till');
        check(d.sold === sold && d.receipts.length === sold, 'Receipt count changed');
        check(Object.keys(d.items).length === 6 - sold, 'Unit count changed');
        for (const [id, unit] of Object.entries(initial.items)) {
            if (Number(id) > sold) {
                check(JSON.stringify(unit) === JSON.stringify(d.items[id]), 'Inventory changed: ' + id);
                continue;
            }
            const receipt = d.receipts[Number(id) - 1];
            const line = receipt.lines[0];
            check(!d.items[id] && receipt.lines.length === 1 && line.id === id &&
                receipt.id === initial.queue[Number(id) - 1] && line.product === unit.product &&
                line.price === unit.price && line.cost === unit.cost &&
                receipt.total === unit.price, 'Wrong receipt: ' + id);
        }
        const front = initial.queue[sold];
        check(d.queue[0] === front && d.customers[front].scanned === scanned, 'Unexpected scan state');
    }

    async function waitUntil(predicate) {
        const deadline = performance.now() + 30000;
        while (!predicate(read())) {
            check(performance.now() < deadline, 'Timed out waiting for shop action');
            await new Promise(resolve => requestAnimationFrame(resolve));
        }
    }

    async function press() {
        await waitUntil(() => !window.replayHoldInput && !document.hidden);
        const canvas = document.getElementById('canvas');
        const gl = canvas.getContext('webgl2');
        check(gl && !gl.isContextLost() && !document.hidden && !window.replayDisplayLost, 'Display lost');
        canvas.focus();
        for (const type of ['keydown', 'keyup']) {
            canvas.dispatchEvent(new KeyboardEvent(type, {key: 'e', code: 'KeyE', bubbles: true}));
        }
    }

    async function verify(trial) {
        await waitUntil(() => window.rjOwner && !document.getElementById('status'));
        if (trial === 1) {
            reconcile(0, 0);
            await press();
            await waitUntil(d => d.customers['day1-00'].scanned === 1);
        }
        if (trial <= 3) reconcile(0, 1);
        if (trial === 3) {
            await press();
            await waitUntil(d => d.sold === 1);
        }
        if (trial >= 3 && trial <= 5) reconcile(1, 0);
        if (trial === 5) {
            await waitUntil(d => d.customers['day1-01'].settled);
            await press();
            await waitUntil(d => d.customers['day1-01'].scanned === 1);
            reconcile(1, 1);
            await press();
            await waitUntil(d => d.sold === 2);
        }
        if (trial >= 5) reconcile(2, 0);
        const d = read();
        localStorage.setItem(marker, String(trial));
        console.log('RJ PASS ' + trial + ' cash=' + d.cash + ' sold=' + d.sold + ' mute=' + d.settings.mute);
    }

    try {
        const trial = Number(localStorage.getItem(marker)) + 1;
        check(Number.isInteger(trial) && trial >= 1 && trial <= 6, 'Expected a disposable upgrade profile');
        if (trial === 1) {
            check(!Object.keys(localStorage).some(k => k.startsWith(key)), 'Refusing existing business');
            localStorage.setItem(key, fixture);
        }
        let started = false;
        window.shopReady = () => {
            if (started) return;
            started = true;
            verify(trial).catch(fail);
        };
    } catch (error) {
        fail(error);
    }
})();
