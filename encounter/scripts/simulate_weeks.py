#!/usr/bin/env python3
"""Replay synthetic weeks with Godot 4.6.2. Use --baseline for the original #22 rules."""

import argparse
import io
import json
from pathlib import Path
import shutil
import subprocess
from statistics import median
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[2]
BASELINE = "42e1aaa2d15fd51e8c5f902450b179a209075bbe"


def prepare(work, baseline):
    # Only model scripts are needed. Neither the user's project nor its save
    # directory is opened. The historical inputs stay in Git.
    project = work / "encounter"
    if baseline:
        archive = subprocess.check_output([
            "git", "archive", "--format=zip", BASELINE, "encounter/week_content.gd",
            "encounter/first_person/store.gd", "encounter/first_person/visitors.gd",
        ], cwd=ROOT)
        with zipfile.ZipFile(io.BytesIO(archive)) as files:
            files.extractall(work)
    else:
        models = project / "first_person"
        models.mkdir(parents=True)
        for script in (ROOT / "encounter/first_person").glob("*.gd"):
            shutil.copy(script, models)
        shutil.copy(ROOT / "encounter/week_content.gd", project)
    (project / "project.godot").write_text(
        f'config_version=5\n[application]\nconfig/name="Replay {work.name}"\n'
        'config/use_custom_user_dir=false\n'
    )
    shutil.copy(Path(__file__).with_name("simulate_week.gd"), project)
    return project


def summarize(lines, baseline):
    weeks = [json.loads(line[5:]) for line in lines if line.startswith("WEEK ")]
    routes = ["fill", "rack", "skip"] if baseline else ["hardware", "used", "small", "empty", "cash_trades"]
    seeds = [0] if baseline else list(range(1, 31))
    for route in routes:
        runs = [w for w in weeks if w["strategy"] == route]
        if [w["seed"] for w in runs] != seeds:
            raise SystemExit(f"Incomplete seed series for {route}")
        paid = [w for w in runs if w["day"] == 8]
        print(f"{route} · rent paid {len(paid)}/{len(runs)} · min/median/max")
        for key in ("cash", "wanted", "sold", "spent", "margin", "rep", "missed", "kept", "broken", "used_sold"):
            # Exclude insolvent runs from day-eight cash, and report them above.
            values = [w[key] for w in (paid if key == "cash" else runs)]
            if values:
                print(f"  {key} {min(values)}/{median(values):g}/{max(values)}")
    if not baseline:
        for line in lines:
            if line.startswith("BOOTH ") or (line.startswith("WEEK ") and '"strategy":"idle"' in line):
                print(line)
        controls = {w["seed"]: w for w in weeks if w["strategy"] == "cash_trades"}
        extra = [w["used_sold"] - controls[w["seed"]]["used_sold"]
                 for w in weeks if w["strategy"] == "used"]
        print(f"Seven or more extra $8 resales versus cash trades without rack · {sum(n >= 7 for n in extra)}/30")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", default="godot")
    parser.add_argument("--trace", action="store_true", help="Print per-day ledger and receipts")
    parser.add_argument("--baseline", action="store_true",
                        help=f"Replay three original strategies against {BASELINE[:8]}")
    args = parser.parse_args()
    version = subprocess.check_output([args.engine, "--version"], text=True).strip()
    if version != "4.6.2.stable.official.71f334935":
        parser.error(f"Expected Godot 4.6.2 Standard, found {version}")
    with tempfile.TemporaryDirectory(prefix="replay-week-") as work:
        project = prepare(Path(work), args.baseline)
        run = subprocess.run([
            args.engine, "--headless", "--path", str(project), "--script",
            "res://simulate_week.gd", "--", "baseline" if args.baseline else "candidate",
        ], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120)
        if run.returncode or "ERROR:" in run.stdout or "WEEKS PASSED" not in run.stdout:
            print(run.stdout, end="")
            raise SystemExit("Simulation failed")
        print(f"{version} · {BASELINE if args.baseline else 'working tree'} · integer cents")
        if args.trace:
            print(run.stdout, end="")
        summarize(run.stdout.splitlines(), args.baseline)


if __name__ == "__main__":
    main()
