# Replay Junction on Apple platforms

[Release readiness #47](https://github.com/dock108dev/game-store-sim/issues/47) · [Personal install](BUILD.md#personal-iphone-or-ipad-install) · [Store listing drafts](STORE_LISTING.md)

## Decision and dated source check

**Development only.** For an existing app, keep the original authorized development team and follow the [in-place upgrade check](BUILD.md#in-place-upgrade-check). A free Personal Team can be used for a separate fresh install. Keep the owner’s Apple Account, unique development identifier and signing assets on the Mac. Enrollment, agreements, fees, distribution signing, validation with Apple, uploads, invitations, submissions and release each need owner authorization.

On 2026-12-30 we checked [upload requirements](https://developer.apple.com/support/upcoming-requirements/) and [Apple’s submission page](https://developer.apple.com/app-store/submitting/). Plan for at least Xcode 26 and SDK 26 now and the announced SDK 27 requirement in April 2027. This project targets iOS 15 or later for iPhone and iPad. The rehearsal used macOS 27.0.1, Xcode 27.2 and iOS SDK 27.2. [Apple’s support table](https://developer.apple.com/xcode/system-requirements) lists macOS 26.6 or later for this Xcode and supports the iOS 15 target. Recheck against the actual submission date.

[Personal Team](https://developer.apple.com/support/compare-memberships/) profiles expire after seven days. Renew with the same identity and never delete a live shop to update it. For any distribution decision, confirm the account, seller identity, program terms and territory with the owner. Check [review guideline 5.1.1](https://developer.apple.com/app-store/review/guidelines/) for a working in-app and metadata privacy policy link. The local notice and draft copy still need a support address and a public policy URL. Complete the [age-rating questionnaire](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/) including depicted gameplay. Assess [accessibility claims](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels/) across every essential task before advertising any support.

| Recheck immediately before submission | Evidence to preserve |
| --- | --- |
| [Submitting apps](https://developer.apple.com/app-store/submitting/), [upcoming requirements](https://developer.apple.com/news/upcoming-requirements/), [Xcode compatibility](https://developer.apple.com/support/xcode/) | Applicable upload rules, SDK, macOS host, deployment range and device OS. Building with a newer SDK and supporting older phones are separate decisions. |
| [Membership benefits and limitations](https://developer.apple.com/support/compare-memberships/), [enrollment](https://developer.apple.com/programs/enroll/) | Current provisioning limits, renewal terms and program fee in the owner’s region. Confirm individual or organization identity and seller name before committing. |
| [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/), [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/), [App Store Connect Help](https://developer.apple.com/help/app-store-connect/) | Record actual applicable clauses and unresolved device, localization, screenshot, accessibility, age-rating and policy requirements. |
| [Privacy disclosures](https://developer.apple.com/app-store/app-privacy-details/), [required reasons](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api), [SDK requirements](https://developer.apple.com/support/third-party-SDK-requirements/) | Inventory each final binary, SDK and extension, required signatures and reasons. Attach a sanitized archive privacy report. |

## Rehearse unsigned Release on a Mac

From a clean candidate at the repository root use a new directory, matching templates and a dummy ID. Keep the personal Debug project separate. The flag changes both the exported engine library and the scheme. Selecting Release on a previous Debug export can still link the Debug engine.

```sh
set -eu
git rev-parse HEAD
git status --short
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
out="$HOME/ReplayJunction-Rehearsal-$(date +%Y%m%d-%H%M%S)"
python3 encounter/scripts/export_ios.py "$out" --bundle org.example.replayjunction --release-rehearsal
cd "$out"
xcodebuild -list -project ReplayJunction.xcodeproj
xcrun lipo ReplayJunction.xcframework/ios-arm64/libgodot.a -verify_arch arm64
xcrun lipo MoltenVK.xcframework/ios-arm64/libMoltenVK.a -verify_arch arm64
archive="$out/Shop.xcarchive"
xcodebuild -project ReplayJunction.xcodeproj -scheme ReplayJunction \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$out/DerivedData" -archivePath "$archive" \
  CODE_SIGNING_ALLOWED=NO DEBUG_INFORMATION_FORMAT=dwarf-with-dsym archive
app="$archive/Products/Applications/ReplayJunction.app"
xcrun lipo "$app/ReplayJunction" -verify_arch arm64
cmp ReplayJunction.pck "$app/ReplayJunction.pck"
plutil -lint "$app/Info.plist" "$app/PrivacyInfo.xcprivacy"
xcrun dwarfdump --uuid "$app/ReplayJunction"
xcrun dwarfdump --uuid "$archive/dSYMs/ReplayJunction.app.dSYM"
```

Expect an iPhoneOS archive, matching game data, readable manifests and identical executable and dSYM UUIDs per architecture. Keep symbols indexed by version and build in private storage. Test symbolication with Xcode Organizer or Devices and Simulators against a sanitized local crash report. Confirm useful native frames and document missing third-party symbols. An unsigned archive cannot establish on-device behavior, provisioning or App Store validation. Keep the project’s placeholder export options out of any distribution workflow.

### Build facts to remeasure on every candidate

- The [preset](../export_presets.cfg) selects both iPhone and iPad. The generated Xcode settings were arm64, deployment target 15.0, device families 1 and 2, full screen, all four orientations, version 0.1.0 and build 1. Retest actual iPad support including windowing and revisit the target if the selected SDK or device testing requires a change. Do not advertise an unqualified family.
- The [exporter](../scripts/export_ios.py) expects project-only output, one app target and automatic signing. It fixes all scheme references and clears the team. The [pack check](../scripts/check_ios_pack.gd) opens the real entry scene with disposable state, requires $75 and six units, checks the save identity and rejects stray top-level prototype or test files. Desktop Godot reads the pack. This cannot exercise UIKit or the iOS executable.
- Release rehearsal on Linux inspected 2,219 arm64 Godot objects and one arm64 MoltenVK object in the device archives. The Godot simulator archive contained 2,156 x86_64 objects only. Debug had 2,221 arm64 and 2,158 x86_64 respectively. Use a device for qualification. The simulator folder name alone is misleading.
- The 1024-pixel controller artwork comes from [shop_icon.svg](shop_icon.svg). The checker refuses transparent icons and writes opaque RGB PNGs. All 16 tested icons retained identical RGB samples. Inspect the compiled asset catalog on every supported display and capture the actual launch storyboard and transition. The engine’s stock splash remains a presentation review item.

## Review matrix

These guideline groupings are a working checklist. Confirm section numbers and exact wording on Apple’s current pages.

| Area | Current implementation or evidence | Before clearance |
| --- | --- | --- |
| 2.1 completeness, 2.3 metadata, 4.2 gameplay | The [opening week](../../README.md) connects owned cases to customers, trades, rent and improvements. | [#36](https://github.com/dock108dev/game-store-sim/issues/36) owner and uncoached testing. Exercise every menu and pause path. Remove diagnostics and broken placeholders. Match listing, support and reviewer route to the signed build. |
| 2.4 hardware, 2.5 software | Godot GL Compatibility, iOS safe-area handling, focus and pause saves in [shop.gd](shop.gd). No native extensions in the inspected project. | [#21](https://github.com/dock108dev/game-store-sim/issues/21) offline launch, audio interruption, relaunch and protected in-place upgrade. [#35](https://github.com/dock108dev/game-store-sim/issues/35) every supported size, 44 pt reach, motion, thermal, battery and 10-minute 32-unit test with two stations and a 12-person cup. Require 95% of frames within 33.3 ms and stable warm memory. Audit final binary for public API use, signing and executable downloads. |
| 5.1 privacy | Local game state, no sign-in, no observed gameplay HTTP client or ad, analytics or account SDK in shop source. Details below. | Verify archive and runtime traffic with fresh and returning shops, including crashes. Supply policy, in-app access, retention and support process. Reassess ATT if tracking is added. |
| 5.2 rights | Current game sources and template attribution below. | Confirm rights for every image, name, font, recording, app icon, promotional capture and linked binary. Retain proof and license copies. |
| 1 safety, 3 commerce, 5.3 gaming | Simulated US dollars pay for stock and race fees. Fictional guests, no player chat, cash-out, paid random rewards or real checkout in the inspected loop. | Complete current content questionnaire against every accessible game and cover. Recheck any real-money plan with owner approval and applicable Apple payment rules. |
| Store operations | No production access used. | Decide seller identity, support URLs, territory, content rights, age ratings, export compliance and pricing. Review the template’s non-exempt encryption answer with the actual dependency list. |

## Data and dependency audit

| Surface | Observed scope | Verification still required |
| --- | --- | --- |
| [Shop checkpoint](SAVES.md) | Local sales, fictional requests, event records, stock, choices and badge/sign preferences. Native save plus recovery copies in the app container. Web uses origin-local storage. | Verify installation-specific paths and OS backup behavior. Test deletion on disposable state, including recovery siblings. Restarting a week is not erasure. |
| Network, sensors, tracking | No gameplay transport, account service, ad SDK or sensor request in shop scripts. The browser bridge uses local storage. The simulator loads packaged files from its own WebKit scheme. | Verify signed Release traffic and prompts on clean and upgraded shops. Separate Web hosting requests, engine debugging and owner support from gameplay. Check system backups and crash reporting independently. |
| Generated app | Project entitlements empty. No background modes or file sharing. The exporter removes three blank template purposes. Both export and the CI app check reject unexpected purpose strings and services. | Inspect signed entitlements and device logs. Record each prompt and the action that triggered it. |
| Privacy manifest | Tracking false and no collection declared. The shop reads file metadata in its own container (C617.1), never displays file dates, and uses elapsed timers (35F9.1). | Reconcile with a signed archive privacy report and [Apple’s definitions](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons). Include support and diagnostics if added. |

The unsigned binary imports socket APIs and `statvfs`. A symbol alone does not show a request. Godot [requires a disk reason](https://github.com/godotengine/godot/blob/4.6.2-stable/editor/export/editor_export_platform_apple_embedded.cpp#L180-L194) and links [the Unix capacity query](https://github.com/godotengine/godot/blob/4.6.2-stable/drivers/unix/dir_access_unix.cpp#L516-L526). The [engine movie writer](https://github.com/godotengine/godot/blob/4.6.2-stable/servers/movie_writer/movie_writer.cpp#L98-L114) checks capacity before recording and displays available space in a low-space warning. E174.1 and 85F4.1 reflect that engine functionality. The game never requests recording or queries free space. It verifies a temporary write before replacing a checkpoint. Confirm the applicability of these template reasons on the intended signed build before release.

### Microphone review

Godot 4.6.2 includes a [recording permission request](https://github.com/godotengine/godot/blob/4.6.2-stable/drivers/apple_embedded/os_apple_embedded.mm#L822-L842) for `appleembedded.permission.AUDIO_RECORD`. It is separate from [CoreAudio input setup](https://github.com/godotengine/godot/blob/4.6.2-stable/drivers/coreaudio/audio_driver_coreaudio.mm#L182-L185) and [capture activation](https://github.com/godotengine/godot/blob/4.6.2-stable/servers/audio/audio_server.cpp#L1853-L1865), which both check `audio/driver/enable_input`. The shop synthesizes playback. No game call requesting permission or activating capture was found. The [pack probe](../scripts/check_ios_pack.gd) checks the setting and its feature overrides, including ones that would be inactive on the desktop running the probe.

Repeat the call-site review after changes to game code, the engine or plugins. Check the signed build for actual prompts on a fresh device profile before distribution. Leave microphone usage text absent unless the product has an actual use and approved explanation.

### Rights register

The source commits identify where to start checking provenance. A Git history entry alone cannot establish rights.

| Material | Source | Evidence to retain before release |
| --- | --- | --- |
| Cover sheets, murals, mall, surfaces and controller icon | Originals in `42e1aaa2`. [Atlas packer](../scripts/pack_shop_art.gd) and reviewed regions below. | Original masters, author or generator terms, commercial permission, recognizable logo and trademark clearance. Include screenshots. |
| [January product sheet](january.svg), [battery and wallet artwork](supplies.svg), packaging, shelf art, shaders, 3D models and hands | `packs.svg`, `bay.svg`, [fixtures](fixtures.gd), [characters](shopper.gd), [hands](hand.gd), [materials](vinyl.gdshader), [interior](interior.gd) | Confirm contributor rights, design references and every later texture. Keep old prototype art and inspiration directories out of the product. |
| Fictional names and dialogue | [catalog](catalog.gd), [regulars](regulars.gd), [week content](../week_content.gd) | Check game name, companies and brands by territory. Obtain approval for any real marks. |
| Sound | Original synthesized effects in [shop_audio.gd](shop_audio.gd). No external soundtrack identified in this export. | Recheck added audio, keep author, source, tool terms and permissions for game and marketing. |
| Engine, fonts and libraries | [Godot 4.6.2 license](https://github.com/godotengine/godot/blob/4.6.2-stable/LICENSE.txt), [component notices](https://github.com/godotengine/godot/blob/4.6.2-stable/COPYRIGHT.txt), [MoltenVK upstream](https://github.com/KhronosGroup/MoltenVK/blob/v1.2.9/LICENSE). The Xcode project links the template Godot and MoltenVK archives. | Inspect in-game licenses, match exact shipped versions and constituent notices, including font and shader tooling, verify signatures where applicable. The arm64 template library and linked executable contain the version string `1.2.9`. Reconcile the library build and Apache notices with that source tag. |

### Rebuild reviewed textures

All twelve original sleeves carried rating-style marks and an unused part of the carton sheet contained a branded shipping label. The checked-in Godot textures replace those regions **before** mipmap generation. Remaining art keeps its UVs. Only the packed textures belong in the shop. Recover the masters from the pinned baseline outside the project if the art needs repacking.

```sh
sheets="$(mktemp -d)"
mkdir "$sheets/out"
for name in covers releases surfaces; do
  git show "21d5251f:encounter/first_person/$name.png" > "$sheets/$name.png" || exit 1
done
godot --headless --path encounter --script res://scripts/pack_shop_art.gd -- "$sheets" "$sheets/out"
```

The packer reloads and checks all decoded pixels including mipmaps. Review all regions, preserve the print trim and blank carton paper, then compare with the shipped pack before replacing anything. The mural and concourse use shop posters and generic storefront art. No separate audio recording, music file, custom font pack, inspiration folder or promotional capture is needed by the shop. Godot supplies its fallback font. Review the in-game component and license pages on the target and retain upstream attribution. Git authorship and visual inspection do not establish contributor grants, generator terms, trademark clearance or approval for marketing. Those decisions remain with the owner.

## Beyond the rehearsal

1. **Personal proof.** Use [Debug instructions](BUILD.md). Record the clean and upgrade outcomes in #21 with no identifiers. Archive local evidence for #35 separately.
2. **Internal candidate.** Use a clean commit. Rehearse Release, choose the permanent bundle ID and supported devices with the owner, update the preset’s short version and increment build for every uploaded revision. Repeat testing on that precise identity.
3. **Owner-only enrollment and distribution.** Confirm current Apple Developer Program eligibility and terms. Paid membership is normally needed for TestFlight and App Store distribution. Only after authorization, use the approved team, App ID, capabilities, profiles and matching Connect record. Generate a fresh Release project, archive for generic iOS with distribution signing, verify the signed contents and dSYMs, then use Organizer validation. Resolve each warning on the same build or increment and repeat. The free-profile container cannot be assumed to migrate to another team.
4. **Authorized TestFlight.** After upload and processing, complete compliance and test information. Start internal testing, then seek approval for external beta review and invitations. Collect anonymous task outcomes, version, OS, device class, steps, expected/actual and opt-in diagnostics. Reproduce crashes with matching symbols. File defects against the exact build and retest before promotion.
5. **Submission readiness.** Recheck policy, all advertised hardware and [listing drafts](STORE_LISTING.md), then present the build and evidence to the owner. Only the owner authorizes submission. Log Apple’s actual review response, exact guideline, reproduction, repair, new evidence and proposed response. Track review approval, release schedule and actual availability separately.
