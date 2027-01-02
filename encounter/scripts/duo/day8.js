// Two ordinary launches on the disposable week identity only. Finish the
// first sale before restoring the earned report for a separate comparison.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const data = () => JSON.parse(localStorage.getItem(key));
    const snapshot = business => JSON.stringify(business, (_, value) => {
        if (value && typeof value === 'object' && !Array.isArray(value))
            return Object.fromEntries(Object.entries(value).sort(([a], [b]) => a.localeCompare(b)));
        return value;
    });
    const expected = localStorage.getItem('rj-diagnostic-advance');
    const check = (ok, message) => { if (!ok) throw new Error(message); };
    let canvas;
    if (expected) {
        try {
            const earned = JSON.parse(localStorage.getItem('rj-diagnostic-day7'));
            const paid = data();
            check(paid.seed === 174288 && paid.day === 8 && paid.cash === 20500 && paid.sold === 1 &&
                  paid.receipts[0].lines[0].id === '17', 'Expected diagnostic Day 8 sale');
            const report = JSON.parse(earned[key]);
            check(report.seed === 174288 && report.day === 7 && report.rent === 15000 &&
                  report.phase === 'report' && report.cash === 18500, 'Expected paid report');
            for (const suffix of ['.week', '.bak', '']) {
                if (earned[key + suffix]) localStorage.setItem(key + suffix, earned[key + suffix]);
            }
            localStorage.removeItem('rj-diagnostic-advance');
        } catch (error) {
            window.report('FAIL ' + error.message);
            return;
        }
    }
    const frame = () => new Promise(resolve => requestAnimationFrame(resolve));
    async function waitFor(predicate, label) {
        const deadline = performance.now() + 45000;
        while (!predicate(data())) {
            check(performance.now() < deadline, 'Waiting for ' + label);
            await frame();
        }
    }
    async function visible() {
        for (let i = 0; i < 5; ++i) await frame();
        await waitFor(() => !window.replayHoldInput, 'display');
        const gl = canvas.getContext('webgl2');
        check(gl && !gl.isContextLost() && !window.replayDisplayLost && !document.hidden,
              'Missing rendered shop');
        canvas.focus();
    }
    async function press(key = 'e') {
        await visible();
        const code = key === 'e' ? 'KeyE' : key;
        for (const type of ['keydown', 'keyup']) {
            canvas.dispatchEvent(new KeyboardEvent(type, {key, code, bubbles: true}));
        }
    }
    // The portrait HUD is 390 logical units wide. Desk is centered, the
    // catalog starts at the top and the payment row tracks the bottom edge.
    async function tap(x, y) {
        await visible();
        const rect = canvas.getBoundingClientRect();
        const scale = rect.width / 390;
        for (const type of ['mousedown', 'mouseup']) {
            canvas.dispatchEvent(new MouseEvent(type, {
                clientX: rect.left + x * scale, clientY: rect.top + y * scale,
                button: 0, buttons: type === 'mousedown' ? 1 : 0, bubbles: true, cancelable: true
            }));
        }
    }
    async function capture(stage) {
        window.replayCaptureDone = null;
        const motion = () => {
            const c = data().customers['day8-00'];
            report('Ellis ' + stage + ' state=' + c.state + ' settled=' + c.settled);
            if (stage === 'walking') check(['arriving','browsing'].includes(c.state) ||
                (c.state === 'queued' && !c.settled), 'not moving at walking capture');
            else check(c.settled, 'expected Ellis at checkout');
        };
        motion();
        report('Ellis ' + stage);
        await waitFor(() => window.replayCaptureDone === stage, stage + ' snapshot');
        motion();
        check(data().cash === 16100 && !data().receipts.length, 'Unexpected payment during ' + stage);
    }
    async function play() {
        canvas = document.getElementById('canvas');
        await waitFor(() => window.rjOwner && !document.getElementById('status'), 'shop');
        const height = canvas.height * 390 / canvas.width;
        // The folded Duo's safe area exposes 382 × 644. Its centered
        // Desk, full-screen catalog and bottom action rows fit at that size.
        const folded = canvas.width === 382 && canvas.height === 644;
        check(height > 730 || folded, 'Expected compact portrait or folded Duo');
        report('Day 8 drawable ' + canvas.width + 'x' + canvas.height);
        if (expected) {
            check(data().day === 7 && data().phase === 'report', 'Report missing');
            await tap(195, height / 2 + 87);
            await waitFor(d => d.day === 8, 'advance');
            await visible();
            check(snapshot(data()) === expected, 'Changed morning after ordinary advance');
            report('PASS Day 7 advance to Day 8, till $185');
            return;
        }
        const start = data();
        check(!window.replayWeek && start.seed === 174288 && start.day === 8 && start.phase === 'prep' &&
              start.cash === 18500 && start.books.length === 1 && start.books[0].rent === 15000 &&
              start.next_id === 17 && !Object.keys(start.items).length, 'Expected earned morning');
        await press('Escape');
        await tap(275, height / 2 - 157);
        await tap(341, 258);
        await visible();
        check(snapshot(data()) === snapshot(start), 'Review changed the shop before payment');
        await tap(322, height - 31);
        await waitFor(d => d.cash === 16100 && d.items['17']?.product === 'glass', 'Glasswing order');
        await press('Escape');
        await press('Escape');
        await press();
        await waitFor(d => d.items['17'].location === 'backroom', 'delivery');
        await press();
        await waitFor(d => d.carried === '17', 'pickup');
        await tap(286, height - 36);
        await waitFor(d => d.items['17'].location === 'shelf', 'display');
        await tap(289, height - 36);
        await waitFor(d => d.phase === 'open', 'admission');
        await visible();
        await waitFor(d => d.customers['day8-00']?.state === 'arriving', 'Ellis entering');
        await capture('walking');
        await waitFor(d => d.customers['day8-00']?.settled, 'Ellis');
        await visible();
        await capture('waiting');
        await press();
        await waitFor(d => d.customers['day8-00'].scanned === 1, 'scan');
        check(data().cash === 16100 && !data().receipts.length, 'Charged at scan');
        await visible();
        await capture('unpaid');
        report('Day 8 unpaid $44');
        await press();
        await waitFor(d => d.sold === 1, 'payment');
        const d = data();
        const receipt = d.receipts[0];
        check(d.cash === 20500 && d.receipts.length === 1 && receipt.name === 'Ellis' &&
              receipt.lines[0].id === '17' && receipt.total === 4400 && receipt.cost === 2400 &&
              !d.items['17'] && JSON.stringify(d.books) === JSON.stringify(start.books), 'Wrong Day 8 receipt');
        localStorage.setItem('rj-diagnostic-advance', snapshot(start));
        report('PASS Day 8 sale Ellis $44, till $205');
    }
    window.shopReady = () => play().catch(error => report('FAIL ' + error.message));
})();
