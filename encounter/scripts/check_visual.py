"""Input-driven visual diagnostic on fresh Chromium profiles or exported for Duo."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

from check_web_startup import KEY, READY, launch_flags
from check_web_upgrade import serve, require
from export_diagnostic import export_diagnostic

SCRIPTS = Path(__file__).resolve().parent
# The last required cold relaunch of each journey, in both viewports.
ROWS = {"11": 0, "12": 1, "13": 3, "15": 3, "16": 1}
VIEWS = ((402, 778), (1280, 720))


def build(args):
    result = subprocess.run([args.godot, "--headless", "--path", str(SCRIPTS.parent),
                             "--script", "res://scripts/visual_seed.gd"], capture_output=True, text=True)
    if result.returncode or "ERROR:" in result.stderr:
        raise RuntimeError(result.stderr)
    seed, = [x.removeprefix("VISUAL_SEED ") for x in result.stdout.splitlines() if x.startswith("VISUAL_SEED ")]
    seed_digest = hashlib.sha256(seed.encode()).hexdigest()
    index = export_diagnostic(SCRIPTS.parent, args.output / "web", args.godot,
                              ("visual_web.gd", "simulate_display.gd"), "VisualWeb",
                              ("test_week_input.gd", "test_tray.gd", "test_adaptive.gd", "test_shop.gd"))
    html = index.read_text()
    marker = "const engine = new Engine(GODOT_CONFIG);"
    require(html.count(marker) == 1, "Unexpected Godot loader")
    bridge = (SCRIPTS / "visual.js").read_text().replace("__SEED__", json.dumps(seed))
    index.write_text(html.replace(marker, bridge + "\n" + marker))
    revision = os.getenv("GITHUB_SHA") or subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=SCRIPTS, text=True).strip()
    (args.output / "evidence" / "visual-build.json").write_text(json.dumps({
        "revision": revision, "fixture": "seed 5 small, Day 63 legacy Wire", "fixture_sha256": seed_digest,
        "pack_sha256": hashlib.sha256(index.with_suffix(".pck").read_bytes()).hexdigest()
    }, indent=2))


def check_image(path):
    from PIL import Image
    with Image.open(path) as image:
        lo, hi = image.convert("L").resize((16, 16)).getextrema()
        require(hi - lo > 12, f"Flat capture at {path.name}")


def run(args, chromium, origin, playable, width, height, completed):
    profile = args.output / f"profile-{width}"
    evidence = args.output / "evidence"
    size = {"width": width, "height": height}
    for turn in range(8):
        stage, cold = divmod(turn, 2)
        name = f"{width}-{stage}" + ("-cold" if cold else "")
        for row, last in ROWS.items():
            if stage == last:
                (evidence / f"{row}.result").write_text("failed\n")
        context = chromium.launch_persistent_context(
            profile, headless=not args.headed, executable_path=args.chromium,
            args=launch_flags(args.headed), viewport=size, device_scale_factor=1, has_touch=width < 700,
            record_video_dir=args.output / "raw", record_video_size=size)
        page = context.pages[0]
        errors = []
        try:
            with (evidence / f"{name}.log").open("w") as log:
                def message(msg):
                    line = msg.text
                    if line.startswith(("RJ ", "TAP ", "STOP ")):
                        print(line, flush=True)
                        print(line, file=log, flush=True)
                    if msg.type == "error" or line.startswith(("RJ FAIL", "STOP ", "SCRIPT ERROR:", "ERROR:")):
                        errors.append(line)

                page.on("console", message)
                page.on("pageerror", lambda error: errors.append(str(error)))
                print(context.browser.version, time.time_ns() // 1_000_000, file=log)
                if cold:
                    page.goto(playable + "index.html")
                    page.wait_for_function(READY, arg=KEY, timeout=90000)
                    page.evaluate("() => {window.report = text => {console.log('RJ ' + text); window.lastMessage=text}}")
                    probe = "\n".join((SCRIPTS / "duo" / n).read_text() for n in ("checkout.js", "visual_cold.js"))
                    page.evaluate(probe + "\nvoid window.shopReady()")
                    page.wait_for_function("/^(PASS|FAIL) /.test(window.lastMessage)", timeout=90000)
                    require(page.evaluate("lastMessage").startswith(f"PASS visual ordinary {stage} "), "cold continuation")
                    require(not errors, str(errors))
                    path = evidence / f"{name}.png"
                    page.screenshot(path=path)
                    check_image(path)
                else:
                    page.goto(origin + "index.html")
                    deadline = time.monotonic() + 360
                    while True:
                        require(time.monotonic() < deadline, f"Timed out in {name}")
                        state = page.evaluate("""() => window.visual && [visual.stage,visual.pending,visual.done]""")
                        require(not errors, str(errors))
                        require(state and state[0] == stage, f"Expected cold stage {stage} in {name}")
                        if state[2]:
                            break
                        if state[1]:
                            require(re.fullmatch("[a-z0-9-]+", state[1]), "Invalid capture")
                            path = evidence / f"{width}-{state[1]}.png"
                            page.screenshot(path=path)
                            check_image(path)
                            page.evaluate("() => { window.replayCaptureDone = visual.pending; visual.pending = ''; }")
                        page.wait_for_timeout(100)
        finally:
            video = Path(page.video.path())
            context.close()
            require(video.stat().st_size > 0, f"Missing recording for {name}")
            video.replace(evidence / f"{name}.webm")
        require(not errors, str(errors))
        if cold:
            for row, last in ROWS.items():
                if stage == last:
                    completed[row].add((width, height))
                    status = "passed" if completed[row] == set(VIEWS) else "blocked"
                    (evidence / f"{row}.result").write_text(status + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--chromium", type=Path)
    parser.add_argument("--web", type=Path, help="Ordinary Web release export")
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--export-only", action="store_true")
    args = parser.parse_args()
    evidence = args.output / "evidence"
    evidence.mkdir(parents=True)
    build(args)
    if args.export_only:
        return
    from playwright.sync_api import sync_playwright
    require(args.web, "Supply --web with the ordinary release export")
    for row in ROWS:
        (evidence / f"{row}.result").write_text("blocked\n")
    with serve(args.web, args.output / "web") as (origin, prefixes), sync_playwright() as pw:
        completed = {row: set() for row in ROWS}
        for width, height in VIEWS:
            run(args, pw.chromium, origin + prefixes[1], origin + prefixes[0], width, height, completed)


if __name__ == "__main__":
    main()
