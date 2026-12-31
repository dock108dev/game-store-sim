"""Compare complete, rendered week traces without exporting any business files."""
import argparse
from pathlib import Path


def compare_records(lines, reference=None):
    for tag, count in (("TAP ", 142), ("AUDIO ", 41), ("REPORT ", 7), ("RECEIPT ", 15)):
        current = [line for line in lines if line.startswith(tag)]
        if len(current) != count:
            raise ValueError(f"Expected {count} {tag.strip()} entries, got {len(current)}")
        if reference is not None:
            expected = [line for line in reference if line.startswith(tag)]
            if expected != current:
                raise ValueError(f"{tag.strip()} differs from continuous week")


def simulator_lines(path):
    return [line[3:] for line in path.read_text(errors="replace").splitlines() if line.startswith("RJ ")]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("continuous", type=Path)
    parser.add_argument("variants", type=Path, nargs="+")
    args = parser.parse_args()
    base = simulator_lines(args.continuous)
    compare_records(base)
    for variant in args.variants:
        compare_records(simulator_lines(variant), base)
        print(f"PASS {variant.name} matched 142 actions, 41 cues, 7 reports and 15 receipts")
