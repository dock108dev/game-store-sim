#!/usr/bin/env python3
"""Run #119 against a frozen copy of the actual Godot model and summarize paired results."""

import argparse
import concurrent.futures
import hashlib
import json
from math import ceil
from pathlib import Path
import re
import shutil
from statistics import mean, stdev
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
POLICIES = ("guide", "markup", "discount", "premium", "reader", "used", "collector", "speculator", "cash",
            "pricing", "selective", "reserve", "rescue", "keeper")
PICKUP_POLICIES = ("guide", "selective", "reserve", "rescue", "keeper")
HORIZONS = (7, 28, 90, 365)
ENGINE = "4.6.2.stable.official.71f334935"
SPLITS = {"development": (12001, 12), "pilot": (2001, 12), "evaluation": (30001, 100), "parity": (2001, 1)}


def snapshot(project):
    """Isolate saves and identify the precise model, including uncommitted changes."""
    (project / "project.godot").write_text(
        f'config_version=5\n[application]\nconfig/name="Replay {project.name}"\n'
    )
    inputs = {}
    pending = ["scripts/fair_market.gd"]
    while pending:
        source = pending.pop()
        if source in inputs:
            continue
        dst = project / source
        dst.parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(ROOT / source, dst)
        inputs[source] = hashlib.sha256(dst.read_bytes()).hexdigest()
        pending.extend(re.findall(r'preload\("res://([^"]+\.gd)"\)', dst.read_text()))
    return hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()


def linux_template(template, project):
    """Start the same SceneTree driver from an official release runtime without --script."""
    runtime = project / "runner"
    shutil.copy(template, runtime)
    official = ("7b4e248a8da4743b1138d8a19d7b77df86ce8cf6a65406c1304ad3724eeced71"
                "656940877fabc69f25517c4ba4ab644c485225773408b7a18888244e870af147")
    if hashlib.sha512(runtime.read_bytes()).hexdigest() != official:
        raise ValueError("Expected official 4.6.2 templates/linux_release.x86_64")
    runtime.chmod(0o700)
    (project / ".godot").mkdir()
    (project / ".godot/global_script_class_cache.cfg").write_text("list=[]\n")
    with (project / "project.godot").open("a") as conf:
        conf.write('run/main_scene="res://runner.tscn"\n')
    (project / "runner.tscn").write_text(
        '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://launch.gd" id="1"]\n'
        '[node name="Run" type="Node"]\nscript = ExtResource("1")\n'
    )
    (project / "launch.gd").write_text(
        'extends Node\nfunc _ready():\n\tvar worker = preload("res://scripts/fair_market.gd").new()\n'
        '\tworker._initialize()\n\tget_tree().quit(int(worker.failed))\n\tworker.free()\n'
    )
    return str(runtime)


def batch(engine, project, policy, start, count, days, parity):
    command = [engine, "--headless"]
    if not (project / "runner.tscn").exists():
        command.extend(["--path", str(project), "--script", "res://scripts/fair_market.gd"])
    command.extend(["--", policy, str(start), str(count), str(days)])
    if parity:
        command.append("parity")
    run = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=600)
    if run.returncode or "ERROR:" in run.stdout or "MATCHES COMPLETE" not in run.stdout:
        raise RuntimeError(f"{policy}, seeds from {start}\n{run.stdout}")
    return [json.loads(line[6:]) for line in run.stdout.splitlines() if line.startswith("MATCH ")]


def grouped(rows, seeds, horizons, policies=None):
    results = {(p, d): {} for p in (policies or POLICIES) for d in horizons}
    for row in rows:
        key = row["policy"], row["day"]
        seed = row["seed"]
        if key not in results or seed not in seeds or seed in results[key]:
            raise ValueError(f"Unexpected or duplicate record {key}, seed {seed}")
        results[key][seed] = row
    for key, group in results.items():
        if group.keys() != set(seeds):
            raise ValueError(f"Incomplete sample {key}")
    return results


