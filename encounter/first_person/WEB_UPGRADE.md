# Check an upgrade on disposable shops

## Browser

Use two ordinary [Shop Web exports](BUILD.md#desktop-and-browser) in separate directories. Keep the nine files from each export together. A new version needs a new path for the entire directory, including the page, engine, pack and both audio worklets. Keep the protocol, host, port and browser profile unchanged so the same [checkpoint group](SAVES.md#upgrade-and-recovery) remains available. For example, move from `http://127.0.0.1:8765/index.html` to `http://127.0.0.1:8765/<new-revision>/index.html`. Close previous game tabs before switching.

From the repository root, use Python with Playwright, Chromium and Godot 4.6.2 Standard. The migration fixture needs commit `42e1aaa2` in local Git history. Supply an unused output directory. On a Linux host with a GL display, append `--headed` or run that mode under Xvfb. Omit `--capture` to skip screenshots.

```sh
python3 encounter/scripts/check_web_upgrade.py "$base_web" "$candidate_web" "$new_output" \
  --engine "$godot" --chromium "$chromium" --capture
```

The [check](../scripts/check_web_upgrade.py) probes the proposed PCK, then serves both exports on one temporary loopback origin with caching enabled. It keys the new directory by all nine file digests. It logs the manifests and the browser's transferred and decoded pack sizes. It checks the loaded resource paths, page errors, WebSockets and unexpected page requests. Chromium may refresh the previous favicon on restart. The check allows that local GET only when the icons match byte for byte. Browser-level background traffic is outside that observation.

1. Open the earlier writer’s synthetic queue on the baseline, scan Alex’s $20 Curb and keep the original v1 bytes. Expect $75 and six copies.
2. Close Chromium and copy the entire profile to `before-upgrade`. Launch the candidate on the original test profile. Pay once, restart twice and compare inventory, service rights and receipts. Scan and charge the next $26 copy. Expect $121 and four copies.
3. Restore a second copy of the prior profile to `rollback`. Verify the complete original local storage group before opening the baseline. Complete Alex’s charge there. The upgraded shop remains separate under `profile`. Keep the test profiles private.
4. In a separate `storage` profile, start with a truncated primary and the unpaid scan as backup. Inject a read denial, restore access and confirm recovery. Check that the damaged bytes survive. Fill the real local storage quota and charge Alex. The saved shop should still show $75 until space is freed and **Retry save** records exactly one $20 receipt. Reopen twice and sell Tidebound for $26. Both the retry and ordinary upgrade branches should reach $121.
5. In a third profile, scan Sam’s $14 Orbit and charge $4.40 cash plus $9.60 store credit. Count the till and advance. Review the original allocation under **Desk → Service desk**. Only confirmation should refund it. Reopen to check the $75 till, restored credit and quarantined copy #3, then pick up #1.

For the six v1 conversions, interrupted writes, 13 earlier v2 checkpoints and old-reader rollback, run `python3 encounter/scripts/check_migration.py --engine "$godot" --v2`. This also needs commit `21d5251f` in local Git history. The model checks compare every saved field after conversion, including payments and reserved gear. Keep them distinct from browser and Simulator results.

## iOS Simulator

The [ordinary build](BUILD.md#play-on-the-iphone-duo-simulator) checks the installed package inputs before launch. The [package check](../scripts/check_simulator_package.py) compares each bundled Web file with the source export and checks the generated app identity, Simulator platform, permissions and single-window declaration.

The [diagnostic run](../scripts/duo/run_checks.sh) uses a fresh Simulator and an isolated upgrade identity. Its [test script](../scripts/simulator_upgrade.py) generates a seed-174288 shop with three queued purchases. It refuses to seed an existing business. Keep the same app identity and `replay://shop` origin across the update. Install over the first version without deleting it.

The first launch scans Alex’s copy. Launches two and three check the unpaid scan, then charge once. Launches four and five verify the paid checkpoint, then scan and sell Tidebound. Launch six checks $121 and two receipts. Each trial starts after the native display check. These generated keyboard events exercise the Web game in the diagnostic wrapper. Keep its script out of the ordinary playable package.

The [storage suite](../scripts/duo/check_storage.sh) shuts down the disposable Simulator after the first scan and clones the whole device before updating. It boots the original device to install the candidate. It then boots the separate clone with its prior app, checks the $75 unpaid scan and pays once to $95 there. On each branch it compares the installed HTML and PCK against the matching export and checks WebKit asset delivery in the launch log.

Separate test identities repeat the storage-pressure and split-tender routes above. The shared [pressure probe](../scripts/duo/pressure.js) fills local storage until even one more character fails. It then frees only the increase needed to rotate the prior primary into the backup. The game must complete that rotation byte for byte and hit a real quota error writing the paid primary. The probe records keyboard delivery, display holds, attempted checkpoint roles, exception names and pending versus saved totals in cents. A failed backup, missed input or early payment fails the check. A final cold restart verifies the second sale. Keep these profiles and the complete rollback copy private.
