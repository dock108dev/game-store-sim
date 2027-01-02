"""Clean release smoke. Use an ordinary profile through three process launches."""
import argparse
import io
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image, ImageStat
from playwright.sync_api import sync_playwright

from check_web_startup import KEY, READY
from check_web_upgrade import serve, require, frames


def run(web, output, chromium, headed, record=False):
    output.mkdir(parents=True)
    probe = Path(__file__).with_name("duo").joinpath("opening.js").read_text()
    failures = []
    with serve(web) as (origin, _), sync_playwright() as pw, TemporaryDirectory() as profile:
        for stage in ("stocked", "charged", "reconciled"):
            context = pw.chromium.launch_persistent_context(
                profile, executable_path=chromium, headless=not headed,
                args=[] if headed else ["--enable-gpu"], has_touch=False,
                viewport={"width": 402, "height": 778},
                record_video_dir=output if record else None)
            page = context.pages[0]
            page.set_default_timeout(90000)
            page.on("pageerror", lambda error: failures.append(str(error)))
            page.on("console", lambda msg: failures.append(msg.text) if msg.type == "error"
                    or msg.text.startswith(("ERROR:", "SCRIPT ERROR:")) else None)
            try:
                page.goto(origin + "/seed")
                if stage == "stocked":
                    require(page.evaluate("localStorage.length") == 0, "Expected empty storage")
                page.goto(origin + "/index.html")
                page.wait_for_function(READY, arg=KEY)
                frames(page, 5)
                page.evaluate("window.report = line => {console.log(line); window.lastMessage=line}")
                page.on("console", lambda msg: print(stage, msg.text, flush=True))
                page.evaluate(probe + "\nvoid window.shopReady()")
                page.wait_for_function("/^(PASS|FAIL) /.test(window.lastMessage)")
                msg = page.evaluate("lastMessage")
                require(msg.startswith("PASS " + stage), msg)
                require(not failures, str(failures))
                png = page.locator("canvas").screenshot(path=output / f"{stage}.png")
                with Image.open(io.BytesIO(png)) as screen:
                    require(screen.size == (402, 778) and ImageStat.Stat(screen.convert("L")).stddev[0] > 8,
                            "Blank or partial canvas")
                page.goto("about:blank")
                require(not failures, str(failures))
                if stage != "stocked":
                    (output / ("01.result" if stage == "charged" else "02.result")).write_text("passed\n")
            finally:
                if not (output / f"{stage}.png").exists():
                    page.screenshot(path=output / f"failed-{stage}.png", timeout=5000)
                context.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--chromium")
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--record", action="store_true")
    run(**vars(parser.parse_args()))
