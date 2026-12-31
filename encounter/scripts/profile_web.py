#!/usr/bin/env python3
"""Make a standalone diagnostic Web export. Use a fresh origin for every run."""
import argparse
import json
from pathlib import Path

from export_diagnostic import export_diagnostic


# Test-only observer. Keep the first interruption even when it clears between
# two Godot frames. Never focus a hidden, interrupted or covered canvas.
OBSERVER = """
(() => {
    const events = [];
    const probe = window.profileProbe = {
        active: false, fault: "", events,
        snapshot() {
            const canvas = document.getElementById("canvas");
            const gl = canvas?.getContext("webgl2");
            return JSON.stringify({
                ms: performance.now(), css: [innerWidth, innerHeight], density: devicePixelRatio,
                drawable: [gl?.drawingBufferWidth, gl?.drawingBufferHeight],
                lost: !gl || gl.isContextLost() || !!window.replayDisplayLost,
                held: !!window.replayHoldInput, hidden: document.hidden,
                ready: !window.replaySimulator || !!window.replayWeekReady,
                focus: document.hasFocus(), keyWindow: window.replayKeyWindow, canvasFocus: document.activeElement === canvas,
                events, glCalls: probe.calls
            });
        },
        ready() {
            const canvas = document.getElementById("canvas");
            if (!canvas || document.hidden || window.replayDisplayLost || window.replayHoldInput ||
                (window.replaySimulator && !window.replayWeekReady)) return false;
            if (document.activeElement !== canvas) canvas.focus();
            // A foreground WKWebView can have an active canvas while
            // document.hasFocus() remains false. Require the visible native
            // key window there. Godot must independently report focus.
            const foreground = window.replaySimulator ? window.replayKeyWindow : document.hasFocus();
            return !!foreground && document.activeElement === canvas;
        }
    };
    function record(e) {
        const kind = e.type === "replaydisplaychange" ?
            (window.replayDisplayLost ? "display lost" : window.replayHoldInput ? "display held" : "display restored") :
            e.type;
        events.push([performance.now(), kind]);
        if (events.length > 8) events.shift();
        if (probe.active && !probe.fault) {
            probe.fault = kind;
            console.log("PROFILE INTERRUPTION " + probe.snapshot());
        }
    }
    for (const type of ["visibilitychange", "replaydisplaychange"]) document.addEventListener(type, record);
    for (const type of ["blur", "pagehide", "webglcontextlost", "webglcontextrestored"])
        window.addEventListener(type, record, type.startsWith("webgl"));
    // Observe infrequent synchronizing calls only on the six-entry route.
    // The wall time in a call may include queued work on a different thread.
    if (profileConfig.mode !== "earned") return;
    probe.calls = {};
    const proto = WebGL2RenderingContext.prototype;
    for (const name of ["compileShader", "linkProgram", "getProgramParameter", "getShaderParameter",
                        "texImage2D", "texStorage2D", "renderbufferStorageMultisample", "blitFramebuffer"]) {
        const original = proto[name];
        proto[name] = function(...args) {
            const start = performance.now();
            const value = original.apply(this, args);
            const item = probe.calls[name] ??= {count: 0, ms: 0};
            item.count++;
            item.ms += performance.now() - start;
            return value;
        };
    }
})();
"""


def export(args):
    source = Path(__file__).resolve().parent.parent
    config = {"mode": args.mode, "seconds": args.seconds}
    if args.mode == "earned":
        config["earned"] = args.checkpoint.read_text(encoding="utf-8")
        state = json.loads(config["earned"])
        if state["day"] != 66 or state["event"] != "cup" or state["booked"] != 12:
            raise ValueError("Expected test_growth.gd's earned Day 66 pre-cup.json")
    scripts = ("profile_web.gd", "profile_shop.gd", "profile_entry.gd")
    index = export_diagnostic(source, args.output, args.godot, scripts, "ReplayProfileWeb")
    data = json.dumps(config).replace("<", "\\u003c")
    index.write_text(index.read_text().replace(
        "<head>", f"<head><script>window.profileConfig={data};{OBSERVER}</script>", 1))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkpoint", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--mode", choices=("earned", "busy"), required=True)
    parser.add_argument("--seconds", type=int, default=600)
    args = parser.parse_args()
    if args.seconds < 30:
        parser.error("Use at least 30 seconds for the shop and race")
    export(args)
