#!/usr/bin/env python3
"""Upgrade and roll back an isolated Chromium shop using ordinary Web exports."""

import argparse
from contextlib import contextmanager
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import shutil
import subprocess
from threading import Thread

import check_migration
from check_simulator_package import WEB_FILES, web_manifest
from check_web_startup import KEY, launch_flags
from simulator_upgrade import diagnostic


# Assign headers from the verified export before accepting any requests.
CONTENT_TYPES = {
    ".html": "text/html",
    ".js": "text/javascript",
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".png": "image/png",
}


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
        for name, digest in manifest.items():
            path = build / name
            files[prefix + name] = (path, digest, CONTENT_TYPES[path.suffix])

    class Assets(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/seed":
                # Storage setup only. No game page or pending lock.
                body, mime = b'<title>Disposable profile</title><link rel="icon" href="data:,">', "text/html"
            elif self.path in files:
                path, expected, mime = files[self.path]
                body = path.read_bytes()
                if hashlib.sha256(body).hexdigest() != expected:
                    self.send_error(500, "Build changed during the check")
                    return
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "max-age=86400, immutable")
            self.end_headers()
            self.wfile.write(body)
            if self.path == "/index.icon.png":
                print("GET", self.path, 200, expected)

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


def capture(page, directory, state):
    from PIL import Image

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
def launch(chromium, args, profile, origin, prefix, label, setup=None, *, same_icon=False):
    context = chromium.launch_persistent_context(
        profile, executable_path=args.chromium, viewport={"width": 720, "height": 420},
        headless=not args.headed, args=launch_flags(args.headed))
    page = context.pages[0]
    page.bring_to_front()
    page.set_default_timeout(90000)
    unexpected = []
    allowed = {origin + prefix + name for name in WEB_FILES} | {origin + "/seed"}
    # Chromium may refresh the previous page's favicon on a profile restart.
    # Only permit that same-origin GET when the two export icons match.
    if same_icon:
        allowed.add(origin + "/index.icon.png")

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
        # Chromium can restore a background game tab alongside about:blank.
        # Release this isolated shop before retiring the process, so a
        # restored tab cannot claim the next launch's Web Lock.
        page.goto("about:blank")
        require(not unexpected, f"Unexpected traffic or page errors: {unexpected}")
    finally:
        context.close()


def storage_failures(args, chromium, origin, prefix, unpaid):
    """Refuse reads, recover a damaged primary and retry after quota exhaustion."""
    broken = '{"truncated":'

    def seed(page):
        page.evaluate("""([key, broken, unpaid]) => {
            localStorage.setItem(key, broken);
            localStorage.setItem(key + '.bak', unpaid);
        }""", [KEY, broken, unpaid])
        # Only deny this origin's shop reads. Leave writes intact to catch a
        # fallback starter shop overwriting the damaged save or its backup.
        page.add_init_script("""{
            const read = Storage.prototype.getItem;
            window.denied = 0;
            window.restoreReads = () => { Storage.prototype.getItem = read; };
            Storage.prototype.getItem = function(key) {
                if (key.startsWith(%s)) {
                    window.denied++;
                    throw new DOMException('Blocked', 'SecurityError');
                }
                return read.call(this, key);
            };
        }""" % json.dumps(KEY))

    profile = args.output / "storage"
    with launch(chromium, args, profile, origin, prefix, "retry", seed) as page:
        def keys(*sequence):
            for key in sequence:
                page.keyboard.press(key)
            frames(page, 3)

        def capture(label):
            if args.capture:
                page.screenshot(path=args.output / (label + ".png"))

        require(page.evaluate("window.denied > 0"), "Did not encounter blocked reads")
        keys("e")
        capture("denied")
        page.evaluate("window.restoreReads()")
        require(page.evaluate("() => ({...localStorage})") == {KEY: broken, KEY + ".bak": unpaid},
                "Changed the shop while reads were unavailable")
        keys("Tab", "Enter")  # Try again
        capture("corrupt")
        keys("Tab", "Tab", "Enter")  # Offer recovery
        require(page.evaluate("k => localStorage.getItem(k)", KEY) == broken, "Recovered without consent")
        keys("Tab", "Tab", "Enter")  # Confirm
        require(page.evaluate("k => localStorage.getItem(k+'.damaged')", KEY) == broken,
                "Lost damaged original")
        require(ledger(page, 0)["customers"]["day1-00"]["scanned"] == 1, "Lost unpaid scan")

        # Use the same bounded pressure probe on both engines. Keep its
        # report even if a missing action never reaches the save boundary.
        page.add_script_tag(path=Path(__file__).parent / "duo/pressure.js")
        page.evaluate("""key => {
            window.attempts = [];
            window.pressure = observePressure(key, detail => attempts.push(detail));
        }""", KEY)
        try:
            keys("e")
            page.wait_for_function("pressure.attempted()", timeout=15000)
            page.evaluate("pressure.verify()")
            ledger(page, 0)
            keys("Escape")
            capture("full")
        finally:
            print("STORAGE", json.dumps(page.evaluate("attempts")))
            page.evaluate("pressure.release()")
        keys("Tab", "Tab")
        ledger(page, 0)
        keys("Enter")  # Retry save without repeating payment
        paid = ledger(page, 1)
        print("PASS denied reads, corrupt primary, real quota exhaustion and retry")
    cold_sales(args, chromium, origin, prefix, profile, "retry-paid", paid)
    print("PASS quota retry survived two cold reopens and a second sale")


