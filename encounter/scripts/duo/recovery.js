// Loaded only by a diagnostic bundle with its own WKWebsiteDataStore.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const phase = 'recovery-phase';
    const read = () => JSON.parse(localStorage.getItem(key));
    const check = (ok, reason) => { if (!ok) throw new Error(reason); };
    const tick = () => new Promise(resolve => requestAnimationFrame(resolve));
    const wait = async test => {
        const start = performance.now();
        while (!test(read())) {
            check(performance.now() - start < 20000, 'timeout ' + test);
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

    async function exercise() {
        await wait(() => window.rjOwner && !window.replayHoldInput && !document.hidden);
        if (localStorage.getItem(phase) === 'paid') {
            paid();
            return report('PASS payment retained');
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
            canvas.addEventListener('webglcontextlost', () => {
                canvas.dispatchEvent(new MouseEvent('mouseup', point));
                press();
                unpaid();
                check(window.replayDisplayLost, 'input still enabled');
                localStorage.setItem(phase, 'interrupted');
                report('HELD display lost unpaid');
            });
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
