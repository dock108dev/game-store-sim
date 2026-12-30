# Matched market experiment · #119

## Shelf prices and supply · #104, #106, #115, #119

After January, ordinary regulars shop the same shelves as walk-ins. A slow seller can be worth marking down. A distributor stockout can make a spare copy useful. Check **Desk → Stock**, pick the actual case, change its sticker and put it back. Compare a printed ad with the case price. The shopper decides at the shelf. Only trade-in value is negotiated.

The older reservation experiment below is historical. New businesses have no same-day express refill and no recurring reservation task. January stories and launch commitments remain. Previously paid deliveries, including the historical $4 surcharge on an express copy, keep their original cost. A saved hold keeps its terms through checkout or a missed pickup. Keep earlier saved businesses with their matching binaries for rollback.

### Matched tests

The primary comparisons use the same guide and selective strategies as before. Both order staples. Selective also uses the public club pick, demand and competing new-box ads. Neither can call a customer, negotiate a retail price, or bypass supply limits. The [store](store.gd) checks the [distributor calendar](market.gd) on every order. From day 30 onward, smaller runs can be unavailable for up to four shifts. The distributor prints the first day it will accept orders again. This differs from the day the copy arrives.

| Test | Distributor orders after January | Day 29 opening cash |
| --- | --- | --- |
| Ordinary | Every morning, subject to stock | Earned balance |
| Scarce | Wednesday and Saturday only, subject to stock | Earned balance |
| Tight | Same as ordinary | At most $75 |
| Combined | Same as scarce | At most $75 |
| Severe, secondary | Same as scarce | At most $10 |

The two-day ordering window and opening cash draw exist only in the evaluation driver. The draw removes excess cash before the new week begins and leaves inventory intact. It never injects funds or changes operating profit. Each close reconciles cash, stock at cost, investments and the draw against starting assets and cumulative operating profit, with unpaid rent deducted at insolvency. No failed shop is restarted or discarded.

At days 7, 28, 90 and 365, report selective minus guide in the same world under the same restriction. A lean close means less than $150 in cash after closing from day 29 on. Recovery means a later close reaches $150 again. A shortage attempt counts an affordable attempted refill blocked by the distributor, so the same title can count again. A missed customer is a separate measure. Fewer appointments cannot establish improved promise fulfillment.

