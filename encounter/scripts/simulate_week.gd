extends SceneTree
## Run via simulate_weeks.py. This driver is copied into disposable model projects.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")

# Historical observations from #22. These hold only for 42e1aaa2.
# Sold, wanted, reputation, cash after rent in cents.
const ORIGINAL = {
	"fill": [35, 35, 77, 56100],
	"rack": [35, 35, 77, 50600],
	"skip": [7, 28, 16, 6000],
}

var store
var route: String
var run_seed: int
var path: String
var failed := false
var booth := ""
var gear := []


func check(ok: bool, action: String) -> bool:
	if not ok:
		failed = true
		push_error("%s seed=%d day=%d %s %s" % [
			route, run_seed, store.data.day, action, store.error,
		])
	return ok


func reload_shop() -> bool:
	var restored = Store.new()
	if not check(store.save_to(path), "save") or not check(restored.load_from(path), restored.error):
		return false
	var expected: Dictionary = store.data.duplicate()
	check(is_equal_approx(expected.clock, restored.data.clock), "clock")
	expected.clock = restored.data.clock
	check(expected == restored.data, "contents changed across reload")
	store = restored
	return not failed


func display(id: String, slot := -1) -> bool:
	var item: Dictionary = store.data.items[id]
	var cents: int = store.resale(item.product, item.condition)
	return check(store.pick(id) and store.price(cents), "price " + id) and check(
		store.stock() if slot < 0 else store.stock(slot), "display " + id)


func prepare_original() -> void:
	if store.data.day == 1:
		check(store.receive(), "unpack")
	if store.data.day == 2 and route == "rack":
		check(store.upgrade("rack") and store.data.spent == 5500, "rack spend")
	if store.data.day > 2 and route == "skip":
		return
	for product in store.demand():
		var copy_id := ""
		for id in store.data.items:
			var item: Dictionary = store.data.items[id]
			if item.location == "backroom" and item.product == product:
				copy_id = id
				break
		if copy_id == "":
			copy_id = str(store.data.next_id)
			if not check(store.order(product, 1) and store.receive(), "restock " + product):
				return
		if not display(copy_id):
			return


func has_product(product: String) -> bool:
	return store.data.items.values().any(func(i): return i.product == product)


func prepare_candidate() -> void:
	var d: Dictionary = store.data
	if route == "idle":
		if d.day == 1:
			check(store.receive(), "unpack")
		return
	if d.day == 1:
		check(store.pin("Blair"), "pin Blair")
	elif d.day == 2:
		check(d.cash == 12700 and d.rep == 4, "Wednesday result")
		var before: Dictionary = d.duplicate(true)
		check(not store.invest("both") and before == store.data, "reject $137 cart")
		d = store.data
		match route:
			"hardware":
				check(store.invest(route) and store.data.cash == 3700, "Thursday hardware order")
			"used":
				check(store.invest(route) and store.data.cash == 5800, "Thursday used order")
			_:
				check(store.order("fury", 1) and store.data.cash == 11300, "Thursday small order")
	elif route == "empty":
		for id in d.items:
			if d.items[id].location == "shelf":
				check(store.pick(id) and store.pick(""), "empty shelf")
		return
	else:
		if d.day == 3 and not d.hold:
			check(store.pin("Dee"), "pin Dee")
		# Buy the announced launch, then reorder missing titles while there
		# is still a day for delivery. Never read the hidden roster.
		for product in ["signal", "rally", "street", "orbit", "tide", "curb", "fury"]:
			var title: Dictionary = store.catalog[product]
			if title.release > d.day or has_product(product):
				continue
			if (title.release < d.day and d.day == 7) or d.cash < title.cost:
				continue
			check(store.order(product, 1), "reorder " + product)
	if booth and d.day == 6:
		check(store.order("gx", 1) and store.order("curb", 2), "plan demo")
	if d.items.values().any(func(i): return i.location == "box" and i.available_day <= d.day):
		check(store.receive(), "receive")
	if booth and d.day == 7:
		check(store.upgrade("demo"), "buy booth with earnings")
		if booth != "control":
			check(store.assign_demo(), "assign booth gear")
			gear = d.demo.duplicate()
	var spare := false
	# Set out one copy per game on Wednesday, then put out each arrival at
	# guide. Preserve the second bay for used games, with no fabricated stock.
	var used_slot := 8
	for id in d.items:
		var item: Dictionary = d.items[id]
		if item.location != "backroom" or item.available_day > d.day:
			continue
		if d.day == 1 and int(id) > 3:
			continue
		if booth and d.day == 7:
			if item.product == "gx":
				continue # Leave the unassigned control's hardware in storage.
			if item.product == "curb" and booth == "sold_out":
				if spare:
					continue
				spare = true
		if item.kind == "used" and route == "used":
			while d.items.values().any(func(other): return other.slot == used_slot):
				used_slot += 1
			if used_slot < 16:
				display(id, used_slot)
		elif store.free_slot() >= 0:
			display(id)


