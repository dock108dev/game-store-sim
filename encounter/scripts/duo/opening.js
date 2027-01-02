// Shared release-export input. No writes to storage, including at process boundaries.
window.shopReady = async () => {
    const key = 'replay-junction.shop-floor.v1';
    const read = () => JSON.parse(localStorage.getItem(key));
    const frame = () => new Promise(resolve => requestAnimationFrame(resolve));
    const check = (ok, why) => { if (!ok) throw Error(why); };
    const surface = document.querySelector('canvas');
    const active = () => {
        check(!window.replayDisplayLost && !document.hidden && !surface.getContext('webgl2').isContextLost(), 'lost display');
    };
    async function wait(predicate, label) {
        const deadline = performance.now() + 45000;
        while (!predicate(read()) || window.replayHoldInput) {
            active();
            check(performance.now() < deadline, label);
            await frame();
        }
        for (let i = 0; i < 5; ++i) await frame();
        active();
        report('opening ' + label + ' ms=' + Math.round(performance.now()));
    }
    async function tap(x, offset, predicate, label) {
        const rect = surface.getBoundingClientRect();
        const y = rect.height - offset;
        const start = performance.now();
        {
            surface.focus();
            for (const type of ['mousedown', 'mouseup'])
                surface.dispatchEvent(new MouseEvent(type, {clientX:x, clientY:y, bubbles:true,
                    button:0, buttons:type === 'mousedown' ? 1 : 0, cancelable:true}));
        }
        const end = start + 45000;
        while (!predicate(read())) {
            check(performance.now() < end, label);
            await frame();
        }
        await frame();
        report(label + ' input to checkpoint + RAF ms=' + Math.round(performance.now()-start));
        await wait(predicate, label);
    }
    try {
        await wait(d => d && window.rjOwner && !document.getElementById('status'), 'ready');
        const d = read();
        check(!window.replayWeek && d.day === 1 && innerWidth === 402 && innerHeight === 778, 'wrong launch');
        const ids = state => Object.keys(state.items).sort().join(',');
        if (d.phase === 'prep' && d.items['1'].location === 'box') {
            check(d.cash === 7500 && ids(d) === '1,2,3,4,5,6' && !d.receipts.length, 'starter business');
            await tap(200,38, s => Object.values(s.items).every(i => i.location === 'backroom'), 'receive');
            await tap(84,38, s => s.carried === '1' && s.items['1'].price === 2000, 'pick');
            await tap(364,90, s => s.items['1'].price === 2100, 'raise');
            await tap(273,90, s => s.items['1'].price === 2000, 'reduce');
            await tap(300,38, s => s.items['1'].location === 'shelf' && !s.carried, 'place');
            report('PASS stocked');
        } else if (d.phase === 'prep') {
            const unit = d.items['1'];
            check(d.cash === 7500 && unit.product === 'curb' && unit.price === 2000 &&
                  unit.location === 'shelf' && unit.slot === 0 && ids(d) === '1,2,3,4,5,6', 'cold shelf');
            await tap(310,38, s => s.phase === 'open', 'open');
            await wait(s => s.customers['day1-00']?.settled && s.queue[0] === 'day1-00', 'Alex');
            await tap(86,38, s => s.customers['day1-00'].scanned === 1, 'scan');
            const pending = read();
            check(pending.cash === 7500 && !pending.receipts.length && pending.items['1'].location === 'customer', 'unpaid scan');
            await tap(200,38, s => s.sold === 1, 'charge');
            report('PASS charged');
        } else {
            const r = d.receipts[0];
            check(d.sold === 1 && d.cash === 9500 && ids(d) === '2,3,4,5,6' &&
                  d.receipts.length === 1 && r.name === 'Alex' && r.total === 2000 &&
                  r.lines.length === 1 && r.lines[0].id === '1' && r.lines[0].product === 'curb' &&
                  r.lines[0].price === 2000 && r.cost === 800, 'cold receipt or inventory');
            report('PASS reconciled Alex #1 $95');
        }
    } catch (error) { report('FAIL ' + error.message); }
};
