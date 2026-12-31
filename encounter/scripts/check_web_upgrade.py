#!/usr/bin/env python3
"""Upgrade and roll back an isolated Chromium shop using ordinary Web exports."""

import argparse
from contextlib import contextmanager
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import mimetypes
from pathlib import Path
import shutil
import subprocess
from threading import Thread

from playwright.sync_api import sync_playwright

import check_migration
from check_simulator_package import WEB_FILES, web_manifest
from check_web_startup import KEY, launch_flags


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


@contextmanager
def serve(*builds):
    """Serve the first build at the root and any updates under distinct paths."""
    files = {}
    prefixes = []
    for build in builds:
        manifest = web_manifest(build)
        revision = hashlib.sha256(json.dumps(manifest, sort_keys=True).encode()).hexdigest()
        prefix = "/" if not prefixes else "/" + revision + "/"
        prefixes.append(prefix)
        print(build, "SHA-256", json.dumps(manifest, sort_keys=True))
        for name in manifest:
            files[prefix + name] = (build / name, manifest[name])

    class Assets(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/seed":
                # Storage setup only. No game page or pending lock.
                body, mime = b"<title>Disposable profile</title>", "text/html"
            elif self.path in files:
                path, expected = files[self.path]
                body = path.read_bytes()
                if hashlib.sha256(body).hexdigest() != expected:
                    self.send_error(500, "Build changed during the check")
                    return
                mime = mimetypes.guess_type(self.path)[0] or "application/octet-stream"
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "max-age=86400, immutable")
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    with ThreadingHTTPServer(("127.0.0.1", 0), Assets) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}", prefixes
        finally:
            server.shutdown()
            thread.join()


def frames(page, count=2):
    page.evaluate("""n => new Promise(resolve => {
        function step() { if (--n <= 0) resolve(true); else requestAnimationFrame(step); }
        requestAnimationFrame(step);
    })""", count)


def saved(page):
    return page.evaluate("key => JSON.parse(localStorage.getItem(key))", KEY)


def ledger(page, sold):
    """Compare against the three queued physical copies in the v1 fixture."""
    d = saved(page)
    totals = [7500, 9500, 12100]
    require(d["cash"] == totals[sold] and d["day"] == 1 and d["sold"] == sold,
            f"Unexpected till, day or sales count at sale {sold}")
    require(set(d["items"]) == set(map(str, range(sold + 1, 7))), "Unexpected inventory IDs")
    require(len(d["receipts"]) == sold, "Unexpected receipt count")
    for i, (product, price, cost) in enumerate([("curb", 2000, 800), ("tide", 2600, 1200)]):
        unit = str(i + 1)
        if i < sold:
            receipt = d["receipts"][i]
            require(receipt["id"] == f"day1-0{i}" and len(receipt["lines"]) == 1,
                    "Unexpected receipt identity")
            line = receipt["lines"][0]
            require(line["id"] == unit and receipt["total"] == price, "Wrong copy charged")
        else:
            line = d["items"][unit]
            require(line["location"] == "customer", "Lost queued copy")
        require((line["product"], line["price"], line["cost"]) == (product, price, cost),
                "Price or cost changed")
    print("Day 1", d["cash"], "cents", len(d["items"]), "units", sold, "receipts")
    return d


def interact(page, condition):
    page.keyboard.press("e")
    page.wait_for_function(f"key => {{const d=JSON.parse(localStorage.getItem(key)); return {condition}}}",
                           arg=KEY)


@contextmanager
def launch(chromium, args, profile, origin, prefix, label, setup=None):
    context = chromium.launch_persistent_context(
        profile, executable_path=args.chromium, viewport={"width": 720, "height": 420},
        headless=not args.headed, args=launch_flags(args.headed))
    page = context.pages[0]
    page.set_default_timeout(90000)
    unexpected = []
    allowed = {origin + prefix + name for name in WEB_FILES} | {origin + "/seed"}

    def inspect(request):
        # Godot sets the window icon from a PNG blob owned by this document.
        local_blob = request.url.startswith("blob:" + origin + "/")
        if request.method != "GET" or (request.url not in allowed and not local_blob):
            unexpected.append(request.url)

    context.on("request", inspect)
    page.on("websocket", lambda ws: unexpected.append(ws.url))
    page.on("pageerror", lambda error: unexpected.append(str(error)))
    try:
        if setup:
            page.goto(origin + "/seed")
            setup(page)
        url = origin + prefix
        page.goto(url + "index.html")
        page.wait_for_function("window.rjOwner && !document.getElementById('status')")
        frames(page, 3)
        page.locator("canvas").focus()
        resources = page.evaluate("""() => performance.getEntriesByType('resource')
            .map(r => [r.name, r.transferSize, r.decodedBodySize])""")
        for name in ("index.js", "index.pck", "index.wasm"):
            require(any(row[0] == url + name and row[2] > 0 for row in resources),
                    f"Missing or stale {name}")
        print(label, "PCK transfer and decoded bytes",
              next(row[1:] for row in resources if row[0] == url + "index.pck"))
        yield page
        if args.capture:
            page.screenshot(path=args.output / (label + ".png"))
        require(not unexpected, f"Unexpected traffic or page errors: {unexpected}")
    finally:
        context.close()


