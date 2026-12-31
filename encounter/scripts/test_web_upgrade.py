"""Check the upgrade server without launching a browser."""

from contextlib import redirect_stdout
from http.client import HTTPConnection
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from urllib.parse import urlsplit

from check_simulator_package import WEB_FILES
from check_web_upgrade import serve


class UpgradeServerTests(unittest.TestCase):
    def test_only_manifest_assets_have_fixed_content_types(self):
        expected = {
            ".html": "text/html", ".js": "text/javascript", ".png": "image/png",
            ".wasm": "application/wasm", ".pck": "application/octet-stream",
        }
        with TemporaryDirectory() as tmp:
            builds = [Path(tmp) / version for version in ("old", "new")]
            for build in builds:
                build.mkdir()
                for name in WEB_FILES:
                    (build / name).write_text(build.name)

            # Host MIME settings must not influence the response headers.
            with (
                redirect_stdout(StringIO()),
                patch("mimetypes.guess_type", return_value=("text/plain", None)),
                serve(*builds) as (origin, prefixes),
            ):
                server = HTTPConnection(urlsplit(origin).netloc, timeout=5)
                self.addCleanup(server.close)
                for build, prefix in zip(builds, prefixes, strict=True):
                    for name in WEB_FILES:
                        with self.subTest(asset=prefix + name):
                            server.request("GET", prefix + name)
                            with server.getresponse() as response:
                                self.assertEqual(response.status, 200)
                                self.assertEqual(response.read(), build.name.encode())
                                self.assertEqual(response.headers.get_all("Content-Type"),
                                                 [expected[Path(name).suffix]])
                server.request("GET", "/index.html%0D%0AX-Test%3Ayes")
                with server.getresponse() as response:
                    self.assertEqual(response.status, 404)
                    self.assertIsNone(response.getheader("X-Test"))
