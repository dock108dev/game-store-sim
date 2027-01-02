# Build the first-person shop

Use [Godot 4.6.2 Standard](https://godotengine.org/download/archive/4.6.2-stable/) with matching export templates. Install them through **Editor → Manage Export Templates**. Open `encounter/project.godot` and let the import finish. Use the **Shop** presets under **Project → Export**. **Personal Mac** targets the older illustrated game.

The Shop presets use the `shop_floor` feature. The shop reuses the original catalog and names from `week_content.gd`. Its continuing campaign, transactions and checkpoints live in `first_person/store.gd`. Native exports keep `shop-floor.json` in the `replay-junction-floor-v1` user directory. Web exports use the current site's local storage key `replay-junction.shop-floor.v1`. Clearing site data erases that progress. Saves do not sync across devices.

## Personal iPhone or iPad install

**Existing development install** · Follow the [in-place upgrade check](#in-place-upgrade-check) before building or running anything on the phone. Preserve the app, team and bundle ID. The following fresh-install instructions are for a separate isolated business.

On a Mac, check [Xcode’s supported macOS and iOS versions](https://developer.apple.com/support/xcode/) and [Personal Team limits](https://developer.apple.com/support/compare-memberships/). Install Xcode, open it once, install the iOS platform if prompted and add your regular Apple Account in **Xcode → Settings → Accounts**. This development workflow needs no paid enrollment.

From the repository root, with Godot Standard at `/Applications/Godot.app`, choose a unique reverse-domain ID and keep it for future installs. Use a new output folder each time.

```sh
git rev-parse HEAD
out="$HOME/ReplayJunction-$(date +%Y%m%d-%H%M%S)"
python3 encounter/scripts/export_ios.py "$out" --bundle com.yourname.replayjunction &&
open "$out/ReplayJunction.xcodeproj"
```

The native app requires iOS 15.0 or later. The 27.2 device SDK requires at least 15.0, above the pinned Godot (14.0) and MoltenVK (13.0) device objects. The preset supplies the target and the exporter verifies it for both project and app configurations. Do not pass a deployment target override.

The script uses **Shop iOS** with **Export Project Only** and Debug. It points the shared scheme at the generated app target, clears the placeholder team and sets your bundle ID in the local project. It checks the privacy resources and icons and launches the game pack in desktop Godot with a disposable save. Look for **Verified shop, starter save and app icons** followed by a PCK checksum. Keep the adjacent PCK, frameworks and resources together. Godot requires a placeholder to export. Leave the checked-in preset alone and keep signing information local. Do not use the generated `export_options.plist` to distribute an app.

1. Connect and unlock your iPhone. Trust the Mac and finish pairing in Xcode’s **Devices and Simulators**. If prompted, enable **Settings → Privacy & Security → Developer Mode**, restart and confirm.
2. In the **ReplayJunction** app target under **Signing & Capabilities**, leave automatic signing enabled and choose the authorized development team. For a new personal installation you can use a **Personal Team** with a unique ID. Confirm **Edit Scheme → Run → Debug**, Apple Development signing and your phone as the destination. Press **⌘R**. If iOS asks you to trust your developer account, use **Settings → General → VPN & Device Management**.
3. After the first launch, stop the debugger, disconnect the cable and launch from the Home Screen. Renew an expired profile by running again with the same team and bundle ID. Avoid deleting the app, which can erase local progress. Personal Team profiles are short-lived. Check Apple’s current limits before relying on a renewal date.

### In-place upgrade check

1. On the paired phone, launch the existing app from the Home Screen without a debugger. Before any change, inspect the day, cash, remaining unit IDs, receipts and outstanding actions. Keep a private backup of the [checkpoint group](SAVES.md#upgrade-and-recovery) on the authorized Mac. If the shop has progressed, preserve it and compare its actual state across the update. Never reset it to match the example.
2. For the isolated $75 opening business, unpack both cartons, put Curb on display at $20, open and scan. Background and resume before payment. Expect $75 and an unpaid basket or a safe rescan. Charge once, cold launch and verify **day one, $95, five units, one $20 receipt**. Record the surviving IDs and receipt before advancing. Keep this paid checkpoint separately.
3. Install the prepared development update over the same app with the same team and bundle ID. Verify the intended source revision, signature and profile locally first. Stop if anything would require deleting the app or changing its identity. Relaunch from the Home Screen and compare cash, day, exact unit IDs and receipt with the paid checkpoint. Only then finish the shift, start day two and make a useful order or stock a case. For a progressed business verify a suitable next action.
4. Record both revisions, device class, iOS, Xcode version and observed results in [#21](https://github.com/dock108dev/game-store-sim/issues/21) and [#23](https://github.com/dock108dev/game-store-sim/issues/23). Keep account, team, device and bundle identifiers private. Record profile renewal separately.

### Diagnose a build before signing

Run in the same shell after export. These checks use the iOS device SDK. The 4.6.2 template’s Godot simulator archive was x86_64 only despite its manifest. Do not assume support for an Apple silicon simulator.

```sh
cd "$out"
xcodebuild -version
xcodebuild -list -project ReplayJunction.xcodeproj
xcrun lipo -archs ReplayJunction.xcframework/ios-arm64/libgodot.a
xcrun lipo -archs MoltenVK.xcframework/ios-arm64/libMoltenVK.a
xcodebuild -project ReplayJunction.xcodeproj -scheme ReplayJunction \
  -configuration Debug -destination 'generic/platform=iOS' \
  -derivedDataPath "$out/DerivedData" CODE_SIGNING_ALLOWED=NO build
```

Expect the **ReplayJunction** scheme, **arm64** twice and **BUILD SUCCEEDED**. Record that result, the source revision, template and Xcode versions in [#58](https://github.com/dock108dev/game-store-sim/issues/58). An unsigned build cannot run on the phone. If export fails or the scheme is missing, close Xcode, check the engine and template versions and export to another new folder. Reuse the bundle ID and select your team again. Avoid overlaying an existing project or copying target IDs from another export.

- **Wrong command line tools**. In Xcode’s **Settings → Locations** select the installed full Xcode and confirm `xcrun --sdk iphoneos --show-sdk-version` returns a version. If the phone appears as unavailable, check that Xcode supports its OS.
- **No profile or team**. Confirm the Apple Account, original development team, automatic signing, connected device and matching bundle ID. If your account has reached a free provisioning limit, check the [membership comparison](https://developer.apple.com/support/compare-memberships/) before retrying. Changing the ID creates a separate app and save container.
- **Unexpected privacy, icon or pack check**. Keep the error message and revision for [#47](https://github.com/dock108dev/game-store-sim/issues/47). Use the official Standard engine and matching templates. A changed permission, library or save path needs review before continuing.

Release engineering has a [separate unsigned rehearsal and archive checklist](APPLE.md). Keep using Debug for personal installation.

## Play on the iPhone Duo simulator

Use an Apple silicon Mac, Xcode with the Duo runtime, XcodeGen, and Godot 4.6.2 Standard with its iOS and single-threaded Web release templates. Check the actual destinations first. On Xcode 27.2 the Duo used a separate iOS 27.2 runtime. If the device is missing, use the [display lab](DISPLAYS.md).

```sh
xcrun simctl list runtimes
xcrun simctl list devices available
```

From the repository root, set `device` to the **simulator** UDID. Use a dedicated bundle ID for this playtest. Keep the same ID and install over the app to retain progress.

```sh
device='YOUR_SIMULATOR_UDID'
bundle=local.replayjunction.duo
out="$HOME/ReplayJunction-Duo-$(date +%Y%m%d-%H%M%S)"
bash encounter/scripts/build_ios_simulator.sh "$out" "$device" "$bundle" &&
xcrun simctl bootstatus "$device" -b &&
open "$(xcode-select -p)/../Applications/DeviceHub.app" &&
xcrun simctl install "$device" "$out/Simulator/DD/Build/Products/Release-iphonesimulator/Duo.app" &&
xcrun simctl launch "$device" "$bundle"
```

Select iPhone Duo in Device Hub. Use **Closed**, **Partially Open** and **Open** below the phone. Drag the stick to walk and drag the room to look. Try unpacking, picking up Curb, lowering its sticker to $19, placing it and opening. Scan Alex's case, close and reopen the Duo. Expect an unpaid $75 balance and **Charge $19**. Charge once and relaunch. Expect $94, one sale and five copies left.

The simulator target packages the Shop Web export inside a local WKWebView. It loads bundled files at `replay://shop/index.html` without a server. WebKit storage belongs to this app and origin. Deleting the app can erase that save. The script runs the existing Shop iOS export for its checks and app icons. Its signing message applies only to the separate device project. Simulator play does not establish native iOS storage, device performance or signing.

### Recover a stalled simulator

Keep the app installed. The simulator withholds taps until the Web export has started, WebGL has a context and the view shows a nonuniform frame with opaque coverage. Rotation cancels active gestures and invalidates outstanding snapshots. The host holds input until UIKit finishes the transition and a fresh sample shows the shop again. A startup timeout (30 seconds for the document and a further 30 seconds for WebAssembly and the first visible frame), later display stall, context loss or WebKit process failure opens the native retry screen. Tap the main message to reopen the same local save. If audio startup repeatedly times out, **Reopen without sound** bypasses Web Audio for this session only. The next ordinary launch tries sound again. Recovery depends on the last successful save. A timeout alone cannot identify an audio fault.

For [#57](https://github.com/dock108dev/game-store-sim/issues/57) use the same simulator binary on a conventional iPhone and Duo. On each, compare known healthy and unavailable host audio. Keep silent diagnostics separate. Use dedicated simulator businesses and preserve each installation.

```sh
# Run an ordinary cold start, then exercise the shop before the next trial.
xcrun simctl launch --terminate-running-process "$device" "$bundle"
# Diagnostic control only
xcrun simctl launch --terminate-running-process "$device" "$bundle" --silent-diagnostic
```

- Target five consecutive sustained cold starts per model and condition. Record every attempt, first usable frame, active display size, continuing visibility, actual sound, GPU or audio failure and recovery. Capture the active Duo display listed by `xcrun simctl io "$device" enumerate`. A launch screenshot alone cannot establish sustained play.
- Rotate, stock, scan and interrupt before payment. Background immediately after a successful display probe for longer than eight seconds. On return the simulator must wait for a fresh visible frame before accepting taps. Check the unpaid basket, charge once, reopen and verify the receipt and remaining units. With $20 Curb and a $75 start the paid balance is $95. Try another action after recovery.
- On healthy outputs, compare speakers and headphones while walking, trading, scanning and during a cup. Switch outputs, mute, interrupt and resume. Check for doubled loops, clipping, unmistakable scan and payment cues, saved mute and visible feedback while silent. Record listening and device results separately under [#71](https://github.com/dock108dev/game-store-sim/issues/71).

### Native arm64 simulator diagnosis

The official 4.6.2 Debug simulator archive advertised arm64 in its manifest but contained only x86_64. Inspect the actual slice with `xcrun lipo -archs "$out/ReplayJunction.xcframework/ios-arm64_x86_64-simulator/libgodot.a"`. For native debugging, build the missing slice from the [matching Standard source](https://godotengine.org/download/archive/4.6.2-stable/) with SCons in its own directory. Use the following commands only on a fresh export with the Intel-only simulator archive.

```sh
# From the extracted godot-4.6.2-stable directory
scons platform=ios target=template_debug arch=arm64 simulator=yes metal=no vulkan=no opengl3=yes scu_build=yes optimize=none debug_symbols=no -j8
sim="$out/ReplayJunction.xcframework/ios-arm64_x86_64-simulator/libgodot.a"
xcrun lipo -create "$sim" bin/libgodot.ios.template_debug.arm64.simulator.a -output "$sim.new" &&
mv "$sim.new" "$sim" &&
xcodebuild -project "$out/ReplayJunction.xcodeproj" -scheme ReplayJunction -configuration Debug \
  -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$out/NativeDerivedData" \
  IPHONEOS_DEPLOYMENT_TARGET=17.0 CODE_SIGN_IDENTITY=- build
```

This fixes the link step. On the tested Duo runtime, OpenGL ES used Apple's software renderer and the simulated Apple2 GPU fell below Godot's Apple4 Metal requirement. Use the WebKit build for play. Leave the installed templates and the device library intact.

## Desktop and browser

Run these commands from the repository root with Godot 4.6.2 on your PATH. Choose a fresh output directory for each build.

```sh
out="$(mktemp -d)"
godot --headless --path encounter --editor --import --quit
godot --headless --path encounter --export-release "Shop Linux" "$out/ReplayJunction.x86_64"
godot --headless --path encounter --export-release "Shop Windows" "$out/ReplayJunction.exe"
godot --headless --path encounter --export-release "Shop Mac" "$out/ReplayJunction-Mac.zip"
mkdir "$out/web"
godot --headless --path encounter --export-release "Shop Web" "$out/web/index.html"
echo "$out"
```

- Linux and Windows x86-64 builds include the game data in one executable. The Windows build is unsigned.
- The universal Mac ZIP is unsigned and unnotarized. macOS may block it, especially on Apple silicon. To play from source on a Mac, open the project in Godot and press F5.
- The Web build uses WebGL 2 and a single-threaded WebAssembly runtime. Keep the entire `web` directory together. For a local test, run `python3 -m http.server 8765 --bind 127.0.0.1 --directory "$out/web"` and open [localhost](http://127.0.0.1:8765/).

### Browser display recovery

Use a disposable browser profile on localhost. Scan Alex’s $20 copy at the
$75 opening and leave the charge unpaid. In the browser console, simulate
loss of the game surface with the WebGL test extension if available.

```js
document.getElementById('canvas').getContext('webgl2')
    .getExtension('WEBGL_lose_context').loseContext()
```

The shop must show recovery guidance. Click the previous Charge location,
press E and Escape, then choose Reopen shop. Check for $75 and no receipt.
Charge deliberately and reopen once more. Expect $95, five units and one
receipt. Repeat with a press held across the interruption and release after
the message appears. The browser and the simulator have separate recovery
screens. Exercise both before relying on either.

### Disposable browser and Simulator checks

Open the ordinary browser export under a new localhost origin. Use the same port and browser profile when continuing a shop. A new build goes under a different versioned path at that origin. Keep a backup of the entire closed profile with the matching build before testing an upgrade. See [Web upgrades](WEB_UPGRADE.md) and [profiling](PROFILING.md).

For Chromium, install Python Playwright and Pillow and pass the path to Chromium via `--chromium` if necessary. Use new output directories outside the project. These checks create isolated businesses. The week export includes a test driver and must stay separate from the playable package.

```sh
python3 encounter/scripts/check_web_startup.py "$out/web" --headed
python3 encounter/scripts/check_web_recovery.py "$out/web" "$out/recovery" --headed
python3 encounter/scripts/export_week.py "$out/variants" --matrix
python3 encounter/scripts/check_week_web.py "$out/variants/week" "$out/week-check" --headed --ordinary "$out/web"
for variant in original-reload reload; do
    python3 encounter/scripts/check_week_web.py "$out/variants/$variant" "$out/$variant-check" --headed --variant "$variant" --compare "$out/week-check/week.json" || exit 1
done
for variant in refusal singles tray; do
    python3 encounter/scripts/check_week_web.py "$out/variants/$variant" "$out/$variant-check" --headed || exit 1
done
```

The six variants share one diagnostic pack. Each opens a fresh profile. Compare continuous advancement with the historical gap (`--original-reload`) and same-frame replacement (`--reload`). The historical control requires the flat samples to fall inside the interval with no shop. Only the continuous and repaired routes must have zero flat samples. The ordinary continuation reopens the earned morning and separately advances the paid report. Keep profiles and week.json private. They contain synthetic checkpoints.

For an individual check, export a new directory with the matching argument, `--refusal`, `--controls singles` or `--controls tray`. Use `--skip-idle-draws` only for targeted diagnostic work. It still draws actions and the Day 7 transition. Never use the fixed-speed week driver for timing. The optional PR marker `[browser-profile]` runs Chromium on a separate Mac with its default graphics backend. Inspect the logged renderer before classifying the run.

The Shop iOS build selects an installed iPhone Simulator, preferring Duo. Its ReplayJunction-simulator artifact contains the playable Duo.app archive. Extract both archives before installation. On a fresh Simulator, use `xcrun simctl install "$device" Duo.app` and `xcrun simctl launch "$device" org.example.replayjunction.smoke`. This identity is shared by subsequent smoke builds. Preserve a used Simulator before upgrading. The automation bundles have separate identities and use synthetic shops.

Include `[simulator-profile]` in a PR description before pushing to run the separate timing matrix. The base and candidate shop are measured sequentially on one runner. The functional job checks the ordinary bundle before compiling any probes. Only the functional job captures the opening frame. The gameplay job records two live race frames and the following checkout separately from timing. Run both Simulator week variants with continuous draws. A sparse driver waiting for a display hold can otherwise stop drawing before the host gets a fresh frame.

The rotation probe requires a distinct hold and a complete unpaid frame in each orientation. Check the captured lower controls as well as the viewport dimensions. On the disposable CI device only, a timed-out termination can recover through one verified shutdown and reboot with the same app and data containers. Treat any change of identity, failed shutdown or failed boot as an infrastructure error. Never replay a timed-out launch or transaction.

If hosted Apple silicon capacity is unavailable, include `[simulator-intel]` before pushing to select the standard Intel macOS 15 runner for both jobs. When Duo is unavailable the Intel comparison prefers iOS 18 and Apple silicon prefers iOS 26. The logs identify the actual runtime and model. Record the architecture alongside the results. After a cold launch failure the suite also tries a minimal WebGL 2 canvas under the same display watchdog. Its two-tone frame isolates WebKit and the native snapshot path from Godot, WebAssembly, storage and audio. A separate diagnostic launch logs WebGL activity when startup fails. These controls cannot turn a failed launch into a pass.

On Intel, the functional job also builds the pinned native Simulator template with x86_64 and a separate disposable identifier. It checks the native PCK and privacy declarations, looks for the first saved six-copy delivery and captures the screen. This isolates the game from WebKit. Inspect the frame before drawing conclusions about the graphics path. The native control uses a different save container and does not test an upgrade from Duo.app.

If a high-density Simulator loses its WebGL context, try one drawable pixel per point on the same installed build. Quit the app first. The following command applies only to that launch. Normal launches retain native density. Text and edges can appear coarser. Confirm the actual canvas dimensions before comparing results.

```sh
SIMCTL_CHILD_REPLAY_STANDARD_DENSITY=1 xcrun simctl launch "$device" org.example.replayjunction.smoke
```

For a matched CI comparison include `[simulator-1x]` before pushing. Both the baseline and proposed Web packs use the same host and density. This comparison does not establish a native-density pass.

### Hosted Simulator graphics comparison

Some virtual Macs lose the WebKit GPU process in the Metal argument encoder during the first shop draw. On hosted Apple silicon use the compatibility mode below with one pixel per point. Run this command after installation, using the same Simulator ID and isolated bundle as above.

```sh
SIMCTL_CHILD_REPLAY_STANDARD_DENSITY=1 SIMCTL_CHILD_REPLAY_INLINE_UNIFORMS=1 xcrun simctl launch "$device" org.example.replayjunction.smoke
```

The host logs “Replay Junction using ordinary uniforms”. This mode reflects the original Godot 4.6.2 shader layouts and uploads the shop's values as ordinary WebGL uniforms. Variants can reuse the original link's field offsets when both stages agree on declarations and the converted programs agree on all active uniforms. A conditional inside a declaration forces fresh reflection. Locations, bindings and uploaded data stay local to each program. The functional suite checks a second program with the same layout and one with different padding. The initial covered wait after navigation is 90 seconds in this mode. The eight-second watchdog after opening and immediate input hold are unchanged. Relaunch without either environment variable for the standard path. In CI use `[simulator-uniforms]` and `[simulator-1x]` for both versions in the same comparison. Keep its measurements separate from the standard path. Check the two-tone controls with ordinary uniforms and with a uniform block if startup fails.

This opt-in path is specific to the bundled single-context Web export, its uniform types and the shop's light counts. Recheck the mappings and rendered frames when changing Godot versions, shaders or lighting. The browser build does not include this adapter.

On hosted Metal the same option uploads the three RGB shop sheets as RGBA with opaque alpha, retaining the original colors and mip levels. Verify the racing banner, boxed deliveries, unpacked sleeves and wood counter against the browser. Review the hosted opening and synthetic checkpoint artifacts, including the gameplay captures. Only the functional and gameplay jobs capture images. The timing job runs alone on a separate Simulator. Keep automated sales, blocked storage tests and full-quota checks in the dedicated diagnostic identities.
