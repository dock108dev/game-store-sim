"""Create disposable, fixed-step control drivers and the earned cup booking fixture."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

from export_diagnostic import export_diagnostic
from export_week import configure
from simulate_weeks import prepare


def booking(engine):
    with tempfile.TemporaryDirectory(prefix="rj-growth-") as tmp:
        project = prepare(Path(tmp), False)
        (project / ".godot").mkdir()
        growth = subprocess.run([engine, "--headless", "--path", str(project),
                                 "--script", "res://first_person/test_growth.gd", "--", "--booking"],
                                text=True, stdout=subprocess.PIPE, check=True, timeout=180)
        if "PASS earned progression" not in growth.stdout:
            raise ValueError("Missing Day 83 progression check")
        output = Path(next(line[7:] for line in growth.stdout.splitlines() if line.startswith("Output ")))
        before = output.joinpath("before-booking.json").read_bytes()
        after = output.joinpath("pre-cup.json").read_bytes()
        if (hashlib.sha256(before).hexdigest() != "1b304f023b01bbef913235dd51cbba692be9f70fb994dac628df012d56ed646f"
                or hashlib.sha256(after).hexdigest() != "21d1fae80a48c9bd0f50d79ca959f9932ffe4d4cbcb27df79eda4c51e40c1c7b"):
            raise ValueError("Earned Day 66 booking or pre-cup shop changed")
        return before.decode()


def export(output, godot, commerce=False):
    fixture = None if commerce else booking(godot)
    routes = ("orders", "catalog", "rent") if commerce else ("trade", "refund", "repair", "staff", "flight", "booking")
    scripts = ("services_web.gd", "simulate_display.gd")
    if commerce:
        scripts = ("commerce_web.gd", *scripts)
    index = export_diagnostic(
        Path(__file__).resolve().parent.parent, output / routes[0], godot,
        scripts, "ReplayServicesWeb",
        ("test_week_input.gd", "test_tray.gd", "test_adaptive.gd", "test_shop.gd"))
    for name in reversed(routes):
        target = output / name
        if name != routes[0]:
            shutil.copytree(index.parent, target)
        html = target / index.name
        configure(html, ["--fixed-fps", "30", "--", name])
        if name == "booking":
            # Checksum-pinned synthetic fixture only, never embed a user's save.
            html.write_text(html.read_text().replace("window.replayWeek = 'running';",
                "window.bookingFixture = " + json.dumps(fixture) + ";\nwindow.replayWeek = 'running';"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--commerce", action="store_true")
    export(**vars(parser.parse_args()))
