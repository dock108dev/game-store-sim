# One shop across displays

From the repository root, use Godot 4.6.2 Standard. Import the project once before using scripts.

```sh
godot --headless --path encounter --import
godot --path encounter --script res://scripts/simulate_display.gd
```

This source-only lab opens a separate local `user://display-lab.json` shop. F1–F10 select compact phone, large phone, outer, inner, tabletop, narrow, expanded, tablet, desktop and web layouts in order. F11 rotates. F12 simulates pause and resume. Resize the window freely. Keyboard shortcuts may need Fn on Mac. Edit the preset array to vary the logical window, safe insets, central gap and touch controls. Quit and relaunch the lab to check the last saved command. The web preset only simulates dimensions and input. Use an actual export for storage tests.

1. Try F3, then **Desk → Pocket summary**. Check the delivery count, open Blair’s request and decide whether to promise a pickup. The simulation pauses while reading.
2. Receive the delivery and pick up Curb. Choose **Case**, drop the price to $19, then press F4. The cover opens to a booklet and disc. A fair or worn used copy has no booklet. Try changing the sticker on either side, then press F3. **Done** returns the same unit to your hand. Select a shelf slot or use Place. The manual Cover/Open control overrides automatic opening until Done.
3. Once Alex settles, choose **Till** and try F5. Scan, press F12 twice, then rotate or reopen. The calculator only helps make change. **Charge** records the exact sale once. Check the remaining inventory in Pocket summary. The standard scan and charge buttons remain available outside the split view.

For automated coverage use `godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_adaptive.gd`. Omit `--headless` and append `-- --shots` for rendered checkpoints in the development user directory.

These are experimental logical layouts. Only the case and register reserve central gaps in their respective orientations. The lab does not provide a hardware hinge sensor, simulate the full OS lifecycle or establish physical touch sizes. Record real device and usability results separately in #21, #35, #36 and #48.
