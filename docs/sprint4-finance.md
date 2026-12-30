# Reading a shift and deciding when to sell

On the first sale, a $20 charge for an $8 Curb Circuit earns $12 gross. That leaves $95 in the till. A $68 GX and an $8 pad use $76 of cash while they wait for a buyer. Now the shop is profitable but has just $19 against $150 rent. The $118 of stock at cost includes the prepaid GX. Selling for a modest gain can keep the next order possible.

## Where to look

- Inspect a case to see its basis and what the sticker would earn. The comparison about waiting uses illustrative odds. It cannot predict who will walk in.
- At closing, use **Check margin & markup** for each paid copy. A scan by itself has no financial effect. A charge earns revenue even when a customer pays with store credit.
- Open **Weekly books** for sales, spending, profit, cash and outstanding credit. **Turnover, aging & commitments** shows the value still tied up, sales by category and upcoming rent and pickups as of each close. No report needs to be opened to advance a day.

## How the amounts reconcile

[Store](../encounter/first_person/store.gd) records the actual unit cost. A credit-funded trade adds the credit issued, not the cash alternative. Add paid parts once. The seller quote, distributor price, a comparable sale and the current sticker have no power to revalue an owned copy. [Aftercare](../encounter/first_person/aftercare.gd) preserves the original split. The [weekly close](../encounter/first_person/campaign.gd) books each day once. [Finance](../encounter/first_person/finance.gd) reports the same transactions in integer cents and rounds display rates to one decimal place.

| Example | Gross result | Effect on cash, stock and obligations |
| --- | --- | --- |
| Pay $12 and replace the case for $2, sell at $20 | $20 − $14 = $6. Margin is $6 ÷ $20 = 30%. Markup is $6 ÷ $14 ≈ 42.9%. | If rent is the only fixed charge and there are no other variable costs, $150 ÷ $6 takes 25 sales. Round a fractional count up. A zero or negative contribution cannot fund rent. |
| Offer Sam $8, settle for 120% in credit | No income until sale. | $9.60 of stock, $9.60 outstanding, zero immediate cash payment. |
| Clear an $8 copy for $5 | $3 loss at checkout. | $5 cash collected. A full cash refund next morning removes $5 of revenue and restores $8 of recoverable cost. The two-day gross is zero. |
| Sell a $110 GX and $18 pad to Casey with $9.60 credit | $128 − $76 = $52 gross. | $118.40 cash, $9.60 redeemed. Returning the pad restores $18 cash. Returning the GX restores $100.40 cash and $9.60 credit. |
| Exchange a returnable unit | Subtract replacement basis, add recoverable original basis. | Transfer the same tender to the replacement. An opened nontradeable return has zero recoverable basis. The seven-shift quarantine is for custody only. |

Net merchandise revenue subtracts refunds. Net cost of sales subtracts recovered basis from sold and replacement basis. Gross profit is their difference. Operating profit adds ticket receipts and subtracts hosting fees, wages and rent. Fixtures use cash on purchase and are tracked separately as investments. No depreciation, tax or borrowing is modeled. The cash bridge adds sales and tickets to opening cash and subtracts redeemed credit, cash refunds, stock and parts paid in cash, investments, fees, wages and rent. Cash refunds are total refunds less restored credit. Outstanding credit changes by issues plus restorations less redemptions.

### What the ratios mean

