#!/usr/bin/env python3
"""Exercise native v1 migration and rollback using 42e1aaa2's actual save writer."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

from simulate_weeks import BASELINE, prepare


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


def run(engine, project, operation, saves, *extra):
    shutil.copy(Path(__file__).with_name("migration.gd"), project)
    result = subprocess.run([
        engine, "--headless", "--path", str(project), "--script", "res://migration.gd",
        "--", operation, str(saves), *extra,
    ], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=30)
    print(result.stdout, end="")
    if result.returncode or "ERROR:" in result.stdout or "PASS " + operation not in result.stdout:
        raise SystemExit(f"Migration check failed during {operation}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", default="godot")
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


if __name__ == "__main__":
    main()