def summarize(rows, seeds, horizons, policies=None):
    policies = policies or POLICIES
    groups = grouped(rows, seeds, horizons, policies)
    for day in horizons:
        base = groups["guide", day]
        yield f"### Day {day}"
        yield ""
        yield "| Shop | Failed | Profit | P10 | Cash | Stock | Turns | Paired Δ | Δ SD | Wins | Ties |"
        yield "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"
        for policy in policies:
            group = groups[policy, day]
            fail = sum(bool(row["failed_day"]) for row in group.values())
            profits = sorted(row["profit"] / 100 for row in group.values())
            low = profits[ceil(len(profits) / 10) - 1]
            cash = mean(row["cash"] for row in group.values()) / 100
            stock = mean(row["stock"] for row in group.values()) / 100
            turns = mean(row["costs"] * (row["elapsed"] + 1) / row["stock_sum"] for row in group.values())
            diffs = [(group[s]["profit"] - base[s]["profit"]) / 100 for s in seeds]
            spread = f"{stdev(diffs):.2f}" if len(diffs) > 1 else "—"
            wins = sum(delta > 0 for delta in diffs)
            yield (f"| {policy} | {fail} | {mean(profits):.2f} | {low:.2f} | {cash:.2f} | {stock:.2f} | "
                   f"{turns:.2f} | {mean(diffs):.2f} | {spread} | {wins} | {diffs.count(0)} |")
        yield ""
        if set(PICKUP_POLICIES).issubset(policies):
            yield from pickup_summary(groups, seeds, day)


def pickup_summary(groups, seeds, day):
    """Report the cost of protecting sales, including failed shops and outstanding holds."""
    base = groups["selective", day]
    yield "Pickup comparison against selective stocking. Means include all matched worlds."
    yield ""
    yield "| Shop | Kept | Broken | Pending | No-shows | Overnight | Rush | Paid for both | Δ kept | Δ profit | Both higher |"
    yield "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"
    for policy in PICKUP_POLICIES:
        group = groups[policy, day]
        kept = [group[s]["promises"] - base[s]["promises"] for s in seeds]
        profit = [group[s]["profit"] - base[s]["profit"] for s in seeds]
        both = sum(k > 0 and p > 0 for k, p in zip(kept, profit))
        counts = [mean(row[k] for row in group.values()) for k in
                  ("promises", "broken", "pending", "no_shows", "bookings", "rushes")]
        spend = mean(r["booking_cost"] + r["rush_cost"] for r in group.values()) / 100
        yield (f"| {policy} | " + " | ".join(f"{n:.2f}" for n in counts)
               + f" | {spend:.2f} | {mean(kept):.2f} | {mean(profit)/100:.2f} | {both} |")
    yield ""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", default="godot")
    parser.add_argument("--release-template", type=Path,
                        help="Optional faster official Godot 4.6.2 templates/linux_release.x86_64")
    parser.add_argument("--workers", type=int, default=3, choices=range(1, 9))
    parser.add_argument("--split", choices=SPLITS, default="pilot")
    parser.add_argument("--start", type=int, help="First world in an explicitly reserved block, using the split size")
    parser.add_argument("--pickups", action="store_true",
                        help="Run only guide, selective and the three pickup strategies")
    parser.add_argument("--raw", type=Path, help="New JSON file for seed-level results")
    args = parser.parse_args()
    version = subprocess.check_output([args.engine, "--version"], text=True).strip()
    if version != ENGINE:
        parser.error(f"Expected Godot {ENGINE}, found {version}")
    start, count = SPLITS[args.split]
    if args.start is not None:
        if not 1 <= args.start <= 1000000 - count:
            parser.error("The full block must fit world IDs 1 through 999999")
        start = args.start
    parity = args.split == "parity"
    horizons = HORIZONS[:2] if parity else HORIZONS
    seeds = range(start, start + count)
    policies = PICKUP_POLICIES if args.pickups else POLICIES
    with tempfile.TemporaryDirectory(prefix="replay-fair-") as temp:
        project = Path(temp)
        model = snapshot(project)
        engine = linux_template(args.release_template, project) if args.release_template else args.engine
        runtime = "Linux release" if args.release_template else "editor"
        print(f"Godot {version} ({runtime}) · {args.split} · seeds {start}–{seeds[-1]} · model `{model}`\n", flush=True)
        rows = []
        with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
            jobs = [pool.submit(batch, engine, project, policy, first, min(10, start + count - first),
                                horizons[-1], parity)
                    for first in seeds[::10] for policy in policies]
            for job in concurrent.futures.as_completed(jobs):
                rows.extend(job.result())
    report = list(summarize(rows, seeds, horizons, policies))
    if args.raw:
        with args.raw.open("x") as file:
            json.dump({"engine": version, "runtime": runtime, "model": model, "split": args.split,
                       "rows": sorted(rows, key=lambda r: (r["seed"], r["policy"], r["day"]))}, file)
    print("\n".join(report))


if __name__ == "__main__":
    main()