Development used 41001–41012. Independent QA locked worlds 877727–877826 before evaluation at model revision `c17a33c8`. The $75 development comparison affected liquidity more than profit, so a secondary $10 condition was registered before the frozen run. See [registration](https://github.com/dock108dev/game-store-sim/issues/19#issuecomment-8206550865) and [sensitivity](https://github.com/dock108dev/game-store-sim/issues/19#issuecomment-8206638015). Reuse the evaluation block for regression only.

```sh
python3 -B encounter/scripts/fair_market.py --stress --split development --start 41001 --workers 4
python3 -B encounter/scripts/fair_market.py --stress --split evaluation --start 877727 --workers 4 --raw floor-877727.json
```

Use Godot 4.6.2 Standard. The optional Linux release template uses the same driver. To replay an older experiment, use the complete source at its named revision in isolation.

### Campaign comparison

The scripted seed 7 growth route matched the old ledger through day 29. The revised route skips unavailable stock and serves regular club shoppers without appointments. It sold 160 units on days 29–82, up from 149. Gross profit rose $39.60. Earlier event access mattered more. Qualifier, LAN, cup and remodeled floor first appeared on days 35, 65, 66 and 76, previously 40, 73, 74 and 82. Net event receipts increased $168. Closing cash changed from $240.10 to $446.10. This regression uses scripted seller knowledge and is excluded from the fair comparison.

With Morgan’s sealed spare in #130 the same route still matches through day 29. Day 30 costs $14 instead of $8.40. Day 31 brings in $69 instead of $65. That $1.60 reduction in cash matters on day 63. At booking, the shop has $194.70 against $185 rent and a $10 qualifier. The previous $196.30 covered both. Skipping the race forgoes $16 tickets less $10 fee. The shop reaches the same milestones and reopens on day 83 with $438.50, down $7.60. The first failed comparison and revised checks are recorded in [#130](https://github.com/dock108dev/game-store-sim/pull/130).

## Historical reservation experiment · 79db00cc

The following records describe the previous build, including its retired commands. They preserve the comparison behind the simplification.

### Protecting a pickup while selling today · #115 and #119

From day 29, **Desk → Requests** lets you compare a free hold against another order. The regular can have an already paid delivery. Otherwise, keeping a single shelf copy for them can cost today's sale. Order & hold pays the posted wholesale today and assigns tomorrow's incoming copy, leaving the shelf copy available. A rush on the due morning includes the $4 fee and consumes the day's express slot. Remaining cash and rent exposure matter even when the gross profit looks attractive. Receive, label and display the reserved copy. Only its actual payment on the due date counts as kept.

[Store](store.gd) rechecks the public offer, supply, affordability, available inventory and active hold at purchase. It shares the ordinary distributor and express paths. A bound hold stays with its exact unit. A booking is inventory at cost until sale. The shop has one active hold and a player may still pass, promise without stock, or choose the cheaper free hold. No save schema change.

### Same shelf, different decisions

The [moving visitor test](test_collection.gd) starts a disposable day-66 shop on development world 21005. A $10 Rally reaches the shelf on day 67. Hal wants one today and Nico requests one for day 68. At $24 stickers these paths give the following results through pickup day.

| Decision | Served | Revenue | Cost of sales | Gross profit | Nico |
| --- | --- | ---: | ---: | ---: | --- |
| Hold copy 7 | Nico | $24 | $10 | $14 | Kept |
| Book copy 8 overnight or reserve it after ordering | Hal and Nico | $48 | $20 | $28 | Kept |
| Wait and rush copy 8 on pickup morning | Hal and Nico | $48 | $24 | $24 | Kept |
| Wait and place a standard order on pickup morning | Hal | $24 | $10 | $14 | Broken, $10 arrives a day late |

An extra copy carries real risk. The [input test](test_appraisal_input.gd) also uses a separate rent-day fixture where prepaying leaves $146 against $150 due. A future pickup cannot fund that bill. The owner can still choose to risk it.

### Independent comparison

The frozen model and assignment were recorded before disclosing new evaluation outcomes. See [#119](https://github.com/dock108dev/game-store-sim/issues/119) for the paired evidence. The earlier two studies below retain their original interpretation.

All five routes follow their existing rules in January. After day 28 three variants use the selective shop's stickers, orders, reserve and bidding rules. They use only the posted request, eligible stock, public market signals and current costs. Each accepts the next posted request after service if free to do so.

* **guide** and **selective** are unchanged comparison policies. Both can miss tomorrow's pickup by pinning only after today's last sale.
* **reserve** pins during prep. If nothing can fill the request, it tries a normal paid booking. It never rushes.
* **rescue** waits until the due morning and tries to rush a missing copy.
* **keeper** plans before service. It uses an existing paid delivery first. If one eligible copy is in hand, interest is above quiet and there is room for two, it tries a normal paid booking to keep one sellable. It also orders if empty, otherwise reserves for free. If a prior commitment prevented planning and a copy is missing on pickup morning, it tries a rush.

The paid actions require an available quote below the posted pickup price and cash after the usual reserve. The simulation retains failures at first unpaid rent. The pickup table counts purchases made via Requests only. Their spend includes basis and applicable fees already recorded in ordinary accounting. It is not an additional deduction. “Both higher” counts worlds with strict improvements in both cumulative kept promises and operating profit over selective. Report total commitments as kept, broken, no-shows and pending combined. No cherry-picking survivors or dropping ties.

```sh
python3 -B encounter/scripts/fair_market.py --pickups --split development --start 21001 --workers 4
python3 -B encounter/scripts/fair_market.py --pickups --split evaluation --start 381680 --workers 4 --raw pickups-381680.json
```

The development run uses 12 worlds. The second command reproduces 100 independently reserved worlds on the model frozen at `edf752ed`. Use an unused output path. Append `--release-template /path/to/templates/linux_release.x86_64` for the verified Linux runtime. Use a separate unused evaluation block before changing the model again.

## Follow-up · pricing and assortment

[Independent results and outstanding work in #119](https://github.com/dock108dev/game-store-sim/issues/119) · [Integration record](https://github.com/dock108dev/game-store-sim/issues/19)

The tables below this follow-up preserve the **original** experiment on the earlier rules. Check out `59f98384` to repeat that integration run. Both published evaluation blocks are now regression data. Reserve different worlds before making another balance decision.

### What went wrong

We ran all eight combinations of three reader decisions on the old store on development worlds 12001–12012. We retained first unpaid bills and verified that both endpoints reproduced their original policies. Adding one rule to guide gave these day-365 mean paired differences.

| Change | Operating profit vs guide | Wins in 12 |
| --- | ---: | ---: |
| Restock wanted games first | +$621.34 | 12 |
| Bid on wanted, missing games | +$134.66 | 11 |
| Both buying rules | +$615.81 | 12 |
| Reader stickers only | −$772.82 | 0 |
| All three together | −$276.17 | 3 |

Buying a title often used up the opportunity to trade for it. Averaging the marginal contributions across all six orders of adding rules gives about +$440 for restocking, +$94 for trading and −$810 for prices. These estimates include changes to future sales, cash, availability and survival. Twelve pilots do not measure a population effect.

Guide is already a competent operator with a launch calendar, staples and a rent reserve. The original reader often reduced the sticker on a sealed game because a used dealer was cheaper. A two-dollar cut could still lose the price shopper while giving away margin to a collector or someone with a pickup. Even a small premium mattered. In development world 12010 Devon declined Tide on day four. The shop reached its second $150 bill with $149 in cash despite $131 in cumulative operating profit. Keeping the markdowns and skipping the premium sold Tide at $26 and left $22.80 after rent.

### What a player can try

* From day 29, use **Desk → Market notes** to check the weekly club pick and the date it expires. The paper rotates across the catalog. Fans may pay a little extra. A feature can end without a buyer, and recent sales still reduce interest.
* Compare Big Box new stock with Second Spin used stock. Belle checks new copies, Lena and Gus consider either, and Max and Mari will cross the mall for weekend clearance. Collectors still check what is in the case. A lost sale names the actual substitute when a shopper compared one.
* Revisit the ads from a case. Check the agreed pickup terms before pricing a reserved unit. A normal Thursday distributor order no longer counts as buying Sam's disc for the Friday visit.
* The pilot where Max and Mari chased every new-box markdown reduced guide earnings from $2,818.41 to $2,322.47. We rejected that behavior because mature lines routinely sell below launch guide. The final rule distinguishes clearance from ordinary repricing.
* The seed 7 scripted growth route keeps the same orders and upgrade rules. The new mix of visits moved first qualifier, linked race and cup from days 35/70/71 to 40/73/74. Remodel stays on day 82. Day 83 reopens with $240.10 versus $267.70.

### Frozen test

QA committed to a matched 100-world block and the original reader minus guide contrast before results. The primary statistic is the change in that paired difference between games at day 365. Retain all failures. Report absolute outcomes, paired uncertainty and tails. The additional rules are secondary tests.

* **pricing** uses guide buying decisions. Keep guide through day 28, on used stock and on each reserved copy. Add $2 for a club pick or wanted title with no advertised new copies. Otherwise match a cheaper new-box ad on quiet lines, advertised budget reprints or weekend clearance only if at least half of the guide spread survives rounding down to a reachable sticker.
* **selective** uses those stickers and adds post-January sourcing. Try the current pick unless quiet, then wanted games ahead of staples, preserving the same reserve, launch, pickup and capacity rules. Both challengers retain guide bidding.
* Check both rules on the old gameplay with the new driver. The old paper has no club column. Verify both unchanged controls against the old driver. A gain for selective over pricing reflects buying decisions and their downstream effects. A gain on the old market too would limit how much credit the new mechanics deserve.

The candidate was frozen at `48a15bba` before disclosure. Its transitive model digest is `95bec5740ed96df0759b134a8554f4f5c0e1b785fa35e6ef156d6d9cf0ab1e2c`. Repeat from the repository root with Godot 4.6.2 Standard and a fresh output file.

```sh
python3 -B encounter/scripts/fair_market.py --split development --workers 4
python3 -B encounter/scripts/fair_market.py --split evaluation --start 751021 --workers 4 --raw replay-751021.json
```

## Original evaluation · 30001–30100

**Guide pricing survived all 100 held-out worlds. The reader earned 3.99% less on average.** That contradicts the proposed 10–25% operating-profit lift. At day 365 mean paired profit was −$124.24, with 36 reader wins and two failures. The approximate paired 95% interval was −$225.65 to −$22.84 using the sample standard deviation and a t multiplier of 1.984. This describes variation across these simulated worlds under fixed policies. It cannot establish how human players would perform.

* In world 30097 the reader made $3,570.10 versus $3,040.30 at guide. In 30096 the reader still showed $76.60 cumulative profit after accruing the second bill but held $194 in merchandise and only $102.60 in cash. The $150 bill ended the run.
* The reader moved more units on average (711 vs 658). Permanent undercutting sold about 795 per shop but earned only $1,243.36. More sales did not make up for the sacrificed spread. The used shop won every comparison at day 28, 47 by day 90 and none by day 365. All used shops survived. The cash-conserving route survived 97 worlds and kept only $82.48 tied up on average.
* Every premium, collector and speculative shop failed by day 28. The median failure was rent two for premium and collector, rent one for speculation. Most new launch stock is first print, so a blanket collector premium also affects ordinary games. These policies could not reach the broader competing walk-ins that start after January. This experiment does not establish whether selective collecting by an established shop pays.
* Keep the opening accessible. Investigate one change at a time on new worlds, starting with selective collector premiums after first rent and narrower discounts where rivals have comparable stock. The present reader changes assortment, bids and pricing together. Comparing against an attentive guide-price operator is a demanding baseline. These results do not isolate the causal effect of any one clue or rule out a better fixed markup.

## Scope and reproduction

The [driver](../scripts/fair_market.gd) ran the initial evaluation on game code from `14cd6d3f` with Godot 4.6.2 Standard. The integration replay kept the same decision rules and seed list. It checks regression on known worlds and adds no new independent observations. The [runner](../scripts/fair_market.py) copies its transitive GDScript dependencies into a disposable project and fingerprints their contents. The evaluation used the official Linux x86-64 release template. The editor can run the same driver directly. For the faster path append `--release-template /path/to/templates/linux_release.x86_64` to the Python commands. The runner checks both engine version and release binary digest. Run from the repository root with the pinned engine on PATH.

```sh
python3 -B -m unittest discover -s encounter/scripts -p test_fair_market.py -v
python3 -B encounter/scripts/fair_market.py --split parity
python3 -B encounter/scripts/fair_market.py --split pilot
python3 -B encounter/scripts/fair_market.py --split evaluation --workers 4 --raw matched-worlds.json
godot --headless --path encounter --script res://first_person/test_market_replay.gd
godot --headless --path encounter --script res://first_person/test_appraisal.gd -- --cold
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_appraisal_input.gd
godot --headless --path encounter --script res://first_person/test_market.gd
```

Use a fresh output path for the optional raw JSON. Each observation records the seed and policy, profit, till, inventory, purchases from sellers, rejected or abandoned bids, promises kept, units sold, cost of goods, inventory samples and failure date. The runner rejects incomplete or duplicate samples. The [separate lifecycle test](test_market.gd) advances the district through years of catalog aging without simulating long-run shop finances.

## Design decided before evaluation

* The pilot used seeds 2001–2012. The held-out evaluation uses 30001–30100 once per policy. World ID only initializes the business. The policies observe the release calendar, public supplier prices, shelf and till, posted requests, competitor ads, displayed interest, inspected copy and seller terms. No strategy reads future rosters, private thresholds, seed values or the random generator. Later visits may diverge through actual outcomes.
* A fresh shop starts at $75 plus the six ordinary cases with $50 total cost. All serve at guide on opening day, promise Blair a used racer and buy Sam’s disc for $8. On Thursday they take the advertised hardware cart except the used specialist, who takes the rack cart. Other shops buy a second rack from $160 when permitted. Everyone tries posted pickups, launches, advertised Sunday GX sets and a public twelve-title refill list. The list favors Rally, Orbit and Curb, so the guide shop represents an attentive owner with a shopping routine. It does not estimate a beginner’s performance.
* The ordinary buying reserve is $80 the shift before rent and $150 on rent day. Unavailable, unaffordable or disallowed orders cannot spend cash. Standard refill attempts stop two copies short of fixture capacity. A real preorder ties up its cost immediately. Stocking respects widths, overnight eligibility and individual reservations. The test uses no loans, staff, events, expansion, personal display or resale credit.
* Start each game sticker at its condition guide and use whole-dollar button steps. Hardware stays at guide. A seller receives the highest displayed choice at or below 55% of their stated list if still profitable after parts and affordable within the reserve. An actual counter may be accepted through 65% including parts. Buyers are served before sellers. The seller's quote uses information available at inspection and any notes already consulted that shift.
* The accelerated route skips walking and queue animation. Store creates visitors, selects eligible units, takes rival stock, settles baskets, updates holdings, handles trades, closes the books and advances the market. The parity test compares all nine policies on seed 2001 against normal Visitors movement at days 7 and 28, through failure if earlier. Editor and release summaries agreed. This check does not establish late-year motion parity, device behavior, uncoached play or enjoyment.
* The main comparison never retries. A first unpaid rent stops that business. Carry its terminal figures through every later horizon, including zero profits and losses. The separate recovery test exercises the actual protected week. Each active day reconciles till plus inventory plus fixture investments less unpaid rent to starting assets plus cumulative profit.

| Policy | Rule after opening |
|---|---|
| guide | Keep guide stickers. Decline subsequent trades. |
| markup | Set a 70% markup on actual game cost. |
| discount | Stay a dollar below the cheaper of guide and the lowest advertised rival. Use guide less a dollar when both sell out. |
| premium | Ask 10% above guide. |
| reader | Prioritize missing games marked wanted, including inspected trades. Add a dollar if wanted and competitors are dearer or sold out. Reduce by two for a quiet market or a cheaper competing ask, aiming for at least one dollar over cost. |
| used | Buy Curb and missing trade titles, advertise used stock on rack two and reduce other used games by a dollar. |
| collector | Inspect the early printing when Sam brings a pair. Seek first printings with manuals and ask two dollars extra for them. |
| speculator | Accumulate up to four each of Glasswing, Ash and Vector. Ask 50% over guide for these and other wanted titles. |
| cash | Skip ordinary refills above $15. From day seven reserve $150 on both rent-eve and rent day, $60 otherwise. Mark down two dollars when short near rent. |

## Interpretation

All money below is in dollars. Profit is cumulative merchandise sales less the exact cost of units sold and all rent due, including a failed final bill. Inventory stays at actual acquisition cost. Upgrades consume cash separately. Cash is the physical till after settlements. For insolvent shops the remaining till is less than the unpaid $150, leaving no uncommitted cash. A profitable business can still fail with unsold stock.

The columns show failed shops, mean profit, nearest-rank tenth percentile of profit, mean till, mean inventory, mean cumulative turnover, mean and sample standard deviation of paired profit differences versus guide, then strict wins and ties. Each count is out of 100 and thus also a percentage. Turnover divides each shop’s cumulative cost sold by its average inventory cost sampled at opening and every active close. This denser sampling avoids depending on two particular days. The weekly UI uses the average of its opening and closing balances. Neither measure annualizes a failed business.

The pilot found day-365 guide profit averaging $3,064.78. The reader averaged $2,785.35 and won five of twelve comparisons, with one failure. All guide, cash and used shops survived. All premium, collector and speculative shops failed. The adverse pilot stayed in the record. No policy or game parameter was tuned to reproduce a target percentage.

## Recovery and challenge cases

[Replay](test_market_replay.gd) earned day 29 on pilot seed 2001 and took a protected checkpoint. Repricing the same copy in both directions, reopening, viewing every game and attempting to retry while solvent preserved all 24 public quotes. Overbuying Curb and skipping service left $416.80 in stock and $146.20 in the till against $150 rent. The day-35 failure could not advance. Replay restored the same inventory, money and market and refused a second reset. Returning to service reproduced the uninterrupted day-36 business exactly at $458.20 with 82 units sold. An initial attempt to admit shoppers before receiving was correctly rejected. Receiving let the next sale proceed.

[Appraisal](test_appraisal.gd) ran two seven-stage scenarios in 14 cold Linux processes, each using seed 7. The first attempt failed to reload a counteroffer because JSON changed the numeric representation of printing fields. After normalizing those fields, the offered printing, agreed terms, acquired unit, unpaid scan, receipt and refund survived reopening and immediate autosave. Duplicate offers after acceptance, purchases, charges and refunds were refused. The better copy brought $24 against $12 basis while a $20 copy on the same shelf remained available. The later copy sold at $5 against $7.20 issued credit, a $2.20 loss. Pip chose a $12 Orbit. Returning copy 8 to quarantine and receiving Signal left $147 on the cash route and $159 on the credit route. The latter still owed Sam $7.20.

The [compact scene](test_appraisal_input.gd) separately exercised seven visible clicks through comparison, ads and sales, back to the same pending copy, a $10.80 bid, $12 counter, payment and scene reopening. The scripts contribute zero human participants. They cannot establish comprehension, fun or continued interest.

## Held-out results

The 900 shops produced 3,600 distinct records. The first evaluation used the frozen model below. After the optional collection features were added, all 36 pilot records for seed 2001 matched the earlier pilot exactly, including failures. Animated and accelerated checkout also agreed on all 18 day-7 and day-28 checkpoints for that seed. The nine policies leave personal display unused.

Godot 4.6.2.stable.official.71f334935 (Linux release) · evaluation · seeds 30001–30100 · model `bd534f79fb334bc00bf18ada627edad0b81abc82bfc3b06e33280e8d4ea33f6d`

The full integration replay used the collection, receipt, seller and dated wholesale validation snapshot `81648a71813fb1c89807b56dfeb9b6157fed753d66e2f4f9eab2886fdb9ed18a`. On the same release runtime and 100 seeds, **all 3,600 records matched on every field**, including failure dates, failed bids, promises, acquisitions, unit sales and inventory samples. The tables therefore apply to both runs. Both raw `rows` arrays produced SHA-256 `c6f6b7d9b7ec39790f271a5d78cd20c17adfb0cc9aa7360b9f3e964161bc1801` when encoded as compact JSON with sorted object keys in the runner’s output order.

The collection commit `cc4e9918` subsequently added Sam’s optional referral, display access for Four Tap and its day-366 order cutoff, plus presentation text. None of the policies use that referral or display. The test ends before the cutoff. On this commit with model `2adeae92811c10fd0ceb40e32169bbd915afd44e8693c59f886534f72f8def5c`, all 36 pilot records on seed 2001 again matched across the four horizons. This last check sampled one world.

### Day 7

| Shop | Failed | Profit | P10 | Cash | Stock | Turns | Paired Δ | Δ SD | Wins | Ties |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| guide | 0 | 83.80 | 61.00 | 97.27 | 56.53 | 4.95 | 0.00 | 0.00 | 0 | 100 |
| markup | 0 | 34.32 | 24.00 | 52.89 | 51.43 | 5.34 | -49.48 | 11.53 | 0 | 0 |
| discount | 0 | 64.77 | 47.00 | 78.34 | 56.43 | 5.02 | -19.03 | 5.94 | 0 | 1 |
| premium | 3 | -13.09 | -25.00 | 34.53 | 75.83 | 2.37 | -96.89 | 17.82 | 0 | 0 |
| reader | 0 | 75.17 | 52.00 | 88.10 | 57.07 | 4.75 | -8.63 | 13.91 | 21 | 0 |
| used | 0 | 86.47 | 69.80 | 106.98 | 49.49 | 5.05 | 2.67 | 12.03 | 66 | 2 |
| collector | 0 | 35.66 | 18.00 | 28.79 | 76.87 | 3.59 | -48.14 | 17.94 | 0 | 0 |
| speculator | 71 | -14.94 | -19.00 | 93.20 | 68.36 | 2.29 | -98.74 | 14.73 | 0 | 0 |
| cash | 0 | 79.74 | 61.00 | 106.97 | 42.77 | 5.49 | -4.06 | 6.38 | 0 | 71 |

### Day 28

| Shop | Failed | Profit | P10 | Cash | Stock | Turns | Paired Δ | Δ SD | Wins | Ties |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| guide | 0 | 462.08 | 394.00 | 343.21 | 188.87 | 8.46 | 0.00 | 0.00 | 0 | 100 |
| markup | 54 | 125.96 | 9.00 | 112.95 | 164.01 | 8.02 | -336.12 | 83.01 | 0 | 0 |
| discount | 3 | 331.28 | 244.00 | 218.46 | 187.32 | 8.70 | -130.80 | 44.74 | 0 | 0 |
| premium | 100 | -126.32 | -171.00 | 34.03 | 108.60 | 2.12 | -588.40 | 67.01 | 0 | 0 |
| reader | 2 | 423.86 | 357.40 | 297.03 | 199.83 | 8.16 | -38.22 | 59.99 | 18 | 0 |
| used | 0 | 569.71 | 501.80 | 444.09 | 195.62 | 9.58 | 107.63 | 30.08 | 100 | 0 |
| collector | 100 | -67.35 | -116.00 | 37.37 | 115.28 | 2.98 | -529.43 | 67.30 | 0 | 0 |
| speculator | 100 | -51.56 | -155.00 | 95.74 | 72.70 | 2.34 | -513.64 | 80.83 | 0 | 0 |
| cash | 2 | 320.87 | 237.00 | 297.70 | 96.17 | 11.73 | -141.21 | 69.79 | 0 | 0 |

### Day 90

| Shop | Failed | Profit | P10 | Cash | Stock | Turns | Paired Δ | Δ SD | Wins | Ties |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| guide | 0 | 1100.57 | 949.30 | 1012.47 | 158.11 | 18.35 | 0.00 | 0.00 | 0 | 100 |
| markup | 65 | 198.07 | 8.00 | 204.12 | 161.45 | 12.42 | -902.50 | 166.06 | 0 | 0 |
| discount | 4 | 611.91 | 497.60 | 533.48 | 154.43 | 20.20 | -488.66 | 109.97 | 0 | 0 |
| premium | 100 | -126.32 | -171.00 | 34.03 | 108.60 | 2.12 | -1226.89 | 116.68 | 0 | 0 |
| reader | 2 | 1037.05 | 903.50 | 941.23 | 168.82 | 18.27 | -63.52 | 155.48 | 26 | 0 |
| used | 0 | 1101.15 | 938.10 | 1019.55 | 151.59 | 19.22 | 0.58 | 98.20 | 47 | 0 |
| collector | 100 | -67.35 | -116.00 | 37.37 | 115.28 | 2.98 | -1167.92 | 116.06 | 0 | 0 |
| speculator | 100 | -51.56 | -155.00 | 95.74 | 72.70 | 2.34 | -1152.13 | 129.70 | 0 | 0 |
| cash | 3 | 655.80 | 562.70 | 658.26 | 72.05 | 28.54 | -444.77 | 129.29 | 0 | 0 |

### Day 365

| Shop | Failed | Profit | P10 | Cash | Stock | Turns | Paired Δ | Δ SD | Wins | Ties |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| guide | 0 | 3110.81 | 2634.60 | 3045.12 | 135.69 | 63.81 | 0.00 | 0.00 | 0 | 100 |
| markup | 77 | 131.70 | 8.00 | 160.53 | 156.67 | 28.95 | -2979.11 | 297.78 | 0 | 0 |
| discount | 4 | 1243.36 | 855.90 | 1188.43 | 130.93 | 74.96 | -1867.45 | 291.03 | 0 | 0 |
| premium | 100 | -126.32 | -171.00 | 34.03 | 108.60 | 2.12 | -3237.13 | 362.22 | 0 | 0 |
| reader | 2 | 2986.57 | 2622.90 | 2910.00 | 149.57 | 64.81 | -124.24 | 511.11 | 36 | 0 |
| used | 0 | 2052.20 | 1588.50 | 1978.85 | 143.35 | 62.55 | -1058.61 | 306.78 | 0 | 0 |
| collector | 100 | -67.35 | -116.00 | 37.37 | 115.28 | 2.98 | -3178.16 | 363.63 | 0 | 0 |
| speculator | 100 | -51.56 | -155.00 | 95.74 | 72.70 | 2.34 | -3162.37 | 373.72 | 0 | 0 |
| cash | 3 | 1709.68 | 1382.40 | 1701.70 | 82.48 | 95.64 | -1401.12 | 348.81 | 0 | 0 |
