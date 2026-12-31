// Every process starts in a fresh ephemeral WebKit store. Exercise the actual
// highlighted control and verify the saved inventory before reporting success.
window.shopReady = async () => {
    const key = 'replay-junction.shop-floor.v1';
    const data = () => JSON.parse(localStorage.getItem(key));
    const wait = () => new Promise(resolve => requestAnimationFrame(resolve));
    const start = performance.now();
    while (!data() && performance.now() - start < 10000) await wait();
    const d = data();
    if (!d || d.cash !== 7500 || d.day !== 1 || d.receipts.length) return report('FAIL opening');
    const initial = outputs[0]?.currentTime;
    const canvas = document.getElementById('canvas');
    const stocked = where => {
        const items = Object.values(data().items);
        return items.length === 6 && items.every(item => item.location === where);
    };
    if (!stocked('box')) return report('FAIL expected sealed delivery');
    canvas.focus();
    for (const type of ['keydown','keyup']) {
        canvas.dispatchEvent(new KeyboardEvent(type, {key:'e',code:'KeyE',bubbles:true}));
    }
    while (!stocked('backroom') && performance.now() - start < 20000) await wait();
    if (!stocked('backroom')) return report('FAIL unable to unpack');
    report('unpacked_ms=' + performance.now());
    while (performance.now() - start < 2000) await wait();
    if (window.replayDisplayLost || window.replayHoldInput || document.hidden) return report('FAIL display lost');
    if (!window.AudioContext) return report(outputs.length ? 'FAIL unexpected mixer' : 'PASS fallback');
    const advancing = () => outputs.length === 1 && outputs[0].state === 'running' && outputs[0].currentTime > initial;
    report('audio check ' + JSON.stringify(outputs.map(c => [c.state, c.currentTime])));
    while (!advancing() && performance.now() - start < 5000) await wait();
    if (!advancing()) return report('FAIL audio did not advance');
    if (window.replayDisplayLost || window.replayHoldInput || document.hidden) return report('FAIL display lost');
    report('audio advanced ' + JSON.stringify([performance.now(), outputs[0].currentTime]));
    report('PASS normal');
};
