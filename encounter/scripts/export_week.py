#!/usr/bin/env python3
"""Export the seed 174288 input driver for a fresh localhost origin or isolated Duo app."""
import argparse
import json
from pathlib import Path

from export_diagnostic import export_diagnostic


def export(args):
    index = export_diagnostic(
        Path(__file__).resolve().parent.parent, args.output, args.godot,
        ("week_web.gd", "simulate_display.gd"), "ReplayWeekWeb",
        ("test_week_input.gd", "test_tray.gd", "test_adaptive.gd", "test_shop.gd"),
    )
    options = ["--fixed-fps", "30", "--"]
    if args.reload:
        options.append("--reload")
    if args.refusal:
        options.append("--refusal")
    if args.controls:
        options.append("--" + args.controls)
    if args.skip_idle_draws:
        options.append("--skip-idle-draws")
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
    scenario.add_argument("--reload", action="store_true", help="Reproduce the old scene replacements")
    scenario.add_argument("--refusal", action="store_true", help="Separate $25 Alex trial")
    scenario.add_argument("--controls", choices=("singles", "tray"),
                          help="Synthetic delivery, stocking, ordering and remodel")
    parser.add_argument("--skip-idle-draws", action="store_true",
                        help="Render every action and checkpoint, skipping intermediate waits")
    export(parser.parse_args())
