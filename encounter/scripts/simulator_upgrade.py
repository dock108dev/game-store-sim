#!/usr/bin/env python3
"""Generate an isolated Simulator upgrade diagnostic from the shop's own writer."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

from simulate_weeks import prepare


# Only the disposable model runs this setup. The exported app handles every
# subsequent scan and payment itself through the normal keyboard control.
SETUP = """extends SceneTree
func _initialize():
    var shop = load("res://first_person/store.gd").new()
    shop.data.seed = 174288
    assert(shop.receive())
    var closing = OS.get_cmdline_user_args()[1] == "close"
    for i in range(1 if closing else 3):
        assert(shop.pick(str(i + 1)) and shop.price([2000, 2600, 1400][i]) and shop.stock(i))
    assert(shop.open())
    load("res://first_person/visitors.gd").new(shop).step(7 if closing else 28)
    if closing:
        assert(shop.data.queue == ["day1-00"] and shop.close())
    else:
        assert(shop.data.queue == ["day1-00", "day1-01", "day1-02"])
    if OS.get_cmdline_user_args()[1] == "scanned":
        assert(shop.scan("day1-00"))
    if OS.get_cmdline_user_args()[1] == "open":
        shop.data.settings.mute = true
    assert(shop.save_to(OS.get_cmdline_user_args()[0]))
    print("PASS queue")
    quit()
"""


def make_fixture(engine, closing=False, scanned=False):
    with tempfile.TemporaryDirectory(prefix="shop-upgrade-") as directory:
        project = prepare(Path(directory), False)
        (project / "queue.gd").write_text(SETUP)
        path = project / "fixture.json"
        result = subprocess.run([
            engine, "--headless", "--path", str(project), "--script", "res://queue.gd", "--", str(path),
            "close" if closing else "scanned" if scanned else "open",
        ], capture_output=True, timeout=30, text=True)
        if result.returncode or "PASS queue" not in result.stdout or "ERROR:" in result.stderr:
            raise RuntimeError(result.stdout + result.stderr)
        return path.read_text()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--godot", default="godot")
    scenario = parser.add_mutually_exclusive_group()
    scenario.add_argument("--recovery", action="store_true")
    scenario.add_argument("--layout", action="store_true")
    scenario.add_argument("--storage", action="store_true")
    args = parser.parse_args()
    script = next((name + ".js" for name in ("layout", "recovery", "storage") if getattr(args, name)), "upgrade.js")
    template = (Path(__file__).parent / "duo" / script).read_text()
    fixture = make_fixture(args.godot, closing=args.recovery or args.layout, scanned=args.storage)
    source = template.replace("__QUEUE__", json.dumps(fixture))
    with args.output.open("x") as target:
        target.write(source)
