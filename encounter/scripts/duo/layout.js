// Diagnostic-only rotation through UIWindowScene, followed by app switching.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const read = () => JSON.parse(localStorage.getItem(key));
    const frame = () => new Promise(resolve => requestAnimationFrame(resolve));
    const waitFor = async predicate => {
        const deadline = performance.now() + 25000;
        while (!predicate()) {
            if (performance.now() > deadline) throw new Error('timeout ' + predicate);
            await frame();
        }
        for (let i=0; i<5; ++i) await frame();
    };
    const unpaid = () => {
        const d = read();
        if (d.cash !== 7500 || d.receipts.length || d.customers['day1-00'].scanned !== 1)
            throw new Error('unpaid basket changed');
        report(JSON.stringify({css:[innerWidth,innerHeight], drawable:[canvas.width,canvas.height],
                              scale:devicePixelRatio, hidden:document.hidden, cash:d.cash}));
    };
    const fail = error => report('FAIL ' + error.message);
    async function rotate() {
        canvas.focus();
        for (const type of ['keydown','keyup'])
            canvas.dispatchEvent(new KeyboardEvent(type, {key:'e',code:'KeyE',bubbles:true}));
        await waitFor(() => read().customers['day1-00'].scanned === 1);
        unpaid();
        for (const target of ['landscape','portrait']) {
            const down = {clientX:innerWidth/2+75,clientY:innerHeight-40,bubbles:true};
            canvas.dispatchEvent(new MouseEvent('mousedown', {...down,buttons:1}));
            await frame();
            report(target);
            const wide = target === 'landscape';
            await waitFor(() => !window.replayHoldInput && (innerWidth>innerHeight)===wide &&
                           (canvas.width>canvas.height)===wide);
            canvas.dispatchEvent(new MouseEvent('mouseup', down));
            await frame();
            unpaid();
        }
        let hidden = false;
        document.addEventListener('visibilitychange', () => {
            if (document.hidden) hidden = true;
            else if (hidden) waitFor(() => !window.replayHoldInput).then(() => {
                unpaid();
                report('PASS resume unpaid');
            }).catch(fail);
        });
        report('PASS rotations');
    }
    if (read()) return report('FAIL expected isolated layout profile');
    localStorage.setItem(key, __QUEUE__);
    window.shopReady = () => rotate().catch(fail);
})();
