# Shop continuity, upgrade and Apple qualification

The engineering checks below used isolated Linux state, Godot Standard 4.6.2 and its matching templates. No device, signing identity or installed shop was accessed. Keep [the device checklist](../encounter/first_person/BUILD.md) and [Apple review register](../encounter/first_person/APPLE.md) with the owner for actual hardware and distribution decisions.

## Protection and race nights

* A synthetic seed-7 business on e169bd8a scanned Alex's Curb at $20 with $75 in the till, six units and no receipt. A separate desktop process using the unsigned iOS **game pack** from cc4e9918 read the unpaid scan, accepted payment once and rejected a duplicate payment. A third process confirmed day one, $95, IDs 2–6 and one receipt. The paid snapshot was retained before the next cold process advanced to day two and ordered Fury, leaving $81 and IDs 2–7. A separate copy of the retained original resumed and paid once under the original source. Its backup matched the original bytes. This tests old-to-new save handling and restoration of the retained source snapshot. The Apple executable was never run.
* Adjacent checks passed on the evolving district working tree. Operations covered 1,206 assertions and league 200. Adaptive layout covered 216 and input intent 169. [Audio](../encounter/first_person/test_shop_audio.gd) verified cached clips, distinct scan and receipt data, loop configuration and silent interruption behavior with the Dummy driver. These are software tests. The control measurements in #48 and the earlier second-morning stall in #19 remain open.

```sh
for check in operations league adaptive intent shop_audio; do
  godot --headless --path encounter --script "res://first_person/test_${check}.gd" || exit 1
done
(cd encounter/scripts && python3 -B -m unittest test_ios_preflight test_export_ios)
```

## Release rehearsal

The unsigned Release rehearsal used an isolated archive of `encounter/` at `cc4e9918a92212c39cddbbc0ea1d23678bb36b42`. [export_ios.py](../encounter/scripts/export_ios.py) ran with a placeholder bundle ID and the matching Apple template. The game pack SHA-256 was `0496b60d28f9dab3c57a3c24ea996cdf1af3180d72fa594f496219b6c4c87e1e`. The exporter verified the entry scene, save identity, six-unit opening checkpoint, pack exclusions and opaque marketing icon. The project held 16 generated PNG icons. There was no Xcode, signing, app archive, validation upload or submission.

The earlier district working tree after 51bc705c also passed the unsigned export. Its pack SHA-256 was `3c79f1a21a1d93babb38e18c37deb9896f94b012fc84bc3b2c770cc559b665c8`. Six Python preflight and scheme tests passed during that round.

* Template SHA-512 matched [the workflow](../.github/workflows/ios.yml). Counting Mach-O headers in the Release template archives gave 2,219 arm64 engine objects plus one arm64 MoltenVK object for devices. The simulator engine archive held 2,156 x86_64 objects. The directory name alone is insufficient to infer native simulator support.
* The Release device archive contains `recordPermission` and `requestRecordPermission` in the Apple OS object. The [pinned engine source](https://github.com/godotengine/godot/blob/4.6.2-stable/drivers/apple_embedded/os_apple_embedded.mm#L822-L852) requests recording via the explicit `appleembedded.permission.AUDIO_RECORD` branch on iOS 17+. The audio stream and registration objects also mention `AudioStreamMicrophone`. No such permission or capture calls appeared in active game scripts. Static evidence cannot establish an actual prompt or final binary acceptance. Inspect the linked archive and runtime before release. If unused capture code is flagged, evaluate removal from the template. Avoid inventing a recording purpose.
* New market and appraisal text, package variants, displays and review captures need contributor and trademark clearance alongside the existing cover sheets, icon, environments and synthesized audio. Keep real product references in research. Confirm the final pack excludes research and test scripts. Recheck exact engine, fonts, MoltenVK and component notices, support and policy URLs, age rating, pricing, territory and current Apple rules with the owner.

## Observations still required

| Issue and lead | Trigger and route | Evidence of success |
|---|---|---|
| #21 #23 · Native and persistence QA | Original paired Mac and phone. Inspect the installed business before any action. Retain the actual checkpoint. If still isolated, interrupt Alex before payment and capture paid state before advancing. Otherwise follow the current business. Preserve the same development team and identifier from c9c55fb0 through the prepared 4d3f46bf update and the new build. Never uninstall. | Record app revisions and OS class, no identifiers. Home Screen cold launch, exact inventory, cash, receipt, one settlement, post-update resume and next ordinary action. |
| #35 #48 #72 · Device and display QA | On representative hardware run [the ten-minute route](../encounter/first_person/PROFILING.md) with at least 32 units. Compare matched cold and warm starts through cup entry. Carry a $19 sticker, quote, scroll and unpaid basket across compact, expanded and tabletop layouts where supported. | Count frames within 33.3 ms against 95%, p50, p95, max, resident memory trend, thermal state, latency, actual usable dimensions, target sizes, insets, obstruction, errors and comfort. Preserve twelve participants, two feeds, event outcome and all equipment. |
| #57 · WebKit QA | On each supported conventional and Duo simulator run five consecutive sustained cold launches per healthy and impaired audio condition. Retain failed attempts. Observe opening, rotate, stock, interrupt unpaid, pay once, advance, use the second morning and cold reopen. | Record first usable frame, sustained visibility, actual audio, GPU process, input blocking during loss and recovery. Separate diagnostic mute from ordinary launches. Time and capture the first action after day change to investigate the prior stall. |
| #71 · Audio QA | Healthy speakers and headphones. Switch outputs while walking, trading, scanning, paying and running the cup. Mute, background, resume and reopen. | Log correct cue, clipping, intelligibility, no doubled loop, saved mute, visual feedback and responsive controls. Independent listener recognition requires separately authorized participants. |
| #47 · Release engineering and owner | Rebuild the exact promotion revision, compare packed bytes, inspect permissions and exercise on hardware. Owner controls rights, enrollment, distribution signing and release. | Link hosted jobs only when they actually ran for this candidate. The iOS workflow has a narrow path filter. Keep approval, observed runtime behavior and archive evidence separate. |

## Combined validation

The iOS export now exercises an interrupted $20 sale through two fresh Store readers against the generated pack, including refusal of a second charge. It uses the export's temporary directory. This guard passed against the cc4e9918 Release pack in the Linux engine. The generic Apple hosted build and paired installation are separate observations.
