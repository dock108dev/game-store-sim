"""Replay the service, pricing, clerk, challenge and booking routes across process restarts."""
import argparse
from pathlib import Path
import tempfile

from playwright.sync_api import sync_playwright

from check_web_startup import KEY, READY
from check_web_upgrade import frames, require, serve
from export_services import export

# Each group shares one disposable profile through all launches.
GROUPS = [
    [("trade", ()), ("refund", ("10", "14")), ("repair", ("20",))],
    [("flight", ("17",))], [("staff", ("19",))], [("booking", ("booking",))],
]


def run(args, build):
    scripts = Path(__file__).with_name("duo")
    groups = [[("orders", ("04",))], [("catalog", ("05",))], [("rent", ("07",))]] if args.commerce else GROUPS
    cold = "\n".join((scripts / name).read_text() for name in ("checkout.js", "commerce.js" if args.commerce else "services.js"))
    routes = [name for group in groups for name, _ in group]
    failed = []
    with serve(args.web, *(build / name for name in routes)) as (origin, prefixes), sync_playwright() as pw:
        paths = dict(zip(["ordinary", *routes], prefixes))
        for group in groups:
            with tempfile.TemporaryDirectory() as profile:
                log = []
                for route, rows in group:
                    status = "failed"
                    try:
                        launch(pw, args, profile, origin + paths[route], route, log)
                        if rows:
                            launch(pw, args, profile, origin + paths["ordinary"], route, log, cold)
                        status = "passed"
                    except Exception as error:
                        print("FAIL", route, error, flush=True)
                        failed.append(route)
                        break
                    finally:
                        (args.output / f"{route}.log").write_text("\n".join(log) + "\n")
                        for row in rows:
                            (args.output / f"{row}.result").write_text(status + "\n")
    require(not failed, f"Failed service routes {failed}")


def launch(pw, args, profile, url, route, log, cold=None):
    label = ("cold-" if cold else "") + route
    expected = "PASS " + ("cold " if cold else "services ") + route + " "
    errors = []

    def observe(message):
        line = message.text
        if message.type == "error" or "ERROR:" in line:
            errors.append(line)
        if line.startswith(("RUN ", "TAP ", "READ ", "RECEIPT ", "REPORT ", "STOP ", "FRAME ", "PASS ", "FAIL ")):
            print(line, flush=True)
            log.append(line)

    with pw.chromium.launch_persistent_context(
            profile, executable_path=args.chromium, headless=not args.headed, has_touch=True,
            args=([] if args.headed else ["--enable-gpu"]) + ["--autoplay-policy=no-user-gesture-required"],
            viewport={"width": 402, "height": 778}) as context:
        page = context.pages[0]
        page.on("console", observe)
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.set_default_timeout(240000)
        try:
            page.goto(url + "index.html")
            if cold:
                page.wait_for_function(READY, arg=KEY)
                frames(page, 5)
                page.evaluate("window.report = line => {console.log(line); window.lastMessage=line}")
                page.evaluate(cold + "\nvoid window.shopReady()")
                page.wait_for_function("/^(PASS|FAIL) /.test(window.lastMessage)")
                require(page.evaluate("lastMessage").startswith(expected), "cold " + route)
            else:
                if route == "catalog":
                    for name, width, height in (("landscape", 778, 402), ("portrait", 402, 778)):
                        page.wait_for_function("name => window.rotateTo === name || replayWeek !== 'running'", arg=name)
                        require(page.evaluate("replayWeek") == "running", "missing " + name)
                        page.set_viewport_size({"width": width, "height": height})
                page.wait_for_function("['passed','failed'].includes(window.replayWeek)")
                require(page.evaluate("replayWeek") == "passed", "diagnostic " + route)
                require(page.evaluate("prefix => replayWeekLog.some(x => x.startsWith(prefix))", expected),
                        "missing completion " + route)
            frames(page, 4)
        finally:
            page.screenshot(path=args.output / (label + ".png"), timeout=10000)
            page.goto("about:blank")
            if errors:
                log.append("FAIL script or runtime error during " + label)
                raise RuntimeError(errors)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--chromium")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--commerce", action="store_true")
    options = parser.parse_args()
    options.output.mkdir(parents=True)
    with tempfile.TemporaryDirectory() as temp:
        export(Path(temp), options.godot, options.commerce)
        run(options, Path(temp))
