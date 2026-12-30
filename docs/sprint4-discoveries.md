# At the counter with Sam

Play in an isolated business. On Wednesday stock Curb, Tidebound and Orbit. Sell to Alex. Keep a second Curb at $20. Check Sam's game, agree on cash, keep the pickup for Blair and serve the rest of the queue. Thursday's new visitor is the same seller with two choices. If Sam is a returning creditor instead, Pat can occupy the trade counter.

1. Inspect the scuffed copy. Switch to the first run and look for the booklet. Sam will sell one. **Check ads & sales** compares a $23 completed sale to a $59 asking price for a sealed copy. Return to the quote. Advice, evidence and bids may require scrolling.
2. Offer $10.80, consider the spoken counter and agree to $12. Reopen before paying. Buy once. Leave the case in back until Friday. In another business, try the later printing on credit, or recommend keeping the map.
3. Price the complete used copy at $24, keeping the $20 racer and a $12 Orbit in view. June values the shortcut booklet. Pip wants a cheap game for a GX. Recheck Big Box's circular. Try holding a copy in **Desk → Personal collection** before opening and compare your available cash.
4. Scan and charge separately. Compare **Check margin & markup** against the till. A $5 clearance on $7.20 credit basis loses $2.20. On the following shift try a refund at the service desk, then order Signal. The original tender determines the refund. The $7.20 issued to the seller remains an obligation until redeemed.
5. The supplier, calendar and personal display have separate jobs. To sell a displayed game, return it to the backroom before opening and set its price. The commercial console cabinet remains a sales fixture.

## Things to find

| Trigger | What gives it away | Choice and consequence |
| --- | --- | --- |
| Keep the first three titles | Display count behind the counter | Put one of each aside for Blair's remark or leave those spaces earning. Completing the set adds no cash. |
| Inspect Thursday's ordinary Curb | Scuffs and no booklet | Pass or buy the budget printing. The apparent discount can become a loss after credit and clearance. |
| Switch to Sam's other case | Shortcuts and the family drawing | Sell the complete print to a map collector or advise Sam to keep it. The latter introduces June on Friday without a guaranteed sale. An ordinary pass gives no referral. |
| Examine a plain mystery game | Signal's ending club has little reason to replay | A small print run can tie up rent money. Buy cheaply, clear it or decline. |
| Order Glasswing on day 8 | One numbered launch sleeve per shop in a run of twelve | Check both copies of a pair. Selling the numbered one preserves its owner and allows a later buyback at a new basis. |
| Order Turbo Finch on day 20 | Store-exclusive box, distinct from ordinary stock | Retain the promo or release it for Kit's visit. The next shipment is standard. |
| Order Vector on day 27 | An unassuming first-run case contains the foldout | Check inserts and keep the original or sell before supply and tastes change. The map is evidence, not a promised premium. |
| Assemble Toast for linked play | Two copies work with two Zips and one lead | Tie up five units to earn tickets or sell an individual cartridge. Reserved gear cannot join the display. |
| Serve Blair and inspect Tidebound | A referral points to friends comparing maps | Preserve the launch set or free up a title for the group. The commercial trade-off is immediate even when the dialogue is cosmetic. |
| Read the distributor circular near year end | The GX Four Tap has a last order date | A final order on day 365 still arrives the next day. Keep it or try to find a four-player club. The factory stops taking orders. |
| Check the revived puzzle column around year five | A quiet original Glasswing attracts a small following | Sell into renewed interest or wait. The interest window passes and there is no new wholesale stock. |
| Finish the shop's first GX tournament | Jo marks the Curb disc used in the race. The report gives Rory's departure date. | Keep playing, display the disc or accept $210 on one of the next three mornings. A pass ends the offer. Only a paid checkout funds expansion. |

## What happened to Curb #1

The [collection replay](../encounter/first_person/test_collection.gd) starts a funded day-four shop on seed 7. The first race uses #1 on day 5. The shop has $233 on day 6 and needs $265 for the second rack and neighboring unit. **Desk → Personal collection** shows the offer through day 8, even if the player keeps the game on display.

