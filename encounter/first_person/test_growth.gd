extends SceneTree
## After January reserve the full lease, use dated wholesale and skip quiet lines.
## Scripted seed 7 path through 82 days of the first-person store.
## Review only. No grants, debug purchases or writes to the player's shop.
## godot --headless --path encounter --script res://first_person/test_growth.gd
## The printed directory holds snapshots and a daily ledger in integer cents.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
var store := Store.new()
var output: String
var failed := false
var firsts := {}
var expanded_on := 0


func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error("Day %d %s %s" % [store.data.day, label, store.error])
		failed = true
	return ok


func resume() -> bool:
	var path := output.path_join("shop.json")
	var restored := Store.new()
	if not check(store.save_to(path) and restored.load_from(path), "checkpoint"):
		return false
	var before := store.data.duplicate()
	check(is_equal_approx(before.clock, restored.data.clock), "clock")
	before.clock = restored.data.clock
	check(before == restored.data, "changed shop")
	store = restored
	return not failed


func prepare_first_week():
	var d := store.data
	if d.day == 1:
		check(store.pin("Blair"), "promise Blair")
	elif d.day == 2:
		check(d.cash == 12700 and d.rep == 4, "opening shift")
		check(store.invest("hardware") and d.cash == 3700, "Thursday cart")
	else:
		if d.day == 3 and not d.hold:
			check(store.pin("Dee"), "promise Dee")
		for p in ["signal", "rally", "street", "orbit", "tide", "curb", "fury"]:
			var title: Dictionary = store.catalog[p]
			if title.release > d.day or d.items.values().any(func(x): return x.product == p):
				continue
			if (title.release < d.day and d.day == 7) or d.cash < title.cost:
				continue
			check(store.order(p, 1), "order " + p)


func prepare_growth():
	var d := store.data
	if d.day % 7 == 4 and d.cash >= 8100:
		for part in ["gx", "pad"]:
			var reserve := int("demo" in d.upgrades) + int("booth" in d.upgrades) if part == "gx" else 0
			if d.items.values().filter(func(x): return x.product == part).size() <= reserve:
				check(store.order(part, 1), "Sunday console set")
	buy_upgrades()
	for p in store.catalog:
		var title: Dictionary = store.catalog[p]
		if not title.active or title.release > d.day or title.type != "Game":
			continue
		var stock: int = d.items.values().filter(func(x): return x.product == p and x.kind == "new").size()
		# Avoid buying duplicates of idle games or filling the floor with
		# back orders that will crowd out new launches.
		if title.release < d.day and p != "curb" and d.items.size() >= store.capacity() - 2:
			continue
		var target := 1
		if p == "curb":
			target = 4 if "expand" in d.upgrades else (3 if "demo" in d.upgrades else 2)
		var reserve := 18500 if d.day % 7 in [0,6] else 12500 if d.day % 7 == 5 else 0
		var quote := store.wholesale(p)
		if d.day > 28 and store.Market.public_quote(d,p).signal == "quiet":
			continue
		if quote and not store.supply_status(p) and stock < target and d.cash >= quote + reserve:
			check(store.order(p, 1), "order " + p)
	var consoles: int = d.items.values().filter(func(x): return x.product == "gx").size()
	if "demo" in d.upgrades and d.cash >= (store.rent_due(d)+6800 if d.day % 7 in [0,6] else 17500) and consoles < (2 if "expand" in d.upgrades else 1):
		check(store.order("gx", 1), "order GX")


func buy_upgrades():
	var d := store.data
	for id in ["rack", "demo", "expand", "booth", "remodel", "posters", "plants", "signs"]:
		if id in d.upgrades:
			continue
		var reserve := 24000 if d.day % 7 in [0, 6] else 16000
		if d.cash - store.upgrades[id].cost >= reserve and store.can_upgrade(id):
			check(store.upgrade(id), "buy " + id)
			if id == "expand": expanded_on = d.day


func stock_and_book():
	var d := store.data
	if d.items.values().any(func(x): return x.location == "box"):
		check(store.receive(), "unpack")
	if d.day > 7 and d.day % 7 == 5:
		# Make room in the top row for a two-slot set and its spare pad.
		for key in d.items:
			if d.items[key].slot in [0,1,2]:
				check(store.pick(key) and store.pick(""), "Clear shelf")
		for part in ["gx","pad"]:
			for key in d.items:
				if d.items[key].location=="backroom" and d.items[key].product==part:
					check(store.pick(key) and store.price(store.catalog[part].reference) and store.stock(), "Display set")
					break
	if d.day == 66 and "--booking" in OS.get_cmdline_user_args():
		check(store.save_to(output.path_join("before-booking.json")), "capture earned unassigned booths")
	if "demo" in d.upgrades and store.assign_demo():
		if d.day == 63:
			check(d.cash == 19470 and store.rent_due(d) == 18500, "thirty cents short of the qualifier")
		var options := store.event_options()
		options.reverse()
		for option in options:
			if option.id == "cup" and not firsts.has("league"):
				continue
			if not option.reason and d.cash >= option.cost + (store.rent_due(d) if d.day % 7 == 0 else 0):
				check(store.schedule_event(option.id), "book")
				break
	for id in d.items:
		var x = d.items[id]
		if x.location != "backroom" or x.available_day > d.day or store.free_slot() < 0:
			continue
		if x.product == "gx" and d.day > 7 and (d.day % 7 != 5 or not range(store.capacity()).any(func(n): return store.fits(n,2))):
			continue
		if d.day == 1 and int(id) > 3:
			continue
		var cents := store.resale(x.product, x.condition)
		check(store.pick(id) and store.price(cents) and store.stock(), "display " + id)


