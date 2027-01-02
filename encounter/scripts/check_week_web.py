#!/usr/bin/env python3
"""Run export_week.py's diagnostic Web package in a new Chromium profile."""
import argparse
from contextlib import contextmanager
import json
from pathlib import Path
from tempfile import TemporaryDirectory

from playwright.sync_api import sync_playwright

from week_result import compare_records, verify_variant
from check_web_startup import KEY, OBSERVE, READY, launch_flags
from check_web_upgrade import frames, interact, require, saved, serve


def compare_week(data, reference):
    # Only compare derived records and the two primary business checkpoints.
    # Rendering timestamps and the previous rotating backup can differ.
    compare_records(data["entries"], reference["entries"] if reference else None)
    if reference:
        for day in ("7", "8"):
            require(data["checkpoints"][day][KEY] == reference["checkpoints"][day][KEY],
                    f"Day {day} primary differs from reference")
        print("PASS identical reports, receipts, actions, cues and Day 7/8 checkpoints")


def run(page, url, output, reference, variant):
    page.add_init_script(OBSERVE.replace("DENY", "false"))
    page.on("console", lambda entry: print(entry.text, flush=True))
    page.goto(url)
    try:
        page.wait_for_function("['passed', 'failed'].includes(window.replayWeek)", timeout=1800000)
    finally:
        page.screenshot(path=output / "result.png")
        data = page.evaluate("""() => ({
            status: window.replayWeek,
            entries: window.replayWeekLog,
            checkpoints: window.replayWeekCheckpoints,
            storage: {...localStorage},
            audio: observedAudio.map(c => [c.state, c.currentTime])
        })""")
        (output / "week.json").write_text(json.dumps(data, indent=2))
    require(data.get("status") == "passed", "Week driver failed")
    require(len(data["audio"]) == 1 and data["audio"][0][0] == "running"
            and data["audio"][0][1] > 0, "Expected one live mixer")
    if reference:
        require(reference["status"] == "passed" and reference.get("checkpoints") and data["checkpoints"],
                "Compare two complete weeks")
    if variant:
        verify_variant(data["entries"], variant, "candidate")
        require(data["checkpoints"], "No retained Day 7/8 checkpoints")
    if data["checkpoints"]:
        compare_week(data, reference)
        seven, eight = (data["checkpoints"][d] for d in ("7", "8"))
        report = json.loads(seven[KEY])
        require(report["phase"] == "report" and report["rent"] == 15000, "Wrong Tuesday rent")
        require(report["cash"] == json.loads(eight[KEY])["cash"] == 18500, "Wrong closing cash")
        require(page.evaluate("key => localStorage.getItem(key)", KEY) == eight[KEY], "Stale primary")
    return data["checkpoints"]


@contextmanager
def open_build(chromium, args, profile, origin, prefix, day7=None):
    ordinary = prefix != "/"  # serve() puts subsequent builds on versioned paths.
    flags = launch_flags(args.headed)
    if not ordinary:
        # Godot's scripted actions are not trusted browser gestures. The
        # ordinary startup suite separately tests real autoplay behavior.
        flags.append("--autoplay-policy=no-user-gesture-required")
    print("Chromium flags", flags, flush=True)
    motion = args.motion and ordinary and day7 is None
    context = chromium.launch_persistent_context(
        profile, record_video_dir=args.output if motion else None,
        record_video_size={"width": 1024, "height": 844} if motion else None,
        executable_path=args.chromium, headless=not args.headed, args=flags,
        viewport=dict(zip(("width", "height"), (390, 844) if ordinary else args.viewport)),
        has_touch=True, device_scale_factor=1 if ordinary else args.dpr)
    try:
        page = context.pages[0]
        errors = []
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.on("console", lambda m: errors.append(m.text) if m.type == "error"
                or m.text.startswith(("SCRIPT ERROR:", "ERROR:")) else None)
        page.bring_to_front()
        page.set_default_timeout(90000)
        if ordinary:
            if day7:
                page.goto(origin + "/seed")
                page.evaluate("data => { Object.assign(localStorage, data) }", day7)
            page.goto(origin + prefix + "index.html")
            page.wait_for_function(READY, arg=KEY)
            page.locator("canvas").focus()
            require(page.evaluate("typeof window.replayWeek === 'undefined'"), "Expected ordinary shop")
        yield page
        # Don't restore the diagnostic page over the next cold launch.
        page.goto("about:blank")
        require(not errors, f"Export errors: {errors}")
    finally:
        context.close()


def resize(page, output, label, width=390, height=844):
    page.set_viewport_size({"width": width, "height": height})
    page.wait_for_function("""([w,h]) => {
        const canvas = document.getElementById('canvas');
        return canvas.width===w && canvas.height===h && !window.replayDisplayLost;
    }""", arg=[width, height])
    frames(page, 5)
    print("Viewport", label, page.evaluate("""() => ({
        display: [innerWidth, innerHeight], canvas: [canvas.width, canvas.height],
        scale: devicePixelRatio, visible:!document.hidden
    })"""))
    page.screenshot(path=output / (label + ".png"))


