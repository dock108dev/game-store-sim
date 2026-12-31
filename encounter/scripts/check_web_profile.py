#!/usr/bin/env python3
"""Time a standalone profile_web.py export in a fresh, foreground Chromium process."""
import argparse
import json
from pathlib import Path
from time import monotonic

from playwright.sync_api import sync_playwright

from check_web_startup import launch_flags
from check_web_upgrade import require, serve


def renderer_rss(session):
    # Linux only. Include all renderer processes in this isolated browser.
    totals = []
    for proc in session.send("SystemInfo.getProcessInfo")["processInfo"]:
        if proc["type"] == "renderer":
            try:
                status = Path(f"/proc/{proc['id']}/status").read_text()
                totals.append(int(status.split("VmRSS:")[1].split()[0]))
            except (OSError, IndexError):
                return None
    return sum(totals) if totals else None


def run(args):
    require("window.profileConfig=" in (args.web / "index.html").read_text(), "Expected profile export")
    flags = launch_flags(args.headed) + ["--autoplay-policy=no-user-gesture-required"]
    with serve(args.web) as (origin, _), sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=args.chromium, headless=not args.headed, args=flags)
        session = browser.new_browser_cdp_session()
        page = browser.new_page(viewport={"width": 720, "height": 420}, has_touch=True)
        page.bring_to_front()
        lines = []

        def record(message):
            line = message.text
            if line.startswith(("PROFILE ", "ROUTE ")) or message.type == "error":
                lines.append(line)
                print(round((monotonic() - start) * 1000), line, flush=True)

        page.on("console", record)
        page.on("pageerror", lambda error: lines.append("PROFILE FAILED " + str(error)))
        start = monotonic()
        page.goto(origin + "/index.html")
        config = page.evaluate("() => [profileConfig.mode,profileConfig.seconds]")
        graphics = session.send("SystemInfo.getInfo")["gpu"]["auxAttributes"]
        print(browser.version, flags, config, graphics.get("glRenderer"), flush=True)
        measured = 0
        while not any(line.startswith(("PROFILE COMPLETE", "PROFILE FAILED")) for line in lines):
            require(monotonic() - start < config[1] + 300, "Profile completion timeout")
            page.wait_for_timeout(250)
            samples = sum(line.startswith("PROFILE SAMPLE ") for line in lines)
            if samples > measured:
                print("Renderer RSS KiB", samples, renderer_rss(session), flush=True)
                measured = samples
        browser.close()
    require("PROFILE COMPLETE" in lines and not any("FAILED" in line for line in lines), "Profile failed")
    if config[0] == "earned":
        routes = [json.loads(line[6:]) for line in lines if line.startswith("ROUTE ")]
        require([r["trial"] for r in routes] == list(range(6)), "Incomplete entry trials")
        print("Cold then warm ms", [r["entry_us"] / 1000 for r in routes])
    else:
        summary, = [json.loads(line.split(" ", 2)[2]) for line in lines if line.startswith("PROFILE SUMMARY ")]
        overall = summary["overall"]
        require(overall["seconds"] >= config[1], "Missing active frames")
        require(overall["seconds"] >= 600 and overall["percent_within_33_3_ms"] >= 95,
                "Outside ten-minute frame budget")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("--chromium", default="/usr/bin/chromium")
    parser.add_argument("--headed", action="store_true")
    run(parser.parse_args())
