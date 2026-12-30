# Replay Junction

It’s January 2003. You have $75, two starter packs and an empty display in a mall. Walk around your shop, put price stickers on individual cases, stock the shelves and work the register. Shoppers can walk away over price. Make offers on trade-ins, watch the release calendar and set aside $150 for rent every seventh day.

## First shift

1. **Unpack delivery** at the table. Pick up Curb, leave its sticker at $20, then walk to a rack and tap the space you want. **Place** offers a guided walk to an available space. Use **Flip** to inspect the back.
2. Put out Tidebound and Orbit at their guide prices. Open up and let Alex reach the till. Scanning previews the total. Charging once should take the till from $75 to $95.
3. During service use **Desk → Stock** to fetch backroom copies. Visit the trade counter to inspect Sam’s racer. Offer $8 for a good copy and confirm. **Requests** lets you promise Blair a tested $16 copy for tomorrow. The shop pauses while you read.
4. Serve all three shoppers and count the till. With Sam paid you should have $127. On Thursday use **Supplier** before opening. The $90 cart includes Fury, a second pad and Friday’s GX. The $69 cart buys Fury and a used rack. You can also buy just Fury. A GX needs two neighboring spaces in one row. **Talk** before scanning to offer Jo a spare pad. Keep one for Casey if you promised a set.
5. Display tested copies on the second rack to advertise used games. Save a GX and a spare pad for Casey if you chose hardware. Earn 16 reputation to buy the $95 booth. It ties up an actual GX and Curb until close. If a racing fan leaves empty-handed, check **Requests** for a pickup. From Thursday, Kit can bring a used racer to the trade counter after the last seller leaves. Watch for replacement costs and failed boot tests.
6. Watch the rent countdown. Tuesday’s report deducts $150 once. If you fall short, confirm **Replay this week** to restore the protected start of the week. Keep playing on day eight. Check **Desk → Calendar** for launch dates and your next weekly goal.

Set the sticker before a shopper takes a copy to the register. To move slow stock, use **Desk → Stock** before opening, pick the case, change its price and put it back. A competitor’s ad might suggest a markdown. A shortage might be a reason to wait. Release-day orders arrive that day. Ordinary restocks arrive tomorrow. After January, regulars browse the shelves and the supplier lists when sold-out games can be ordered again. [See how the market was tested](encounter/first_person/FAIR_MARKET.md).

| Input | Move | Look | Interact |
| --- | --- | --- | --- |
| Touch | Left thumbstick | Drag the scene | Tap an object or action. Open **Desk** for the full menu. |
| Desktop | WASD or arrows | Drag, or press F to toggle mouse capture | Click an object, press E for the highlighted action or Esc for the desk. |

Walking manually cancels an automatic walk. Opening the desk pauses the shop. The game saves locally after actions and resumes on launch. See [inventory and save recovery](encounter/first_person/SAVES.md) before moving a prior shop. Native development runs use `user://shop-floor.json`. Exports and the older first-week game use separate saves. Web saves belong to the browser profile and site.

## Running January

- **Tray** at receiving lets you carry up to six spaces of stock in one walk. Use **To bay**, then tap each empty slot. Change the sticker on each copy before placing it. A yellow pickup tag names the buyer and the exact unit.
- **Calendar** shows upcoming orders. Prepaying for a launch box spends real till cash. Review the delivery before committing. A promise reserves a copy for a customer and earns nothing until checkout. Watch for Zip Pocket on January 10, Arc Disc on January 15 and Vector Station on January 27.
- **Service desk** handles returns for seven shifts starting the next morning. An $8 offer can instead issue $9.60 credit to that seller. When they come back, checkout draws their balance first. Keep cash available for refunds and parts.
- **Upgrades** lets you reposition a loaded display before opening. Preview the layout, turn the bay, then apply it. A $12 clerk can restock for a shift at 30 reputation. Expanding costs $210 and raises rent to $185 starting with the next full week. You can keep the original unit.
- **Weekly books** keeps the last four weekly summaries. Compare operating profit with cash left after restocking, rent and upgrades. Keep taking orders after the fourth Tuesday.

## From an empty unit to a LAN night

