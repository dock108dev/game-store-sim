import json
import unittest

from profile_result import check


class ProfileResultTests(unittest.TestCase):
    def busy(self, percent=95, seconds=600):
        result = {"seconds": seconds, "percent_within_33_3_ms": percent,
                  "samples": 30000, "p50_ms": 17, "p95_ms": 24, "max_ms": 968}
        checkout = dict(result, seconds=3, samples=179, percent_within_33_3_ms=92.18, p95_ms=43)
        actions = [dict(command=cmd, receipts=i//2, copies=40-i//2, input_to_draw_us=20000)
                   for i, cmd in enumerate(["close"] + ["scan", "sale"]*3)]
        return ['PROFILE SAMPLE {"phase":"store"}', 'PROFILE PAUSE 2000000 us',
                'PROFILE SAMPLE {"phase":"cup","feed_distances":[1,2]}',
                'PROFILE SAMPLE {"phase":"cup","feed_distances":[2,4]}',
                "PROFILE DEMO 24 passed 1", "PROFILE SUMMARY " + json.dumps(dict(overall=result, checkout=checkout, checkout_actions=actions)), "PROFILE COMPLETE"]

    def test_phase_miss_cannot_hide_in_aggregate(self):
        from contextlib import redirect_stdout
        from io import StringIO
        report = StringIO()
        with redirect_stdout(report):
            check(self.busy(98.27), "busy")
        self.assertIn("Checkout below", report.getvalue())
        with self.assertRaisesRegex(ValueError, "checkout inputs"):
            check([s.replace('"copies": 37', '"copies": 38') for s in self.busy()], "busy")

    def test_missing_workload_or_frozen_feed(self):
        for i in range(5):
            lines = self.busy()
            del lines[i]
            with self.assertRaisesRegex(ValueError, "Missing store"):
                check(lines, "busy")
        lines = self.busy()
        lines[3] = lines[3].replace("[2,4]", "[2,2]")
        with self.assertRaisesRegex(ValueError, "movement"):
            check(lines, "busy")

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