| Decision | Consequence |
| --- | --- |
| Display #1, then accept | Moving it leaves its $8 cost and the till unchanged. Reopen after the scan. One $210 payment brings cash to $443 and earns $202 gross. The rack and expansion leave $178. |
| Pass while displaying #1 | The disc stays on its stand. No promise was made, so no one is let down. Reopening cannot bring the offer back. |
| Accept, then cancel checkout | The disc returns to the shelf unpaid. The missed agreement counts once at close. Rory does not return for a second appointment. |
| Wait through day 8 | Put #1 out for $21 on day 9 beside ordinary #4 at $20. Harper buys #4 for $12 gross profit. #1 remains unsold and can return to its stand. |

An older business that already promised the disc to Rory keeps the appointment even after the new deadline. An unaccepted offer expires according to the original tournament date. Replaying another race cannot restart that clock.

The [ownership replay](../encounter/first_person/test_provenance.gd) uses separate test funding. Alex buys #1 for $20 on day 6 and receives one refund the next morning. A $2 repair brings basis to $10. Harper pays $16 on day 9. The test damages a disposable primary file, recovers the paid backup, and verifies that the checkout cannot pay again.

On day 15 Harper still owns #1 and the shop has $152. After return rights expire, buying it back on day 17 for $9.60 leaves $142.40. With no other sales the shop misses $150 rent on day 21. Retrying the week restores Harper's ownership and $152. Repeating the purchase produces the same single copy and seven history entries. A separate branch leaves #1 with Alex for three simulated years before a $12 buyback. Both paths keep the original $8 invoice and the day-five race.

## Replays and limits

Use Godot 4.6.2 Standard from the repository root with a disposable user directory.

```sh
godot --headless --path encounter --script res://first_person/test_appraisal.gd -- --cold
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_appraisal_input.gd
godot --headless --path encounter --script res://first_person/test_collection.gd
godot --headless --path encounter --script res://first_person/test_provenance.gd
godot --headless --path encounter --script res://first_person/test_market.gd
```

The appraisal replay uses two seven-stage runs. The first earns $12 before refund and the second loses $2.20. After refund and the next delivery the tills hold $147 and $159 respectively. The collection test covers advising versus declining, the protected stand and sale path, the launch pair and the last Four Tap order. Provenance tests track the inaugural ID across later acquisition and detect duplicate serials. Scripted tests use disposable starting stock, including funded event setups. The matched businesses skip optional collecting. The table includes authored clues, long-horizon supply changes and equipment decisions. These have different levels of interactivity. It does not establish that people will find every clue or want to keep a particular copy.

See [the market contract](../encounter/first_person/MARKET.md), [cost and cash examples](sprint4-finance.md), [strategy evidence](../encounter/first_person/FAIR_MARKET.md) and [observation protocol](sprint4-learning.md).

## A second visit from Morgan

Once January ends, an advertised used rack can bring Morgan in after Sam. Sam needs cash for the bus and takes the first low bid in the replay. Morgan already has a competing offer. Paying Morgan for an ordinary copy earns a look at a sealed launch copy on a later visit. An insulting bid sends the spare to Second Spin. You can still buy ordinary games from Morgan or order a replacement from the distributor.

The wrap is inspectable without opening it. With permission, a boot test lowers the ask from $18 to $14 and rules out a sealed-only customer. You can back out before the test, walk away afterward or agree to a counter. This is a trade-in decision. Shoppers buy at the posted sticker.

| Development replay | Result |
| --- | --- |
| Keep the wrap and pay the $14 counter | Vida buys the exact copy for $22. Gross profit is $8. |
| Test and accept the $11.20 cash counter in credit | Issue $13.44 once. That is both the copy’s cost and the amount owed. Vida passes. |
| Take the same sealed deal and clear it at $11 in a different shop | Gus buys it. The shop loses $3. |
| Lose the opportunity and order instead | The $7.20 replacement sells for $22. The alternative can be better. |

These visits use deliberately chosen development worlds and funded shops. They establish possible outcomes. The matched policies do not exercise every relationship branch.

```sh
godot --headless --path encounter --script res://first_person/test_seller_memory.gd
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_wrap_input.gd
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_copy_marks.gd
```

For rendered comparisons remove `--headless` from the input or copy test and append `-- --shots`. Screenshots and test businesses go into the disposable user directory.
