#!/usr/bin/env python3
"""Export the seed 174288 input driver for a fresh localhost origin or isolated Duo app."""
import argparse
import json
from pathlib import Path
import shutil

from export_diagnostic import export_diagnostic


def export(args):
    # Matrix variants differ only in the diagnostic HTML command line.
    # Use one fresh PCK and keep every runtime profile independent.
    target = args.output
    if args.matrix:
        if args.skip_idle_draws:
            raise ValueError("The Simulator matrix must render every frame")
        target.mkdir(parents=True, exist_ok=False)
        target = target / "week"
    index = export_diagnostic(
        Path(__file__).resolve().parent.parent, target, args.godot,
        ("week_web.gd", "simulate_display.gd"), "ReplayWeekWeb",
        ("test_week_input.gd", "test_tray.gd", "test_adaptive.gd", "test_shop.gd"),
    )
    options = ["--fixed-fps", "30", "--"]
    if args.matrix:
        for variant in ("original-reload", "reload", "refusal", "singles", "tray"):
            copy = args.output / variant
            shutil.copytree(target, copy)
            configure(copy / index.name, options + ["--" + variant])
    if args.original_reload:
        options.append("--original-reload")
    if args.reload:
        options.append("--reload")
    if args.refusal:
        options.append("--refusal")
    if args.controls:
        options.append("--" + args.controls)
    if args.skip_idle_draws:
        options.append("--skip-idle-draws")
    configure(index, options)


def configure(index, options):
    html = index.read_text()
    marker = "const engine = new Engine(GODOT_CONFIG);"
    if html.count(marker) != 1:
        raise ValueError("Unexpected Web export template")
    index.write_text(html.replace(marker, """
window.replayWeek = 'running';
window.replayWeekLog = [];
window.replayWeekCheckpoints = {};
GODOT_CONFIG.args = %s;
GODOT_CONFIG.onPrint = (...args) => {
    const line = args.join(' ');
    console.log(line);
    window.replayWeekLog.push(line);
    if (line.startsWith('CHECKPOINT ')) {
        const day = line.split(' ')[1];
        window.replayWeekCheckpoints[day] = {...localStorage};
        if (day === '7' && location.protocol === 'replay:') {
            // Only the disposable Simulator identity needs a second launch
            // with the paid report. The ordinary build ignores this key.
            localStorage.setItem('rj-diagnostic-day7', JSON.stringify(window.replayWeekCheckpoints[day]));
        }
    }
    if (line.startsWith('STOP ')) window.replayWeek = 'failed';
    if (line.startsWith('PASS ') && window.replayWeek === 'running') window.replayWeek = 'passed';
};
GODOT_CONFIG.onPrintError = (...args) => {
    console.error(...args);
    const line = args.join(' ');
    window.replayWeekLog.push(line);
    if (line.includes('ERROR:')) window.replayWeek = 'failed';
};
""" % json.dumps(options) + marker))
    print("Test-only export", index)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--godot", default="godot")
    scenario = parser.add_mutually_exclusive_group()
    scenario.add_argument("--matrix", action="store_true", help="Export all six fully rendered variants")
    scenario.add_argument("--original-reload", action="store_true", help="Reproduce the old scene gap")
    scenario.add_argument("--reload", action="store_true", help="Replace the scene within one frame")
    scenario.add_argument("--refusal", action="store_true", help="Separate $25 Alex trial")
    scenario.add_argument("--controls", choices=("singles", "tray"),
                          help="Synthetic delivery, stocking, ordering and remodel")
    parser.add_argument("--skip-idle-draws", action="store_true",
                        help="Render every action and checkpoint, skipping intermediate waits")
    export(parser.parse_args())
