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
| Finish the shop's first GX tournament | Jo annotates the actual Curb unit used in the race | Display the sole signed disc, keep playing or book Rory's $210 pickup on a later morning. The price can fund expansion only once the sale clears. The archive remembers the owner even after return rights expire. |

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
