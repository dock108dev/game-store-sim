# Reading a used-game counter

A costly mistake is buying a game for the price of its best example. Check which printing is on the counter, what comes with it, who wants it, how soon they might show up and what else the cash could buy. A plausible fallback sale matters more than a spectacular listing when rent is due.

## What a retailer can actually observe

* **Cost and supply.** GameStop's [3 April 2006 10-K discussion](https://github.com/cnclabs/codes.fin.attention/blob/30a897142e9d3a06a7960888cf335af0cda99a9f/dataset/mdna/2006/36467W109-10-K-20060403.mda.tok.model) records trade inventory at the credit granted and sales at the retail amount. It connects new releases to incoming trades and describes lower margins on new hardware than on software and used goods. The archived text strips numbers. The [28 March 2016 filing](https://github.com/sophia-jihye/Incorporation_of_Company-Related_Factual_Knowledge_into_Pre-trained_Language_Models/blob/e4c3e722ecade2937e2ba13315743cf3af830561/SEC-API.io/Ticker=GME_CIK=1326380_FiledAt=2016-03-28.txt) gives average prices of $23 pre-owned versus $44 new, a US-dollar chain comparison across product mixes. It describes refurbishment and negotiated vendor price protection. Neither establishes independent-shop wholesale terms in January 2003. Use fictional wholesale quotes. Record the exact accepted cost plus attributable parts. Replacement cost means today's cost to replenish an equivalent copy, which can be unavailable.
* **Cash, credit and asks.** [CeX Portugal catalog snapshot](https://github.com/mistercimba/retro-deal-hunter/blob/b5f520cdbcf109e17dbc880b2a4f7f5e627378d2/data/reference/cex-lookup/gamecube/m.json), archive revision 29 December 2026, individual observation times unknown. Five GameCube quotes below. Amounts in euros inferred from national catalog. A price can remain listed while stock is unavailable. Verify the complete package before crediting the seller. The difference between ask and bid still has to pay for failures, slow stock and running the store.

| Product and package | Cash bid | Exchange credit | Retail ask | Online flag |
|---|---:|---:|---:|---|
| Madagascar | 1.40 | 2 | 6 | No |
| Mario Kart Double Dash, standard entry | 18 | 24 | 42 | Yes |
| With Zelda disc, boxed, missing manual | 29 | 37 | 65 | No |
| With Zelda disc, boxed with manual | 41 | 51 | 75 | No |
| With Zelda disc, top condition | 46 | 57 | 85 | No |

The manual distinguishes two dealer tiers separated by €12 cash, €14 credit and €10 asking price. These are posted terms. No matched sale isolates the manual's causal effect. In the existing [Sam transaction](../encounter/first_person/test_aftercare.gd), a different fictional choice gives $8 cash or $9.60 credit. The latter preserves till cash and creates both a $9.60 basis and a $9.60 obligation.

* **Time and liquidity.** The [Vinted observations](https://github.com/mistercimba/retro-deal-hunter/blob/b5f520cdbcf109e17dbc880b2a4f7f5e627378d2/data/vinted-observed-market-ledger.json) at 29 December 2026 contain 55,000 retained listing records. Filter platform GameCube and EUR at both endpoints. Of 2,310 matches, 107 span at least 30 days between first and last sightings, 60 finish with lower asks and one €1,650 ask spans 72 days unchanged at the endpoints. The archive caps retained observations, omits product names here and misses activity between checks. These are sighting intervals. Disappearance can mean withdrawal. Time to a confirmed sale and sell-through remain unknown.
* **Individual outcomes.** A [collector's account](https://github.com/bnohara/video-game-reselling/blob/364bff6f9fd90fa836b90721fceea4527baedb50/README.md) archived June 2026 reports buying one Path of Radiance for $130 in 2017 and selling for $220. Currency jurisdiction, region, condition, receipts, listing duration and exact resale year are unverified. Treat the $90 spread as anecdotal, before fees. In a different class, [Jay Peters, The Verge, 24 July 2021](https://www.theverge.com/2021/7/24/22587929/super-mario-64-heritage-auctions-most-expensive-wata-games) reported a sealed Super Mario 64 auction result of US$1,560,000, one copy. Reviewed via the [contemporaneous news abstract](https://github.com/knowledgefutures/NewsFeedResults-Data/blob/1dd0ecd7d7b6349af1495f076d7d21b5207a2115/data/bingnews_10001_07-24-2021%2012%3A04%3A44_meta.csv). Grade, printing, region, settlement, holding period and net proceeds were not independently checked. The ordinary loose guide below is a different comparison class.

## Which copy earns its shelf space?

**A repeat seller.** [OpenIntro's October 2009 study](https://github.com/OpenIntroStat/openintro/blob/be3dc62dd51954975085c7520fd5967226a195b1/man/mariokart.Rd) recorded 143 US eBay auctions for Mario Kart Wii over one week. In the [auction records](https://github.com/vincentarelbundock/Rdatasets/blob/cc03c29690889dbe83089f5206e2422db8c3f71f/csv/openintro/mariokart.csv), filter to used copies with zero wheels and exclude row 65, a ten-game lot. The 32 remaining auctions had a median 14 bids, five days of bidding and a US$38.03 median total including shipping (range $28.98–47.00). Packaging varied. This is a reason to try a small reorder. The sample required a bidder and excluded auctions ended by Buy It Now. It cannot estimate the chance of a sale, confirm settlement or tell a local shop how many copies to buy.

**Scarce on the shelf.** A third-party monitor recorded online products offered by exactly one CeX Portugal branch on [2](https://github.com/mistercimba/retro-deal-hunter/blob/656b2e98a202533ff067a5f55a1386ad2853f0ea/data/cex-single-store-stock.json#L7894-L7905), [9](https://github.com/mistercimba/retro-deal-hunter/blob/3ce32c8bebbba4c0f77e681b1d3ae28f05394f42/data/cex-single-store-stock.json#L7971-L7982), [15](https://github.com/mistercimba/retro-deal-hunter/blob/0169b5ea23caaa101bdfe30adc9e70c31d3e4659/data/cex-single-store-stock.json#L7828-L7839), [22](https://github.com/mistercimba/retro-deal-hunter/blob/854d8df823e52f731b8af3cba12ff375f7253831/data/cex-single-store-stock.json#L7784-L7795) and [29 December 2026](https://github.com/mistercimba/retro-deal-hunter/blob/b5f520cdbcf109e17dbc880b2a4f7f5e627378d2/data/cex-single-store-stock.json#L7795-L7806). Of 1,907 product IDs on 2 December, 1,154 appeared at the same sole branch in all five snapshots. Two examples illustrate the risk of paying an asking price.

| Product and branch | Observed terms in euros | Decision |
| --- | --- | --- |
| Clock Tower, PS1, box and manual, Alegro Sintra, `SPS1G1170AB` | €475 retail, €299 cash, €346 credit at every check. The [availability record](https://raw.githubusercontent.com/mistercimba/retro-deal-hunter/b5f520cdbcf109e17dbc880b2a4f7f5e627378d2/data/cex-event-state.json) shows no recorded offline transition since 19 September. | A hypothetical €350 purchase followed by an eligible €299 dealer sale loses €51 before expenses. The €475 sticker cannot pay rent until someone buys. |
| Jimmy Neutron Boy Genius, PS2, Madeira Shopping, `4005209035323`, package unspecified | [€12 retail, €2 cash, €4 credit](https://github.com/mistercimba/retro-deal-hunter/blob/854d8df823e52f731b8af3cba12ff375f7253831/data/cex-single-store-stock.json#L10820-L10831) on 22 December. [€10, €2 and €3](https://github.com/mistercimba/retro-deal-hunter/blob/b5f520cdbcf109e17dbc880b2a4f7f5e627378d2/data/cex-single-store-stock.json#L10732-L10743) a week later. | The dealer cut its ask by 16.7% while its cash bid held steady. A lower sticker need not mean a lower immediate cash exit. |

These are localized availability and quote histories. The [monitor tracks online status](https://github.com/mistercimba/retro-deal-hunter/blob/b5f520cdbcf109e17dbc880b2a4f7f5e627378d2/scripts/cex-catalog-events.mjs#L85-L101) by product. A sole branch could hold several units or sell and replace one between checks. The records cannot identify an unsold serial, establish a worldwide print run or isolate demand from pricing. Do not pool Portugal and US prices across these dates.

**Similar guides, different activity.** A [GameCube dashboard archived 9 June 2026](https://github.com/bnohara/video-game-reselling/blob/6f661e5daa81c66bdf5cb0cca31cd56ef2a6f34e/highest_value_games.jpg) shows a complete guide of 232.80 for Zelda Wind Waker & Ocarina Master Quest and 231.32 for Pokémon XD: Gale of Darkness. The corresponding sales-volume fields are 23 and 863. These two selected rows show why to check activity separately. The image omits currency, region, volume window and condition mix for sales. Thin activity could reflect few copies offered, few buyers or both. Avoid converting it into days to sell.

## Product histories

Two secondary guide observations per row. Join [A, archived 12 May 2022](https://github.com/cam-wit/game-sale-data-may10-2022/blob/30ed5c99e460c833530d898c364d4e75c145db42/price-guide.csv) (74,667 products, collection name suggests May 10) to [B, 22 March 2023](https://github.com/EJNBaldonado/Game-Sales-Data-Analysis/blob/5f1f59505420096164c2c9cad0ef845aa9867436/game_prices.csv) (9,480 nonempty rows) by exact product name and lower-case console with spaces replaced by hyphens. A's ID is the lookup key below. Each price pair means **loose / complete in box** in nominal dollars. US-market and USD assumed from default regional catalog and dollar formatting. Neither file proves seller location, underlying sample size or time to sell. Year is A's catalog year, sometimes shared by reprints. Unqualified entries do not prove a first printing. Purposive Nintendo-heavy sample, chosen for contrasts across eras, hardware, packages and ordinary stock. No claim of population returns.

| A ID | Year | System and product | A | B | Buying question |
|---:|---:|---|---:|---:|---|
|9889|1985|NES Super Mario Bros|15.50 / 341.14|13.00 / 167.25|Does the packaging justify tying up cash?|
|12451|1985|NES Super Mario Bros and Duck Hunt|6.62 / 32.71|8.11 / 36.00|Check for the cheaper compilation.|
|12530|1987|NES World Class Track Meet|5.01 / 5.89|4.87 / 16.70|Identify the exact label.|
|9964|1989|NES Tetris|7.79 / 24.99|11.33 / 30.50|An accessible substitute for play.|
|12595|1989|NES Tetris, Tengen|115.00 / 210.40|98.81 / 256.44|Loose and boxed move apart.|
|3073|1989|Game Boy Tetris|10.05 / 76.00|10.26 / 62.50|A playable copy stayed near $10.|
|9891|1990|NES Super Mario Bros 3|16.45 / 64.95|21.00 / 77.30|Check label alignment against the next lot.|
|241987|—|NES Super Mario Bros 3, Left Bros|26.76 / 198.50|24.00 / 161.79|The variant premium shrank.|
|7172|1996|SNES Tetris Attack|15.79 / 44.86|14.99 / 38.25|Avoid pricing every puzzle title alike.|
|3924|1996|N64 Super Mario 64|34.44 / 130.95|37.50 / 112.26|Auction headlines say little about this cart.|
|42337|1999|N64 Super Mario 64, Player’s Choice|36.99 / 110.50|40.98 / 82.96|Reissue trails boxed, leads loose.|
|3818|1997|N64 Mario Kart 64|35.44 / 125.03|42.38 / 125.22|Can the racing club absorb loose copies?|
|3918|1997|N64 Star Fox 64|21.33 / 114.25|21.60 / 114.11|Check bundle contents before bidding.|
|3977|1998|N64 Ocarina of Time|39.97 / 111.25|38.89 / 103.02|Ordinary package gives a fallback.|
|14315|1998|N64 Ocarina of Time, Collector’s Edition|80.50 / 291.02|75.13 / 311.71|Authenticate before assuming a premium.|
|3862|2001|N64 Paper Mario|77.00 / 320.00|77.25 / 337.80|Packaging dominates the spread.|
|2335|2001|GBA Mario Kart Super Circuit|18.52 / 65.00|23.00 / 61.47|The handheld has its own audience.|
|3587|2001|GC Super Smash Bros. Melee|50.00 / 68.74|46.84 / 72.44|Test restocks against actual local requests.|
|3475|2001|GC Pikmin|31.48 / 49.50|48.98 / 65.50|A growing guide can raise replacement cost.|
|3161|2002|GC Animal Crossing|38.20 / 55.50|44.99 / 57.00|A loose copy narrowed the gap.|
|3368|2002|GC Madden 2003|3.75 / 5.90|3.99 / 4.08|Little room for repair costs.|
|3282|2002|GC FIFA 2003|3.52 / 7.97|4.99 / 7.77|Stock cheaply for a known buyer.|
|3428|2002|GC NBA Live 2003|4.87 / 6.89|5.01 / 5.49|A small missing-manual discount may suffice.|
|3376|2002|GC Mario Party 4|50.50 / 74.65|50.00 / 73.21|Compare multi-player appeal with yearly sports.|
|3398|2002|GC Metroid Prime|24.11 / 39.99|24.24 / 40.04|Compare against the reissue.|
|66624|2002|GC Metroid Prime, Player’s Choice|25.38 / 36.94|26.24 / 36.72|Loose reissue holds up.|
|3229|2002|GC Cubivore|340.77 / 661.58|300.00 / 500.94|A high-priced hold can lose money.|
|3514|2002|GC Robotech Battlecry|7.08 / 12.26|9.69 / 18.34|The regular issue rose.|
|38386|2002|GC Robotech Battlecry Collector’s Edition|81.64 / 138.49|61.49 / 105.00|The special package fell.|
|2462|2003|GBA Pokémon Ruby|59.22 / 270.11|79.61 / 291.65|Check authenticity and save function.|
|3375|2003|GC Mario Kart Double Dash|59.95 / 69.44|62.98 / 79.00|Try the everyday copy before a costly bundle.|
|3671|2003|GC Wind Waker|59.63 / 65.12|55.68 / 70.36|A player and a collector may disagree.|
|3476|2004|GC Pikmin 2|60.04 / 78.00|80.59 / 123.15|A sequel can outperform its predecessor.|
|3293|2005|GC Fire Emblem Path of Radiance|199.98 / 289.97|228.75 / 324.62|Confirm there is a local buyer.|
|4080|2005|DS Mario Kart DS|12.32 / 15.00|10.58 / 20.73|Compare complete handheld alternatives.|
|3670|2006|GC Twilight Princess|79.33 / 115.09|91.09 / 116.76|Check which console the buyer owns.|
|7510|2006|Wii Twilight Princess|13.09 / 14.99|10.72 / 16.23|A cheaper alternative for dual owners.|
|14613|2006|Wii Sports|17.82 / 19.01|17.95 / 23.52|Check for a customer replacing a lost disc.|
|32420|2008|Wii Fit, game only|3.99 / 4.41|4.04 / 5.50|Will the buyer have a board?|
|13841|2008|Wii Fit, Balance Board bundle|6.46 / 17.62|13.33 / 25.88|Factor shelf space into gross profit.|
|33363|2012|Wii U Deluxe black 32GB console|141.26 / 206.85|132.51 / 157.50|Check every component on discontinued hardware.|
|34919|2014|Wii U Mario Kart 8|11.90 / 14.73|13.12 / 15.00|Keep platforms distinct.|
|37433|2017|Switch Mario Kart 8 Deluxe|38.84 / 38.90|37.42 / 37.84|Tiny complete premium.|
|67626|2020|Switch Animal Crossing New Horizons|35.58 / 35.86|37.00 / 39.33|An ordinary copy can hold up.|

**Cross-checks.** A lists boxed Super Mario 64 at $30.99 in Japan (62191), $52.28 PAL (40190) and $130.95 default (3924). Its new default guide is $3,449.83 against $1,211.94 for Player’s Choice. Even these guides cannot establish a particular copy's seal or grading. In B every new field equals the complete field, and Stadium Events (A 12224) has a suspicious 000.00 complete field against A's $55,000. Exclude B's new field and suspect high values. Never convert bad data into a windfall. A hypothetical $550 purchase of boxed Cubivore followed by liquidation at B's guide loses $49.06 before costs. This models failed speculation. The observations cannot prove that trade occurred or establish persistent low demand from price alone.

## Decisions for the shop

| Decision | Rule and uncertainty |
|---|---|
| Adopt exact comparisons | Identify region, printing, seal, inserts, repair and provenance separately. Ask what a buyer actually wants. A replacement case cannot restore a seal. Keep dated asks separate from paid receipts. |
| Adopt cash discipline | Freeze accepted quotes and parts. Preserve historical basis when wholesale changes. Show cash and credit separately. A verified wholesale invoice series would help calibrate margins. |
| Adopt distinct demand and availability | Count compatible visits and paid units separately. In a [four-week test with equal shelf exposure](https://github.com/dock108dev/game-store-sim/issues/104#issuecomment-8207332937), common Curb Circuit sold 165 units including 76 substitutions. Small-press Glasswing sold 20. Curb led in all 12 fictional shops. Try one more racer before tying up cash in another puzzle copy. A revival or a known collector can reverse the decision. |
| Simplify competition and adoption | Give nearby stores limited stock, promotions and trade bids. Let launches seed later trades and reprints compete for ordinary buyers. Track local compatible hardware and substitutes. Revisit with dated regional stock and transaction panels. |
| Simplify authentication | Reward checking details and evidence. Allow unresolved risk and walking away. Defer formal grading services, national auctions and vendor rebate accounting until those decisions justify their complexity. |

The available material is strongest on package differences, bidding and dealer terms. Independent January 2003 distributor invoices, confirmed listing-to-payment times, documented speculative losses and serial-level unsold inventory remain gaps. A dealer ledger linking intake, markdowns, replacements and settlement could distinguish persistent low demand from rapid replenishment. Until then, keep that distinction explicit in calibration.
