"""Check the same active frame and entry records on Chromium and WebKit."""
import argparse
import json
import math
from pathlib import Path


def check(lines, mode, baseline=False):
    def records(tag):
        return [json.loads(line[len(tag):]) for line in lines if line.startswith(tag)]

    for line in lines:
        if line.startswith(("PROFILE FAILED", "PROFILE INTERRUPTION", "ERROR:", "SCRIPT ERROR:")):
            raise ValueError(line)
    if lines.count("PROFILE COMPLETE") != 1:
        raise ValueError("Expected one completed profile")
    if mode == "earned":
        routes = records("ROUTE ")
        outcomes = records("PROFILE OUTCOME ")
        for series in (routes, outcomes):
            if [r["trial"] for r in series] != list(range(6)):
                raise ValueError("Expected one cold and five warm trials")
        if any(r["shop"]["samples"] != 60 or r["cup"]["samples"] != 30 for r in routes):
            raise ValueError("Incomplete shop or race frame waits")
        print("Cold then warm ms", [r["entry_us"] / 1000 for r in routes])
        return

    summary, = records("PROFILE SUMMARY ")
    overall = summary["overall"]
    seconds = overall["seconds"]
    percent = overall["percent_within_33_3_ms"]
    if not math.isfinite(seconds) or seconds < 600 or not 0 <= percent <= 100:
        raise ValueError("Incomplete ten-minute measurement")
    points = records("PROFILE SAMPLE ")
    feeds = [p["feed_distances"] for p in points if p["phase"] == "cup"]
    if (not any(p["phase"] == "store" for p in points)
            or not any(line.startswith("PROFILE DEMO ") for line in lines)
            or not any(line.startswith("PROFILE PAUSE ") for line in lines)
            or not feeds or any(len(pair) != 2 for pair in feeds)
            or any(len(set(values)) < 2 for values in zip(*feeds))):
        raise ValueError("Missing store, active demo, interruption or movement on both race feeds")
    checkout = summary.get("checkout", {})
    actions = summary.get("checkout_actions", [])
    for phase in (overall, checkout):
        if (not phase.get("samples", 0) or not 0 <= phase.get("percent_within_33_3_ms", -1) <= 100
                or not 0 <= phase["p50_ms"] <= phase["p95_ms"] <= phase["max_ms"] < math.inf):
            raise ValueError("Invalid or absent phase measurements")
    if ([a["command"] for a in actions] != ["close", "scan", "sale", "scan", "sale", "scan", "sale"]
            or [a["receipts"] for a in actions] != [0,0,1,1,2,2,3]
            or [a["copies"] for a in actions] != [40,40,39,39,38,38,37]
            or any(not 0 < a["input_to_draw_us"] < math.inf for a in actions)):
        raise ValueError("Missing checkout inputs, receipts or inventory")
    print("Overall", overall, "Checkout", checkout)
    print("Checkout dispatch to draw ms", [(a["command"], a["input_to_draw_us"]/1000) for a in actions])
    if checkout["percent_within_33_3_ms"] < 95:
        print("::warning::Checkout below the 95% phase target")
    if not baseline and percent < 95:
        raise ValueError(f"Only {percent:.3f}% of active frames met 33.3 ms, require 95%")
    print("Comparison only" if baseline else "Frame budget met. Review warm memory separately.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("mode", choices=("earned", "busy"))
    parser.add_argument("version", choices=("previous", "current"))
    args = parser.parse_args()
    raw = args.log.read_text(errors="replace").splitlines()
    check([line[3:] for line in raw if line.startswith("RJ ")], args.mode, args.version == "previous")
