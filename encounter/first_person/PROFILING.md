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