- A period runs from its first recorded day to its last paid close within a seven-day rent week. Compare equal lengths. The shop retains at most four periods. A prior build's incomplete history stays summary-only until a fresh period begins. Legacy transactions without a known category appear as **Earlier** when included in new detail.
- Inventory includes owned merchandise at cost, including transit, reserved gear and the separately identified personal portion. Moving an item to a display produces no income. Written-off goods are excluded. Opening value equals closing value plus net cost of sales less cash stock and parts purchases and credit issued. Period turnover divides net cost of sales by the mean of those two values. This is a two-point approximation, sensitive to late orders and returns.
- Sell-through divides units sold at checkout by units sold plus units remaining at close. It measures gross checkout activity. A returned item can be in closing stock and can sell again. Time to sell averages elapsed days from dated acquisition to each sale. A same-day sale takes zero days. Below-cost losses total negative spreads at checkout before any later reversals. Net gross profit and category results incorporate returns and exchanges.
- With positive inventory and zero sales, gross sell-through is zero. A zero denominator gives a dash. Stock held at least seven days counts as aging. Unknown acquisition dates stay out of age and duration averages. Age by itself cannot show whether a collectible is worth keeping.

## Choosing between today and later

These exercises use a $14 basis and invented outcomes in dollars. Each comparison is between selling today and trying for one later buyer before clearing the copy. The alternative is profit that would be lost by waiting. In play, check observed sales, known promises, stock positions and cash first. The actual odds remain private.

| Decision and visible clue | Today | Later high / fallback | Assumed high chance | Alternative forgone | Expected edge of waiting | Waiting won / 10,000 | Observed mean edge |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Recent collector sale, spare cash until next week | 20 | 30 / 16 | 40% | None | +1.60 | 4,040 | +1.6560 |
| Same evidence, tomorrow's restock needs the cash | 20 | 30 / 16 | 40% | $2 refill gain | −0.40 | 4,040 | −0.3440 |
| Last slot before a launch | 20 | 31 / 14 | 50% | $4 launch gain | −1.50 | 4,979 | −1.5357 |
| Scarce printing, few sales this month | 20 | 40 / 12 | 25% | None | −1.00 | 2,531 | −0.9132 |
| Spare pad needed for a promised set tomorrow | 18 | 24 / 15 | 50% | $5 incremental basket gain | −3.50 | 4,979 | −3.5189 |

In the first row, waiting yields 0.40 × $16 + 0.60 × $2 = $7.60 expected gross against $6 today. A well-reasoned wait can still realize only $2 gross. With a blocked refill, the same collector sale can make an inferior decision look successful. The fourth row wins less often but occasionally yields $26 gross. A rent deadline may make a wait infeasible regardless of average profit.

The illustrative trials reset Godot's random generator to 174288 for each row. The same uniform draws test both cash situations. These conditional arithmetic checks give no estimate of shopper demand or of a strategy advantage in the campaign. The separate [strategy evaluation](https://github.com/dock108dev/game-store-sim/issues/119) must establish that.

## Reproduction

Use Godot 4.6.2 Standard with disposable storage. From the repository root run each command with the pinned binary on the path.

```sh
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_finance.gd
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_provenance.gd
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_aftercare.gd
godot --headless --path encounter --fixed-fps 30 --script res://first_person/test_month.gd
```

The finance checks use an actual opening checkout and orders, a separate below-cost checkout and Sam credit purchase, a refund, JSON reopen, a migration case and a funded 365-shift run with early closes. In the Linux run, serialized weekly summaries grew from 2,191 characters on day 28 to 2,205 on day 365. This checks bounded storage with quiet shifts. It does not measure phone frame time.

For comparison, the seed 7 regression routes on the appraisal base with weekly accounting gave these results. They use private seller terms for regression and are ineligible for the fair strategy study.

| Days 22–28 | Opening cash | Revenue | Cost sold | Stock purchases | Rent | Operating profit | Closing cash | Stock at cost | Day 29 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Hardware | $380 | $365 | $187 | $195 | $150 | $28 | $400 | $97 | Pip paid $14 |
| Used | $219.20 | $312.60 | $150.80 | $145 | $150 | $11.80 | $236.80 | $95 | Pip paid $14 |

Neither route incurred wages, investments, returns, tickets or noncash tender that week. The hardware shop sold 12 units and had seven left. The used shop sold 18 and had seven left. Higher unit movement did not outweigh the different dollar spreads in this sample. The uncoached study must still establish whether people can find the reports, understand the difference and use it on a new title.
