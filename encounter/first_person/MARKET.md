# The Living Market · economic contract

The reference shop is Sprint 3 e169bd8a (tree 3a400e4c). The separate pricing experiment reported in #119 sampled one title on 4,096 visits and 32 weeks. No matching prototype branch was present at kickoff. Its 4.6% per-visit and roughly 1% weekly gross lifts are hypotheses only. Neither measures operating profit. The active project uses no remote data or real brands.

## Decision record

* From [retail research](../../docs/sprint4-retail.md), preserve price type, date and copy facts. A loose price guide, unsold listing, completed sale and current cash offer answer different questions. Scarcity constrains supply. It confers no willingness to pay. Ordinary repeat demand can finance slow discoveries. Never infer a sale probability from a single exceptional result.
* From [learning research](../../docs/sprint4-learning.md), keep the sticker and a spoken reason in the world. Offer free optional research and receipt arithmetic after the first task. Never reveal hidden budgets, minimums, arrival rolls or odds. Preserve actual counteroffers and agreed pickups. A new player can ignore the cabinet and books.
* Keep one small seeded mall. No national quote engine, real-time timer, second inventory or per-frame market update. Preserve January appointments as explicit commitments and learning opportunities. Test long aging separately from authored calendar content.

## Ownership and replacement

| Fact | Authority and lifetime | Reader and validation |
| --- | --- | --- |
| Product, hardware fit, initial list price, release and base cost | Catalog keyed by product, immutable for a content revision | Supplier and sticker suggestions. Store checks release, size and fit. |
| Audience, repeat appeal, platform, substitutes and production | Market profile by catalog key, stable between shops | Selection and visits. No single rarity price score. |
| Local supply, interest and rival offers | Store market state and seed. Rival stocks and momentum move at trading boundaries. The desk derives a dated public quote. | Market validates bounded counts. Stockouts remove alternatives. Demand responds to launches, competing supply, sell-through, restocks and community play. |
| Current wholesale and replacement | Market owns the dated wholesale quote and temporary stockouts. A positive quote alone does not mean a distributor can fill an order. | Supplier and Store share the next order date. Historical costs, including retired express fees, stay with the paid unit. |
| Edition, printing, revision, region, seal, inserts and evidence | The selected physical variant is copied to a decimal Store unit ID at acquisition. Missing historical detail stays unknown. | Provenance validates serial range and uniqueness. Opening or repair cannot restore factory wrap. |
| Owner and story | Store items alone represent possession. Personal display is a protected location. Persistent archive records numbered or historic identity and offsite history. | Archive grants no stock, sale or money. A later buyback reuses the original ID with a new basis and reduces net units away. |
| Seller and basis | Store freezes inspected offer, actual counter and accepted bid before payment. Acquisition records cash or actual issued credit plus paid parts once. Later repair adds paid cost once. | Settlement requires accepted state, funds and space. Never revalue an existing purchase or quote at a new rate. |
| Shopper | Opening creates dated visits with private limits and goals. Eligible copies must fit platform, condition, commitments and budget. A complete earlier copy can beat a cheaper reissue. Price-sensitive shoppers may substitute, defer or leave for a competitor. | Store checks the same ID from shelf through basket, cancellation, scan and sale. Reserved items take precedence. |
| Sticker and comparable | Owner edits a held unit. Its paid receipt freezes actual price and cost. A completed sale is evidence for its own condition and date only. | Desk separates asks from sales. Browsing, parking, pause, load and repricing draw no visitors or offers. |
| Tender, obligations and profit | Store commits once on charge. Service spends a buyer's credit in receipt order and retains line-level cash and credit rights for seven following shifts. Exchanges carry tender. Holds reserve inventory, never income. Campaign books record paid closes, wages, rent and ticket income. | Validate exact allocations and aggregate redemption, cash, outstanding credit and cost. Reverse refunds before recognizing subsequent sales. No unrealized income. |

## Clock, storage and rollback

The saved seed and integer shop day drive dated events. Consume supply at the actual choice, record sales at settlement and reverse returns once. Advance momentum once on advancing a paid or ordinary close. A failed close cannot tick the market. Keep only per-product state, the active visit set (24), 128 physical units, four summary weeks and short dated evidence. Preserve the origin of exceptional pieces separately from their recent owners. Keep the existing 512 KiB save limit. Work scales with the catalog and live units at command boundaries. Measure rendered performance against #35 separately.

Read legacy v1 through the existing migration and extend coherent older v2 records before strict validation. Never invent a serial, manual, acquisition date or return right for an old business. A legacy commercial cabinet stays commercial. Reject partial or contradictory records before publishing them. See [save recovery](SAVES.md). Before upgrade retain the complete original primary, backup and week group separately. Roll back with the matching old binary and that unchanged group. Restoring a week replaces the entire business including market and ownership. Never combine snapshots. Existing read/write failure interlocks remain authoritative.

## Three counter decisions in cents

1. Pay 1200 plus 200 case, sell at 2000. Basis 1400, gross 600, margin 600/2000 = 30%, markup 600/1400 ≈ 42.9%. With no other costs 15000 rent needs 25 such sales.
2. An incomplete copy at 840 plus 200 case clears at 900. Gross is −140 even though the sticker exceeded the bid. A credit trade would issue 1008, consuming 1208 of basis.
3. At basis 1400 take 2000 now or wait for 3000 or 1600. An illustrative 40% chance yields 760 expected gross, only 160 above immediate sale. A lost refill worth 200 reverses the preference. This teaching assumption never enters shopper logic.

Independent QA compares fixed, discount and selective policies on matched unused worlds. Check disappearing liquidity, sunk cost, hoarding, insolvency, replay and repeated settlement, including failures. The proposed advantage and voluntary continuation remain empirical questions.
