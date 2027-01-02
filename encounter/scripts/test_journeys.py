import unittest

from journeys import IDS, inventory, score


class JourneyTests(unittest.TestCase):
    def test_platform_gate(self):
        records = dict.fromkeys(IDS | {"booking"}, "passed")
        def evaluate(*parts):
            return score(parts, "webkit", "abc")

        def trial(attempt=1):
            parts = {}
            for key, suite in [(r["id"], r["suites"]["webkit"]) for r in inventory()] + [("booking","services")]:
                if key not in records:
                    continue
                part = parts.setdefault(suite, dict(platform="webkit", revision="abc", suite=suite,
                                         attempt=attempt, evidence="synthetic", records={}))
                part["records"][key] = records[key]
            return evaluate(*parts.values())

        self.assertFalse(evaluate()["qualified"])
        self.assertTrue(trial()["qualified"])
        records.update({"20":"skipped", "19":"failed"})
        self.assertEqual(trial()["percent"], 90)
        self.assertTrue(trial()["qualified"])
        del records["booking"]
        self.assertFalse(trial()["qualified"])
        records.update({"booking":"passed", "19":"passed", "01":"blocked"})
        self.assertFalse(trial()["qualified"])
        records["01"] = "passed"
        self.assertEqual(trial(2)["passed"], 0)
        run = dict(platform="webkit", revision="abc", suite="commerce", attempt=1,
                   evidence="synthetic", records={"01":"passed"})
        for parts in [(run,run), (dict(run,suite="timing"),), (dict(run,evidence=""),), (dict(run, revision="other"),), (dict(run, platform="chromium"),)]:
            with self.assertRaises(ValueError):
                evaluate(*parts)