func trade() -> void:
	var d: Dictionary = store.data
	if route in ORIGINAL or route == "idle" or d.day >= 7 or (d.day > 1 and route not in ["used", "cash_trades"]):
		check(store.refuse(), "pass")
		return
	check(store.inspect_trade(), "inspect")
	var bid: int = d.seller.floor
	if not bid or d.cash < bid + d.seller.parts:
		check(store.refuse(), "insufficient funds")
	else:
		check(store.offer(bid) and store.purchase_used(), "cash trade")


func checkout(id: String) -> void:
	if route not in ORIGINAL:
		var buyer: Dictionary = store.data.customers[id]
		for key in buyer.basket:
			check(store.scan(id), "scan " + key)
	check(store.sale(id), "charge " + id)
	check(not store.sale(id), "block repeated charge")
	if route == "hardware" and store.data.day in [2,3] and not store.data.hold:
		check(store.pin(store.request_name()), "pin next pickup")


func verify_receipts() -> int:
	var d: Dictionary = store.data
	var revenue := 0
	var costs := 0
	var used := 0
	var units := {}
	for receipt in d.receipts:
		revenue += receipt.total
		costs += receipt.cost
		for line in receipt.lines:
			check(line.id not in units and line.id not in d.items, "duplicate unit")
			units[line.id] = true
			if line.condition != "new":
				check(line.price == store.resale(line.product, line.condition) and line.cost == store.trade_value(line.product, line.condition, 0), "used cash spread")
				used += 1
		if receipt.name == "Casey" and d.day == 3:
			check(receipt.total == 12800 and receipt.cost == 7600, "Casey bundle")
		if receipt.name == "Blair" and d.day == 2:
			check(receipt.total == 1600 and receipt.cost == 800 and receipt.lines[0].seller == "Sam"
				and receipt.lines[0].id == "7", "Sam to Blair")
	check(revenue == d.revenue and revenue - costs == d.margin, "receipts")
	if d.day == 2 and route != "idle":
		check(d.receipts.any(func(r): return r.name == "Blair"), "Blair served")
	if d.day == 3 and route == "hardware":
		check(d.receipts.any(func(r): return r.name == "Casey"), "Casey served")
	return used


func serve(late_copy := "") -> void:
	var visitors = Visitors.new(store)
	var d: Dictionary = store.data
	# Let every admitted shopper browse. Cap simulated time to flag stuck queues.
	for tick in 1200:
		visitors.step(0.25)
		if late_copy and d.customers.values().any(func(c): return c.name == "Nell" and c.state == "arriving"):
			display(late_copy)
			late_copy = ""
		if d.seller.status == "ready":
			trade()
		if not d.queue.is_empty():
			var id: String = d.queue.front()
			if d.customers[id].settled:
				checkout(id)
		if failed:
			return
		if d.customers.values().all(func(c): return c.state == "gone"):
			check(store.close(), "close")
			visitors.step(5.0)
			check(store.finalize(), "finalize")
			return
	check(false, "shop did not drain")


