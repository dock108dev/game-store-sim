// Loaded only by a diagnostic bundle with its own WKWebsiteDataStore.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const phase = 'recovery-phase';
    const read = () => JSON.parse(localStorage.getItem(key));
    const check = (ok, reason) => { if (!ok) throw new Error(reason); };
    const tick = () => new Promise(resolve => requestAnimationFrame(resolve));
    const wait = async (test, timeout = 20000) => {
        const start = performance.now();
        while (!test(read())) {
            check(performance.now() - start < timeout, 'timeout ' + test);
            await tick();
        }
    };
    const press = () => {
        canvas.focus();
        for (const type of ['keydown', 'keyup'])
            canvas.dispatchEvent(new KeyboardEvent(type, {key:'e', code:'KeyE', bubbles:true}));
    };
    const unpaid = () => {
        const d = read();
        check(d.cash === 7500 && !d.sold && !d.receipts.length &&
            d.customers['day1-00'].scanned === 1 && d.items['1'].location === 'customer',
            'unpaid copy changed');
    };
    const paid = () => {
        const d = read();
        check(d.cash === 9500 && d.sold === 1 && d.receipts.length === 1 &&
            d.receipts[0].lines[0].id === '1' && !d.items['1'], 'payment count or identity');
    };

    // Register at document start, after the native guard and before the
    // Web shell stops propagation in its window capture listener. A listener
    // on the canvas never receives the loss. Ignore unrelated losses.
    let heldPoint;
    window.addEventListener('webglcontextlost', event => {
        if (!heldPoint || event.target !== canvas) return;
        const point = heldPoint;
        heldPoint = null;
        canvas.dispatchEvent(new MouseEvent('mouseup', point));
        press();
        unpaid();
        check(window.replayDisplayLost, 'input still enabled');
        localStorage.setItem(phase, 'interrupted');
        report('HELD display lost unpaid');
    }, true);

    async function visible() {
        for (let i = 0; i < 5; ++i) await tick();
        await wait(() => !window.replayHoldInput && !document.hidden);
        check(!window.replayDisplayLost && !canvas.getContext('webgl2').isContextLost(), 'display unavailable');
    }

    function morning() {
        const d = read();
        check(d.day === 2 && d.phase === 'prep' && d.cash === 9500 && d.carried === '2' &&
              Object.keys(d.items).length === 5 && !d.items['1'] && d.items['2'].product === 'tide',
              'wrong Day 2 shop');
    }

    async function exercise() {
        await wait(() => window.rjOwner && !window.replayHoldInput && !document.hidden);
        if (localStorage.getItem(phase) === 'morning') {
            morning();
            return report('PASS Day 2 cold $95, Tidebound #2');
        }
        if (localStorage.getItem(phase) === 'paid') {
            paid();
            await wait(d => Object.values(d.customers).every(c => ['gone','cancelled'].includes(c.state)), 90000);
            await visible();
            press();
            await wait(d => d.phase === 'report');
            await visible();
            const r = canvas.getBoundingClientRect();
            check(r.height > r.width, 'expected portrait');
            // The Day 1 report places Start day 2 just above Details.
            for (const type of ['mousedown','mouseup']) {
                canvas.dispatchEvent(new MouseEvent(type, {clientX: r.left + r.width / 2,
                    clientY: r.top + r.height / 2 + 87 * r.width / 390, button: 0,
                    buttons: type === 'mousedown' ? 1 : 0, bubbles: true, cancelable: true}));
            }
            await wait(d => d.day === 2);
            await visible();
            press();
            await wait(d => d.carried === '2');
            morning();
            localStorage.setItem(phase, 'morning');
            return report('PASS payment retained, till counted and Tidebound picked up');
        }
        if (!localStorage.getItem(phase)) {
            press();
            await wait(d => d.customers['day1-00'].scanned === 1);
            unpaid();
            for (let n = 0; n < 6; ++n) await tick();
            const point = {clientX: innerWidth / 2 + 75, clientY: innerHeight - 40, bubbles:true};
            canvas.dispatchEvent(new MouseEvent('mousedown', {...point, buttons:1}));
            await tick();
            unpaid();
            const lose = canvas.getContext('webgl2').getExtension('WEBGL_lose_context');
            check(lose, 'missing loss extension');
            heldPoint = point;
            lose.loseContext();
            return;
        }
        unpaid();
        press();
        await wait(d => d.sold === 1);
        paid();
        localStorage.setItem(phase, 'paid');
        report('PASS recovered charge');
    }

    try {
        if (!localStorage.getItem(phase)) {
            check(!read(), 'unexpected shop');
            localStorage.setItem(key, __QUEUE__);
        }
        window.shopReady = () => exercise().catch(error => report('FAIL ' + error.message));
    } catch (error) { report('FAIL ' + error.message); }
})();
