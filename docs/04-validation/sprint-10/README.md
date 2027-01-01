# Replay Junction • store design

[Integration record and platform results](https://github.com/dock108dev/game-store-sim/issues/166) · [Approved studies](https://github.com/dock108dev/game-store-sim/tree/f00ffdd3763a9514891db47b9f37aec2bb0852ca/docs/03-production/sprint-10)

## What changed at the same camera position

Godot 4.6.2 Standard, Linux Compatibility renderer, 1280 × 720. Left is 1d5bb05f. Right is the game at 668f01f3. The HUD is hidden. Both use the home view and a camera at (0, 1.59, 10.1) looking at (0, 1.7, 4.8). The comparison places the old camera outside its old walking bounds.

![Opening, second rack, lease and remodel from inside](Interior.jpg)

![Opening, second rack, lease and remodel from the concourse](Storefront.jpg)

The opening is untouched. Later rows use a disposable Day 5 shop funded with $3,000 and 85 reputation to compare the same investments. Merchandise is ordered, received and placed. The developed shop buys the rack, signs, plants, posters and hooks. The next unit adds the lease, cabinet and bin. The last row adds the remodel. On the right the player chooses jade Blueberry, then Halo, Zip Pocket on the left, cobalt walls, charcoal tiles and cool lights. Specialty fixtures have their own addresses. Only standard spaces count toward 8 → 16 → 32.

### Approaching the store

![The two approaches, full shop, till, rear rack and long-name sign](Approach.jpg)

The second fixture stocked all 32 standard spaces before opening. With three visitors in the scene, the guided walk from each side reached the till, receiving, each of the four standard bays and the home position. The last view tests a long sign with two lines.

### Replacing an occupied rack on a narrow screen

![Blueberry quote, jade finish, moved rack and cold reload](Touch.jpg)

Chromium 156 on Linux, 390 × 844, emulated touch, 668f01f3 Web release. This shop earned $937 and owns Wire. The $55 credit brings Blueberry down to $40. Selecting jade and moving one step left leaves $897 after confirmation. The model, finish, placement and all eleven inventory records matched on cold reload. The portrait view shows part of the back wall. Turn to see the entire sign.

## From the distributor to Casey

![Split order, Fury and pad, Jo at checkout, held GX front and back, shelf, Casey at checkout](Checkout.jpg)

The checkout sequence was recorded at 668f01f3. Run the following with a graphical Godot instance in a disposable profile to reproduce the trace.

```sh
godot --path encounter --fixed-fps 30 --resolution 390x844 --script res://first_person/test_package_delivery.gd -- --shots
```

This particular synthetic Day 2 business has six starter copies and $127. Its $90 order leaves $37. Jo pays $29 for Fury (#7). The prepaid GX (#8) arrives the next day. Casey pays $128 for that GX and the pad (#9). After both receipts the shop has $194 and all six starter copies. In an ordinary week that also buys Sam’s trade, the new IDs start one higher.

### Inspect the assortment

These are renders of the in-game models at guide prices under even lighting. The catalog, availability and physical IDs remain independent of the pictures. All 48 product records matched the previous build. The 14 upgrade IDs, costs, names and reputation gates also matched.

| Assortment | Front | Back |
| --- | --- | --- |
| 24 games | [Covers and spines](games-front.jpg) | [Game details](games-back.jpg) |
| Three consoles, 15 accessories, four print titles and two care items | [Fronts and spines](hardware-front.jpg) | [Contents and compatibility](hardware-back.jpg) |

## Cash after replenishment and rent

From the repository root with Godot 4.6.2 on PATH, use disposable user data and run the following.

```sh
python3 encounter/scripts/simulate_weeks.py --trace
godot --headless --path encounter --script res://scripts/simulate_design.gd
godot --headless --path encounter --script res://scripts/simulate_design.gd -- --alternatives
```

The first-week hardware, used and small scripts each pay rent in 30/30 shops. Their median closing cash is $167, $119.30 and $115 respectively. The longer study uses the hardware start throughout, 30 paired seeds, no racing and up to 56 selling days. It buys stock and sets aside next rent before investment. Each purchase cell is the median completed selling days **among buyers**, with the number of buyers in parentheses. Every row pays first rent 30/30 times. Survival means eight rents paid.

| Buying policy | First rack | Halo | Lease | Median after first rent | Survival |
| --- | ---: | ---: | ---: | ---: | ---: |
| Keep one rack | — | — | — | $167 | 16/30 |
| Wire and stay small | 4 (30) | — | — | $112 | 28/30 |
| Wire then lease | 4 (30) | — | 27 (27) | $112 | 26/30 |
| Start with Blueberry | 6 (30) | — | 34 (10) | $74.50 | 8/30 |
| Save directly for Halo | 20 (8) | 20 (8) | — | $167 | 9/30 |
| Buy each style early | 4 (30) | 19 (11) | 40 (10) | $74.50 | 10/30 |
| Wire, lease, then style with $76 stock buffer | 4 (30) | 47 (17) | 27 (27) | $112 | 26/30 |

Keep Wire at $55 with all functional benefits. Keep $95 and $165 as optional totals and credit the full current price once. Buying a used-game display matters early. Cosmetic spending is much safer after expansion with enough cash for a replacement console and pad. The poor early premium outcomes are a risk for players who ignore the cash warning. These are scripted policies, with no evidence of how often people choose them.

## Reproduction notes

Run `encounter/scripts/validate.py --ci` with Python and the matching engine. The design regression covers blocked placement, malformed designs, a failed staged write, a retry without another lease charge and rollback to the protected week. The floor-plan regression exercises occupied bays and routes. For stationary frame samples run the same [profile script](../../../encounter/scripts/profile_design.gd) against each imported project using its absolute path, a graphical 720 × 420 window, dummy audio and disabled vsync. It discards 12 draws and times 60 per scene. Keep the renderer, window and machine fixed. These timings do not measure a phone.


## Stationary results

The first pair ran the candidate first. The second ran the baseline first. The table reports ranges across those two runs on four Linux vCPUs with Mesa llvmpipe 25.0.7. The stocked test includes a lease, remodel, signs, posters and plants. The empty test starts on the first morning.

| Build | Displayed copies | Median ms | p95 ms | Draw calls | Static MiB | Graphics MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1d5bb05f | 0 | 210–217 | 289–374 | 59 | 48.2 | 72.8 |
| 668f01f3 | 0 | 161–184 | 275–389 | 61 | 47.3 | 70.3 |
| 1d5bb05f | 32 | 398–399 | 558–646 | 213 | 54.3 | 75.3 |
| 668f01f3 | 32 | 273–302 | 425–543 | 203 | 52.9 | 72.8 |

Both versions rendered slowly. A separate run with two llvmpipe threads gave full-shop medians of 312–330 ms on the baseline and 326–328 ms on the candidate. The lower full-shop draw count and memory use were consistent. The timing difference depended on scheduling. See [#166](https://github.com/dock108dev/game-store-sim/issues/166) for the separate browser and Simulator trials, including failed attempts.

## Sustained Chromium comparison

[Chromium 151 with Apple Metal on macOS 15](https://github.com/dock108dev/game-store-sim/actions/runs/53210725711/job/164778727419) ran the same earned shop for ten minutes per version. The candidate passed the overall requirement of 95% of active frames within 33.3 ms. There were real regressions within that pass.

| Build | Active frames | Within 33.3 ms | p50 / p95 / max in ms | Final renderer RSS |
| --- | ---: | ---: | ---: | ---: |
| 1d5bb05f | 35,898 | 99.811% | 16.6 / 22.5 / 169.1 | 503 MiB |
| 668f01f3 | 33,831 | 97.553% | 16.6 / 26.2 / 1340.5 | 789 MiB |

The adaptive renderer switched off multisampling during the candidate run. Trade met budget in 92.25% of its frames and checkout in 93.30%. The worst frame occurred in the home view. The last three resident memory samples stayed near 789 MiB on this run. These measurements warrant more profiling and do not establish a leak.
