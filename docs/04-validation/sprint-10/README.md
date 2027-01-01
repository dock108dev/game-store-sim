# Replay Junction • store design

[Integration record and platform results](https://github.com/dock108dev/game-store-sim/issues/166) · [Approved studies](https://github.com/dock108dev/game-store-sim/tree/f00ffdd3763a9514891db47b9f37aec2bb0852ca/docs/03-production/sprint-10)

## What changed at the same camera position

Godot 4.6.2 Standard, Linux Compatibility renderer, 1280 × 720. Left is 1d5bb05f. Right is the game in this commit. The HUD is hidden. Both use the home view and a camera at (0, 1.59, 10.1) looking at (0, 1.7, 4.8). The comparison places the old camera outside its old walking bounds.

![Opening, second rack, lease and remodel from inside](Interior.jpg)

![Opening, second rack, lease and remodel from the concourse](Storefront.jpg)

The opening is untouched. Later rows use a disposable Day 5 shop funded with $3,000 and 85 reputation to compare the same investments. Merchandise is ordered, received and placed. The developed shop buys the rack, signs, plants, posters and hooks. The next unit adds the lease, cabinet and bin. The last row adds the remodel. On the right the player chooses jade Blueberry, then Halo, Zip Pocket on the left, cobalt walls, charcoal tiles and cool lights. Specialty fixtures have their own addresses. Only standard spaces count toward 8 → 16 → 32.

## From the distributor to Casey

![Split order, Fury and pad, Jo at checkout, held GX front and back, shelf, Casey at checkout](Checkout.jpg)

The checkout sequence was recorded at 6fa72e51 before the window display and Web checkmark polish. Run the following with a graphical Godot instance in a disposable profile to reproduce the trace.

```sh
godot --path encounter --fixed-fps 30 --resolution 390x844 --script res://first_person/test_package_delivery.gd -- --shots
```

This particular synthetic Day 2 business has six starter copies and $127. Its $90 order leaves $37. Jo pays $29 for Fury (#7). The prepaid GX (#8) arrives the next day. Casey pays $128 for that GX and the pad (#9). After both receipts the shop has $194 and all six starter copies. In an ordinary week that also buys Sam’s trade, the new IDs start one higher.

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