func week() -> void:
	store = Store.new()
	if route not in ORIGINAL:
		store.data.seed = run_seed
	var label := route if not booth else "demo_" + booth
	path = ProjectSettings.globalize_path("res://%s-%d.json" % [label, run_seed])
	if route not in ORIGINAL and not reload_shop():
		return
	var wanted := 0
	var missed := 0
	var spent := 0
	var revenue := 0
	var margin := 0
	var used := 0
	var unit_count := 0
	var repeats := 0
	for day in range(1, 8):
		if route in ORIGINAL:
			prepare_original()
		else:
			prepare_candidate()
			if not reload_shop():
				return
		if route not in ORIGINAL and day in [6, 7]:
			check(("Nell" in store.forecast()) == (route == "used"), "Blair referral forecast")
		if failed or not check(store.open(), "open"):
			return
		if route not in ORIGINAL and day == 7:
			var referred = store.data.customers.values().filter(func(c): return c.name == "Nell")
			check(referred.size() == int(route == "used"), "one referral only on advertised rack")
		var available: int = store.data.items.values().filter(func(i): return i.location == "shelf").size()
		serve()
		if failed or not reload_shop():
			return
		var d: Dictionary = store.data
		wanted += d.customers.size()
		missed += d.missed
		spent += d.spent
		revenue += d.revenue
		margin += d.margin
		var rent := 15000 if day == 7 else 0
		var unpaid: bool = d.phase == "bankrupt"
		check(d.rent == rent and d.cash == 7500 + revenue - spent - (0 if unpaid else rent), "unbalanced till")
		if route not in ORIGINAL:
			used += verify_receipts()
			for receipt in d.receipts:
				unit_count += receipt.lines.size()
			check(d.total_sold == unit_count, "unit turnover")
			check(d.regulars >= repeats, "repeat visits")
			repeats = d.regulars
			if day == 7 and route == "used":
				check(d.history.get("Nell") in ["sold", "unavailable"], "Nell browsed at guide")
		check(d.sold + d.missed == d.customers.size(), "unserved visitors")
		var closing_cash: int = d.cash
		check(not store.finalize() and store.data.cash == closing_cash, "second finalization")
		var row := {
			"day":day, "strategy":label, "seed":run_seed, "available":available,
			"wanted":d.customers.size(), "sold":d.sold, "missed":d.missed,
			"revenue":d.revenue, "margin":d.margin, "spent":d.spent,
			"rent":d.rent, "rep":d.rep, "cash":d.cash,
		}
		if route not in ORIGINAL:
			row["receipts"] = d.receipts
			row["held"] = d.hold.duplicate()
			row["units"] = d.items.keys().map(func(id):
				var unit = d.items[id]
				return [id, unit.product, unit.location, unit.cost, unit.available_day])
			row["arrivals"] = d.customers.values().map(func(c): return [c.name, c.product, c.decision])
			row["used_sold"] = used
		if booth and day == 7:
			check(d.demo.is_empty(), "release demo")
			for id in gear:
				check(d.items[id].location == "backroom", "gear restored")
			check(d.trials == int(booth != "control") and d.conversions == int(booth == "spare")
				and d.stockouts == int(booth == "sold_out"), "demo attribution")
			print("BOOTH ", JSON.stringify({"mode":booth, "seed":run_seed, "gear":gear,
				"cash":d.cash, "rep":d.rep, "trials":d.trials, "conversions":d.conversions,
				"stockouts":d.stockouts, "demo_margin":d.demo_margin, "margin":d.margin}))
		if unpaid:
			check(day == 7 and d.cash < rent, "unexpected bankruptcy")
			row.next_day = null
			print("DAY ", JSON.stringify(row))
			break
		if failed or not check(store.advance(), "advance") or not reload_shop():
			return
		row.next_day = store.data.day
		check(row.next_day == day + 1 and store.data.phase == "prep"
			and store.data.queue.is_empty() and store.data.customers.is_empty()
			and store.data.cash == row.cash and store.data.rent == 0, "next prep")
		print("DAY ", JSON.stringify(row))
	var result := [wanted - missed, wanted, store.data.rep, store.data.cash]
	if route in ORIGINAL:
		check(result == ORIGINAL[route], "historical mismatch " + str(result))
	print("WEEK ", JSON.stringify({
		"strategy":label, "seed":run_seed, "sold":wanted - missed,
		"wanted":wanted, "missed":missed, "spent":spent, "revenue":revenue,
		"margin":margin, "cost":revenue - margin, "rep":store.data.rep, "cash":store.data.cash, "day":store.data.day,
		"units":unit_count if route not in ORIGINAL else wanted - missed, "repeat_sales":repeats,
		"remaining":store.data.items.size(),
		"referral":store.data.get("history", {}).get("Nell", ""),
		"used_sold":used, "kept":store.data.get("kept", 0), "broken":store.data.get("broken", 0),
	}))

	if route == "used" and store.data.day == 8:
		var missed_nell: bool = store.data.history.get("Nell") == "unavailable"
		check(("Nell" in store.forecast()) == missed_nell, "forecast only a missed sale")
		if missed_nell:
			recover_referral()
	if route == "idle":
		check(store.data.phase == "bankrupt" and store.data.cash == 7500, "unpaid rent")
		check(store.retry_week(path) and reload_shop(), "retry insolvent week")
		check(store.data.day == 1 and store.data.cash == 7500 and store.data.seed == run_seed
			and store.data.items.size() == 6 and store.receive(), "retry starter stock")


