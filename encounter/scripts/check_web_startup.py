#!/usr/bin/env python3
"""Cold Chromium launches of the playable export, using only new profiles."""
import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import sys
from pathlib import Path
from threading import Thread
from time import monotonic

KEY = "replay-junction.shop-floor.v1"
# Observe the engine's own context. A successful new AudioContext by the
# harness would prove neither the game mixer nor the fallback path.
OBSERVE = """
window.observedAudio = [];
window.AudioContext = class extends AudioContext {
    constructor(...args) {
        if (DENY) throw new DOMException('Rejected by startup test', 'NotAllowedError');
        super(...args);
        observedAudio.push(this);
    }
};
"""
READY = """key => {
    if (!window.rjOwner || !localStorage.getItem(key) || document.getElementById('status')) return false;
    const gl = document.getElementById('canvas').getContext('webgl2');
    return gl && !gl.isContextLost() && gl.drawingBufferWidth > 0;
}"""


class Assets(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


def start(browser, url, denied):
    page = browser.new_page(viewport={"width": 720, "height": 420}, has_touch=True)
    page.set_default_timeout(90000)
    page.add_init_script(OBSERVE.replace("DENY", json.dumps(denied)))
    begin = monotonic()
    page.goto(url)
    result = {"condition": "denied" if denied else "normal", "version": browser.version}
    if denied:
        retry = page.get_by_role("button", name="Reopen without sound")
        retry.wait_for()
        result["retry_ms"] = round((monotonic() - begin) * 1000)
        with page.expect_navigation():
            retry.click()
    page.wait_for_function(READY, arg=KEY)
    page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve())))")
    result["ready_ms"] = round((monotonic() - begin) * 1000)
    before = page.evaluate("key => JSON.parse(localStorage.getItem(key))", KEY)
    assert before["cash"] == 7500 and len(before["items"]) == 6
    assert all(item["location"] == "box" for item in before["items"].values())
    page.keyboard.press("e")
    page.wait_for_function("""key => Object.values(JSON.parse(localStorage.getItem(key)).items)
        .every(item => item.location === 'backroom')""", arg=KEY)
    result["unpacked_ms"] = round((monotonic() - begin) * 1000)
    audio = page.evaluate("""() => ({
        unavailable: !window.AudioContext && !window.webkitAudioContext,
        contexts: observedAudio.map(ctx => [ctx.state, ctx.currentTime])
    })""")
    result.update(audio)
    if denied:
        assert audio["unavailable"] and not audio["contexts"] and page.url == url
    else:
        assert len(audio["contexts"]) == 1 and audio["contexts"][0][0] == "running"
        page.wait_for_function("t => observedAudio[0].currentTime > t", arg=audio["contexts"][0][1])
    return result


def launch_flags(headed):
    if headed and sys.platform == "darwin":
        return []  # Default ANGLE Metal path, matching the hosted timing run.
    return (["--use-gl=angle", "--use-angle=gl", "--ignore-gpu-blocklist", "--enable-gpu"]
            if headed else ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])


def main():
    from playwright.sync_api import sync_playwright

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("--chromium", default="/usr/bin/chromium", type=Path)
    parser.add_argument("--headed", action="store_true", help="Use the host's ANGLE GL display")
    parser.add_argument("--runs", type=int, default=5)
    args = parser.parse_args()
    if args.runs < 1 or not (args.web / "index.html").is_file():
        parser.error("Expected a Web export and at least one run per condition")
    flags = launch_flags(args.headed)
    failed = False
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Assets, directory=args.web)) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        url = f"http://127.0.0.1:{server.server_port}/index.html"
        with sync_playwright() as pw:
            for denied in (False, True):
                for n in range(args.runs):
                    browser = pw.chromium.launch(executable_path=str(args.chromium),
                                                 headless=not args.headed, args=flags)
                    try:
                        print(json.dumps({"trial": n+1, **start(browser, url, denied)}), flush=True)
                    except Exception as error:
                        import traceback
                        traceback.print_exc()
                        failed = True
                        print(f"FAILED trial {n+1} denied={denied}: {error!r}", flush=True)
                    finally:
                        browser.close()
        server.shutdown()
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
