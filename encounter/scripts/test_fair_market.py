import unittest

from fair_market import STRESS_POLICIES, POLICIES, grouped, summarize


class MatchedWorlds(unittest.TestCase):
    def setUp(self):
        self.rows = []
        for shop in dict.fromkeys(POLICIES + STRESS_POLICIES):
            for world, profit in [(1, 0), (2, 200)]:
                if shop == "reader":
                    profit = 100
                self.rows.append({"policy": shop, "seed": world, "day": 28, "failed_day": 7 if world == 1 else 0,
                                  "elapsed": 7 if world == 1 else 28, "profit": profit, "cash": 50, "stock": 90,
                                  "promises": world, "broken": 1, "pending": 0, "no_shows": 0,
                                  "draw": 0, "missed": 1, "lean_days": 0, "shortages": 0, "recovered": 0,
                                  "costs": 1000, "stock_sum": 800 if world == 1 else 2900})

        self.stress = [r for r in self.rows if r["policy"] in STRESS_POLICIES]
        self.rows = [r for r in self.rows if r["policy"] in POLICIES]

    def test_pair_by_seed_preserve_zero_and_failed(self):
        lines = list(summarize(self.rows[::-1], [1, 2], [28]))
        self.assertIn("| reader | 1 | 1.00 | 1.00 | 0.50 | 0.90 | 10.00 | 0.00 | 1.41 | 1 | 0 |", lines)
        self.assertIn("| guide | 1 | 1.00 | 0.00 | 0.50 | 0.90 | 10.00 | 0.00 | 0.00 | 0 | 2 |", lines)

    def test_incomplete_or_duplicate_results_are_errors(self):
        for damaged in [self.rows[:-1], self.rows + self.rows[:1]]:
            with self.assertRaises(ValueError):
                grouped(damaged, [1, 2], [28])

    def test_stress_pairs_with_own_control_and_counts_recoveries(self):
        for row in self.stress:
            if row["policy"].endswith("-tight"):
                row.update(profit=row["profit"] - 500, lean_days=3, recovered=45 if row["seed"] == 2 else 0)
            if row["policy"] == "selective-tight":
                row["profit"] += 100
        lines = list(summarize(self.stress[::-1], [1, 2], [28], STRESS_POLICIES))
        self.assertIn("| selective-tight | 1 | -3.00 | -4.00 | 0.50 | 0.90 | 10.00 | 1.00 | 0.00 | 2 | 0 |", lines)
        self.assertIn("| selective-tight | 0.00 | 1.00 | 0.00 | 3.00 | 1 / 2 |", lines)
        with self.assertRaises(ValueError):
            list(summarize(self.stress[1:], [1, 2], [28], STRESS_POLICIES))
