// Diagnostic only. Build once with the earned pre-cup.json, then launch the
// same disposable app twice without --fresh-start. Never seed on relaunch.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const marker = 'rj-cup-morning';
    const source = __CUP__;
    const initial = JSON.parse(source);
    const read = () => JSON.parse(localStorage.getItem(key));
    const check = (ok, reason) => { if (!ok) throw Error(reason); };
    const fail = error => window.report('FAIL cup ' + error.message);
    const frame = () => new Promise(resolve => requestAnimationFrame(resolve));
    const frames = async n => { for (let i = 0; i < n; i++) await frame(); };
    let canvas;

    async function waitFor(test, label, seconds = 60) {
        const deadline = performance.now() + seconds * 1000;
        while (!test(read())) {
            check(!window.replayDisplayLost, 'lost display at ' + label);
            check(performance.now() < deadline, 'timeout at ' + label);
            await frame();
        }
    }

    async function visible() {
        await frames(4);
        await waitFor(() => !window.replayHoldInput, 'display');
        const gl = canvas.getContext('webgl2');
        check(gl && !gl.isContextLost() && !window.replayDisplayLost && !document.hidden, 'display unavailable');
        check(gl.getError() === gl.NO_ERROR, 'WebGL error');
        canvas.focus();
    }

    async function interact() {
        await visible();
        for (const type of ['keydown', 'keyup']) {
            canvas.dispatchEvent(new KeyboardEvent(type, {key: 'e', code: 'KeyE', bubbles: true}));
        }
    }

    async function tap(x, y) {
        await visible();
        const rect = canvas.getBoundingClientRect();
        const scale = rect.width / 390;
        check(rect.height / scale > 600, 'expected compact portrait');
        for (const type of ['mousedown', 'mouseup']) {
            canvas.dispatchEvent(new MouseEvent(type, {
                clientX: rect.left + scale * x, clientY: rect.top + scale * y, button: 0,
                buttons: type === 'mousedown' ? 1 : 0, bubbles: true, cancelable: true
            }));
        }
    }

    // The diagnostic host acknowledges only after a nonempty snapshot is
    // written. Keep the live game rendering and reject a stale stage.
    async function capture(stage, label, valid) {
        await visible();
        check(valid(read()), 'wrong state before ' + stage);
        window.replayCaptureDone = null;
        report(label);
        await waitFor(d => {
            check(valid(d), 'state changed during ' + stage);
            return window.replayCaptureDone === stage;
        }, stage + ' snapshot');
        await visible();
        check(valid(read()), 'wrong state after ' + stage);
    }

    async function cup(height) {
        const opening = read();
        check(opening.day === 66 && opening.phase === 'open' && opening.cash === 8520 &&
              opening.event === 'cup' && opening.booked === 12 && !opening.event_done &&
              opening.demo.join(',') === '104,44,193,195', 'expected earned Day 66 pre-cup');
        await interact();
        await waitFor(d => d.phase === 'closing', 'cup start');
        const live = d => d.day === 66 && d.phase === 'closing' && d.event === 'cup' &&
            d.booked === 12 && d.cash === 8520 && !d.event_done;
        await capture('race', 'CUP running', live);
        // Wait for progress *after* the first snapshot, even on a slow host.
        await frames(60);
        await capture('progress', 'CUP progress', live);
        // The right-hand action is Finish, not the optional lap.
        await tap(305, height - 36);
        await waitFor(d => d.event_done, 'Finish');
        const paid = read();
        check(paid.cash === 16920 && paid.attendance === 12 && paid.event_income === 8400 &&
              paid.cups === initial.cups + 1, 'incorrect settlement');
        await interact();
        await waitFor(d => d.phase === 'report', 'count till');
        const closed = read();
        check(closed.cash === 16920 && !closed.demo.length && closed.cups === paid.cups, 'repeated payout');
        for (const id of initial.demo) {
            const returned = {...initial.items[id], location: 'backroom'};
            check(JSON.stringify(closed.items[id]) === JSON.stringify(returned), 'wrong returned unit ' + id);
        }
        await visible();
        // Start day is the row above Details and Weekly books.
        const r = canvas.getBoundingClientRect();
        const center = {clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, bubbles: true};
        canvas.dispatchEvent(new MouseEvent('mousemove', center));
        for (let i = 0; i < 5; ++i) {
            canvas.dispatchEvent(new WheelEvent('wheel', {...center, deltaY: 4000, cancelable: true}));
            await frame();
        }
        report('CUP report, returned ' + initial.demo.join(','));
        await tap(195, height / 2 + 170);
        await waitFor(d => d.day === 67, 'advance');
        await visible();
        const morning = read();
        check(morning.phase === 'prep' && morning.cash === 16920 && morning.cups === paid.cups &&
              !morning.receipts.length, 'wrong morning');
        localStorage.setItem(marker, localStorage.getItem(key));
        report('PASS cup 12 racers, one $84 settlement, Day 67 $169.20');
    }

    async function sale(height, expected) {
        check(localStorage.getItem(key) === expected, 'morning changed on cold launch');
        const morning = read();
        check(morning.day === 67 && morning.phase === 'prep' && morning.cash === 16920 &&
              morning.seed === initial.seed && morning.cups === initial.cups + 1, 'wrong cold shop');
        const boxed = d => Object.values(d.items).some(unit => unit.location === 'box');
        if (boxed(morning)) {
            await interact();
            await waitFor(d => !boxed(d), 'unpack');
        }
        await tap(300, height - 36);
        await waitFor(d => d.phase === 'open', 'open');
        await waitFor(d => d.queue.length && d.customers[d.queue[0]].settled, 'customer', 240);
        const waiting = read();
        const id = waiting.queue[0];
        const buyer = waiting.customers[id];
        check(buyer.name === 'Kit' && buyer.offer === 2700 && buyer.basket.join(',') === '184',
              'unexpected earned buyer');
        await interact();
        await waitFor(d => d.customers[id].scanned === 1, 'scan');
        const unpaid = read();
        check(unpaid.cash === 16920 && !unpaid.receipts.length &&
              unpaid.items['184'].location === 'customer', 'scan moved cash or lost copy');
        await capture('scanned', 'CUP Kit unpaid $27, #184',
            d => d.day === 67 && d.cash === 16920 && !d.receipts.length && d.customers[id].scanned === 1);
        await interact();
        await waitFor(d => d.receipts.length === 1, 'charge');
        await visible();
        const sold = read();
        const receipt = sold.receipts[0];
        const line = receipt.lines[0];
        check(sold.sold === 1 && sold.receipts.length === 1 && sold.cash === 19620 &&
              receipt.id === id && receipt.name === buyer.name && receipt.total === buyer.offer &&
              receipt.lines.length === 1 && line.id === '184' && !sold.items[line.id] &&
              line.cost === waiting.items[line.id].cost && line.product === waiting.items[line.id].product &&
              line.price === buyer.offer, 'wrong payment');
        report('PASS cup sale Kit #184 $27, till $196.20');
    }

    try {
        const expected = localStorage.getItem(marker);
        if (!expected) {
            check(!Object.keys(localStorage).some(k => k.startsWith(key)), 'refusing existing business');
            localStorage.setItem(key, source);
        }
        let started = false;
        window.shopReady = async () => {
            if (started) return;
            started = true;
            try {
                canvas = document.getElementById('canvas');
                await waitFor(() => window.rjOwner && !document.getElementById('status'), 'opening');
                await visible();
                const height = canvas.height * 390 / canvas.width;
                check(!window.replayWeek && height > 600, 'expected portrait ordinary game');
                if (expected) await sale(height, expected);
                else await cup(height);
            } catch (error) { fail(error); }
        };
    } catch (error) { fail(error); }
})();
