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
    function interact() {
        canvas.focus();
        for (const type of ['keydown','keyup'])
            canvas.dispatchEvent(new KeyboardEvent(type, {key:'e',code:'KeyE',bubbles:true}));
    }
    async function rotate() {
        interact();
        await waitFor(() => read().customers['day1-00'].scanned === 1);
        unpaid();
        let holds = 0;
        document.addEventListener('replaydisplaychange', () => {
            if (window.replayHoldInput) ++holds;
        });
        for (const target of ['landscape','portrait']) {
            const prior = holds;
            const down = {clientX:innerWidth/2+75,clientY:innerHeight-40,bubbles:true};
            canvas.dispatchEvent(new MouseEvent('mousedown', {...down,buttons:1}));
            await frame();
            report(target);
            const wide = target === 'landscape';
            await waitFor(() => holds > prior && !window.replayHoldInput && (innerWidth>innerHeight)===wide &&
                           (canvas.width>canvas.height)===wide);
            canvas.dispatchEvent(new MouseEvent('mouseup', down));
            await frame();
            unpaid();
            window.replayCaptureDone = null;
            report('layout ' + target);
            await waitFor(() => window.replayCaptureDone === target && !window.replayHoldInput);
            unpaid();
            report('rotation confirmed ' + target + ' holds=' + holds);
        }
        const mixer = outputs[0];
        await waitFor(() => mixer && mixer.state === 'running' && mixer.currentTime > 0);
        let hidden = false;
        document.addEventListener('visibilitychange', () => {
            if (document.hidden) {
                hidden = true;
                report('background audio ' + JSON.stringify([mixer.state, mixer.currentTime]));
            } else if (hidden) {
                hidden = false;
                const before = mixer.currentTime;
                waitFor(() => !window.replayHoldInput && mixer.state === 'running' && mixer.currentTime > before)
                    .then(async () => {
                        unpaid();
                        if (outputs.length !== 1 || outputs[0] !== mixer) throw new Error('mixer replaced');
                        report('PASS resume unpaid, audio ' + before + ' -> ' + mixer.currentTime);
                        interact();
                        await waitFor(() => read().sold === 1);
                        const paid = read();
                        if (paid.cash !== 9500 || paid.receipts.length !== 1 ||
                            paid.receipts[0].lines[0].id !== '1' || paid.items['1'])
                            throw new Error('wrong charge after foreground');
                        report('PASS resumed charge $95, one receipt');
                        await waitFor(() => read().customers['day1-01'].settled);
                        interact();
                        await waitFor(() => read().customers['day1-01'].scanned === 1);
                        if (read().cash !== 9500 || read().receipts.length !== 1)
                            throw new Error('scan charged the next buyer');
                        interact();
                        await waitFor(() => read().sold === 2);
                        const next = read();
                        if (next.cash !== 12100 || next.receipts.length !== 2 ||
                            next.receipts[1].lines[0].id !== '2' || next.items['2'])
                            throw new Error('wrong second sale after foreground');
                        report('PASS resumed second sale $121');
                    }).catch(fail);
            }
        });
        report('PASS rotations');
    }
    if (read()) return report('FAIL expected isolated layout profile');
    localStorage.setItem(key, __QUEUE__);
    window.shopReady = () => rotate().catch(fail);
})();
