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
	if route in ORIGINAL or route == "idle" or d.day == 7 or (d.day > 1 and route not in ["used", "cash_trades"]):
		check(store.refuse(), "pass")
		return
	check(store.inspect_trade(), "inspect")
	if d.cash < 800:
		check(store.refuse(), "insufficient funds")
	else:
		check(store.offer(800) and store.purchase_used(), "cash trade")


func checkout(id: String) -> void:
	if route not in ORIGINAL:
		var buyer: Dictionary = store.data.customers[id]
		check(store.scan(id), "scan " + id)
		if buyer.name == "Casey":
			check(store.scan(id), "scan second pad")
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
				check(line.price - line.cost == 800, "used cash spread")
				used += 1
		if receipt.name == "Casey":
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


func serve() -> void:
	var visitors = Visitors.new(store)
	var d: Dictionary = store.data
	# Let every admitted shopper browse. Cap simulated time to flag stuck queues.
	for tick in 1200:
		visitors.step(0.25)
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
	for day in range(1, 8):
		if route in ORIGINAL:
			prepare_original()
		else:
			prepare_candidate()
			if not reload_shop():
				return
		if failed or not check(store.open(), "open"):
			return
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
		"margin":margin, "rep":store.data.rep, "cash":store.data.cash, "day":store.data.day,
		"used_sold":used, "kept":store.data.get("kept", 0), "broken":store.data.get("broken", 0),
	}))


func extra_cases() -> void:
	# Issue #22's control has two productive days. Also run a shop with
	# zero service the entire week to exercise actual insolvency and recovery.
	route = "idle"
	run_seed = 7
	week()
	check(store.data.phase == "bankrupt" and store.data.cash == 7500, "unpaid rent")
	check(store.retry_week(path) and reload_shop(), "retry insolvent week")
	check(store.data.day == 1 and store.data.cash == 7500 and store.data.seed == run_seed
		and store.data.items.size() == 6 and store.receive(), "retry starter stock")
	# Same earned hardware route and booth cost. Only the allocation and
	# number of extra display copies change on Tuesday.
	route = "hardware"
	for mode in ["control", "spare", "sold_out"]:
		booth = mode
		week()
		if failed:
			return


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["baseline", "candidate"]:
		push_error("Use simulate_weeks.py")
		quit(1)
		return
	var historical := args[0] == "baseline"
	var strategies := ORIGINAL.keys() if historical else ["hardware", "used", "small", "empty", "cash_trades"]
	for strategy in strategies:
		route = strategy
		# No randomized decisions on the original model.
		for number in ([0] if historical else range(1, 31)):
			run_seed = number
			week()
			if failed:
				quit(1)
				return
	if not historical:
		extra_cases()
	if failed:
		quit(1)
		return
	print("WEEKS PASSED")
	quit(0)
