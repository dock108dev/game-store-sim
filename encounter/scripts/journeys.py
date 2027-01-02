"""Count distinct player outcomes from a single exported candidate per target."""
import argparse
import json
import os
from pathlib import Path

PLATFORMS = ("chromium", "webkit")
IDS = {f"{n:02}" for n in range(1, 21)}
STATES = {"passed", "failed", "blocked", "flaky", "skipped", "missing"}


def inventory():
    rows = json.loads(Path(__file__).with_name("journeys.json").read_text())
    if len(rows) != len(IDS) or {r["id"] for r in rows} != IDS:
        raise ValueError("Duplicate or missing journey")
    for row in rows:
        if row["platforms"] != list(PLATFORMS) or row["critical"] != (int(row["id"]) <= 13):
            raise ValueError("Missing platform or incorrect priority")
        if not all(row[k] for k in ("owner", "runner", "fixture", "outcome", "method", "evidence")):
            raise ValueError("Incomplete journey definition")
    return rows


def collect(directory, platform, revision, suite, evidence, attempt):
    records = {}
    for path in directory.rglob("*.result"):
        key = path.stem
        state = path.read_text().strip()
        if key not in IDS | {"booking"} or key in records or state not in STATES:
            raise ValueError(f"Invalid or duplicate outcome {key}")
        records[key] = state
    return dict(platform=platform, revision=revision, suite=suite, evidence=evidence,
                attempt=attempt, records=records)


def score(parts, platform, revision):
    if platform not in PLATFORMS or not revision:
        raise ValueError("Expected platform and revision")
    rows = inventory()
    expected = {row["id"]: row["suites"][platform] for row in rows}
    expected["booking"] = "services"
    seen = {}
    for part in parts:
        if part["platform"] != platform or part["revision"] != revision:
            raise ValueError("Mixed platforms, revisions or missing evidence")
        for key, state in part["records"].items():
            if key not in IDS | {"booking"} or key in seen or state not in STATES:
                raise ValueError(f"Invalid or duplicate outcome {key}")
            if part["suite"] != expected[key] or not part["evidence"]:
                raise ValueError(f"Unexpected suite or missing evidence for {key}")
            if part["attempt"] != 1 and state == "passed":
                state = "flaky"
            seen[key] = (state, part)
    results = []
    for row in rows:
        key = row["id"]
        required = [key] + (["booking"] if key == "18" else [])
        checks = [seen.get(k, ("missing", {})) for k in required]
        state = next((s for s, _ in checks if s != "passed"), "passed")
        results.append(dict(row, status=state, input="pointer / keyboard via exported canvas",
                         build="Godot 4.6.2 Standard Web", revision=revision, platform=platform,
                         attempts=[dict(suite=p.get("suite"), first=s if p.get("attempt")==1 else "unknown",
                                        retry=p.get("attempt") if p.get("attempt", 1)>1 else None,
                                        evidence=p.get("evidence"), status=s) for s,p in checks]))
    passed = [r for r in results if r["status"] == "passed"]
    critical = sum(r["critical"] for r in passed)
    return dict(platform=platform, revision=revision, critical=critical, passed=len(passed),
                percent=len(passed)*5, qualified=critical == 13 and len(passed) >= 18, rows=results)


def markdown(summary):
    lines = [f"## {summary['platform']} · {summary['passed']}/20 ({summary['percent']}%) "
             f"· {summary['critical']}/13 critical",
             f"Tested `{summary['revision']}`. Journey coverage only. Review #166 and #171 separately.",
             "", "| ID | Result | Method | Expected outcome | Evidence |", "|---|---|---|---|---|"]
    for r in summary["rows"]:
        evidence = " ".join(f"[{a['suite']}]({a['evidence']})" for a in r["attempts"] if a["evidence"])
        lines.append(f"| {r['id']} | {r['status']} | {r['method']} | {r['outcome']} | {evidence} |")
    return "\n".join(lines)+"\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=PLATFORMS)
    parser.add_argument("directory", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--revision", default=os.getenv("GITHUB_SHA"), required=not os.getenv("GITHUB_SHA"))
    parser.add_argument("--suite")
    parser.add_argument("--evidence")
    parser.add_argument("--require", action="store_true")
    parser.add_argument("--diagnostic-only", action="store_true")
    args = parser.parse_args()
    if args.suite:
        result = collect(args.directory, args.platform, args.revision, args.suite,
                         args.evidence, int(os.getenv("GITHUB_RUN_ATTEMPT", "1")))
    else:
        parts = [json.loads(p.read_text()) for p in args.directory.rglob("part-*.json")]
        result = score(parts, args.platform, args.revision)
        report = markdown(result)
        print(report)
        if "GITHUB_STEP_SUMMARY" in os.environ:
            with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as stream:
                stream.write(report)
    args.output.write_text(json.dumps(result, indent=2, ensure_ascii=False)+"\n")
    if not args.suite and ((not result["passed"] and not args.diagnostic_only) or (args.require and not result["qualified"])):
        raise SystemExit("Missing gameplay or insufficient journey coverage")


if __name__ == "__main__":
    main()
