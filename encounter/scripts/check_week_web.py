#!/usr/bin/env python3
"""Run export_week.py's diagnostic Web package in a new Chromium profile."""
import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
from threading import Thread

from playwright.sync_api import sync_playwright

from check_web_startup import Assets, KEY, OBSERVE, launch_flags


def run(page, url, output):
    page.add_init_script(OBSERVE.replace("DENY", "false"))
    page.on("console", lambda entry: print(entry.text, flush=True))
    page.on("pageerror", lambda error: print("JS ERROR", error, flush=True))
    page.goto(url)
    try:
        page.wait_for_function("['passed', 'failed'].includes(window.replayWeek)", timeout=900000)
    finally:
        page.screenshot(path=output / "result.png")
        data = page.evaluate("""() => ({
            status: window.replayWeek,
            entries: window.replayWeekLog,
            checkpoints: window.replayWeekCheckpoints,
            audio: observedAudio.map(c => [c.state, c.currentTime])
        })""")
        (output / "week.json").write_text(json.dumps(data, indent=2))
    assert data.get("status") == "passed", "Week driver failed"
    assert len(data["audio"]) == 1 and data["audio"][0][0] == "running"
    assert data["audio"][0][1] > 0
    if data["checkpoints"]:
        seven, eight = (data["checkpoints"][d] for d in ("7", "8"))
        report = json.loads(seven[KEY])
        assert report["phase"] == "report" and report["rent"] == 15000
        assert report["cash"] == json.loads(eight[KEY])["cash"] == 18500
        assert page.evaluate("key => localStorage.getItem(key)", KEY) == eight[KEY]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--chromium", default="/usr/bin/chromium")
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--viewport", nargs=2, type=int, default=[390, 844])
    parser.add_argument("--dpr", type=float, default=1)
    args = parser.parse_args()
    if "window.replayWeekLog" not in (args.web / "index.html").read_text():
        parser.error("Expected the test-only export from export_week.py")
    args.output.mkdir(parents=True)
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Assets, directory=args.web)) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        with sync_playwright() as pw:
            browser = pw.chromium.launch(executable_path=args.chromium, headless=not args.headed,
                                         args=launch_flags(args.headed))
            page = browser.new_page(viewport=dict(zip(("width", "height"), args.viewport)),
                                    has_touch=True, device_scale_factor=args.dpr)
            run(page, f"http://127.0.0.1:{server.server_port}/index.html", args.output)
            browser.close()
        server.shutdown()


if __name__ == "__main__":
    main()
