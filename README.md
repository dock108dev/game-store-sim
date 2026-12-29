# Replay Junction

It’s January 2003. You have $75, two starter packs and an empty display in a mall. Walk around your shop, put price stickers on individual cases, stock the shelves and work the register. Shoppers can walk away over price. Haggle over used copies, watch the release calendar and set aside $150 for rent every seventh day.

## First shift

1. **Unpack delivery** at the table. Pick up a case and use **+** or **−** to adjust its label. **Place on shelf** fills the first free slot. Every displayed game is part of your stock.
2. Put out one of each starter title at the guide price for a straightforward first day. **Stock** shows what shoppers want. Open up and wait for your first customer to reach the counter.
3. Scan the case, then charge the customer. The trade counter takes a separate seller. Purchases there can go on display tomorrow.
4. Close and check the report. Use **Desk** to buy from the supplier or spend cash and reputation on upgrades. Unlock a playable racing demo, grow from 8 to 32 slots and remodel the store. The calendar continues after the last scheduled release on day 14.

| Input | Move | Look | Interact |
| --- | --- | --- | --- |
| Touch | Left thumbstick | Drag the scene | Tap an object or action. Open **Desk** for the full menu. |
| Desktop | WASD or arrows | Drag, or press F to toggle mouse capture | Click an object, press E for the highlighted action or Esc for the desk. |

Walking manually cancels an automatic walk. Opening the desk pauses the shop. The game saves locally after actions and resumes on launch. Native development runs use `user://shop-floor.json`. Exports and the older first-week game use separate saves. Web saves belong to the browser profile and site.

## Play from source

Use Godot **4.6.2 Standard**. On macOS, with Godot installed at `/Applications/Godot.app`, run from the repository root:

```sh
zsh 'encounter/Launch Encounter.command'
```

Alternatively, import `encounter/project.godot` in Godot. `encounter/` is the active game; `game/` and the root scripts contain earlier prototypes.

See [first-person builds for desktop, iOS and web](encounter/first_person/BUILD.md) and [local development](docs/02-technical/local-development.md). The 3D shop uses fixed upgrade layouts and has no staff management. The [illustrated seven-day game](encounter/README.md) with hiring and rack placement is still available through `godot --path encounter res://main.tscn` and the [Personal Mac preset](encounter/MAC-BUILD.md).

## Validate

Requires Python 3 and the installed Godot engine:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s encounter/scripts -p 'test_*.py' -v
python3 encounter/scripts/validate.py --ci
```

The validator uses isolated synthetic saves. See [local development](docs/02-technical/local-development.md#validation) for the larger check set, engine overrides and output locations.

## Illustrated first-week development guides

- [Architecture](docs/02-technical/encounter-architecture.md) and [module ownership](docs/02-technical/ssot.md)
- [Save recovery](docs/02-technical/error-handling.md) and [security](docs/02-technical/security.md)
- [UI design](docs/ui-design.md)

Source assets are versioned. Generated app bundles, videos, raw frame sequences and import caches stay local.
