"""Compare two reviewed, same-platform captures produced by check_visual.py or Duo.

Use separate comparisons per renderer. Both arguments are directories of PNGs.
For browser evidence use --width 402 or --width 1280. Omit it for WKWebView.
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

STAGES = (
    "opening", "long", "catalog", "blocked", "designer", "signed", "expanded", "remodeled",
    "expanded-left", "expanded-right", "zip-window-left", "zip-window-right", "full", "left", "right",
    "left-till", "right-till", "current-rent", "next-rent", "moved-checkout",
    *(f"{product}-{view}" for product in ("gx", "arc", "zip", "curb")
      for view in ("front", "back", "shelf", "checkout")),
)


def difference(before, after, label):
    if before.size != after.size:
        raise ValueError(f"Drawing dimensions changed at {label}: {before.size} -> {after.size}")
    w, h = before.size
    # Compare stable content. Retain full images for reviewing animation.
    region = (0, 0, w, h)
    if label.endswith("-checkout"):
        region = (0, h // 2, w, h)  # scanned goods and payment, below faces
    elif label.endswith("-till"):
        region = (0, 2 * h // 3, w, h)  # scanner and buttons below moving shoppers
    elif label.endswith("-back"):
        region = (0, 0, w, int(h * .90))  # omit variable hover on Flip
    elif label == "next-rent":
        # Camera is still traveling away from the till. Match the rent strip.
        bounds = (.04, .024, .45, .074) if w < h else (.014, .026, .25, .072)
        region = tuple(round(x * axis) for x, axis in zip(bounds, (w, h, w, h)))

    def soften(image):
        return image.crop(region).convert("RGB").filter(ImageFilter.GaussianBlur(1))
    delta = ImageChops.difference(soften(before), soften(after))
    # Keep a local missing label visible even in an otherwise identical frame.
    cols, rows = max(1, delta.width // 24), max(1, delta.height // 24)
    tiles = delta.resize((cols, rows), Image.Resampling.BOX)
    return max(high for _, high in tiles.getextrema())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--width", choices=("402", "1280"))
    args = parser.parse_args()
    changes = {}
    for label in STAGES:
        filename = ((args.width + "-") if args.width else "") + label + ".png"
        with Image.open(args.reference / filename) as old, Image.open(args.candidate / filename) as new:
            changes[label] = difference(old, new, label)
    print(json.dumps(changes, sort_keys=True))
    review = [k for k, v in changes.items() if v > 32]
    if review:
        raise SystemExit("Review visual changes: " + ", ".join(review))


if __name__ == "__main__":
    main()
