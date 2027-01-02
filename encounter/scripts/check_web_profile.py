#!/usr/bin/env python3
"""Time a standalone profile_web.py export in a fresh, foreground Chromium process."""
import argparse
import subprocess
import sys
from pathlib import Path
from time import monotonic

from playwright.sync_api import sync_playwright

from profile_result import check
from check_web_startup import launch_flags
from check_web_upgrade import require, serve


def process_rss(session):
    # Preserve process identity. Shared pages make aggregate RSS misleading.
    samples = {}
    for proc in session.send("SystemInfo.getProcessInfo")["processInfo"]:
        if proc["type"] in ("browser", "GPU", "renderer"):
            try:
                if sys.platform == "darwin":
                    size = subprocess.check_output(["ps", "-o", "rss=", "-p", str(proc["id"])], text=True)
                    samples[f"{proc['type']}-{proc['id']}"] = int(size)
                    continue
                status = Path(f"/proc/{proc['id']}/status").read_text()
                samples[f"{proc['type']}-{proc['id']}"] = int(status.split("VmRSS:")[1].split()[0])
            except (OSError, IndexError, ValueError, subprocess.SubprocessError):
                continue
    return samples


def run(args):
    require("window.profileConfig=" in (args.web / "index.html").read_text(), "Expected profile export")
    flags = [] if args.system_gpu else launch_flags(args.headed)
    flags.append("--autoplay-policy=no-user-gesture-required")
    with serve(args.web) as (origin, _), sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=args.chromium, headless=not (args.headed or args.system_gpu), args=flags)
        session = browser.new_browser_cdp_session()
        page = browser.new_page(viewport={"width": 720, "height": 420}, has_touch=True)
        page.bring_to_front()
        lines = []

        def record(message):
            line = message.text
            if line.startswith(("ERROR:", "SCRIPT ERROR:")):
                fail(line)
            elif line.startswith(("PROFILE ", "ROUTE ")) or message.type == "error":
                lines.append(line)
                print(round((monotonic() - start) * 1000), line, flush=True)

        page.on("console", record)
        def fail(error):
            print("Page error", error, flush=True)
            lines.append("PROFILE FAILED " + str(error))

        page.on("pageerror", fail)
        start = monotonic()
        page.goto(origin + "/index.html")
        config = page.evaluate("() => [profileConfig.mode,profileConfig.seconds]")
        graphics = session.send("SystemInfo.getInfo")["gpu"]["auxAttributes"]
        print(browser.version, flags, config, graphics.get("glRenderer"), flush=True)
        if args.system_gpu:
            print("Graphics features", session.send("SystemInfo.getInfo")["gpu"]["featureStatus"])
        measured = 0
        while not any(line.startswith(("PROFILE COMPLETE", "PROFILE FAILED")) for line in lines):
            require(monotonic() - start < config[1] + 300, "Profile completion timeout")
            page.wait_for_timeout(250)
            samples = sum(line.startswith("PROFILE SAMPLE ") for line in lines)
            if samples > measured:
                print("Process RSS KiB", samples, process_rss(session), flush=True)
                measured = samples
        browser.close()
    check(lines, config[0], args.baseline)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("--chromium", default="/usr/bin/chromium")
    display = parser.add_mutually_exclusive_group()
    display.add_argument("--headed", action="store_true")
    display.add_argument("--system-gpu", action="store_true",
                         help="Run headed with the browser's default graphics backend")
    parser.add_argument("--baseline", action="store_true", help="Collect comparison without gating on speed")
    run(parser.parse_args())
