extends SceneTree
## Run with --headless --path encounter --script res://first_person/test_market.gd
const Market = preload("res://first_person/market.gd")
const Store = preload("res://first_person/store.gd")
var failed := false


func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)


func tomorrow(d: Dictionary) -> void:
	Market.advance(d)
	d.day += 1


func _initialize() -> void:
	var d := {"market":{}, "day":1, "seed":7}
	var start := Market.public_quote(d, "curb")
	check(start.wholesale == 800 and d.market.is_empty(), "Quotes do not mutate old saves")
	Market.sold(d, "curb")
	tomorrow(d)
	var ad := Market.public_quote(d, "curb")
	check(ad.rival == 1400 and ad.specialist == 1600, "Day two promotion")
	Market.sold(d, "curb")
	Market.refund(d, "curb", 1)
	check(d.market.curb.fulfilled == {"2":1}, "Return cancels only its original sale")
	tomorrow(d)
	var sold_out := Market.public_quote(d, "curb")
	check(sold_out.mainstream == 0 and sold_out.rival == 1600, "Another shop still has used stock")
	check(Market.takes_rival(d, "curb", 1600), "Used specialist takes the sale")
	check(not Market.takes_rival(d, "curb", 1600) and Market.public_quote(d, "curb").rival == 0, "No phantom stock")
	for i in 7:
		tomorrow(d)
	check(d.market.curb.fulfilled.is_empty(), "Fulfillment expires after the return window")
	distributor()
	club_and_rivals()
	rollout()
	print("Market ", "FAIL" if failed else "PASS")
	quit(int(failed))


func distributor():
	var d := {"market":{}, "day":1, "seed":7}
	var delays := {}
	for product in Market.PROFILE:
		var title: Dictionary = Market.products[product]
		var delayed := 0
		for day in range(1, 211):
			d.day = day
			var reopen := Market.restock_day(d,product)
			if day <= 29 or day < title.release + 7:
				check(not reopen, "Preserve January and launch supply")
			if not reopen:
				continue
			delayed += 1
			check(reopen > day and reopen <= day + 4, "Bounded restock")
			d.day = reopen
			check(not Market.restock_day(d,product) and Market.public_quote(d,product).wholesale > 0,
				"Distributor accepts orders on the posted day")
		delays[product] = delayed
	check(delays.signal > delays.curb and delays.curb > 0, "Small press runs sell out longer")
	check(not d.market and not Market.restock_day(d,"pad"), "Checking supply has no side effects")


func club_and_rivals() -> void:
	var d := {"market":{}, "day":28, "seed":12001}
	check(Market.featured(d).is_empty(), "No January tip")
	var seen := {}
	for week in Market.PROFILE.size():
		d.day = 29 + 7 * week
		var pick := Market.featured(d)
		check(pick not in seen and pick in Market.PROFILE, "One turn for each game")
		seen[pick] = true
		d.day += 6
		var q := Market.public_quote(d, pick)
		check(q.featured and q.bulletin and not d.market, "Printed pick remains visible until close")
	d.day = 29
	check(Market.competing_price(d, "Belle", "curb") == 2000, "Gift buyer checks new stock")
	check(Market.competing_price(d, "Lena", "curb") == 1600, "Price shopper checks used stock")
	check(not Market.competing_price(d, "Hal", "curb"), "A used offer cannot promise an original manual")
	d.day = 220
	check(Market.public_quote(d, "curb").mainstream == 1600 and not Market.competing_price(d, "Max", "curb"),
		"Permanent markdown differs from weekend clearance")
	d.day = 32
	for product in Market.PROFILE:
		var q := Market.public_quote(d, product)
		if q.cause == "Weekend clearance":
			check(Market.competing_price(d, "Mari", product) == q.mainstream and q.mainstream > 0,
				"Weekend circular can pull fans across the mall")
			return
	check(false, "Expected a weekend clearance")


