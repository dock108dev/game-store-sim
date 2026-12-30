import unittest

from fair_market import PICKUP_POLICIES, POLICIES, grouped, summarize


class MatchedWorlds(unittest.TestCase):
    def setUp(self):
        self.rows = []
        for shop in POLICIES:
            for world, profit in [(1, 0), (2, 200)]:
                if shop == "reader":
                    profit = 100
                self.rows.append({"policy": shop, "seed": world, "day": 28, "failed_day": 7 if world == 1 else 0,
                                  "elapsed": 7 if world == 1 else 28, "profit": profit, "cash": 50, "stock": 90,
                                  "promises": world, "broken": 1, "pending": 0, "no_shows": 0,
                                  "bookings": 0, "rushes": 0, "booking_cost": 0, "rush_cost": 0,
                                  "costs": 1000, "stock_sum": 800 if world == 1 else 2900})

    def test_pair_by_seed_preserve_zero_and_failed(self):
        lines = list(summarize(self.rows[::-1], [1, 2], [28]))
        self.assertIn("| reader | 1 | 1.00 | 1.00 | 0.50 | 0.90 | 10.00 | 0.00 | 1.41 | 1 | 0 |", lines)
        self.assertIn("| guide | 1 | 1.00 | 0.00 | 0.50 | 0.90 | 10.00 | 0.00 | 0.00 | 0 | 2 |", lines)

    def test_incomplete_or_duplicate_results_are_errors(self):
        for damaged in [self.rows[:-1], self.rows + self.rows[:1]]:
            with self.assertRaises(ValueError):
                grouped(damaged, [1, 2], [28])

    def test_pickup_summary_requires_both_improvements_in_the_same_world(self):
        rows = [r for r in self.rows if r["policy"] in PICKUP_POLICIES]
        for row in rows:
            if row["policy"] == "keeper":
                row.update(promises=2, broken=0, bookings=1, booking_cost=900)
                if row["seed"] == 2:
                    row["profit"] += 300
        lines = list(summarize(rows[::-1], [1, 2], [28], PICKUP_POLICIES))
        self.assertIn("| keeper | 2.00 | 0.00 | 0.00 | 0.00 | 1.00 | 0.00 | 9.00 | 0.50 | 1.50 | 0 |", lines)
        with self.assertRaises(ValueError):
            list(summarize(rows[1:], [1, 2], [28], PICKUP_POLICIES))
