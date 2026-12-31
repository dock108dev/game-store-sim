import json
import unittest

from profile_result import check


class ProfileResultTests(unittest.TestCase):
    def busy(self, percent=95, seconds=600):
        result = {"seconds": seconds, "percent_within_33_3_ms": percent}
        return ["PROFILE SUMMARY " + json.dumps({"overall": result}), "PROFILE COMPLETE"]

    def test_only_baseline_can_miss_budget(self):
        check(self.busy(), "busy")
        check(self.busy(94.999), "busy", baseline=True)
        with self.assertRaisesRegex(ValueError, "require 95%"):
            check(self.busy(94.999), "busy")

    def test_reject_short_ambiguous_and_broken_runs(self):
        for lines in (self.busy(seconds=599.99), self.busy() * 2, ["PROFILE COMPLETE"],
                      self.busy() + ["SCRIPT ERROR: failure"], self.busy(float("nan"))):
            with self.assertRaises(ValueError):
                check(lines, "busy")

    def test_incomplete_entry_never_qualifies(self):
        with self.assertRaisesRegex(ValueError, "five warm"):
            check(["PROFILE COMPLETE"], "earned")
