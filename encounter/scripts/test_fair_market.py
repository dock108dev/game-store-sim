import unittest

from fair_market import POLICIES, grouped, summarize


class MatchedWorlds(unittest.TestCase):
    def setUp(self):
        self.rows = []
        for shop in POLICIES:
            for world, profit in [(1, 0), (2, 200)]:
                if shop == "reader":
                    profit = 100
                self.rows.append({"policy": shop, "seed": world, "day": 28, "failed_day": 7 if world == 1 else 0,
                                  "elapsed": 7 if world == 1 else 28, "profit": profit, "cash": 50, "stock": 90,
                                  "costs": 1000, "stock_sum": 800 if world == 1 else 2900})

    def test_pair_by_seed_preserve_zero_and_failed(self):
        lines = list(summarize(self.rows[::-1], [1, 2], [28]))
        self.assertIn("| reader | 1 | 1.00 | 1.00 | 0.50 | 0.90 | 10.00 | 0.00 | 1.41 | 1 | 0 |", lines)
        self.assertIn("| guide | 1 | 1.00 | 0.00 | 0.50 | 0.90 | 10.00 | 0.00 | 0.00 | 0 | 2 |", lines)

    def test_incomplete_or_duplicate_results_are_errors(self):
        for damaged in [self.rows[:-1], self.rows + self.rows[:1]]:
            with self.assertRaises(ValueError):
                grouped(damaged, [1, 2], [28])
