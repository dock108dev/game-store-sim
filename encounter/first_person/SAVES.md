# Replay Junction shop checkpoints

## What belongs to the shop

[Store](store.gd) owns the business. Catalog entries describe the product, its footprint and the parts already in its box. Each physical unit has a unique decimal ID. The sum of live units, net units sold and permanently discarded returns equals `next_id - 1`. IDs never recycle. The limits are 128 live units, 24 shoppers, three queued buyers and a 512 KiB checkpoint.

- A prepaid order occupies storage immediately in `transit` or a delivery `box`. Receiving moves it into the backroom. The hand and the remaining tray entries reference existing backroom IDs. They share a six-position load limit. Price edits and the order of cases survive a restart.
- The floor plan records the offsets and quarter turns of owned bays. Each shelf address stays attached to its bay when moved. The rail, cabinet and bargain bin have separate slot ranges and product rules. GX and Arc boxes take two adjacent positions on one row. Purchased fixtures, finish, plaque and settings persist.
- A pickup reserves one specific copy when available. A queued basket claims up to three IDs in `customer` and retains their shelf addresses for cancellation. The clerk cannot take the held copy. Demo equipment leaves the selling floor until the report.
- Only the settled front shopper can check out. A scan records unpaid progress. Payment checks the entire basket, removes those IDs from live stock and records the prices, costs and sources on today's receipt. Buyer state, shortage reasons, recommendation, prior outcomes and promises persist. Advancing clears today's receipts and visitors.

## Furniture and supplier drafts

Older v2 saves without a `design` record start with the Wire model and the original palette. The existing `rack` purchase controls the second bay and its eight spaces. Changing the model costs the difference once and keeps the bay identifier. Finishes are keyed by bay. Promotional window samples never enter the inventory. Incomplete or invalid design records fail validation.

The shopping cart and layout preview live in the open menu. Neither changes the saved shop. Confirming rechecks the quote, available cash and placement or delivery constraints. If writing fails, retry the save to persist the committed shop. Keep the original checkpoint and its recovery files together before changing builds.

## Trades and returns

A seller's inspected condition, boot result, parts cost, counteroffer and accepted cash bid survive reopening. An accepted bid alone transfers nothing. Paying creates a used copy for tomorrow. The completed trade names its own ID even if the shop later acquires other copies.

[Aftercare](aftercare.gd) records credit by regular. A credit trade issues 120% of the cash bid, rounded to cents. The shop still pays for required parts in cash. The copy's cost includes the amount paid or issued and the parts. A buyer spends available credit line by line, leaving the remainder on account or paying the difference in cash.

A sale line retains its receipt, unit, buyer, cost and tender split through the following seven shifts. While today's receipt is available, each recorded return right must match its buyer, receipt, unit, product, price and cost. Credit portions must sum to today's redemption. Historical receipts without a recorded tender grant no new return rights. A refund restores the original cash and credit once. An even exchange transfers the return right and tender to the named replacement. Both bring the original ID into quarantine. Repairable stock needs a paid overnight job and a successful retest before rejoining the backroom. At most two jobs can be booked for the evening. Opened print, care items and AA batteries have no recoverable value. They stay off sale for seven shifts including the return day. On the next morning the game frees the space and increments `service.discarded`, with no sale or payout. The service desk shows the date and cumulative count.

## Cash, weekly books and rent

All amounts use integer cents. Closing cash equals opening cash plus sales and ticket income, less credit redeemed, cash refunds, purchases, investments, wages, hosting fees and paid rent. Cash refunds equal total refunds less credit restored. Outstanding credit equals the opening balance plus issues and restorations less redemptions.

- Hiring the clerk spends $12 once for that shift. The hire and restock count persist until the next morning. A booked race retains the expected attendance, equipment IDs, fee and settlement state. A resumed race restarts its animation. Ticket payment can happen once. Best lap and hosted cups persist.
- The ordinary Tuesday rent is $150. A new adjoining lease raises it to $185 from the end of the next full week. The first higher payment is stored in `lease_day`. Earlier expansions without that field keep the original rent. Unpaid rent leaves the till unchanged.
- [Campaign](campaign.gd) retains up to four weekly summaries of paid closes. The books distinguish purchases and investments from operating profit. Profit deducts sold and replacement costs, refunds, wages, event fees and rent, and adds ticket income and the cost recovered from salvageable returns. Replaying rolls back the whole business including books, commitments, service records and balances.

## Handhelds and race nights

Earlier v2 shops acquire an empty handheld record. The reader rejects partial records. The Finch board retains a personal best, Kit’s challenge and a return date independently of the racing record. Flight attempts have no price or settlement.

An upgraded shop keeps its second booth, bookings, paid inventory and any earlier ticket earnings. Check the backroom for returned Zip stock. Comet Kitchen and Zip Stand retain the original unit numbers, costs and stickers. Race equipment stays on the booked displays until the daily report.

## Upgrade and recovery

Native saves use `user://shop-floor.json`. Personal shop exports use the Godot directory `replay-junction-floor-v1`. Browser saves use `replay-junction.shop-floor.v1` in the same origin and profile. The illustrated game's checkpoint is separate.

