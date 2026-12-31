extends "res://scripts/simulate_week.gd"
## Month continuation of the public first-week policies. No cash, buyer or stock grants.
## godot --headless --path encounter --script res://first_person/test_month.gd

func replenish(product: String, target := 1):
	var d: Dictionary = store.data
	var title: Dictionary = store.catalog[product]
	var have: int = d.items.values().filter(func(i): return i.product == product).size()
	var reserve := 15000 if d.day % 7 == 0 else 8000 if d.day % 7 == 6 else 0
	if d.day >= title.release and not store.supply_status(product) and target > have and d.cash >= reserve + title.cost * (target - have):
		check(store.order(product, target - have), "order "+product)


func later_prep():
	var d: Dictionary = store.data
	var hardware := route == "hardware"
	if hardware and not "rack" in d.upgrades and d.cash >= 16000:
		check(store.upgrade("rack"), "more room")
	if hardware and d.day == 16 and d.rep >= 30:
		check(store.hire_clerk(), "one paid shift")
	if hardware and d.day in [9,14]:
		var key := "zip" if d.day == 9 else "arc"
		if d.cash >= store.catalog[key].cost + (15000 if d.day == 14 else 0):
			check(store.pin(store.request_name()) and store.order(key,1), "launch hold")
			check(not store.order(key,1) and d.hold.unit and not store.pick(d.hold.unit), "unique transit")
	if hardware and d.day % 7 == 4:
		replenish("gx")
		replenish("pad")
	if hardware and d.day == 11:
		replenish("worm", 2)
		replenish("stand")
	if hardware and d.day == 13:
		replenish("light")
	if hardware and d.day == 15:
		replenish("arc")
		replenish("apad")
	if d.day >= 21 and not d.hold and store.request_name():
		check(store.pin(store.request_name()), "regular pickup")
		var product: String = d.hold.product
		if store.catalog[product].release <= d.day:
			replenish(product)
	for id in store.catalog:
		var title: Dictionary = store.catalog[id]
		if title.release == d.day and title.type == "Game":
			replenish(id)
	for id in ["rally", "orbit", "curb", "tide", "signal", "fury", "street", "glass", "kite"]:
		if d.items.size() < store.capacity() - 2:
			replenish(id)
	if d.items.values().any(func(i): return i.location == "box"):
		check(store.receive(), "unpack")
	# Reset the display to put the bulky boxes and promises first.
	for id in d.items:
		if d.items[id].location == "shelf":
			check(store.pick(id) and store.pick(""), "bring back")
	var ids: Array = d.items.keys()
	ids.reverse()
	for group in ["held", "console", "used", "other"]:
		for id in ids:
			var i: Dictionary = d.items[id]
			if i.location != "backroom" or i.available_day > d.day:
				continue
			if group == "held" and id != d.hold.get("unit"): continue
			if group == "console" and store.catalog[i.product].type != "Console": continue
			if group == "used" and i.kind != "used": continue
			if range(store.capacity()).any(func(slot): return store.fits(slot,store.catalog[i.product].width)):
				display(id)


func trade() -> void:
	var d: Dictionary = store.data
	if d.day <= 7:
		super()
		return
	var seller: Dictionary = d.seller
	if route=="used" and seller.floor > 0 and d.cash >= seller.floor + seller.parts + (15000 if d.day % 7 == 0 else 0) and (seller.product == "curb" or not has_product(seller.product)):
		check(store.inspect_trade() and store.offer(seller.floor) and store.purchase_used(), "trade")
	else:
		check(store.refuse(), "decline")


func checkout(id: String) -> void:
	super(id)
	if store.data.day == 26 and not store.data.hold and store.request_name() == "Leon":
		check(store.pin("Leon"), "late pickup")
	if store.data.day == 27 and not store.data.hold and store.request_name() == "Nico":
		check(store.pin("Nico"), "Tuesday pickup")
	if store.data.day == 28 and not store.data.hold and store.request_name() == "Pip":
		check(store.pin("Pip"), "Wednesday pickup")


func month():
	store = Store.new()
	store.data.seed = run_seed
	path = "user://month-%s-%d-%d.json" % [route,OS.get_process_id(),Time.get_ticks_usec()]
	for day in range(1,30):
		if not reload_shop(): return
		if day <= 7: prepare_candidate()
		else: later_prep()
		if not reload_shop() or not check(store.open(), "open"): return
		serve()
		if failed or not reload_shop(): return
		var d: Dictionary = store.data
		if not check(d.phase=="report" and not store.finalize(), "paid once"): return
		check(d.cash == d.opening_cash + d.revenue - d.spent - d.rent, "cash")
		check(d.rent == (15000 if day % 7 == 0 else 0), "rent due")
		if day % 7 == 0:
			var w: Dictionary = d.books.back()
			check(w.last == day and w.first == day - 6 and w.closing == d.cash, "weekly ledger")
			print(route, " ", JSON.stringify(w), " profit ", store.Campaign.profit(w))
			if day == 7:
				check(w.promises >= 2 and w.returning.size() >= 1, "opening goals")
			if day == 14:
				check(w.used >= 3 if route == "used" else w.bundles >= 3, "specialty")
			if day == 21 and route == "hardware":
				check(w.wages == 1200, "paid clerk")
			if day == 28:
				check(w.promises >= 3 and w.returning.size() >= 3 and store.Campaign.profit(w) > 0, "lease review")
				check(d.hold.get("name") == "Pip" and d.hold.unit != "", "carry day 29 pickup")
		if day == 29:
			print(route," day 29 ", JSON.stringify(d.receipts))
			check(d.receipts.any(func(r): return r.name == "Pip" and r.total == 1400) and d.books.size() == 4, "fresh receipt and bounded history")
		if not check(store.advance(), "next day"): return


func _initialize():
	run_seed = 7
	for policy in ["hardware","used"]:
		route = policy
		month()
	print("Month ", "FAIL" if failed else "PASS")
	quit(int(failed))
