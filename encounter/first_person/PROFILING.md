# Measure the busy shop and community cup

Use the browser and iOS Simulator separately. The [source profiler](../scripts/profile_shop.gd) also runs on desktop for diagnosis. Keep the normal playable export separate from all diagnostic builds.

## Profile a Web export or simulator wrapper

Use Godot 4.6.2 Standard with its Web release templates. Generate the Day 66 checkpoint on the baseline and reuse its exact bytes for both builds. Use a fresh test profile for each invocation. Keep the checkpoint and its siblings outside the project.

```sh
godot --headless --path encounter --editor --import --quit
godot --headless --path encounter --script res://first_person/test_growth.gd
# Set checkpoint to pre-cup.json under the printed Output directory.
python3 encounter/scripts/profile_web.py "$checkpoint" ./cup-web --mode earned
python3 encounter/scripts/profile_web.py "$checkpoint" ./busy-web --mode busy
python3 encounter/scripts/check_web_profile.py ./cup-web --headed
python3 encounter/scripts/check_web_profile.py ./busy-web --headed
```

Install Python Playwright and Chromium. The runner serves each build on a new loopback origin and opens a disposable Chromium process. Use `--chromium PATH` for another installed binary and `--system-gpu` instead of `--headed` to request the system default GPU path. Record the actual renderer in the output. Keep software results separate. Use `--baseline` only to record a comparison run without candidate qualification. For manual inspection, serve one directory with `python3 -m http.server 8765 --bind 127.0.0.1 --directory ./cup-web` and open its index.html in a new disposable profile. Both modes write the local shop key and reject nonempty storage. Use synthetic data only.

Keep other rendering jobs, screen capture and accelerated play off. Use the same checkpoint bytes, driver, settings, host load and viewport across revisions. Save the console output, engine version, host and revision. For the Simulator use the isolated timing suite in [run_checks.sh](../scripts/duo/run_checks.sh). It prepares the baseline and candidate with the same profile scripts. The native watchdog must confirm the display before the diagnostic accepts input.

- **Readiness and faults.** `PROFILE READY` records the first focus and display check after setup. The startup wait is bounded to 30 seconds of engine time and retains the native hold. Any subsequent display or document interruption invalidates the active trial. `PROFILE INTERRUPTION` retains the first host event even if it cleared between frames. `PROFILE DIVERGENCE` records the stage, focus, pause, checkpoint and viewport state. Inspect both before repeating a failure.
- **Sampling.** Inspect `initial_msaa` and `final_msaa` on each `PROFILE OUTCOME` or `PROFILE SUMMARY`. Godot mode 1 means two samples and mode 0 disables multisampling. `switch_us` includes the first draw after a switch, or reads −1 if no switch occurred. A qualifying slow Web viewport keeps its reduction across scene replacements. A new browser process starts fresh. The Simulator starts in mode 0.
- **Earned.** The six-trial procedure below retains the 60 shop, 30 racing and five cleanup draws. Each `ROUTE` splits the close-to-draw interval into `until_pre_draw_us` (including the handler, game work and scheduling) and `draw_us` (engine rendering and submission through post-draw). `PROFILE OUTCOME` includes checkpoint and refresh within the handler, HUD rebuilds and the next sale. Compare cumulative `glCalls` in `PROFILE PRE-ENTRY` and `PROFILE ENTRY` for observed WebGL shader, link, status, texture and framebuffer calls. These nested durations can include queued work. They cannot establish GPU execution or presentation time. Verify a full cold reopen separately.
- **Race lighting.** On Web a paid booking prepares the three lit shader variants used with the overheads off. An isolated 8×8 viewport requests a material on each of booking frames 8, 12 and 16, then frees itself. Admission cancels any remaining work. Compare the complete shop frame distribution and startup alongside Close. In the WebKit adapter the link interval includes nested program queries. Do not sum those durations.
- **Busy.** The ordinary-speed fixture holds 40 units. Open the playable kiosk, steer past the first car and return to the same three buyers. This segment counts in shopping and overall time, with a separate demo distribution. At one quarter of the run the driver invokes the visibility handler and checks that the clock stops. `PROFILE PAUSE` records the planned interruption in microseconds. The resumed draw counts toward the active time. Exercise actual OS backgrounding separately. Three buyers leave after service before the 12-person cup. `PROFILE SAMPLE` records phase, workload, resource and checkpoint counters about every ten active seconds. Match each sample to host RSS observations where available. `PROFILE SUMMARY` includes shopping, checkout, aggregate store, cup and overall frame distributions. Checkout is a subset of store. Action-to-draw covers software dispatch through the following submitted frame. The ten-minute target is at least 95% of active intervals at or below 33,300 µs, plus stable warm memory per target. A complete trace alone is insufficient. Shorter `--seconds` runs are diagnostic only.

