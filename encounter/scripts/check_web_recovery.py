#!/usr/bin/env python3
"""Exercise a held, unpaid charge across viewport, focus and WebGL loss."""
import argparse
from contextlib import contextmanager
from pathlib import Path
import subprocess
import time

from PIL import Image
from playwright.sync_api import sync_playwright

from check_web_startup import KEY, READY, launch_flags
from check_web_upgrade import frames, interact, saved, serve
from simulator_upgrade import make_fixture


@contextmanager
def visible_context(chromium, executable, profile, headed):
    # Playwright normally forces focus on every tab. Connect to our own
    # fresh profile with no overrides so Chromium emits real visibility events.
    command = [executable, f"--user-data-dir={profile.resolve()}", "--remote-debugging-port=0",
               "--no-first-run", "--no-default-browser-check", "--disable-background-networking",
               *launch_flags(headed)]
    if not headed:
        command.append("--headless")
    active = profile / "DevToolsActivePort"
    prior = active.read_text() if active.exists() else ""
    with subprocess.Popen(command + ["about:blank"], stderr=subprocess.DEVNULL) as process:
        try:
            deadline = time.monotonic() + 35
            while process.poll() is None and time.monotonic() < deadline:
                contents = active.read_text() if active.exists() else ""
                if contents != prior and len(contents.splitlines()) == 2:
                    port, endpoint = contents.splitlines()
                    break
                time.sleep(.1)
            else:
                raise RuntimeError("Chromium did not publish a fresh debugging endpoint")
            browser = chromium.connect_over_cdp(f"ws://127.0.0.1:{int(port)}{endpoint}", no_defaults=True)
            context = browser.contexts[0]
            page = context.pages[0]
            page.set_viewport_size({"width": 720, "height": 420})
            yield context
            # Some Chromium policies restore the last active tab. Release
            # this synthetic business before the next process opens it.
            page.goto("about:blank")
            browser.new_browser_cdp_session().send("Browser.close")
        finally:
            try:
                process.wait(timeout=6)
            except subprocess.TimeoutExpired:
                process.terminate()


def capture(page, directory, state):
    path = directory / (state + ".png")
    page.screenshot(path=path)
    with Image.open(path) as image:
        actual = page.evaluate("[innerWidth, innerHeight, canvas.width, canvas.height, devicePixelRatio]")
        assert list(image.size) == actual[:2] == actual[2:4], (image.size, actual)
        print(state, "CSS and drawable", actual)
        # Find the highlighted action from its solid fill. Never guess at a
        # charge coordinate if the rendered screen is missing.
        pixels = image.convert("RGB")
        for y in range(image.height - 8, 40, -3):
            row = [x for x in range(image.width) if pixels.getpixel((x, y)) in ((255, 209, 73), (255, 214, 91))]
            if len(row) > 60:
                return (row[0] + row[-1]) // 2, y - 15
    raise AssertionError("No highlighted action on " + state)


def unpaid(page):
    d = saved(page)
    assert d["cash"] == 7500 and not d["receipts"] and d["queue"] == ["day1-00"]
    assert len(d["items"]) == 6 and d["items"]["1"]["location"] == "customer"
    assert d["customers"]["day1-00"]["scanned"] == 1


def verify(args, chromium, origin, prefix):
    profile = args.output / "profile"
    fixture = make_fixture(args.godot, closing=True)

    with visible_context(chromium, args.chromium, profile, args.headed) as context:
        page = context.pages[0]
        page.set_default_timeout(90000)
        page.bring_to_front()
        page.goto(origin + "/seed")
        page.evaluate("([k,v]) => localStorage.setItem(k,v)", [KEY, fixture])
        page.goto(origin + prefix + "index.html")
        page.wait_for_function(READY, arg=KEY)
        frames(page, 4)
        page.locator("canvas").focus()
        interact(page, 'd.customers["day1-00"].scanned === 1')
        for width, height in [(390, 844), (1024, 700), (390, 844), (844, 390)]:
            frames(page, 4)
            previous = page.viewport_size
            point = capture(page, args.output, f"from-{previous['width']}-to-{width}")
            page.mouse.move(*point)
            page.mouse.down()
            page.set_viewport_size({"width": width, "height": height})
            frames(page, 4)
            page.mouse.up()
            frames(page)
            unpaid(page)

        point = capture(page, args.output, "before-background")
        page.mouse.move(*point)
        page.mouse.down()
        with page.expect_popup() as opened:
            page.evaluate("void window.open('about:blank', '_blank')")
        other = opened.value
        other.bring_to_front()
        page.wait_for_function("document.hidden", polling=100)
        clock = saved(page)["clock"]
        time.sleep(9)
        assert saved(page)["clock"] == clock
        print("Hidden 9s, saved clock unchanged", clock)
        page.bring_to_front()
        page.wait_for_function("!document.hidden")
        page.mouse.up()
        frames(page, 5)
        other.close()
        unpaid(page)
        point = capture(page, args.output, "resumed")
        page.mouse.move(*point)
        page.mouse.down()
        page.evaluate("canvas.getContext('webgl2').getExtension('WEBGL_lose_context').loseContext()")
        retry = page.get_by_role("button", name="Reopen shop")
        retry.wait_for()
        page.mouse.up()
        page.mouse.click(*point)
        page.keyboard.press("e")
        page.keyboard.press("Escape")
        unpaid(page)
        page.screenshot(path=args.output / "interruption.png")
        with page.expect_navigation():
            retry.click()
        page.wait_for_function("window.rjOwner && !document.getElementById('status')")
        frames(page, 5)
        unpaid(page)
        point = capture(page, args.output, "recovered")
        page.mouse.click(*point)
        page.wait_for_function("key => JSON.parse(localStorage.getItem(key)).sold === 1", arg=KEY)
        d = saved(page)
        assert d["cash"] == 9500 and len(d["receipts"]) == 1
        assert d["receipts"][0]["lines"][0]["id"] == "1" and "1" not in d["items"]
        page.wait_for_function("""key => Object.values(JSON.parse(localStorage.getItem(key)).customers)
            .every(c => ['gone','cancelled'].includes(c.state))""", arg=KEY)
        frames(page, 4)
        interact(page, "d.phase === 'report'")
        frames(page, 5)
        point = capture(page, args.output, "till")
        page.mouse.click(*point)
        page.wait_for_function("key => JSON.parse(localStorage.getItem(key)).day === 2", arg=KEY)
        frames(page, 4)
        interact(page, "d.carried === '2'")

    with visible_context(chromium, args.chromium, profile, args.headed) as context:
        page = context.pages[0]
        page.bring_to_front()
        page.goto(origin + prefix + "index.html")
        page.wait_for_function(READY, arg=KEY, timeout=90000)
        frames(page, 5)
        d = saved(page)
        assert d["day"] == 2 and d["cash"] == 9500 and d["carried"] == "2"
        assert len(d["items"]) == 5 and "1" not in d["items"]
        page.screenshot(path=args.output / "day-two.png")
        print("PASS Day 2, $95, Tidebound #2 in hand after cold launch")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--chromium", default="/usr/bin/chromium")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--headed", action="store_true")
    parser.set_defaults(capture=False)
    options = parser.parse_args()
    options.output.mkdir(parents=True)
    with serve(options.web, options.web) as (host, paths), sync_playwright() as pw:
        verify(options, pw.chromium, host, paths[1])
