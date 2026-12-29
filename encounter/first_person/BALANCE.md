# Replay Junction • What makes the used rack worth $55?

Serve Blair a tested Curb on Sunday. With a second rack, check **Desk → Supplier** on Monday. Blair recommends the shop to Nell. She wants Tidebound Atlas for at most $26. Order on Monday if necessary and put a used game on the second rack before opening Tuesday. Nell explains the connection at the register. Another shopper can still buy the last copy first. After a stockout, high price or early close, Nell will try once more on Thursday. Wednesday is enough time to order an ordinary $12 refill.

The referral uses existing visit history, adds no reserved stock and grants no cash. [The eligibility rules](regulars.gd) run at admission. [Targeted tests](test_referral.gd) vary Blair’s outcome, the display, the price one cent above budget, reopening during scanning and the next visit.

## Reproduce

Run from the repository root with Godot 4.6.2 Standard on PATH. Pass `--engine /path/to/godot` if needed. Each command uses disposable state. The first also needs the baseline Git object. Remove `--trace` for summaries. Money in the JSON lines is in cents.

```sh
python3 encounter/scripts/simulate_weeks.py --baseline --trace
python3 encounter/scripts/simulate_weeks.py --trace
python3 encounter/scripts/simulate_weeks.py --recovery --trace
godot --headless --path encounter --script res://first_person/test_referral.gd
```

Synthetic runs for #22, #30, #31 and #33 use [the public shop actions](../scripts/simulate_week.gd), guide prices and seeds 1–30 for each current policy. Each day closes, saves, reloads, checks the till and rejects duplicate settlement. The historical scripts come from `42e1aaa2`. Their fill, rack and two-day routes matched 35/35, 35/35 and 7/28 sales, reopening with $561, $506 and $60 respectively. All 155 week records from the original #44 model at `003f8bda`, including its controls, matched a local combination of #43–46 before this change.

## January campaign

The expanded assortment changes demand, so keep these samples separate from the earlier week. Using the policies above on the January build with Godot 4.6.2, all three active routes paid Tuesday rent for seeds 1–30.

| Policy | Median closing cash | Median gross | Median repeat sales | Median reputation |
| --- | ---: | ---: | ---: | ---: |
| Hardware | $167 | $228 | 4 | 15 |
| Used | $115.20 | $237.30 | 9 | 17 |
| Small | $115 | $176 | 4 | 13 |

The used rack attracts more traffic and takes cash up front. Seven additional margins of $8 would cover its $55 price, but real margins vary. Only 11 of 30 paired runs gained seven or more used sales compared with cash trading without the rack. Median cash difference was minus $4.50, with median gross improvement of $45.10. A shop that stopped trading after Thursday could cover week one in all 30 runs. Staying idle paid the second bill in zero runs. Reopening and restocking paid it in 18.

The [month replay](test_month.gd) takes two seed-7 shops through day 29. Both decline the lease and finish with two bays. A separate [operations fixture](test_operations.gd) starts with capital and established demand to isolate attendance and rent. Its events-only shop loses $1,125 over 28 days. Retail alongside events nets $29. The same limited retail policy without the events loses $609. This stress test cannot measure a normal player's progression speed.

## Historical first rent

Median results after the referral change. Cash also shows the minimum and maximum for shops paying rent. Each row covers 30 shops. Gross means revenue less the cost of the merchandise actually sold. Stock, fixture purchases and rent affect cash separately. Repeat sales count payments from buyers whose previous visit ended in a purchase. The medians in each column are independent.

| Policy | Paid | Day 8 cash (range) | Revenue | Item cost | Gross | Units sold / left | Misses | Kept | Repeat sales | Rep |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Hardware | 30 | $167 ($129–209) | $456.50 | $227 | $228 | 16 / 3 | 13 | 3 | 4 | 15 |
| Used rack | 30 | $156.50 ($119–189) | $507.50 | $243 | $264 | 25.5 / 3 | 17 | 2 | 10.5 | 17 |
| Small | 30 | $115 ($77–157) | $328.50 | $151 | $176 | 14 / 3 | 14 | 2 | 4 | 13 |
| Cash trades without rack | 30 | $133.50 ($58–167) | $375 | $178 | $199 | 18 / 3 | 11 | 2 | 6.5 | 16 |
| Stop after Thursday | 30 | $25 ($8–68) | $122 | $53.50 | $68.50 | 6 / 2 | 23 | 1 | 1 | 5 |
| Idle from opening | 0 | — | $0 | $0 | $0 | 0 / 6 | 29 | 0 | 0 | 0 |

All policies except idle serve three customers and pay Sam $8 on Wednesday. They reopen with $127 and 4 reputation. The $137 cart fails without changing state. For seed 7, hardware, used and small keep $37, $58 and $113 after ordering. They close Thursday with $108, $113 and $184, Friday with $230, $103 and $178, and reopen after Tuesday rent with $198, $189 and $146. Blair pays $16 for Sam’s unit 7. Casey’s GX and second pad bring $128 on $76 cost in the hardware route. These policies broke no promises.

The used shop bought and sold at least seven more $8 spreads than cash trades alone on every seed. Previously that barely covered the rack. Median paired cash advantage rose from $1 to $27 (range −$19 to +$91). Median paired gross advantage rose from $56 to $70. Holding the same launch and reorder rules, 25 shops sold Nell stock already on hand. Each sale added $26 cash and $14 margin. The other five recovered on day nine by ordering Wednesday and fetching that copy when Nell arrived. Their receipts are in the `RETURN` records for seeds 1, 8, 15, 16 and 30. No other first-week policy changed its results.

Hardware still leads on cash in 26 of 30 pairs. Used leads on reputation in all 30 and also misses more customers. More traffic means more work. Test whether the referrals feel earned and the extra queue feels worthwhile with #36.

## What happens after skipping five shifts?

The first $150 bill alone is a weak incentive. An entirely idle shop failed in 30/30 and restored all six starter units and $75. A shop that sold for two days covered the first bill every time but never reached 6 reputation. **All 30 failed the second bill** if they kept the shelves empty.

`--recovery` takes those same insolvent shops through the protected replay, checks the complete day-eight state against the original, then serves everyone. Prioritize affordable launch games. Until day 12, fill missing titles up to seven units, retaining $16 on days 8–9 for the next launch. Display at guide price. This policy sees only the supplier list, cash and owned stock. It uses no trades, upgrades or knowledge of future walk-ins.

**13/30 paid the second bill** after restarting service. Median week-two gross was $127.50. Survivors opened day 15 with $0–94, median $24. All 17 failures could restore day eight again. Seed 2 started at $8 with three unsold games. Displaying Orbit brought $14, enough to buy Kickflip FM for $16 the next morning. Its $30 sale financed the next order. Closing cash by day was $22, $36, $24, $29, $102, $132 and $0 after rent. Seed 10 had the same starting resources but its first buyer paid on day 13. It missed rent by $104.

These are scripted outcomes with perfect checkout timing. Keep the first rent and price points for now. Investigate low-cash shops that meet no affordable demand for days before making rent stricter. In player sessions, observe whether owners find backroom stock and tomorrow’s release, identify what skipping service cost, and can explain a recovery plan.