Begin with bare walls, one eight-slot rack, a register and two sealed starter packs. Visit **Desk → Upgrades** before opening. Posters ($8), palms ($15) and signs ($28) use real till money. Decor is optional and has no effect on sales. A used rack opens eight more slots. The next unit adds two more displays and enough room for a second booth. The remodel refits the walls, floor and lights.

At 16 reputation, buy the $95 demo booth. Unpack a spare GX and Curb and open **Desk → Race nights**. Set up the demo, then book Jo’s four-person time trial for $10. The fee is paid immediately. Close admission and serve the remaining shoppers. During the event, watch from the aisle, race a lap yourself or finish the night to collect ticket money. Counting the till returns the same equipment to your backroom.

For Jo’s league, buy the next unit and the $145 LAN booth with its crossover cable. You need two unreserved GX sets and two copies of Curb. The crowd and race feeds are simulated. During an active LAN league, **Link a second player** lets you play Jo’s six-gate GX rally with a friend and collect the same tickets. You can also finish offline. At 52 reputation, host up to eight racers for $25 and collect up to $40 in tickets. At 85, spend $60 to run a twelve-person community cup, collect up to $84 and keep a trophy on the counter. You can stay small and skip every event.

## Zip Pocket and local play

- On January 19, order a Zip Pocket if you need one. Unpack **Turbo Finch** on the 20th and open **Desk → Handhelds** before admission. Boost through the rings with a tap or Space. Beat Kit’s six to earn a rematch. Put the cartridge on the shelf for the return visit or keep it for practice. Curb lap times have their own board.
- For **Toast Patrol**, order two Zips and a Zip Link Lead by January 23. Receive two launch cartridges on the 24th. Use **Handhelds → Fit batteries & reserve all five**. The consoles come with AA pairs. Each correct pair earns $1 on top of $1 for completing the game, once per shift. After play, put the returned copies on sale. Both games stay available after their launches.
- Use two native builds of the same version on trusted private Wi-Fi. In the host shop choose **Host Toast Patrol** or **Host Jo’s GX rally** and select the Wi-Fi address. The other player can join either game from **Desk → Handhelds** at any stage without spending shop money. Enter the host’s IPv4 address and temporary code. Tell each other which topping or lane to pick. The devices exchange game inputs in cleartext. There is no voice channel or account. Web builds retain solo play.
- A guest can rejoin with the same code while the host is waiting. After the host exits or restarts, open the same booking and start a fresh round. The host can also release the handheld gear without pay or finish a league offline. See [save recovery](encounter/first_person/SAVES.md) and [local network permissions](encounter/first_person/APPLE.md).

## Play from source

Use Godot **4.6.2 Standard**. On macOS, with Godot installed at `/Applications/Godot.app`, run from the repository root:

```sh
zsh 'encounter/Launch Encounter.command'
```

Alternatively, import `encounter/project.godot` in Godot. `encounter/` is the active game; `game/` and the root scripts contain earlier prototypes.

See [first-person builds for desktop, iOS and web](encounter/first_person/BUILD.md) and [local development](docs/02-technical/local-development.md). Before opening, you can move and rotate loaded displays and hire a restocking clerk for one shift. The [illustrated seven-day game](encounter/README.md) with hiring and rack placement is still available through `godot --path encounter res://main.tscn` and the [Personal Mac preset](encounter/MAC-BUILD.md).

## Validate

Requires Python 3 and the installed Godot engine:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s encounter/scripts -p 'test_*.py' -v
python3 encounter/scripts/validate.py --ci
```

For the input-driven opening week, import once, then keep the game window focused. This replay sets only the visitor seed and accelerates game time. It saves frames and the disposable business under `encounter/.godot/input-week-*`. The separate month check reloads both businesses through day 29 using Store commands.

```sh
godot --headless --path encounter --editor --import --quit
godot --path encounter --fixed-fps 30 --script res://first_person/test_week_input.gd -- --seed 174288
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_month.gd
```

The validator uses isolated synthetic saves. See [local development](docs/02-technical/local-development.md#validation) for the larger check set, engine overrides and output locations.

## Illustrated first-week development guides

- [Architecture](docs/02-technical/encounter-architecture.md) and [module ownership](docs/02-technical/ssot.md)
- [Save recovery](docs/02-technical/error-handling.md) and [security](docs/02-technical/security.md)
- [UI design](docs/ui-design.md)

Source assets are versioned. Generated app bundles, videos, raw frame sequences and import caches stay local.
