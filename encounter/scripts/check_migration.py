#!/usr/bin/env python3
"""Exercise migration and rollback using historical save writers."""

import argparse
import io
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

from simulate_weeks import BASELINE, ROOT, prepare


PREVIOUS = "21d5251fdb56976f2f27ed7589910609f3493e18"
CASES = ("prep", "open", "closing", "report", "upgraded", "console")


def faults(directory):
    """Each unreadable primary gets a valid backup to exercise recovery boundaries."""
    source = (directory / "open.json").read_bytes()
    valid = json.loads(source)
    phantom = json.loads(source)
    phantom["customers"]["day1-00"]["item"] = "4"
    bad_label = json.loads(source)
    bad_label["customers"]["day1-00"]["offer"] = 1800
    transit = json.loads(source)
    transit["items"]["4"].update(location="transit", available_day=2)
    damaged = {
        "bad_version": json.dumps(dict(valid, version=True)).encode(),
        "transit": json.dumps(transit).encode(),
        "seller_unit": json.dumps(dict(valid, seller=dict(valid["seller"], unit="8"))).encode(),
        "phantom": json.dumps(phantom).encode(),
        "bad_label": json.dumps(bad_label).encode(),
        "future": json.dumps(dict(valid, version=999)).encode(),
        "oversized": source + b" " * (512 * 1024),
        "partial": source[:len(source) // 2],
        "double": json.dumps(dict(valid, queue=valid["queue"] * 2)).encode(),
        "missing": json.dumps({k: v for k, v in valid.items() if k != "cash"}).encode(),
        "balance": json.dumps(dict(valid, cash=valid["cash"] + 1)).encode(),
    }
    for label, payload in damaged.items():
        (directory / f"{label}.json").write_bytes(payload)
        (directory / f"{label}.json.bak").write_bytes(source)
    # Refuse creation of the staging file. This is an I/O fault, not a real full disk.
    (directory / "blocked.json").write_bytes(source)
    (directory / "blocked.json.v1.tmp").mkdir()
    (directory / "conflict.json").write_bytes(source)
    (directory / "conflict.json.v1").write_bytes((directory / "report.json").read_bytes())
    # Simulate interruption after the backup was flushed but before publishing v2.
    (directory / "prep.json.v1").write_bytes((directory / "prep.json").read_bytes())
    (directory / "prep.json.tmp").write_bytes(b'{"version":2')
    return damaged


def run(engine, project, operation, saves, *extra, script="migration.gd"):
    shutil.copy(Path(__file__).with_name(script), project)
    result = subprocess.run([
        engine, "--headless", "--path", str(project), "--script", "res://" + script,
        "--", operation, str(saves), *extra,
    ], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=30)
    print(result.stdout, end="")
    if result.returncode or "ERROR:" in result.stdout or "PASS " + operation not in result.stdout:
        raise SystemExit(f"Migration check failed during {operation}")


def check_previous(engine, work, current):
    # Run the earlier v2 writer against its own model scripts. Only the
    # fixtures cross into the current model. Leave the rollback copy closed.
    archive = subprocess.check_output([
        "git", "archive", "--format=zip", PREVIOUS, "encounter/week_content.gd",
        "encounter/first_person/*.gd",
    ], cwd=ROOT)
    with zipfile.ZipFile(io.BytesIO(archive)) as files:
        files.extractall(work)
    old = work / "encounter"
    shutil.copy(current / "project.godot", old)
    original = work / "original"
    original.mkdir()
    script = "migration_v2.gd"
    print("Native v2 checkpoints from", PREVIOUS)
    run(engine, old, "create", original, script=script)
    names = sorted(path.stem for path in original.glob("*.json"))
    if len(names) != 13:
        raise SystemExit("Incomplete v2 fixture set")
    upgraded = shutil.copytree(original, work / "upgraded")
    run(engine, current, "convert", upgraded, *names, script=script)
    for name in names:
        path = upgraded / (name + ".json")
        before = (original / path.name).read_bytes()
        if (upgraded / (path.name + ".v2")).read_bytes() != before:
            raise SystemExit("Changed original " + name)
        # Independent expected edits for these specific historical records.
        # Every other value, including costs, credit and ownership, must match.
        expected = json.loads(before)
        expected["handheld"].pop("round")
        expected["handheld"].pop("gear")
        expected["bonus_tickets"] = 500 if name == "ticketed" else 0
        if name == "reserved":
            for unit in ("7", "11", "8", "12", "9"):
                expected["items"][unit]["location"] = "backroom"
        if name in ("reserved", "ticketed"):
            expected["items"]["9"]["product"] = "stand"
            for unit in ("11", "12"):
                expected["items"][unit]["product"] = "comet"
        if "toast" in expected["market"]:
            expected["market"]["comet"] = expected["market"].pop("toast")
        if "link" in expected["upgrades"]:
            expected["upgrades"][expected["upgrades"].index("link")] = "booth"
        if expected["event"] == "lan":
            expected["event"] = "league"
        for record in expected["archive"].values():
            for entry in record["history"]:
                if entry["party"] == "lan":
                    entry["party"] = "league"
        actual = json.loads(path.read_bytes())
        if actual != expected:
            changed = [k for k in actual.keys() | expected.keys() if actual.get(k) != expected.get(k)]
            raise SystemExit(f"Unexpected v2 migration in {name}: {changed}")
    run(engine, old, "rollback", original, *names, script=script)
    print("13 v2 shops reopened twice, all fields reconciled and originals preserved")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", default="godot")
    parser.add_argument("--v2", action="store_true", help="Also replay the historical v2 writer")
    args = parser.parse_args()
    version = subprocess.check_output([args.engine, "--version"], text=True).strip()
    if version != "4.6.2.stable.official.71f334935":
        parser.error(f"Expected Godot 4.6.2 Standard, found {version}")
    with tempfile.TemporaryDirectory(prefix="shop-migration-") as folder:
        work = Path(folder)
        old = prepare(work / "old", True)
        new = prepare(work / "current", False)
        saves = work / "fixtures"
        saves.mkdir()
        print("Native checkpoints from", BASELINE)
        run(args.engine, old, "create", saves)
        originals = {name: (saves / f"{name}.json").read_bytes() for name in CASES}
        damaged = faults(saves)
        run(args.engine, new, "convert", saves, *damaged)
        for name, data in originals.items():
            if (saves / f"{name}.json.v1").read_bytes() != data:
                raise SystemExit(f"Lost original {name}")
            if json.loads((saves / f"{name}.json").read_bytes()).get("version") != 2:
                raise SystemExit(f"Failed to upgrade {name}")
        for name, data in damaged.items():
            if (saves / f"{name}.json").read_bytes() != data:
                raise SystemExit(f"Overwrote damaged checkpoint {name}")
        if (saves / "blocked.json").read_bytes() != originals["open"]:
            raise SystemExit("Backup write failure damaged the original")
        if ((saves / "conflict.json").read_bytes() != originals["open"]
                or (saves / "conflict.json.v1").read_bytes() != originals["report"]):
            raise SystemExit("Conflicting backup lost one of the originals")
        run(args.engine, old, "rollback", saves)
        print(f"{len(CASES)} v1 originals preserved byte for byte, {len(damaged)} invalid files protected")
        if args.v2:
            check_previous(args.engine, work / "previous", new)


if __name__ == "__main__":
    main()
