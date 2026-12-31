# Measure the busy shop and community cup

[Device qualification #35](https://github.com/dock108dev/game-store-sim/issues/35) needs a ten-minute measurement on a representative recent iPhone. The [source profiler](../scripts/profile_shop.gd) measures a repeatable rendered workload on the machine running Godot. It is excluded from Shop exports. A software-rendered desktop run can expose a regression but cannot qualify an iPhone.

## Run a comparable pair

Use Godot 4.6.2 Standard with a real rendering display. From the repository root, run the import once per clean checkout. Leave the window active. Avoid other rendering jobs and record unavoidable contention.

```sh
git rev-parse HEAD
git status --short
godot --version
godot --headless --path encounter --editor --import --quit
godot --path encounter --resolution 720x420 --script res://scripts/profile_shop.gd -- --seconds 30
godot --path encounter --resolution 720x420 --script res://scripts/profile_shop.gd
```

The first command after import is a smoke test. The last one measures 600 seconds by default. Use the same resolution, renderer, display, VSync, audio driver and machine load before and after changing graphics. If audio is unavailable, add `--audio-driver Dummy` on both runs and record that difference. Do not use headless rendering, fixed frame rate, movie capture or an FPS override for timing.

The profiler prints a fresh `user://shop-profile-…` directory. Keep its files separate from personal saves. No user checkpoint is read. Verify that the log contains the final `SYNTHETIC SHOP PROFILE` line and no script or engine errors. Interrupted runs may leave partial samples. A zero exit code reports completed measurement, not achievement of the target.

## What the workload does

1. Start a disposable day-five shop with seed 7, $3,000 and 95 reputation. Use the ordinary ordering, receiving and upgrade commands to obtain inventory, the adjacent unit, remodeled fixtures and two booths. Book a cup with two distinct GX consoles and two distinct copies of Curb. Stock 32 spaces at $10 and admit three buyers with Sam at the trade desk. Load this checkpoint into the actual shop.
2. After the first draw and five additional warmup frames, measure a stationary queue with animated visitors and a camera visiting the racks, booths and checkout every eight seconds. There are 40 owned units including shelf stock, backroom copies, reserved baskets and equipment. The queue is deliberately held to keep the sales floor busy.
3. At halfway, close admission, scan and settle the three queued purchases, accelerate the departing visitors and start the cup. Keep the transition cost in the timing. The second half holds 37 units with twelve racers and two live viewport feeds. Both halves include synchronous checkpoint probes about every ten seconds. The profile stops during the race. The [league test](test_league.gd) separately exercises payment and equipment return.

## Read the evidence

- **profile.json** gives the engine, operating system, graphics adapter, viewport and separate intervals for the store, cup and whole run. First frame measures from adding the prepared scene to the first post-draw signal. It excludes editor launch, imports and synthetic fixture preparation. Save latency measures the game’s save call including validation and recovery copies.
- **frames.csv** records monotonic microseconds between consecutive rendered frame signals. Percentiles use the nearest rank. The target is **at least 95% of measured intervals at or below 33,300 microseconds**. Count slow frames directly and retain the worst frame. The first cup interval includes the change of workload. Slow transitions can make a short run overrun its request or supply only one cup sample. Inspect both phase counts before drawing conclusions. Post-draw timing includes CPU work and scheduling. It is not display presentation latency or an isolated GPU cost.
- **samples.csv** records elapsed time, workload counts, save latency, engine static memory, reported graphics and texture memory, draw calls, primitives and the process-time monitor. The monitor values can lag by a frame or more at transitions. Zero graphics memory can mean unsupported reporting. Compare warm samples within each phase, separating allocation of the race scene from subsequent growth. Engine static memory includes the profiler’s growing frame array. Check resident memory independently.
- Keep `synthetic.json` and siblings private to the test. For a matched comparison record both SHAs, exact commands, OS, display dimensions, adapter, background load, sample counts, frame distribution, save distribution, peak draw calls and geometry, warm memory trend and every failed target in #35. Include a sanitized trace and an explanation of any missing observation.

## Confirm on a phone

Use the [device instructions](BUILD.md) to establish install and recovery. For performance record build configuration and exact hardware class, iOS, display modes, charge state, thermal starting state and whether a debugger is attached. Reproduce a busy expanded shop with at least 32 owned copies, visitors, seller, allocated demo gear and an earned twelve-person cup. Keep the same camera route and scenario across candidates. Record deviations from the scripted workload.

Capture actual frame presentation and hitches with Instruments, time CPU work with Time Profiler, check resident memory and allocations after warmup and inspect available GPU and energy diagnostics. Record shader stalls, save pauses, thermal changes and battery behavior only where measured. Compare with a run outside the debugger. Open the supplier, change orientation, interrupt an unpaid scan, resume, charge once and reopen to verify the next action. Attach the device result separately from this source measurement.

## Race feed comparison

An offline Linux GL Compatibility trace isolated the two live race screens in a day-54 cup. With the camera and simulation fixed, a frame that refreshed both screens used 1,584 draw calls. Reusing both previous textures took 254. Disabling the crowd instead left 1,446. Keep both feeds and all guests. The road, lane markers and rails are quadrilaterals, so the race can submit four-point canvas primitives and let the engine batch them.

A matched comparison at a second instant on the combined review used 720×420, seed 7 and two 512×360 feeds. The day-54 checkpoint had 17 owned units, four of them assigned. Hold the initial cup camera, disable automatic processing, step the league manually 90 times at 1/15 s and request three consecutive redraws of both subviewports. Using Godot 4.6.2 and Mesa llvmpipe, total draw calls dropped from 1,601 to 699. The feeds changed from 683 and 662 to 232 and 211. Total primitives stayed at 89,856. The eight feed snapshots at steps 1, 21, 51 and 90 matched byte for byte. Compare the screen images directly. The surrounding crowd has its own animation state.

This checks submission cost and visual continuity. The larger ten-minute workload above and actual device measurements remain separate.

## Cup entry and the cost of a booking

Run the same paid fixture six times per process. Keep the window in focus and keep other rendering jobs idle. On a Mac with unavailable audio we used the same diagnostic driver for both runs.

```sh
godot --audio-driver Dummy --path encounter --resolution 720x420 --script res://scripts/profile_entry.gd
```

The first trial is process-cold. The next five rebuild the scene in that process. The probe measures adding the already booked shop through first draw, allows 60 frames of normal play, then times closing, three checkouts, checkpointing and the first rendered cup frame. It checks 12 guests, two screens, race progress, a single payout, exact equipment return, a fresh load and the next day's first receipt. The probe accelerates service through Store commands. It does not measure a physical touch, display presentation latency or thermal behavior.

On an Apple M3 Pro with Godot 4.6.2 Standard GL Compatibility, we compared the instrumented `09fbe171` gameplay with `cc09cdbd`. Runs interrupted by a lost window focus were discarded. Times below are milliseconds.

| Measurement | Before | Prepared booking |
| --- | ---: | ---: |
| First shop draw, cold | 624.7 | 692.3 |
| First shop draw, warm median | 291.9 | 376.6 |
| Close through scene refresh, warm median | 58.3 | 21.4 |
| Cup entry, cold and worst | 230.6 | 60.5 |
| Cup entry, warm median | 196.6 | 54.4 |
| Cup entry, all six in order | 230.6, 195.5, 202.7, 196.6, 198.6, 196.3 | 60.5, 54.4, 57.3, 43.5, 55.2, 45.7 |

Cold actor creation cost 36.6 ms and the two viewport setups cost 12.6 ms before the change. The remaining draw and checkpoint interval accounted for 158.7 ms of cold entry. Hiding only the screens in a diagnostic run reduced a 240.5 ms entry to 156.4 ms. Dimming the lights independently measured 183.4 ms. These are individual comparisons, and the residual includes rendering, scheduling and shader work that the timer cannot isolate.

The booked shop shows both starting grids, builds one hidden guest per frame and admits the complete field together. That measurement kept the overheads dimmed. The warm median engine static memory just before closing rose from 56.17 to 58.53 MB, and at entry from 57.25 to 57.42 MB. Earlier loading and memory are the trade-off. Entry still exceeds 33.3 ms. Repeat on the combined candidate and use the separate ten-minute device route for sustained performance.

## Check event lighting and guest geometry

At `05f90aa` the five sales lights were dimmed to 0.015 during races. On desktop the central diffuser still drew a shadow map for the moving crowd. During a cup the ceiling circuit now switches off. The screen lights, directional fill, ambient light, floor contact patches and both live feeds remain active. Finish the cup and check that all overheads return at their original energy. Mobile already skipped this shadow map.

To isolate this cost, use a disposable copy with the opening camera from `start_cup()`, the same booking and active feeds. Advance the league by 0.1 seconds per measured draw. In separate short blocks disable only the shadow, then only the overhead circuit. Restore the full scene between comparisons. Exclude the first two frames of each block while changing modes and compare median primitives as well as time. In the Linux GL investigation the median dropped from roughly 227,000 primitives to 127,000 with the circuit off. Host load and race phase vary. Use the complete moving workload above for the comparison that includes the transition.

Check the twelve articulated guests at a distance and up close. They share meshes by appearance and keep independent poses. The named shoppers use additional expression surfaces for decisions during the business day. Do not infer a device pass from lower geometry counts, and do not include the diagnostic switches in the exported game.

## Measure a real close and the next input

Generate a disposable earned checkpoint with the seed-7 growth route. Use the absolute path from its printed output directory. Keep the source file unchanged across builds. For an upgrade comparison, generate it on the older build with the same pre-close capture in `test_growth.gd`. The probe copies it to a separate trial directory each time.

```sh
godot --headless --path encounter --script res://first_person/test_growth.gd
godot --audio-driver Dummy --path encounter --resolution 720x420 --script res://scripts/profile_entry.gd -- --opening
godot --audio-driver Dummy --path encounter --resolution 720x420 --script res://scripts/profile_entry.gd -- --earned "/absolute/path/to/pre-cup.json"
```

Each command with a display runs six trials. Trial zero includes process-cold work. Use the median of trials one through five for warm measurements. `engine_to_draw_us` measures from the engine timer origin, `first_us` from adding the shop to the tree. Inspect the separate frame distributions, static memory, texture, geometry and draw samples. Monitor values may lag and a sample may miss a feed redraw.

After 60 frames, the earned probe presses E on **Close shop** after the final customer has left. `handler_us` covers the synchronous action including the save. `entry_us` includes that handler and runs to the first post-draw with **Race a lap** available. Compare `prepared_us` and `total_build_us` to identify guest or screen creation during entry. Equal counters mean that work happened earlier. The residual contains submission, rendering, synchronization and scheduling. To verify control, the probe injects Escape, waits for a rendered **Desk** and measures that response as `desk_us`. It returns to the race for 30 more draws, checks both feeds, pays $84 once, returns the original equipment and loads a fresh Store to receive any delivery and make a sale. Five cleanup frames separate scenes. The opening variant exercises the Desk in a fresh $75 shop. These are software input and post-draw measurements. Measure physical touch and presentation separately on the phone.

### Isolate the navigation cost

In two copies of the same single-player development tree, compare the previous full route rebuild after guest changes with the footprint update. Keep the original full rebuild when furniture changes. The floor test checks each of 9,350 grid points against the walking collision test during admission, after departure and when a smaller field replaces the cup.

On an M3 Pro, macOS 27.0.1, 720×420, Godot 4.6.2 GL Compatibility with Dummy audio and captures off, the same day-66 checkpoint from `21d5251f` gave these warm medians in milliseconds. The runtime difference was confined to floor routing. This is an isolation experiment on the removal work in progress. Repeat it on the reviewed build.

| Five warm trials | Full grid | Guest footprints |
| --- | ---: | ---: |
| Earned shop first draw | 442.666 | 429.911 |
| Earned close handler | 14.101 | 8.493 |
| Earned close through usable race | 52.287 | 45.582 |
| Earned first draw after handler | 38.223 | 37.082 |
| Three-sale fixture first draw | 501.587 | 506.792 |
| Three-sale fixture close through refresh | 8.296 | 2.704 |
| Three-sale fixture entry | 35.845 | 30.360 |

The earned cold entry went from 84.799 to 78.218 ms. Guest and viewport counters were unchanged from before the close on every trial. The improvement was in the handler. The remaining draw interval alone still missed 33.3 ms on the earned route. No quality settings changed. Do not infer a physical-device pass or a fixed speedup from this short comparison.