def cold_sales(args, chromium, origin, candidate, profile, label, paid, same_icon=False):
    for trial in (1, 2):
        with launch(chromium, args, profile, origin, candidate, f"{label}-{trial}", same_icon=same_icon) as page:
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


def split_refund(args, chromium, origin, prefix):
    """Run the same keyboard trial as the Simulator, including a cold reopen."""
    script = diagnostic(args.engine, "split")

    def install(page):
        page.add_init_script("""if (location.pathname.endsWith('/index.html')) {
            window.results = [];
            window.report = message => results.push(message);
        """ + script + "\n}")

    for label, outcome in (("split", "PASS split refunded"), ("split-cold", "PASS refunded shop reopened")):
        with launch(chromium, args, args.output / "split", origin, prefix, label, install) as page:
            page.evaluate("void window.shopReady()")
            page.wait_for_function("results.some(message => /^(PASS|FAIL) /.test(message))", timeout=180000)
            results = page.evaluate("window.results")
            print(*results, sep="\n")
            require(results and results[-1].startswith(outcome), "Unexpected refund result")


def exercise(args, chromium, origin, prefixes, original):
    base, candidate = prefixes
    same_icon = (args.base / "index.icon.png").read_bytes() == (args.candidate / "index.icon.png").read_bytes()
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

    with launch(chromium, args, profile, origin, candidate, "upgrade", after_exit, same_icon=same_icon) as page:
        require(ledger(page, 0)["items"] == unpaid["items"], "Stock changed on upgrade")
        require(saved(page)["customers"]["day1-00"]["scanned"] == 1, "Lost unpaid scan")
        point = capture(page, args.output, "upgrade-unpaid")
        page.mouse.move(*point)
        page.mouse.down()
        page.set_viewport_size({"width": 390, "height": 844})
        frames(page, 5)
        page.mouse.up()
        frames(page, 3)
        require(ledger(page, 0)["customers"]["day1-00"]["scanned"] == 1, "Stale release charged")
        page.set_viewport_size({"width": 720, "height": 420})
        frames(page, 5)
        interact(page, "d.sold === 1")
        paid = ledger(page, 1)
    cold_sales(args, chromium, origin, candidate, profile, "paid", paid, same_icon)
    rollback = args.output / "rollback"
    shutil.copytree(backup, rollback)

    def check_original(page):
        require(page.evaluate("() => ({...localStorage})") == pending, "Rollback data changed")

    with launch(chromium, args, rollback, origin, base, "rollback", check_original) as page:
        ledger(page, 0)
        interact(page, "d.sold === 1")
        ledger(page, 1)
    storage_failures(args, chromium, origin, candidate, pending[KEY])
    split_refund(args, chromium, origin, candidate)


def main():
    from playwright.sync_api import sync_playwright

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
