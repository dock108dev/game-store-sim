// Only injected into a disposable browser or Simulator shop after recovering
// Alex's unpaid scan. Observe the real storage implementation, never replace it.
window.observePressure = (key, log) => {
    const prefix = 'rj-pressure-';
    const check = (ok, reason) => { if (!ok) throw new Error(reason); };
    const summary = value => {
        const d = JSON.parse(value);
        return {cash: d.cash, receipts: d.receipts.length, total: d.receipts[0]?.total ?? 0,
                scanned: d.customers['day1-00']?.scanned, sold: d.sold};
    };
    const durable = () => summary(localStorage.getItem(key));
    const start = performance.now();
    const elapsed = () => Math.round(performance.now() - start);
    const original = localStorage.getItem(key);
    const backup = localStorage.getItem(key + '.bak');
    const before = durable();
    let rotated = false;
    const write = Storage.prototype.setItem;
    let count = 0, chars = 0, refused = 0, presses = 0, holds = 0, attempts = 0;
    let pending;
    const input = event => {
        if (event.code === 'KeyE') log({ms: elapsed(), presses: ++presses});
    };
    const display = () => {
        if (window.replayHoldInput) ++holds;
        log({ms: elapsed(), held: !!window.replayHoldInput, holds, lost: !!window.replayDisplayLost});
    };
    const release = () => {
        Storage.prototype.setItem = write;
        document.removeEventListener('keydown', input, {capture: true});
        document.removeEventListener('replaydisplaychange', display);
        while (count) localStorage.removeItem(prefix + --count);
    };
    check(!Object.keys(localStorage).some(k => k.startsWith(prefix)), 'existing pressure keys');
    check(before.cash === 7500 && before.scanned === 1 && !before.receipts, 'expected unpaid scan');
    try {
        // Fill in bounded blocks, then extend the last successful value down
        // to one character. Different engines account for strings differently.
        for (let n = 1 << 18; n; n >>= 1) {
            while (true) {
                check(chars < 32 * 1024 * 1024, 'no quota at pressure safety limit');
                const append = n < (1 << 18) && count;
                const name = prefix + (append ? count - 1 : count);
                const value = (append ? localStorage.getItem(name) : '') + 'x'.repeat(n);
                try {
                    localStorage.setItem(name, value);
                    if (!append) ++count;
                    chars += n;
                } catch (error) {
                    if (error.name !== 'QuotaExceededError') throw error;
                    ++refused;
                    break;
                }
            }
        }
        log({ms: elapsed(), before, chars, refused, finalGrowth: 1, error: 'QuotaExceededError'});
        check(count && refused, 'no measurable storage pressure');
        // Store rotates the previous primary before writing the payment.
        // A later walk checkpoint can be longer than the existing backup.
        // Give only that increase back from our filler. Neither shop key
        // is modified here, and the paid primary must still hit real quota.
        check(backup !== null, 'missing recovered backup');
        const reserve = Math.max(0, original.length - backup.length);
        if (reserve) {
            const filler = localStorage.getItem(prefix + '0');
            check(filler.length > reserve, 'backup growth exceeds first filler');
            localStorage.setItem(prefix + '0', filler.slice(0, -reserve));
        }
        log({ms: elapsed(), primaryChars: original.length, backupChars: backup.length, reserve});
        document.addEventListener('keydown', input, {capture: true});
        document.addEventListener('replaydisplaychange', display);
        Storage.prototype.setItem = function (name, value) {
            if (this !== localStorage || !name.startsWith(key)) return write.call(this, name, value);
            let error = null;
            try { return write.call(this, name, value); }
            catch (e) { error = e.name; throw e; }
            finally {
                const target = name === key ? 'primary' : name.slice(key.length);
                // A malformed value must never replace the storage exception
                // or disclose save contents through a JSON parser message.
                try {
                    const state = summary(value);
                    if (name === key + '.bak' && !error && value === original) rotated = true;
                    if (!pending && name === key && state.receipts) pending = {...state, error, rotated};
                    log({ms: elapsed(), attempt: ++attempts, target, error, chars: value.length, state,
                         durable: durable(), presses, holds});
                } catch (e) {
                    log({ms: elapsed(), target, error, observationError: e.name});
                }
            }
        };
    } catch (error) {
        release();
        throw error;
    }
    return {
        attempted: () => !!pending,
        verify() {
            const disk = durable();
            log({ms: elapsed(), presses, holds, attempts, pending, durable: disk});
            check(presses === 1, 'expected one charge key reaching the document');
            check(attempts, 'no checkpoint write reached storage');
            check(pending, 'no payment reached the primary');
            check(pending.rotated && localStorage.getItem(key + '.bak') === original, 'wrong rotating backup');
            check(pending.error === 'QuotaExceededError', 'payment was not refused for quota');
            check(pending.cash === 9500 && pending.receipts === 1 && pending.total === 2000 &&
                  pending.sold === 1, 'wrong pending payment');
            check(disk.cash === before.cash && !disk.sold && disk.scanned === 1 && !disk.receipts,
                  'durable unpaid sale changed');
        },
        release
    };
};