def exercise(args, chromium, origin, prefixes, original):
    base, candidate = prefixes
    profile = args.output / "profile"
    backup = args.output / "before-upgrade"

    def seed(page):
        page.evaluate("([k,v]) => localStorage.setItem(k,v)", [KEY, original])

    with launch(chromium, args, profile, origin, base, "baseline", seed) as page:
        interact(page, "d.version === 2 && d.customers['day1-00'].scanned === 1")
        unpaid = ledger(page, 0)
        require(page.evaluate("key => localStorage.getItem(key+'.v1')", KEY) == original,
                "Original v1 bytes lost")
    # Copy only after the browser releases its files. Rollback uses another copy.
    shutil.copytree(profile, backup)
    pending = {}

    def after_exit(page):
        # The unload visibility callback may advance the saved clock.
        pending.update(page.evaluate("() => ({...localStorage})"))
        require(pending.get(KEY + ".v1") == original, "Lost v1 backup on exit")

    with launch(chromium, args, profile, origin, candidate, "upgrade", after_exit) as page:
        require(ledger(page, 0)["items"] == unpaid["items"], "Stock changed on upgrade")
        require(saved(page)["customers"]["day1-00"]["scanned"] == 1, "Lost unpaid scan")
        interact(page, "d.sold === 1")
        paid = ledger(page, 1)
    for trial in (1, 2):
        with launch(chromium, args, profile, origin, candidate, f"paid-{trial}") as page:
            current = ledger(page, 1)
            for field in ("items", "receipts", "service", "upgrades", "hold"):
                require(paid[field] == current[field], f"Changed {field} on paid reopen")
            if trial == 2:
                page.wait_for_function("""key =>
                    JSON.parse(localStorage.getItem(key)).customers['day1-01'].settled""", arg=KEY)
                interact(page, "d.customers['day1-01'].scanned === 1")
                ledger(page, 1)
                interact(page, "d.sold === 2")
                ledger(page, 2)
    rollback = args.output / "rollback"
    shutil.copytree(backup, rollback)

    def check_original(page):
        require(page.evaluate("() => ({...localStorage})") == pending, "Rollback data changed")

    with launch(chromium, args, rollback, origin, base, "rollback", check_original) as page:
        ledger(page, 0)
        interact(page, "d.sold === 1")
        ledger(page, 1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("output", type=Path, help="New directory for disposable browser profiles")
    parser.add_argument("--engine", default="godot")
    parser.add_argument("--chromium", default="/usr/bin/chromium", help="Chromium executable")
    parser.add_argument("--headed", action="store_true", help="Use the host's ANGLE GL display")
    parser.add_argument("--capture", action="store_true")
    args = parser.parse_args()
    version = subprocess.check_output([args.engine, "--version"], text=True).strip()
    if version != "4.6.2.stable.official.71f334935":
        parser.error("Use Godot Standard 4.6.2 and matching templates")
    args.output = args.output.resolve()
    args.output.mkdir()
    pack = args.candidate.resolve() / "index.pck"
    probe = Path(__file__).resolve().with_name("check_ios_pack.gd")
    result = subprocess.run([args.engine, "--headless", "--main-pack", str(pack),
                             "--script", str(probe), "--", str(args.output), "--web"],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=90)
    print(result.stdout, end="")
    require(not result.returncode and "Verified Web shop manifest" in result.stdout
            and "ERROR:" not in result.stdout, "Failed Web pack probe")
    saves = args.output / "v1"
    saves.mkdir()
    old = check_migration.prepare(args.output / "old", True)
    check_migration.run(args.engine, old, "create", saves)
    with serve(args.base.resolve(), args.candidate.resolve()) as (origin, prefixes), sync_playwright() as pw:
        exercise(args, pw.chromium, origin, prefixes, (saves / "open.json").read_text())
    print("PASS Web upgrade, two paid reopens, subsequent sale and rollback")


if __name__ == "__main__":
    main()
