// Disposable Simulator identity only. The backup is the shop's own scanned
// checkout. Keep both originals intact until the visible recovery is accepted.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const backup = __QUEUE__;
    const broken = '{"truncated":';
    const saved = () => JSON.parse(localStorage.getItem(key));
    const check = (ok, reason) => { if (!ok) throw Error(reason); };
    const frame = () => new Promise(resolve => requestAnimationFrame(resolve));
    const fail = error => report('FAIL storage ' + error.message);
    const originalRead = Storage.prototype.getItem;
    let denied = 0;

    async function keys(...sequence) {
        for (const key of sequence) {
            check(!window.replayHoldInput && !window.replayDisplayLost && !document.hidden, 'display unavailable');
            canvas.focus();
            for (const type of ['keydown', 'keyup'])
                canvas.dispatchEvent(new KeyboardEvent(type, {key, code: key === 'e' ? 'KeyE' : key, bubbles: true}));
            await frame();
        }
        for (let i = 0; i < 5; ++i) await frame();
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
        check(localStorage.getItem(key + '.damaged') === broken && saved().cash === 7500 &&
              saved().customers['day1-00'].scanned === 1, 'lost original or unpaid charge');
        report('STORAGE denied reads, preserved damaged copy, recovered scan');
        // Fill only this empty test app's store up to its actual quota.
        let fill = '';
        for (let n = 1 << 22; n; n >>= 1) {
            const value = fill + 'x'.repeat(n);
            try { localStorage.setItem('pressure', value); fill = value; }
            catch (error) { if (error.name !== 'QuotaExceededError') throw error; }
        }
        const write = Storage.prototype.setItem;
        let rejected;
        Storage.prototype.setItem = function (name, value) {
            try { return write.call(this, name, value); }
            catch (error) {
                if (name === key && error.name === 'QuotaExceededError') rejected = JSON.parse(value);
                throw error;
            }
        };
        try {
            await keys('e');
            check(rejected?.cash === 9500 && saved().cash === 7500 && !saved().receipts.length, 'expected unpaid disk after quota error');
            await keys('Escape');
        } finally {
            Storage.prototype.setItem = write;
            localStorage.removeItem('pressure');
        }
        await keys('Tab', 'Tab', 'Enter');
        const d = saved();
        check(d.cash === 9500 && d.sold === 1 && d.receipts.length === 1 &&
              d.receipts[0].lines[0].id === '1' && !d.items['1'], 'retry changed payment');
        report('PASS storage one $20 receipt after quota retry');
    }

    try {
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
