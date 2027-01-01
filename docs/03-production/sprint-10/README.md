# Replay Junction · Sprint 10

**Design approved for implementation** · [Sprint tracker #166](https://github.com/dock108dev/game-store-sim/issues/166) · [All sprint issues](https://github.com/dock108dev/game-store-sim/milestone/9)

The shop should look like a small independent game store in January 2003. Start with scuffed wire, printed signs and a few well-chosen cases. Let the player work up to molded cobalt acrylic, brushed silver, orange trim and backlit cream lettering. Use recognizable physical fixtures and merchandise instead of permanent floating labels. Racing remains optional.

## Pricing and fixture choices · [#167](https://github.com/dock108dev/game-store-sim/issues/167)

![Wire cart at $55, Blueberry at $95 and Halo tower at $165](06-second-racks.png)

The approved direction calls for more variety and purchases that reflect the shop’s progress. Start testing with these prices. The new premium prices and upgrade credits are tuning targets. Keep the same eight spaces, used-game opportunities and expansion eligibility across all three.

| Second rack | Total | From previous model | Visual identity |
| --- | ---: | ---: | --- |
| Wire cart | $55 | $55 | Worn enamel, wire baskets and a clipped sign |
| Blueberry | $95 | $40 | Rounded translucent shell and orange feet |
| Halo tower | $165 | $70 | Lit shelf edges and a raised header |

Credit the value of the owned model once when upgrading. An original second rack counts as the $55 base. Preserve the existing fit, stock and slot addresses. The new study takes precedence over the premium-looking $55 illustration below.

A Day 2 shop with $127 can buy Fury Strike for $14 and have $113 left. Adding the wire cart leaves $58. Choosing Blueberry with Fury leaves $18. The tower alone is $38 out of reach. Show cash after purchase and how much is still needed for the Day 7 rent of $150 before future sales. A rent warning should leave the choice to the player.

## 01 · Furniture catalog

Show shape, size, capacity, restrictions, unlocks, price and cash after purchase. Keep specialty displays distinct from style choices.

![Four fixtures with a second rack selected and the cash balance after purchase](01-furniture-catalog.png)

## 02 · Store customization

Preview the selected model on the floor. Apply compatible finishes per fixture. Pair the placement outline with text and an icon, and allow rotation, undo and cancellation before purchase.

![Shop layout showing the empty second rack and a choice of four end panel finishes](02-store-designer.png)

## 03 · Supplier catalog

A separate Day 2 example starts with $127. The player pays $90 for the full bundle. Fury Strike and the spare pad arrive today, and the GX arrives on January 3. Show the next bill, reserved pickups and arrival dates in the catalog and at confirmation.

![Supplier preview showing two arrivals today and one tomorrow](03-supplier-catalog.png)

## 04 · Product packaging

Compare the game, console and accessory in the supplier preview with their physical packages. Look for the different game platforms, magazine, care kit and used copy. These are representative products from the 48-item catalog.

![Nine merchandise designs including a worn copy of Tidebound Atlas and the Zip Pocket handheld](04-product-packaging.png)

## 05 · Storefront from the mall

Keep the name readable from either direction. Start with a printed sign, then earn raised lettering and illuminated displays. Use promotional window pieces that never create saleable stock.

![The expanded shop seen from the mall with a GX console on the left and handhelds on the right](05-mall-storefront.png)

## 06 · Interior and expansion

The initial eight slots become sixteen with a second rack. The next unit adds two more racks for thirty-two standard slots. Specialty displays are separate upgrades. The glass counter and additional wall stock are proposals. Existing save, inventory, traffic and price rules remain the starting point.

| Opening shift | Used games and accessories | Expanded shop |
| --- | --- | --- |
| [![Starter shop](progression/01-Opening.png)](progression/01-Opening.png) | [![Second rack](progression/02-Second-Rack.png)](progression/02-Second-Rack.png) | [![Next unit](progression/03-Next-Unit.png)](progression/03-Next-Unit.png) |

## Earlier directions

The [original starter shop](early-studies/Day-One.png), [collector’s shop](early-studies/Collectors.png), [race night](early-studies/Race-Night.png) and [sign lockups](early-studies/Signs.png) show the alternatives behind this direction. The race concept contributed its colors and rounded fixtures. The general shop carries many genres.

## Using these studies

The illustrations are static design references. The tracker and linked issues define implementation and verification. Small shelf graphics, lettering, queue spacing, screen content and stock counts are illustrative. The catalog and placement examples are independent of the supplier example. Check the actual [product catalog](../../../encounter/first_person/catalog.gd), [base games](../../../encounter/week_content.gd), [display rules](../../../encounter/first_person/floor_plan.gd) and [shop economy](../../../encounter/first_person/store.gd) before implementation. Review controls on a phone as well as desktop, and verify that existing shops and paid inventory survive any approved redesign.
