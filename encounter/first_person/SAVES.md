# Replay Junction shop checkpoints

The shop owns one dictionary per live unit, keyed by a never-reused decimal ID. Catalog entries describe products, including the footprint and the parts already in the box. Store commands update the ledger in integer cents. A failed command returns false and exposes an error to the desk.

- A prepaid order already counts against storage in `transit`. Tomorrow it enters a delivery `box`. After receiving, `backroom` stock becomes eligible on its availability date. An accepted trade spends cash once and becomes eligible tomorrow.
- The hand is a reference to one backroom ID. A hold is an exclusive claim on one ID, even before it reaches the shelf. A GX spans two adjacent slots. A queued customer's `basket` claims those exact items at location `customer`, keeping the original slots free for a cancellation. An allocated `demo` removes both units from sale until closing.
- Only the settled front shopper can check out. A scan increments that shopper's unpaid count. Payment validates the complete basket and consumes its IDs, then records prices, costs and sources on today's receipt. The report preserves today's receipts until advancing. Prior v1 sales retain aggregate amounts because their individual IDs were never recorded. Returns and store credit have no command in this beta.
- The day reconciles opening cash plus receipts and ticket income minus purchases, investments and hosting fees, then subtracts paid rent. Unpaid rent leaves the till untouched. Receipts and visitors reset each morning. Up to 128 units, 24 shoppers and three queued buyers are accepted. Completed trades reference the purchased ID, independent of later sellers.

The growth build adds decorations and a second station to the purchased upgrades list. A booked event keeps its equipment in the demo allocation until finalizing the report. Closing with guests present reloads the event. The race animations restart while the booking, payment state and reserved IDs persist. Event fees count toward spend. Ticket income is separate from stock sales and can be collected only once. The counter trophy records hosted cups.

The new fields are added when reading a complete older v2 shop. Keep a copy before testing. Earlier builds can reject the extra fields.

## Upgrade and recovery

Native saves use `user://shop-floor.json`. Personal shop exports use the Godot directory `replay-junction-floor-v1`. Browser saves use `replay-junction.shop-floor.v1` in the same origin and profile. The illustrated game's checkpoint is separate.

1. Before testing an upgrade, copy the original and its siblings somewhere safe with the app closed. Loading v1 converts in memory. Queued GX sets get priority if a wider box displaces a shelf copy. Displaced stock keeps its ID and price in back. The next save validates the conversion and retains the old bytes with a `.v1` suffix before replacing the primary.
2. Native writes stage and read back a temporary file before rename. Browser writes use synchronous local storage. A `.bak` preserves the previous valid state and `.week` protects the first saved prep of the current week. A write error leaves the session live. Free space and use **Desk → Retry save** before quitting. Avoid replaying the purchase or charge.
3. When the primary cannot load, **Desk → Recover previous save** can restore a validated backup after preserving the damaged value as `.damaged`. Newer versions and oversized saves stay protected. If recovery is unavailable, keep the originals and use a matching game version. A recovered checkpoint may precede the last transaction. Check the till and receipt before continuing.
4. To roll back to the original game, close the game, preserve the current files separately and restore the untouched `.v1` copy as the primary. For browser rollback, first export both values from the same origin’s local storage. Restore the saved v1 value under the original key with no game tab running. Progress made after conversion will remain only in the newer copy.

The counter-service candidate extends v2 with a seller's parts and boot-test result, fair declines, customer no-shows, demo wait and a suggested reorder. Older v2 saves acquire empty defaults on read. Keep a separate backup before trying this candidate. The earlier staging build will protect an extended save as unreadable.
