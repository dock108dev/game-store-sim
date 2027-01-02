# Storefront, layout and merchandise

Use the [Chromium workflow](../../.github/workflows/browser.yml) with `[browser-gameplay]` and the [Simulator workflow](../../.github/workflows/ios.yml) with `[simulator-gameplay] [simulator-1x] [simulator-uniforms] [macos-15]`. The visual jobs capture the same camera positions in a release export with a test-only scene driver. Four process restarts per viewport load the ordinary game over the same origin. No test script goes in the playable pack.

## Reproduce

Use Godot Standard 4.6.2 with single-threaded Web release templates, Python, Playwright, its installed Chromium and Pillow. Use a fresh directory outside the checkout. Keep the display awake and unobstructed.

```sh
out=$(mktemp -d)
chrome=$(python3 -c 'from playwright.sync_api import sync_playwright; print(sync_playwright().start().chromium.executable_path)')
bash encounter/scripts/browser_suite.sh visual "$out" "$(command -v godot)" "$chrome"
```

Only retain `$out/visual/evidence`. The parent folders contain isolated browser profiles, the diagnostic fixture and the exports. On Simulator retain `frames` and the filtered `evidence` directory. Check the revision, PCK digest and legacy fixture digest in `visual-build.json`. Match the device, renderer, orientation, drawing size and engine version to the reference.

| Stage | Inputs and checks | Evidence |
|---|---|---|
| 0 · rows 11–12 | Opening $75. Then a funded $500 Day 1, seed 7, long sign, #7 for Blair, #1 at $19. Block, undo and cancel. Buy Wire, Blueberry, Halo for $55, $40 and $70. Turn and move the occupied rack, undo, select jade and change the window. | opening, catalog, blocked, designer, cold $335 |
| 1 · rows 12 and 16 | Sell #1 at $19 with #7 still held. Then start four independent stocked-backroom fixtures. Inspect both sides, display and scan exact copies. Casey pays $128, Dale $111, Sunny $75 and Blair $8. Each receipt is checked from storage. | long, moved-checkout, gx, arc, zip and curb front, back, shelf and checkout, cold Blair receipt |
| 2 · row 13 | Build the no-race small-shop route from seed 5 through Day 62. Represent the earned Wire shop as legacy v2 without design fields. From $938.60, buy signs, the $210 lease and remodel. Keep all 13 inventory records. | signed, expanded, remodeled, cold $390.60 |
| 3 · rows 13 and 15 | Pay $150 on Day 63. Check $185 due on Day 70. Switch to a funded $3,000 shop, 32 standard slots filled, change the window, open and wait for three buyers. After both walks, reopen in the ordinary build and sell #1 for $20. | current-rent, next-rent, full, zip-window, left, right, both till views and a cold paid checkpoint |

The diagnostic uses viewport pointer presses on visible buttons. The shopping and arrival waits use accelerated simulation. The camera at (0, 1.59, 10.1) looks at (0, 1.7, 4.8) for each centered storefront. Window details use x = ±2.84. The busy approaches start at x = ±3.7 and run at normal speed, looking with a drag and walking with thumbstick input through the doorway. Desk → Till completes the route. The camera resets between approaches. There are no resets or cuts during either walk. See `402-3.webm`, `1280-3.webm` and `approaches.mp4`. Use `RJ WALK` for each start timestamp, dimensions, requestAnimationFrame intervals and worst interval offset. Align wall time with the log's recording request and confirm against the visible approach. These samples describe browser callbacks during capture. A compositor or video encoder may deliver fewer frames.

## Compare like for like

Select a reviewed run with matching fixtures as the reference. Keep the reference immutable. Compare both browser sizes, then the Simulator's native snapshots separately.

```sh
python3 encounter/scripts/compare_visual.py "$prior" "$out/visual/evidence" --width 402
python3 encounter/scripts/compare_visual.py "$prior" "$out/visual/evidence" --width 1280
python3 encounter/scripts/compare_visual.py "$prior_sim/frames" "$current_sim/frames"
```

Missing images and changed dimensions fail. A one-pixel blur tolerates minor antialiasing variation. The largest mean channel difference in a roughly 24 × 24 pixel tile flags localized changes above 32 of 255. At checkout compare the lower half, and at the end of the guided walk the lower third, keeping moving faces out of the scanner comparison. Back views omit the bottom 10% where the Flip button can stay highlighted. Day 64 uses only the top-left rent strip because the camera is still traveling. Always retain the full frames. This threshold prompts review. It cannot prove small text is legible. Independently check sign lettering, both window headers, prices, customer clearance and the recording through the next action. In portrait, turn to read each window separately. Compare the individual left and right detail frames. Review intended art changes before choosing a new reference and record its revision and reason in [#176](https://github.com/dock108dev/game-store-sim/issues/176).

To challenge the comparator, copy a candidate evidence folder into an empty disposable location and substitute its Arc front for its GX front. The check must exit nonzero and identify `gx-front`. Restoring the image must restore the original comparison. Removing the displayed model or blocking the entrance also fails the control replay independently of pixel differences.
