# Learning to buy for the shop

A player who paid too much for a worn racing game should know what to look for next time, even when the next trade is a puzzle game. The opening still teaches one physical task at a time. Research, arithmetic and collecting are optional.

## What we can learn from other games

These are published implementation sources at fixed revisions. The cited screens and rules support the visible inputs and feedback below. Uncertainty, recovery tactics and fatigue risks are design interpretations. We did not play these titles for this comparison or observe their players. The sample favors inspectable simulations and collection systems. It cannot establish preference or retention.

| Game and decision | Visible before | Uncertain at the point of choice | Feedback | Recovery route | Repetition risk |
| --- | --- | --- | --- | --- | --- |
| [OpenRCT2](https://github.com/OpenRCT2/OpenRCT2/blob/2a8856a249a9ac6cef0024b2619edf119020c5e4/src/openrct2/entity/Guest.cpp#L1494-L1550) · price a stand item | The stand price | A guest's needs, mood and willingness to spend | Distinct thoughts about affordability and value | Try another price with the next guest | Reading each passing thought to infer one threshold |
| [Endless Sky](https://github.com/endless-sky/endless-sky/blob/dd767f110add65462d732e6ca8d36f6f9d3198c3/source/TradingPanel.cpp#L65-L180) · sell cargo | Local quote, price band and gain against basis where available | Returns at other destinations | A loss or aggregate trading profit on exit | Sell part and move on with cargo space free | Repeating one familiar route |
| [FreeCol](https://github.com/FreeCol/freecol/blob/f9695b15d5fb08a3c3d8891ed695e2e1af33ce64/src/net/sf/freecol/client/gui/label/MarketLabel.java#L80-L93) · sell goods in Europe | Different sale and buy prices | The next quote as [market quantities change](https://github.com/FreeCol/freecol/blob/f9695b15d5fb08a3c3d8891ed695e2e1af33ce64/src/net/sf/freecol/common/model/Market.java#L209-L222) | [Price change message](https://github.com/FreeCol/freecol/blob/f9695b15d5fb08a3c3d8891ed695e2e1af33ce64/src/net/sf/freecol/common/model/Market.java#L389-L440) | Switch commodity or defer another shipment | Checking every small price move |
| [OpenTTD](https://github.com/OpenTTD/OpenTTD/blob/18004196ffe7e4e7986ec044b1c6456042b29e1c/src/graph_gui.cpp#L1445-L1490) · choose freight | Payment curves over transit time | Actual throughput and costs of a route | Separate [income and operating profit histories](https://github.com/OpenTTD/OpenTTD/blob/18004196ffe7e4e7986ec044b1c6456042b29e1c/src/graph_gui.cpp#L965-L1033) | Reallocate equipment or shorten a slow route | Consulting a graph for every purchase |
| [OpenXcom](https://github.com/OpenXcom/OpenXcom/blob/4a4bae5fa2e5a09282928e84943fc84b093e34ff/src/Basescape/SellState.cpp#L590-L692) · clear stores | Quantity, projected proceeds and storage change | Which equipment will be needed soon | [Confirmation credits funds](https://github.com/OpenXcom/OpenXcom/blob/4a4bae5fa2e5a09282928e84943fc84b093e34ff/src/Basescape/SellState.cpp#L350-L376) | Reduce the batch before confirming, retain a reserve | Micromanaging every spare |
| [The Battle for Wesnoth](https://github.com/wesnoth/wesnoth/blob/7eb44091379031615cd58fc6e4de2da1cf3c4748/src/gui/dialogs/units_dialog.cpp#L262-L329) · dismiss a veteran | Identity and progress, with a warning for an experienced unit | Future value of that individual | Confirmed dismissal removes that unit from recall | Cancel while the unit can still be spared | Wading through warnings for ordinary actions |
| [Angband](https://github.com/angband/angband/blob/1b77916bbcf6e775dd5054a81cd24578762ccf8c/src/ui-store.c#L482-L581) · dispose of an item | Item description and sale terms when selling is enabled | [Unidentified properties](https://github.com/angband/angband/blob/1b77916bbcf6e775dd5054a81cd24578762ccf8c/src/ui-store.c#L649-L677) | Confirmation queues a sale. Home stores the item instead. | Stash a doubtful item until better informed | Hoarding everything to avoid regret |

## Five decisions for Replay Junction

| Adapt | Avoid | Example in the shop |
| --- | --- | --- |
| Explain a shopper's reason in their own words | Revealing a cutoff, including through a capped estimate | “I wanted the booklet with the map.” Keep the bare copy out for someone who just wants to play. |
| Pair the actual basis with the outcome | Calling the sticker or the entire till increase profit | A $20 receipt for a $12 purchase with a $2 case leaves $6 gross profit. Optional detail shows how rent changes the week. |
| Distinguish dated market evidence by source and terms | A single fair value or a highlighted winning bid | A high asking price on a sealed reissue says little about a completed sale of the opened early print. Let the player inspect both for free. |
| Show the next commitment alongside a discretionary purchase | A spreadsheet or forced finance tutorial before opening | Before buying hardware, compare the cash left with Tuesday's rent and the cost of meeting a promise. |
| Make attachment specific and reversible while the copy is still in hand | Automatic trophy conversion or a confirmation on every sale | Set aside the actual tournament disc. Require deliberate release to sell it for expansion money. Keep the ordinary register fast. |

### When to teach each decision

- **Novice, first sale.** Unpack, read the sticker, place, scan and charge. Show the amount collected and let the player turn back to the aisle. A missed sale gives one concrete cause, with the relevant item easy to find in Supplier. Keep the opening study unprompted.
- **Novice, first rent.** Count cash, see what is due and choose a small reorder or a larger investment. Explain losses through the week's actual merchandise. Preserve the protected week replay.
- **Intermediate, appraisal and research.** Let the player flip the two cases, ask what is missing, compare dated evidence and offer or decline. A spoken counteroffer and an accepted amount remain readable across interruption. A repair adds cost even when the market cools.
- **Advanced, repeat visits and collecting.** Compare shelf time, local competition and previous sales. Let a regular remember a promise. A tournament copy can stay on display even when selling would fund another bay. A shop that skips collecting still has customers.

**Information boundary.** Show visible condition, sticker, spoken wants, promised deadlines and amounts, actual bids, tender and obligations. On inspection show print marks, inserts, test results, provenance evidence, supplier terms, dated comparable sales, advertisements and the player's own basis and records. Label uncertainty and stale evidence. Keep budgets, minimum bids, future traffic and random draws private. The same rule applies to miss reports, button emphasis, default offer amounts and the fair simulation. The [baseline HUD](https://github.com/dock108dev/game-store-sim/blob/e169bd8abf14fdd0763e8768a85987e3da3054ff/encounter/first_person/hud.gd#L1216-L1233) shows how a hypothetical sale capped at a private budget can disclose it indirectly.

**Transfer example, illustrative.** An owner pays $14 for a later Curb Circuit without the booklet after seeing a $30 listing. Another $2 goes on a clean case. A $13 clearance recovers cash and records a $3 gross loss. A collector's comment about the booklet explains why the new case fell short. Faced with an unfamiliar incomplete Night Camp, the owner compares a recent loose sale, accounts for repair and leaves money for rent. Declining can be sound even if a collector turns up later. The next choice gives the evidence of learning.

**Open hypotheses.** Can players identify the print without color coding, tell an asking price from a sale, and find the free comparison without leaving the counter for too long? Do they return for a person or a discovery? Change the affordance if people repeatedly miss it. A higher simulation profit alone cannot settle these questions.

## Observer sheet for the phone study

For [#36](https://github.com/dock108dev/game-store-sim/issues/36) and [#120](https://github.com/dock108dev/game-store-sim/issues/120). Keep this sheet, the [opening procedure](../encounter/first_person/STORE_LISTING.md) and the walkthrough away from participants. No recruitment or contact until separately authorized. Use a qualified phone build and five or more fresh, independent human players with varied retail or simulation experience. Use an isolated shop per person. Keep raw notes private. Record the build revision, device class, control mode and experience band without device or personal identifiers.

1. **Observe first.** Say only “You run a game store in a mall in January 2003.” Start at the empty rack when control becomes available. Time to payment, including menu time. A scan does not count. Offer no controls, financial advice or suggested next task. Let the player stop. Record whether they voluntarily begin the next shift before mentioning tomorrow or asking for explanations. Observe actual use of the next order screen. If a miss occurs, ask afterward “What happened there?” Match their account to that miss.
2. **Freeze opening results.** Score each of the first five eligible people independently. Target at least four who each complete the sale within 180 seconds inclusive, explain a miss and locate tomorrow's order. Separately target at least three voluntary next shifts. Keep separate totals. Mark unseen events unknown and report counts exposed. Retain abandoned attempts and any assistance, which precludes uncoached credit on the affected task. Report additional sessions separately. Agents, staff rehearsals and owner review contribute zero.
3. **Observe later decisions.** Use two disposable copies of the same pre-trade state. Record their first decision and evidence sought spontaneously. On the second pass make a dated local sale and an unmatched listing available together before the decision. Keep seller, item, time, rent and cash fixed and withhold outcomes until both choices are recorded. Log actual exposure. If both passes saw the sources, record no new exposure. Record sticker changes and any refusal, including whether costs made it a bad deal. After each choice ask “What influenced that decision?” Avoid cueing rarity or a preferred answer. Replay familiarity limits causal inference.
4. **Check transfer.** Offer an unfamiliar title with the same kind of mismatch and different amounts. Record whether the player independently checks relevance and basis, even if the trade later loses money. After a real receipt ask “What did the shop take in, and what did it earn?” At the end ask what stuck with them, what they would change and why they stopped or continued. Observe Jo's offer, Kit's quote, Nell's referral and stocking fatigue only when reached.

Use one private copy per session. For observed tasks mark independent, assisted, unsuccessful or unseen. Keep the observed action and the player's explanation separate from the observer's interpretation.

| Anonymous session ___ | Observation | Explanation | Interpretation |
| --- | --- | --- | --- |
| Build, device class, mode, experience, fresh eligibility, help | | | |
| Payment seconds, miss explained, order located, joint result | | | |
| Voluntary next shift, stopping point, remembered person or discovery | | | |
| First hesitation, camera, readability, repetitive stocking, controls | | | |
| First offer or pass, sources and initial sticker | | | |
| Second offer or pass, changed evidence and sticker | | | |
| New title, cost reasoning and realized result | | | |
| Revenue, gross profit and cash distinction | | | |

Rank recurring friction by people affected, breaking ties by task failure then delay. Correct the leading repeated obstacle and retest on a fresh cohort using the same procedure. Keep revisions separate. Compare observed policies, cash constraints and outcomes with [#119](https://github.com/dock108dev/game-store-sim/issues/119) at matching horizons only. Report unexpected differences, including human time costs and missed information. Five observations cannot estimate long-run profitability. Share only anonymized findings and the correction through the existing issues and [#19](https://github.com/dock108dev/game-store-sim/issues/19). Record the owner's separate judgment of empty, partial and full bays, movement and the continuous case handoff.

After the opening score is frozen, the spare launch copy and the inaugural race disc are optional observation points. Record whether the participant notices the seal before deciding, recognizes that testing is permanent, or understands what Rory is offering for the disc. Ask for the reason only after the decision. Keeping the disc, missing the offer and declining to collect are all valid. Do not substitute a prepared review shop for the first shift.