func rollout() -> void:
	for product in Market.products:
		if Market.products[product].type != "Game":
			continue
		check(Market.PROFILE.has(product), "Every game has an audience")
		var alt := Market.substitute(product)
		check(not alt or Market.products[alt].platform == Market.products[product].platform, "Compatible substitute")
	check(Market.allowed_basis("curb", 0, 1200) and not Market.allowed_basis("curb", 0, 720), "Legacy express at fixed cost")
	check(Market.allowed_basis("gx", 2, 6800) and not Market.allowed_basis("gx", 1, 6800), "Console allocation window")
	check(not Market.allowed_basis("turbo", 19, 1300) and not Market.allowed_basis("turbo", 20, 1700), "No early or launch rush")
	check(not Market.allowed_basis("curb", 120, 560) and Market.allowed_basis("curb", 121, 560), "First day of reprint")
	check(not Market.allowed_basis("curb", 121, 800) and Market.allowed_basis("curb", 210, 960), "Reprint overrides earlier supply rates")
	check(Market.allowed_basis("curb", 211, 640) and not Market.allowed_basis("curb", 211, 560), "Reprint ends")
	check(Market.allowed_basis("curb", 1445, 640) and not Market.allowed_basis("curb", 1446, 640), "Last day before discontinuation")
	check(Market.allowed_basis("curb", 40, 1120), "Rush surcharge on a historical 90% order")
	check(not Market.allowed_basis("curb", 40, 1121) and not Market.allowed_basis("curb", 1, 720), "Reject impossible costs")
	var d := {"market":{}, "day":1, "seed":7}
	check(Market.public_quote(d, "turbo").wholesale == 0, "Announcement is not supply")
	while d.day < 36:
		tomorrow(d)
	# Supply depends on the shop seed even when a wholesale quote exists.
	var unavailable = Store.new()
	unavailable.data.seed = 1
	unavailable.data.day = d.day
	var before = unavailable.data.duplicate(true)
	check(Market.restock_day(unavailable.data,"curb")==37 and not unavailable.order("curb",1)
		and unavailable.data==before,"A sold-out day 36 order leaves the shop untouched")
	var shop = Store.new()
	shop.data.seed = d.seed
	shop.data.day = d.day
	shop.data.market = d.market.duplicate(true)
	if not shop.order("curb", 1):
		check(false,"Expected day 36 supply for the simulated world")
		return
	check(not shop._parse(JSON.stringify(shop.data)).is_empty(), "Restore a real day 36 order")
	shop.data.items["7"].cost = 560
	check(shop._parse(JSON.stringify(shop.data)).is_empty(), "Reject a day 36 order at the future reprint cost")
	d.market.curb.used = 1 # Constant competitor supply for this matched probe.
	var unchanged := d.duplicate(true)
	var visitors := Market.visits(d)
	check(visitors == Market.visits(d) and d == unchanged, "No redraw or stock change on inquiry")
	var ad := Market.public_quote(d, "curb")
	for i in 9:
		Market.sold(d, "curb")
	check(Market.public_quote(d, "curb").signal == "quiet" and ad.signal == "wanted", "Racer saturation")
	for i in 9:
		Market.refund(d, "curb", d.day)
	check(ad == Market.public_quote(d, "curb"), "Return restores demand")
	var raced := d.duplicate(true)
	raced.event_done = true
	tomorrow(raced)
	tomorrow(d)
	check(raced.market.curb.club == 7 and d.market.curb.club == 0, "Player event creates interest")
	var samples := {}
	for seed_value in range(1, 21):
		var district := {"day":29, "seed":seed_value, "market":{}}
		for shift in 28:
			for visit in Market.visits(district):
				check(visit.appearance < 6, "Sam has a reserved appearance")
				samples[visit.product] = samples.get(visit.product, 0) + 1
			tomorrow(district)
	print("Matched weeks ", samples)
	check(samples.get("skate", 0) > samples.get("signal", 0), "Different interest at the same $30 guide")
	check(samples.get("curb", 0) > samples.get("glass", 0), "A common racer draws more visits than a rare puzzle")
	while d.day < 5475:
		tomorrow(d)
		if d.day == 121:
			check_reopen(d)
			check(Market.printing("curb", 120) == 1 and Market.printing("curb", 121) == 2, "New printing only")
			check(Market.public_quote(d, "curb").wholesale == 560, "Reprint cuts replacement cost")
		if d.day in [365, 1825, 3650, 5475]:
			print("Day ", d.day)
			for product in ["curb", "glass", "vector", "camp"]:
				var quote := Market.public_quote(d, product)
				print(product, " ", quote)
				if d.day >= 1825:
					check(quote.wholesale == 0, "New print withdrawn")
					if product == "camp":
						check(quote.signal == "quiet", "No automatic appreciation")
			if d.day == 1825:
				check(Market.public_quote(d, "glass").signal == "wanted", "Puzzle revival")
			if d.day == 3650:
				check(Market.public_quote(d, "vector").signal == "wanted", "Tactics revival")
	check(d.market.size() == Market.PROFILE.size() and JSON.stringify(d.market).length() < 4096, "Bounded district")


func check_reopen(d: Dictionary) -> void:
	var old = Store.new()
	old.data.day = d.day
	old.data.seed = d.seed
	old.data.market = d.market.duplicate(true)
	var restored: Dictionary = old._parse(JSON.stringify(old.data))
	check(not restored.is_empty(), "Restore across the budget reprint")
	if restored.is_empty():
		return
	check(Market.public_quote(restored, "curb") == Market.public_quote(d, "curb"), "Same distributor quote")
	check(Market.visits(restored) == Market.visits(d), "Opening visits survive a reload")
	var bad := restored.duplicate(true)
	bad.market.curb.chain = 7
	check(old._parse(JSON.stringify(bad)).is_empty(), "Reject excess stock")
	bad = restored.duplicate(true)
	bad.market.curb.fulfilled[str(d.day + 1)] = 1
	check(old._parse(JSON.stringify(bad)).is_empty(), "Reject future demand")