def continue_week(page, output, previous):
    require(saved(page) == previous, "Wrong Day 8 shop on cold reopen")
    resize(page, output, "opening")
    resize(page, output, "expanded", 1024, 700)
    resize(page, output, "landscape", 844, 390)
    resize(page, output, "compact")
    require(saved(page) == previous, "A viewport change modified the business")

    # Actual compact Desk > Supplier > Glasswing controls at 390 x 844.
    def tap(x, y, title):
        page.touchscreen.tap(x, y)
        frames(page, 5)
        page.screenshot(path=output / (title + ".png"))

    def wait(condition):
        page.wait_for_function(f"key => {{const d=JSON.parse(localStorage.getItem(key)); return {condition}}}",
                               arg=KEY)

    tap(349, 34, "desk")
    tap(275, 265, "supplier")
    tap(341, 258, "review")
    require(saved(page) == previous, "Review changed the shop before payment")
    tap(322, 813, "order")
    wait("d.cash===16100 && d.items['17']?.product==='glass'")
    for _ in range(2):
        page.keyboard.press("Escape")
        frames(page)
    interact(page, "d.items['17'].location==='backroom'")
    interact(page, "d.carried==='17'")
    tap(286, 808, "stock")
    wait("d.items['17'].location==='shelf'")
    tap(289, 808, "open")
    wait("d.phase==='open'")
    # Keep the real-time approach to the till separate from the settlement.
    for n in range(3):
        frames(page, 3)
        page.screenshot(path=output / f"approach-{n}.png")
    wait("d.queue.length && d.customers[d.queue[0]].settled")
    page.screenshot(path=output / "customer.png")
    interact(page, "d.customers['day8-00'].scanned===1")
    require(saved(page)["cash"] == 16100 and not saved(page)["receipts"], "Charged during scan")
    page.screenshot(path=output / "unpaid.png")
    interact(page, "d.sold===1")
    frames(page)
    paid = saved(page)
    require(paid["cash"] == 20500 and paid["books"] == previous["books"], "Wrong balance or rent")
    require(len(paid["receipts"]) == 1 and "17" not in paid["items"], "Glasswing inventory mismatch")
    receipt = paid["receipts"][0]
    require((receipt["name"], receipt["lines"][0]["id"], receipt["total"], receipt["cost"]) ==
            ("Ellis", "17", 4400, 2400), "Unexpected Day 8 receipt")
    page.screenshot(path=output / "paid.png")
    (output / "paid.json").write_text(json.dumps(paid, indent=2))
    print("PASS Ellis paid $44, till $205")


def advance(page, output, expected):
    initial = saved(page)
    require(initial["day"] == 7 and initial["phase"] == "report" and initial["rent"] == 15000,
            "Expected the paid Day 7 books")
    resize(page, output, "report")
    page.touchscreen.tap(195, 509)
    page.wait_for_function("key => JSON.parse(localStorage.getItem(key)).day===8", arg=KEY)
    frames(page, 5)
    require(saved(page) == expected, "Ordinary advance differs from accelerated")
    resize(page, output, "next")
    print("PASS ordinary Day 7 to Day 8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--variant", choices=("original-reload", "reload"))
    parser.add_argument("--compare", type=Path, help="Check against a complete continuous week.json")
    parser.add_argument("--ordinary", type=Path, help="Continue the paid week in this normal Web export")
    parser.add_argument("--chromium", default="/usr/bin/chromium")
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--motion", action="store_true", help="Record ordinary Day 8 with Playwright FFmpeg")
    parser.add_argument("--viewport", nargs=2, type=int, default=[390, 844])
    parser.add_argument("--dpr", type=float, default=1)
    args = parser.parse_args()
    if "window.replayWeekLog" not in (args.web / "index.html").read_text():
        parser.error("Expected the test-only export from export_week.py")
    args.output.mkdir(parents=True)
    reference = json.loads(args.compare.read_text()) if args.compare else None
    if bool(args.variant) != bool(reference):
        parser.error("Supply both --compare and --variant for each reload")
    variant = "[]" if args.ordinary else None
    if reference is not None:
        verify_variant(reference["entries"], "[]", "continuous reference")
        variant = json.dumps(["--" + args.variant])
        require(reference.get("status") == "passed" and reference.get("checkpoints"),
                "A complete continuous reference is required before replay")
    builds = [args.web] + ([args.ordinary] if args.ordinary else [])
    with serve(*builds) as (origin, prefixes), sync_playwright() as pw, TemporaryDirectory() as temp:
        profile = Path(temp) / "earned"
        with open_build(pw.chromium, args, profile, origin, prefixes[0]) as page:
            checkpoints = run(page, origin + prefixes[0] + "index.html", args.output, reference, variant)
        if args.ordinary:
            require("8" in checkpoints, "Use --ordinary only with a complete week")
            # First reopen the same profile. Only the independent Day 7 branch
            # seeds storage, with the previous day's earned checkpoint.
            expected = json.loads(checkpoints["8"][KEY])
            with open_build(pw.chromium, args, profile, origin, prefixes[1]) as page:
                continue_week(page, args.output, expected)
            with open_build(pw.chromium, args, Path(temp) / "report", origin, prefixes[1], checkpoints["7"]) as page:
                advance(page, args.output, expected)


if __name__ == "__main__":
    main()
