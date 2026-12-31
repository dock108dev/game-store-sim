#!/usr/bin/env python3
"""Compare an Xcode-built Simulator app to its single-threaded Godot Web export."""

import argparse
import hashlib
from pathlib import Path
import plistlib

from export_ios import check_permissions


# Shop Web, Godot 4.6.2 Standard. Both worklets are fetched after the initial page.
WEB_FILES = {
    "index.html", "index.js", "index.wasm", "index.pck",
    "index.audio.position.worklet.js", "index.audio.worklet.js",
    "index.png", "index.apple-touch-icon.png", "index.icon.png",
}


def web_manifest(directory):
    entries = {path.name for path in directory.iterdir()}
    if entries != WEB_FILES:
        raise ValueError(f"Unexpected Web manifest in {directory}: {sorted(entries ^ WEB_FILES)}")
    result = {}
    for name in sorted(entries):
        path = directory / name
        if path.is_symlink() or not path.is_file() or not path.stat().st_size:
            raise ValueError(f"Missing, linked or empty Web resource: {name}")
        result[name] = hashlib.sha256(path.read_bytes()).hexdigest()
    return result


def check_simulator_package(app, source, bundle):
    settings = plistlib.loads((app / "Info.plist").read_bytes())
    check_permissions(settings)
    if settings.get("CFBundleIdentifier") != bundle:
        raise ValueError("Simulator app identity changed")
    if settings.get("CFBundleSupportedPlatforms") != ["iPhoneSimulator"]:
        raise ValueError("Expected an iOS Simulator app")
    # The replay://shop storage lease relies on a single WebView.
    if settings.get("UIApplicationSceneManifest", {}).get("UIApplicationSupportsMultipleScenes") is not False:
        raise ValueError("The Simulator shop must explicitly disallow multiple windows")
    expected = web_manifest(source)
    actual = web_manifest(app / "web")
    for name, digest in expected.items():
        if actual[name] != digest:
            raise ValueError(f"Packaged Web resource differs from export: {name}")
        print(digest, name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("web_export", type=Path)
    parser.add_argument("bundle")
    args = parser.parse_args()
    check_simulator_package(args.app, args.web_export, args.bundle)
