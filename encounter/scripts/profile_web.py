#!/usr/bin/env python3
"""Make a standalone diagnostic Web export. Use a fresh origin for every run."""
import argparse
import json
from pathlib import Path

from export_diagnostic import export_diagnostic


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
        "<head>", f"<head><script>window.profileConfig={data}</script>", 1))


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