1. Before testing an upgrade, copy the original and its siblings somewhere safe with the app closed. Loading v1 converts in memory. The old format allowed 12 visitors and identified a completed trade by the newest ID. Historical sales retain only the totals v1 actually stored. Queued GX sets get priority if a wider box displaces a shelf copy. Displaced stock keeps its ID and price in back. The next save validates the conversion and retains the old bytes with a `.v1` suffix before replacing the primary.
2. Complete older v2 saves acquire missing feature groups in memory. Earlier shops start with no tray, outstanding credit, repair jobs or weekly books. Existing bookings retain the original full turnout. New summaries begin at the next paid close. Historical receipts without a recorded tender split have no new refund rights. Service saves from before the disposal counter start at zero. The writer retains version 2 and validates the extended shape before replacement.
3. Native writes stage and read back a temporary file before rename. Browser writes use synchronous local storage. A `.bak` preserves the previous valid state and `.week` protects the latest weekly prep with a plausible buyer for affordable or owned stock. A write error leaves the session live. Free space and use **Desk → Retry save** before quitting. Avoid replaying the purchase or charge.
4. When the primary cannot load, the shop pauses all actions including autosave. **Retry load** reopens the original after storage access returns. **Recover previous save** offers a validated backup for explicit confirmation when the original is missing or damaged. Existing damage is saved as `.damaged` before replacement. A first install interrupted after writing the weekly start can recover that start if no primary or backup exists. Newer versions and oversized saves stay protected. If recovery is unavailable, keep the originals and use a matching game version. A recovered checkpoint may precede the last transaction. Check the till and receipt before continuing.
5. For rollback, close all game windows and preserve the upgraded profile separately. Restore the matching pre-upgrade group of files or same-origin browser values from step 1 before opening the prior build. For a v1 rollback, the preserved `.v1` bytes can restore the original primary. The first conversion of a previous handheld record preserves the original primary as `.v2`. **Keep an independent copy of the complete group for v2 rollback.** Older v2 readers can reject the new fields, and the next successful save can rotate the only older `.bak` away. Progress made after upgrading stays in the newer profile.

## Concurrent windows and rent

A successful load or save remembers the exact primary bytes. Store compares them inside a per-profile commit lock before touching backups or the primary. If another window has changed them, use **Retry load** to discard this window’s changes and load the latest shop. Native desktop locks use a nonempty directory with a process ID marker. A dead process’s marker may be reclaimed. The personal iPhone app has a single process. In a browser use HTTPS or localhost with Web Locks. Close the owning tab before retrying in a second tab. The simulator’s private `replay://shop` origin assumes its single app WebView. These guards only coordinate current clients. Close all older builds before upgrading or rolling back.

After rent an empty till alone does not trigger a reset. The weekly checkpoint looks ahead for affordable orders and owned copies matching upcoming buyers. This estimates the chance of a sale, not the ability to pay the next rent. An exact-rent sellout keeps the earlier viable week. **Review earlier shop** shows the date and till before replacing the entire run. There are no extra cash payments. If an older build already replaced the only viable week, keep a backup before choosing **Start over**.

Run `godot --path encounter --fixed-fps 30 --script res://first_person/test_recovery.gd -- --shots` for the disposable recovery scene. Omit `-- --shots` and add `--headless` for CI.

## Living Market extension

The game still writes version 2. Earlier shops without market history start a local district in memory. Migrated copies with unknown acquisition dates or printing history keep those facts unknown. Historical invoices retain their original cost. New distributor charges must fit a possible rate for the acquisition day, including release, reprint, express and retirement rules. Within a date, several supply states can be valid. The reader cannot reconstruct every old stock count. Pending quotes carry their own frozen terms through a policy change.

Owner stands use the existing item map. Only the location changes. Ordinary shelf slots, the sales cabinet, holds and reserved equipment keep their commercial roles. A sold numbered jacket or inaugural tournament disc retains a custody record outside the seven-shift return window. An outside owner excludes an in-shop copy of the same ID. History keeps twelve entries per artifact. The origin and first tournament remain pinned when recorded. The inaugural date survives even in older trimmed records. A later purchase pays the new quote and returns that ID to stock on a new basis. The outstanding sold count tracks IDs outside the shop. The prior sale remains revenue in its own period.

Morgan’s first post-January deal uses one entry in the existing history. A paid trade earns the chance to inspect a sealed first printing on the next visit to the used rack. A rejected low bid loses that chance. The visit consumes the opportunity once, including on a pass. Examining the outside preserves the seal. Only confirmed opening before a bid changes the copy and its quoted resale estimate. Morgan names a lower asking price before opening. Once bidding begins, the inspection and terms are fixed. Earlier saved offers still settle on their own terms.

Keep the complete pre-upgrade save group separately before changing versions. Restore that group under its original build to roll back. Do not give a new market save to an older writer. The Linux desktop rehearsal used synthetic unpaid and paid shops. It grants no evidence about an installed phone. See [the platform register](../../docs/sprint4-platforms.md) and [economic update rules](MARKET.md).
