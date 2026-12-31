// Test-only keyboard controls. Keep the native guards and the game’s
// interrupted-press handling active across all recovery and refund trials.
window.checkout = (() => {
    const frame = () => new Promise(resolve => requestAnimationFrame(resolve));
    const check = (ok, reason) => { if (!ok) throw Error(reason); };

    async function until(test, reason) {
        const deadline = performance.now() + 30000;
        while (!test()) {
            check(performance.now() < deadline, reason);
            await frame();
        }
    }

    async function keys(...sequence) {
        for (const key of sequence) {
            await until(() => !window.replayHoldInput && !document.hidden, 'display held');
            check(!window.replayDisplayLost && !canvas.getContext('webgl2').isContextLost(), 'display lost');
            canvas.focus();
            for (const type of ['keydown', 'keyup'])
                canvas.dispatchEvent(new KeyboardEvent(type, {key, code: key === 'e' ? 'KeyE' : key, bubbles: true}));
            await frame();
        }
        for (let i = 0; i < 5; ++i) await frame();
    }

    async function arrive() {
        // A recovered shop walks to the register. A watchdog hold can cancel
        // a sale in transit. Allow two seconds for that walk, counting at
        // most 125 ms per rendered frame (below Godot's 8/60 s delta cap).
        // Arrival is only a precondition. Every action still needs a write.
        let visible = 0, last = performance.now();
        await until(() => {
            const now = performance.now();
            if (!window.replayHoldInput && !document.hidden) visible += Math.min(now - last, 125);
            last = now;
            return visible >= 2000;
        }, 'interrupted walk to register');
    }
    return {check, frame, keys, until, arrive};
})();
