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


# Only Sam reaches the counter. Leave a matching spare in back, so
# Exchange and Refund are both available after the paid checkpoint.
SPLIT_SETUP = """extends SceneTree
const Visitors = preload("res://first_person/visitors.gd")
func _initialize():
    var shop = load("res://first_person/store.gd").new()
    shop.data.seed = 7
    assert(shop.receive() and shop.open())
    Visitors.new(shop).step(11)
    assert(shop.inspect_trade() and shop.offer(800) and shop.purchase_used(true))
    assert(shop.close())
    Visitors.new(shop).step(8)
    assert(shop.finalize() and shop.advance())
    assert(shop.pick("3") and shop.price(1400) and shop.stock(0) and shop.open())
    for customer in shop.data.customers.values():
        customer.arrival = 0.0 if customer.name == "Sam" else 180.0
    Visitors.new(shop).step(7)
    assert(shop.data.queue.size() == 1 and shop.close())
    var buyer = shop.data.customers[shop.data.queue.front()]
    assert(buyer.name == "Sam" and buyer.basket == ["3"] and shop.credit_tender(buyer) == 960)
    assert(shop.save_to(OS.get_cmdline_user_args()[0]))
    print("PASS queue")
    quit()
"""


def make_fixture(engine, closing=False, scanned=False, split=False, layout=False):
    with tempfile.TemporaryDirectory(prefix="shop-upgrade-") as directory:
        project = prepare(Path(directory), False)
        (project / "queue.gd").write_text(SPLIT_SETUP if split else SETUP)
        path = project / "fixture.json"
        result = subprocess.run([
            engine, "--headless", "--path", str(project), "--script", "res://queue.gd", "--", str(path),
            "close" if closing else "scanned" if scanned else "layout" if layout else "open",
        ], capture_output=True, timeout=30, text=True)
        if result.returncode or "PASS queue" not in result.stdout or "ERROR:" in result.stderr:
            raise RuntimeError(result.stdout + result.stderr)
        return path.read_text()


def diagnostic(engine, scenario):
    folder = Path(__file__).parent / "duo"
    scripts = []
    if scenario in ("storage", "split"):
        scripts.append("checkout")
    if scenario == "storage":
        scripts.append("pressure")
    scripts.append(scenario)
    template = "\n".join((folder / (name + ".js")).read_text() for name in scripts)
    fixture = make_fixture(engine, closing=scenario == "recovery", layout=scenario == "layout",
                           scanned=scenario == "storage", split=scenario == "split")
    return template.replace("__QUEUE__", json.dumps(fixture))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--godot", default="godot")
    scenario = parser.add_mutually_exclusive_group()
    for name in ("layout", "recovery", "storage", "split"):
        scenario.add_argument("--" + name, dest="scenario", action="store_const", const=name)
    args = parser.parse_args()
    source = diagnostic(args.godot, args.scenario or "upgrade")
    with args.output.open("x") as target:
        target.write(source)