func recover_referral() -> void:
	# Do not change the matched week. Use its day-eight checkpoint to try
	# the ordinary refill, then bring the new copy out when Nell arrives.
	var copy_id := str(store.data.next_id)
	check(store.order("tide", 1) and not store.pick(copy_id), "reorder for Thursday")
	check(store.open() and store.close() and store.finalize() and store.advance(), "advance to Thursday")
	if not reload_shop():
		return
	check("Nell" in store.forecast() and store.receive() and store.open(), "receive for Nell")
	serve(copy_id)
	if not reload_shop():
		return
	var sales: Array = store.data.receipts.filter(func(r): return r.name == "Nell")
	check(sales.size() == 1 and sales[0].lines[0].id == copy_id
		and sales[0].total == 2600 and sales[0].cost == 1200, "one referral sale after reorder")
	print("RETURN ", JSON.stringify({"seed":run_seed, "day":store.data.day, "receipts":sales}))


func extra_cases() -> void:
	run_seed = 7
	# Same earned hardware route and booth cost. Only the allocation and
	# number of extra display copies change on Tuesday.
	route = "hardware"
	for mode in ["control", "spare", "sold_out"]:
		booth = mode
		week()
		if failed:
			return


func restock() -> void:
	# Only use today's supplier list, cash and inventory. Keep a slot for
	# launch stock and stop ordering next-day refills three days before rent.
	var d: Dictionary = store.data
	for id in store.catalog:
		var product: Dictionary = store.catalog[id]
		if product.active and product.type == "Game" and product.release == d.day and d.cash >= product.cost:
			check(store.order(id, 1), "launch " + id)
	if d.day < 12:
		var reserve := 1600 if d.day < 10 else 0
		for id in ["tide", "curb", "fury", "rally", "signal", "street", "orbit"]:
			if d.items.size() < 7 and not has_product(id) and d.cash >= reserve + store.catalog[id].cost:
				check(store.order(id, 1), "refill " + id)
	if d.items.values().any(func(i): return i.location == "box"):
		check(store.receive(), "receive")
	for id in d.items:
		if d.items[id].location == "backroom" and store.free_slot() >= 0:
			display(id)


func recovery() -> void:
	var start: Dictionary = store.data.duplicate(true)
	if not check(start.day == 8, "first rent paid"):
		return
	# First let the empty shop fail. Use the game's protected replay to
	# start serving again with exactly the same contents, cash and seed.
	for active in [false, true]:
		var first := 0
		var margin := 0
		for day in range(8, 15):
			if active:
				restock()
			if failed or not check(store.open(), "open second week"):
				return
			serve()
			if failed or not reload_shop():
				return
			var d: Dictionary = store.data
			verify_receipts()
			if not first and d.sold:
				first = day
			margin += d.margin
			var unpaid: bool = d.phase == "bankrupt"
			check(d.rent == (15000 if day == 14 else 0) and not store.finalize(), "second rent once")
			check(d.cash == d.opening_cash + d.revenue - d.spent - (0 if unpaid else d.rent), "balance")
			print("RECOVERY ", JSON.stringify({"seed":run_seed, "day":day, "active":active,
				"cash":d.cash, "margin":d.margin, "sales":d.sold, "spent":d.spent, "rent":d.rent,
				"receipts":d.receipts}))
			if unpaid:
				break
			if not check(store.advance(), "advance") or not reload_shop():
				return
		var end: Dictionary = store.data
		print("SECOND ", JSON.stringify({"seed":run_seed, "active":active, "start":start.cash, "first":first,
			"day":end.day, "cash":end.cash, "margin":margin, "rep":end.rep}))
		if not active:
			check(not first and end.phase == "bankrupt" and end.cash == start.cash, "no passive income")
		if end.phase == "bankrupt":
			check(store.retry_week(path) and reload_shop() and store.data == start, "restore day eight")
		else:
			check(end.day == 15 and end.phase == "prep" and end.rent == 0, "reopen after rent")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["baseline", "candidate", "recovery"]:
		push_error("Use simulate_weeks.py")
		quit(1)
		return
	var historical := args[0] == "baseline"
	var strategies := ORIGINAL.keys() if historical else ["hardware", "used", "small", "empty", "cash_trades", "idle"]
	if args[0] == "recovery":
		strategies = ["empty"]
	for strategy in strategies:
		route = strategy
		# No randomized decisions on the original model.
		for number in ([0] if historical else range(1, 31)):
			run_seed = number
			week()
			if not failed and args[0] == "recovery":
				recovery()
			if failed:
				quit(1)
				return
	if args[0] == "candidate":
		extra_cases()
	if failed:
		quit(1)
		return
	print("WEEKS PASSED")
	quit(0)