To check the normal game separately, run this command against the ordinary **Shop Web** export at 720×420. `--headed` requests a host graphics display. Omit it for headless SwiftShader. Choose a new output directory. Keep it private because it includes the test profile.

```sh
python3 encounter/scripts/check_web_cup.py ./web "$checkpoint" ./cup-evidence --headed --capture
```

The check drives Close, Finish, Count the till and Start day 67. It compares both the payout and original gear, starts a new browser process on that same profile and completes the next sale. Compare the two race screenshots to verify both feeds advance. The Simulator diagnostic waits for each non-flat snapshot to be saved before requesting the next stage. Confirm both captures show the live race, then verify Kit buys #184 for $27 and the till reaches $196.20. Keep this run separate from timing.

The browser starts with 2× multisampling in the 3D scene. The Simulator wrapper requests single-sample rendering before the first shop frame, avoiding a multisample allocation while WebKit starts. Edges may look rougher there. The initial setting does not count as a switch. After five warm-up intervals in the browser, the floor checks blocks of 30 consecutive active frames. If 24 or more exceed 33.3 ms, it switches off 3D multisampling for that scene. Texture detail, resolution, the HUD and race feeds stay unchanged. Pauses, long gaps and skipped draws reset the block. The switch interval is included in measured frames. `switch_us` gives the first post-draw interval after switching, or −1 if no switch occurred. The fallback trigger is separate from the 95% frame target.

Zero static-memory counters in release builds are unavailable measurements. Track host resource use separately. Input timings end at Godot’s post-draw signal. They include scheduling and submission but do not isolate the GPU or display presentation.

## Run a comparable desktop pair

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
3. At halfway, close admission, scan and settle the three queued purchases, and start the cup. The desktop diagnostic accelerates departures. The Web driver waits for ordinary departures on both targets. Keep the transition cost in the timing. The second half holds 37 units with twelve racers and two live viewport feeds. Both halves include synchronous checkpoint probes about every ten seconds. The profile stops during the race. The [league test](test_league.gd) separately exercises payment and equipment return.

## Read the evidence

- **profile.json** gives the engine, operating system, graphics adapter, viewport and separate intervals for the store, cup and whole run. First frame measures from adding the prepared scene to the first post-draw signal. It excludes editor launch, imports and synthetic fixture preparation. Save latency measures the game’s save call including validation and recovery copies.
- **frames.csv** records monotonic microseconds between consecutive rendered frame signals. Percentiles use the nearest rank. The target is **at least 95% of measured intervals at or below 33,300 microseconds**. Count slow frames directly and retain the worst frame. The first cup interval includes the change of workload. Slow transitions can make a short run overrun its request or supply only one cup sample. Inspect both phase counts before drawing conclusions. Post-draw timing includes CPU work and scheduling. It is not display presentation latency or an isolated GPU cost.
- **samples.csv** records elapsed time, workload counts, save latency, engine static memory, reported graphics and texture memory, draw calls, primitives and the process-time monitor. The monitor values can lag by a frame or more at transitions. Zero graphics memory can mean unsupported reporting. Compare warm samples within each phase, separating allocation of the race scene from subsequent growth. Engine static memory includes the profiler’s growing frame array. Check resident memory independently.
- Keep `synthetic.json` and siblings private to the test. For a matched comparison record both SHAs, exact commands, OS, display dimensions, adapter, background load, sample counts, frame distribution, save distribution, peak draw calls and geometry, warm memory trend and every failed target in the performance issue. Include a sanitized trace and an explanation of any missing observation.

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
