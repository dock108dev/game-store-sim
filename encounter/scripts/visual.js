// Injected only into disposable visual diagnostic exports.
(() => {
    const marker = "rj-visual-stage";
    const stage = localStorage[marker] ? Number(localStorage[marker]) : (localStorage.length ? -1 : 0);
    const approaches = [];
    let walk, start, previous, samples, worstAt;
    function sample(now) {
        if (!walk) return;
        if (previous) {
            samples.push(now - previous);
            if (now - previous > samples[worstAt]) worstAt = samples.length - 1;
        }
        previous = now;
        requestAnimationFrame(sample);
    }
    window.visual = {
        stage, seed: __SEED__,
        capture(name) {
            window.replayCaptureDone = "";
            if (window.report) window.report("visual " + name);
            else this.pending = name;
        },
        start(side) {
            walk = side;
            previous = 0;
            worstAt = 0;
            samples = [];
            start = Date.now();
            requestAnimationFrame(sample);
        },
        end() {
            const sorted = [...samples].sort((a,b) => a-b);
            const n = sorted.length;
            if (n < 20 || document.hidden || window.replayDisplayLost) throw Error("Invalid walk");
            const canvas = document.getElementById("canvas");
            console.log("RJ WALK " + JSON.stringify({
                side: walk, wall_ms: start, duration_ms: Date.now() - start,
                input: "thumbstick and Till button", orientation: innerWidth < innerHeight ? "portrait" : "landscape",
                css: [innerWidth,innerHeight], drawable: [canvas.width,canvas.height],
                n, median_ms: sorted[Math.floor(n/2)], p95_ms: sorted[Math.ceil(n*0.95)-1],
                max_ms: sorted[n-1], worst_at_ms: samples.slice(0,worstAt+1).reduce((a,b)=>a+b,0),
                within_33ms: sorted.filter(x => x <= 33.3).length/n
            }));
            approaches.push(walk);
            walk = "";
        },
        finish(id) {
            if (id !== stage || walk || document.hidden || window.replayDisplayLost ||
                (id === 3 && approaches.join() !== "left,right")) {
                console.log("RJ FAIL incomplete visual trial");
                return;
            }
            localStorage[marker] = stage + 1;
            console.log("RJ PASS visual " + id);
            this.done = true;
        }
    };
    window.addEventListener("webglcontextlost", () => console.log("RJ FAIL visual context lost"), true);
    GODOT_CONFIG.onPrintError = (...args) => {
        const message = args.join(" ");
        if (message.includes("ERROR:")) console.log("RJ FAIL visual engine");
        console.error(...args);
    };
})();
