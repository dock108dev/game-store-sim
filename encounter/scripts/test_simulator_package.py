"""Exercise the post-build checks with disposable bundles, without Xcode."""

import contextlib
import io
from pathlib import Path
import plistlib
import tempfile
import unittest

from check_simulator_package import WEB_FILES, check_simulator_package


class SimulatorPackageTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.app = Path(work.name) / "Duo.app"
        self.source = Path(work.name) / "export"
        self.web = self.app / "web"
        for directory in (self.web, self.source):
            directory.mkdir(parents=True)
            for name in WEB_FILES:
                (directory / name).write_text(name)
        self.bundle = "org.example.shop"
        self.info = {
            "CFBundleIdentifier": self.bundle,
            "CFBundleSupportedPlatforms": ["iPhoneSimulator"],
            "UIApplicationSceneManifest": {"UIApplicationSupportsMultipleScenes": False},
        }

    def verify(self, **changes):
        (self.app / "Info.plist").write_bytes(plistlib.dumps({**self.info, **changes}))
        with contextlib.redirect_stdout(io.StringIO()):
            check_simulator_package(self.app, self.source, self.bundle)

    def test_simulator_identity_and_permissions(self):
        self.verify()
        for field, value in [
                ("NSMicrophoneUsageDescription~ipad", "audio"),
                ("NSLocalNetworkUsageDescription", ""), ("NSBonjourServices", []),
                ("UIBackgroundModes-iphoneos", ["audio"]), ("UIFileSharingEnabled", True),
                ("CFBundleIdentifier", "org.example.other"),
                ("CFBundleSupportedPlatforms", ["iPhoneOS"]),
                ("UIApplicationSceneManifest", {}),
                ("UIApplicationSceneManifest", {"UIApplicationSupportsMultipleScenes": True})]:
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.verify(**{field: value})

    def test_all_resources_even_when_pack_matches(self):
        (self.web / "index.audio.worklet.js").write_text("stale")
        with self.assertRaisesRegex(ValueError, "index.audio.worklet.js"):
            self.verify()
        (self.web / "index.audio.worklet.js").unlink()
        with self.assertRaisesRegex(ValueError, "manifest"):
            self.verify()
        (self.web / "index.audio.worklet.js").write_text("index.audio.worklet.js")
        for directory in (self.web, self.source):
            (directory / "test.js").write_text("stray driver")
        with self.assertRaisesRegex(ValueError, "test.js"):
            self.verify()
