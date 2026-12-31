#!/usr/bin/env python3
"""Play an earned cup and reopen the ordinary Web export for a new sale."""
import argparse
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from check_web_startup import KEY
from check_web_upgrade import frames, interact, launch, require, saved, serve


def check_cup(args, chromium, origin, prefix):
    source = args.checkpoint.read_text(encoding="utf-8")
    initial = json.loads(source)
    gear = initial["demo"]
    require(initial["day"] == 66 and initial["booked"] == 12 and initial["cash"] == 8520
            and initial["event"] == "cup" and gear == ["104", "44", "193", "195"],
            "Use test_growth.gd's earned Day 66 pre-cup.json")
    profile = args.output / "profile"

    def seed(page):
        page.evaluate("([key,value]) => localStorage.setItem(key,value)", [KEY, source])

    with launch(chromium, args, profile, origin, prefix, "after-cup", seed) as page:
        interact(page, "d.phase === 'closing'")
        for delay, name in ((5, "race-start"), (15, "race-progress")):
            frames(page, delay)
            if args.capture:
                page.screenshot(path=args.output / f"{name}.png")
            race = saved(page)
            require(race["phase"] == "closing" and race["day"] == 66 and not race["event_done"]
                    and race["booked"] == 12 and race["cash"] == 8520 and race["demo"] == gear,
                    f"Race state changed during {name}")
        page.mouse.click(488, 384)  # Finish +$84
        frames(page, 4)
        paid = saved(page)
        require(paid["event_done"] and paid["attendance"] == 12 and paid["cash"] == 16920
                and paid["event_income"] == 8400 and paid["cups"] == initial["cups"] + 1,
                "Unexpected cup settlement")
        interact(page, "d.phase === 'report'")
        report = saved(page)
        require(report["cash"] == 16920 and not report["demo"], "Repeated payout or held equipment")
        for unit in gear:
            expected = dict(initial["items"][unit], location="backroom")
            require(report["items"][unit] == expected, "Equipment mismatch: " + unit)
        frames(page, 3)
        page.mouse.move(350, 232)
        page.mouse.wheel(0, 4000)
        frames(page, 5)
        page.mouse.click(350, 324)  # Start day 67
        frames(page, 4)
        morning = saved(page)
        require(morning["day"] == 67 and morning["cash"] == 16920, "Unexpected next morning")
        print("One $84 settlement, closing cash $169.20, returned", gear)

    with launch(chromium, args, profile, origin, prefix, "next-sale") as page:
        require(saved(page) == morning, "Cold reopen changed the business")
        if any(unit["location"] == "box" for unit in morning["items"].values()):
            interact(page, "!Object.values(d.items).some(unit => unit.location === 'box')")
        frames(page, 4)
        page.mouse.click(480, 384)  # Open shop
        page.wait_for_function("""key => {
            const d = JSON.parse(localStorage.getItem(key));
            return d.queue.length && d.customers[d.queue[0]].settled;
        }""", arg=KEY, timeout=180000)
        waiting = saved(page)
        buyer = waiting["customers"][waiting["queue"][0]]
        require(buyer["name"] == "Kit" and buyer["basket"] == ["184"] and buyer["offer"] == 2700,
                "Expected Kit buying #184 for $27")
        for n, _ in enumerate(buyer["basket"], 1):
            interact(page, f"d.customers[d.queue[0]].scanned === {n}")
            require(saved(page)["cash"] == 16920, "Scan moved the till")
        interact(page, "d.receipts.length === 1")
        sold = saved(page)
        receipt = sold["receipts"][0]
        require([line["id"] for line in receipt["lines"]] == buyer["basket"]
                and receipt["name"] == "Kit" and receipt["total"] == 2700 and sold["cash"] == 19620
                and receipt["lines"][0]["cost"] == waiting["items"]["184"]["cost"]
                and "184" not in sold["items"],
                "Next sale has wrong copies or tender")
        print("Day 67", receipt["name"], receipt["total"], "cents", buyer["basket"], "till", sold["cash"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("checkpoint", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--chromium", default="/usr/bin/chromium")
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--capture", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True)
    with serve(args.web.resolve()) as (origin, prefixes), sync_playwright() as pw:
        check_cup(args, pw.chromium, origin, prefixes[0])


if __name__ == "__main__":
    main()
