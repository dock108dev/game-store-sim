"""Compare complete, rendered week traces without exporting any business files."""
import argparse
from pathlib import Path

# The scripted week adds one explicit confirmation per supplier order,
# including three separate purchases on Day 4.
PAYMENTS = [(2, 90), (3, 2), (4, 16), (4, 4), (4, 8), (6, 10), (7, 18)]
TAPS = 142 + len(PAYMENTS)


def compare_records(lines, reference=None):
    if not any(line.startswith("TAP ") for line in lines):
        raise ValueError("No player actions. Check renderer startup and the first visible frame")
    payments = [line for line in lines if line.startswith("TAP ") and " pay_order_ " in line]
    if payments != [f"TAP {day} pay_order_ Pay ${price}" for day, price in PAYMENTS]:
        raise ValueError("Unexpected supplier payment sequence")
    for tag, count in (("TAP ", TAPS), ("AUDIO ", 41), ("REPORT ", 7), ("RECEIPT ", 15)):
        current = [line for line in lines if line.startswith(tag)]
        if len(current) != count:
            raise ValueError(f"Expected {count} {tag.strip()} entries, got {len(current)}")
        if reference is not None:
            expected = [line for line in reference if line.startswith(tag)]
            if expected != current:
                raise ValueError(f"{tag.strip()} differs from continuous week")


def verify_variant(lines, option, label):
    if [line.split()[-1] for line in lines if line.startswith("RUN ")] != [option]:
        raise ValueError(f"{label}: expected exactly one launch with {option}")
    if sum(line.startswith("READY ") for line in lines) != 1:
        raise ValueError(f"{label}: no unique visible shop at startup")
    if sum(line.startswith("PASS Day 8 $185, receipts 15 ") for line in lines) != 1:
        raise ValueError(f"{label}: missing or repeated Day 8 completion")


def simulator_lines(path):
    if not path.is_file():
        raise ValueError(f"{path.name}: missing launch log")
    raw = path.read_text(errors="replace").splitlines()
    lines = [line[3:] for line in raw if line.startswith("RJ ")]
    for line in raw:
        if any(mark in line for mark in ("gpuProcessExited", "Replay Junction stopped:", "RJ FAIL ",
                                        "RJ STOP ", "RJ ERROR ", "RJ context lost ")):
            raise ValueError(f"{path.name}: {line}")
    return lines


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("continuous", type=Path)
    parser.add_argument("variants", type=Path, nargs=2)
    args = parser.parse_args()
    base = None
    for variant, option in zip([args.continuous, *args.variants], ("[]", '["--original-reload"]', '["--reload"]')):
        lines = simulator_lines(variant)
        verify_variant(lines, option, variant.name)
        compare_records(lines, base)
        if base is None:
            base = lines
        print(f"PASS {variant.name} matched {TAPS} actions including {len(PAYMENTS)} payments, "
              "41 cues, 7 reports and 15 receipts")