func serve():
	var visitors := Visitors.new(store)
	var d := store.data
	for tick in 1200:
		visitors.step(0.25)
		if d.seller.status == "ready":
			if d.day == 1 or d.day > 7:
				check(store.inspect_trade(), "inspect")
				var total: int = d.seller.floor + d.seller.parts
				if d.seller.floor and d.cash >= total and (d.day == 1 or (d.seller.product == "curb" and d.items.values().filter(func(u): return u.kind == "used").size() < 3)):
					check(store.offer(d.seller.floor) and store.purchase_used(), "trade")
				else:
					check(store.refuse(), "pass")
			else:
				check(store.refuse(), "pass")
		if d.queue:
			var id: String = d.queue.front()
			if d.customers[id].settled:
				for unit in d.customers[id].basket:
					check(store.scan(id), "scan " + unit)
				check(store.sale(id) and not store.sale(id), "payment")
				if d.day in [2, 3] and not d.hold:
					check(store.pin(store.request_name()), "pickup")
		if failed:
			return
		if d.customers.values().all(func(c): return c.state == "gone"):
			if d.event == "cup" and not firsts.has("cup"):
				check(store.save_to(output.path_join("pre-cup.json")), "capture earned close")
			check(store.close(), "close")
			visitors.step(5.0)
			return
	check(false, "shop did not drain")


func race():
	var id: String = store.data.event
	check(store.event_active(), "activate")
	var snapshot := "remodeled" if "remodel" in store.data.upgrades else id
	if not firsts.has(snapshot):
		firsts[snapshot] = store.data.day
		check(store.save_to(output.path_join(snapshot + ".json")), "capture")
	if not resume():
		return
	check(store.finish_event() and not store.finish_event(), "settle once")
	if resume():
		check(not store.finish_event(), "second payment after reload")


func _initialize():
	var base = "res://.godot" if "--booking" in OS.get_cmdline_user_args() else "user://"
	output = ProjectSettings.globalize_path(base.path_join("growth-%d-%d" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]))
	if not check(DirAccess.make_dir_absolute(output) == OK, "fresh directory"):
		quit(1)
		return
	print("Output ", output)
	var ledger := FileAccess.open(output.path_join("progression.csv"), FileAccess.WRITE)
	ledger.store_csv_line(["day", "opening", "rep_at_open", "sold", "sales", "gross", "spend_incl_fee",
		"event", "fee", "racers", "tickets", "rent", "cash", "rep", "hosted", "cups", "gear_ids", "upgrades"])
	store.data.seed = 7
	for day in range(1, 83):
		if not resume():
			break
		var rep: int = store.data.rep
		if day <= 7:
			prepare_first_week()
		else:
			prepare_growth()
		stock_and_book()
		if not resume() or not check(store.open(), "open"):
			break
		serve()
		var gear: Array = store.data.demo.duplicate()
		if store.data.event:
			race()
		if failed or not check(store.finalize() and not store.finalize(), "settle shift") or not resume():
			break
		var d := store.data
		for id in gear:
			check(d.items[id].location == "backroom", "recover " + id)
		var fee: int = Store.EVENTS[d.event].cost if d.event else 0
		check(d.phase == "report" and d.rent == ((18500 if expanded_on and day - expanded_on >= 7 else 15000) if day % 7 == 0 else 0), "solvent")
		check(d.cash == d.opening_cash + d.revenue + d.event_income - d.spent - d.rent, "balance")
		# The spare costs $5.60 more than the ordinary trade and sells for
		# $4 more. That $1.60 difference matters on a later rent morning.
		if day == 30:
			check(d.spent == 1400 and d.cash == 21060 and d.history.get(Store.MORGAN_TRADE) == "shown", "sealed trade")
		elif day == 31:
			check(d.revenue == 6900 and d.margin == 3100 and d.cash == 24340, "sealed resale")
		elif day == 63:
			check(d.opening_cash == 28990 and d.spent == 10080 and not d.event and d.cash == 4810, "protect rent before booking")
		var row := [day, d.opening_cash, rep, d.sold, d.revenue, d.margin, d.spent, d.event, fee,
			d.attendance, d.event_income, d.rent, d.cash, d.rep, d.events_hosted, d.cups,
			" ".join(gear), " ".join(d.upgrades)]
		ledger.store_csv_line(PackedStringArray(row.map(func(value): return str(value))))
		if not check(store.advance(), "next morning"):
			break
	ledger.close()
	print("Ending ", store.data.cash, " on ", store.data.day)
	check(resume() and store.data.day == 83, "reopen")
	check(store.data.cash == 43850 and store.data.events_hosted == 46 and store.data.cups == 17, "cash and attendance history")
	check(firsts == {"qualifier":35, "league":65, "cup":66, "remodeled":76}, "milestones")
	print("Firsts ", firsts)
	if not failed:
		print("PASS earned progression")
	quit(int(failed))
