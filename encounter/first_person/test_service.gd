extends SceneTree
## Counter service in a disposable shop. The capacity and demo callback
## fixtures vary opening state. All other scenarios start at $75 on day one.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
var shop
var path: String
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Day %d %s %s" % [shop.data.day, label, shop.error])


func fresh() -> void:
	shop = Store.new()
	shop.data.seed = 7
	path = "user://service-%d.json" % Time.get_ticks_usec()


func step(seconds: float) -> void:
	Visitors.new(shop).step(seconds)


func resume() -> void:
	var restored = Store.new()
	check(shop.save_to(path), "Save")
	check(restored.load_from(path), "Reload " + restored.error)
	var expected: Dictionary = shop.data.duplicate()
	check(is_equal_approx(restored.data.clock, expected.clock), "Preserve visitor clock")
	expected.clock = restored.data.clock
	check(restored.data == expected, "No change across reload")
	shop = restored


func display(id: String, cents: int, slot: int) -> void:
	check(shop.pick(id) and shop.price(cents) and shop.stock(slot), "Display " + id)


func next_day() -> void:
	check(shop.close(), "Close")
	step(10)
	check(shop.finalize() and shop.advance(), "Start next day")


func payment_limit(full: bool) -> void:
	fresh()
	if full:
		# Fund 122 additional copies. Only capacity should block this offer.
		shop.data.cash = 100000
		shop.data.opening_cash = 100000
		check(shop.order("orbit", Store.MAX_COPIES - 6), "Fill storage")
	else:
		check(shop.order("orbit", 14) and shop.data.cash == 500, "Only $5 available")
	check(shop.receive(), "Unpack")
	display("1", 2000, 0)
	check(shop.open(), "Open")
	step(11)
	check(shop.inspect_trade() and shop.offer(800), "Accepted quote before checkout")
	resume()
	var before: Dictionary = shop.data.duplicate(true)
	check(not shop.purchase_used() and shop.data == before, "No partial trade at limit")
	# Alex's purchase both frees a real unit and replenishes cash.
	check(shop.scan("day1-00") and shop.sale("day1-00"), "Remove the constraint")
	check(shop.purchase_used() and not shop.purchase_used(), "Retry once")
	resume()
	check(shop.data.cash == before.cash + 1200 and shop.data.items.size() == before.items.size()
		and shop.data.seller.unit == str(before.next_id), "Stock and cash after retry")


func retrieve_during_scan() -> void:
	fresh()
	check(shop.receive(), "Receive")
	display("1", 2000, 0)
	check(shop.open(), "Open")
	step(7)
	check(shop.scan("day1-00") and not shop.pick("1"), "Reserve first case")
	check(shop.pick("2") and shop.price(2600) and not shop.stock(0), "Do not overwrite reservation")
	resume()
	check(shop.data.carried == "2" and shop.stock(1), "Place fetched case in open shop")
	step(10)
	check(shop.data.queue == ["day1-00","day1-01"] and shop.data.items["1"].location == "customer"
		and shop.data.customers["day1-00"].scanned == 1, "Keep first reservation while stocking")
	check(shop.sale("day1-00"), "Original payment")
	step(1)
	check(shop.scan("day1-01") and shop.sale("day1-01") and shop.data.cash == 12100,
		"Sell the retrieved copy")


func blair(outcome: String) -> String:
	fresh()
	check(shop.pin("Blair") and shop.receive(), "Record Blair's request")
	display("1", 2000, 0)
	check(shop.open(), "Open")
	step(11)
	check(shop.scan("day1-00") and shop.sale("day1-00"), "Serve Alex")
	check(shop.inspect_trade() and shop.offer(800) and shop.purchase_used(), "Sam's copy")
	check(shop.data.hold.unit == "7" and not shop.pick("7"), "Pin overnight")
	next_day()
	display("4", 2000, 0)
	if outcome != "miss":
		display("7", 1600, 1)
	resume()
	check(shop.open(), "Open for Blair")
	if outcome != "early":
		step(7)
		if outcome == "kept":
			check(shop.scan("day2-00"), "Unpaid pickup")
			resume()
			check(shop.sale("day2-00") and not shop.sale("day2-00"), "Serve Blair once")
		else:
			check(shop.data.missed == 1, "No eligible display copy")
	next_day()
	resume()
	var d: Dictionary = shop.data
	check(d.hold.is_empty() and d.items["4"].location == "shelf", "Release promise, keep new copy")
	if outcome == "kept":
		check(d.kept == 1 and d.broken == 0 and not d.items.has("7") and d.cash == 10300,
			"Fulfilled pickup survives")
	else:
		check(d.broken == 1 and d.kept == 0 and d.items.has("7") and d.cash == 8700
			and d.rep == 0, "Broken promise costs two reputation, even on early close")
	for day in [3, 4]:
		check(shop.open(), "Open before return")
		next_day()
	resume()
	check(shop.open() and shop.data.customers["day5-00"].name == "Blair", "Sunday return")
	step(3)
	return shop.profile("Blair").reply


func optional_pad(cents: int) -> void:
	fresh()
	check(shop.receive() and shop.open(), "Open")
	next_day()
	check(shop.order("fury", 1) and shop.order("pad", 1) and shop.receive(), "Fury and a spare")
	display("7", 2900, 0)
	display("8", cents, 1)
	check(shop.open(), "Open for Jo")
	step(17)
	var jo := "day2-01"
	var buyer: Dictionary = shop.data.customers[jo]
	check(buyer.name == "Jo" and buyer.basket == ["7"], "Base game only")
	if cents > 2100:
		check(not shop.offer_extra(jo) and buyer.basket == ["7"], "One cent above budget")
	else:
		check(shop.offer_extra(jo) and buyer.basket == ["7","8"]
			and buyer.offer == 2900 + cents, "Optional pad fits $50")
		resume()
		if cents == 1800:
			check(shop.scan(jo) and not shop.drop_extra(jo) and not shop.sale(jo),
				"Require a second scan")
			resume()
			check(shop.scan(jo) and shop.sale(jo) and not shop.sale(jo), "Sell game and pad")
			resume()
			check(shop.data.revenue == 4700 and shop.data.margin == 2500
				and shop.data.receipts[0].lines.size() == 2, "One receipt for both")
			return
		check(shop.drop_extra(jo), "Remove pad before scanning")
	check(shop.data.items["8"].location == "shelf" and shop.data.items["8"].slot == 1,
		"Keep optional copy on the shelf")
	check(shop.scan(jo) and not shop.offer_extra(jo) and shop.sale(jo), "Lock scanned total")
	resume()
	check(shop.data.revenue == 2900 and shop.data.margin == 1500 and shop.data.items.has("8"),
		"Affordable sale without extra")


func required_pad() -> void:
	fresh()
	check(shop.receive(), "Receive")
	display("1", 2000, 0)
	check(shop.open(), "Open")
	step(7)
	check(shop.scan("day1-00") and shop.sale("day1-00"), "Fund GX")
	next_day()
	check(shop.order("gx", 1) and shop.order("pad", 1) and shop.receive(), "Set aside pad")
	display("8", 1800, 2)
	check(shop.open(), "Open Thursday")
	next_day()
	check(shop.receive(), "Friday delivery")
	display("7", 11000, 0)
	check(shop.open(), "Open for Casey")
	step(7)
	check(not shop.drop_extra("day3-00") and shop.data.customers["day3-00"].basket == ["7","8"],
		"Do not drop a required second pad")
	check(shop.scan("day3-00") and shop.scan("day3-00") and shop.sale("day3-00")
		and shop.data.revenue == 12800, "Charge full required set")


func counter_quote() -> void:
	fresh()
	check(shop.receive() and shop.open(), "Open")
	step(11)
	check(shop.inspect_trade() and shop.offer(100) and shop.data.seller.status == "counter",
		"Sam counters once")
	resume()
	check(shop.offer(100) and shop.data.seller.status == "refused" and not shop.purchase_used()
		and shop.data.cash == 7500, "Refuse second low offer")
	next_day()
	for day in [2, 3]:
		check(shop.open(), "Open for seller")
		step(11)
		check(shop.refuse(), "Pass Sam")
		step(4)
		check(shop.invite_seller(), "Invite Kit")
		step(5)
		check(shop.inspect_trade() and shop.data.seller.name == "Kit", "Examine Kit's copy")
		resume()
		var row: Dictionary = shop.data.seller
		if day == 2:
			check(row.parts == 200 and row.floor == 600 and row.resale == 1600,
				"Deduct $2 parts once")
			check(shop.offer(600), "Accept $6 for the seller")
			resume()
			check(shop.purchase_used() and not shop.purchase_used() and shop.data.cash == 6700,
				"Pay $6 and $2 parts once")
			check(shop.data.items["7"].cost == 800 and not shop.pick("7"), "Correct used cost basis")
		else:
			check(row.unsafe and row.floor == 0 and not shop.offer(100) and not shop.purchase_used(),
				"Unsafe copy cannot be bought")
			check(shop.refuse() and shop.data.cash == 6700 and shop.data.items.size() == 7,
				"Pass unsafe copy")
		step(5)
		check(not shop.invite_seller(), "One invitation per day")
		next_day()
		resume()


func fair_decline() -> void:
	fresh()
	check(shop.receive(), "Receive")
	display("1", 2000, 0)
	check(shop.open(), "Open")
	step(7)
	check(shop.cancel_sale("day1-00") and not shop.cancel_sale("day1-00"), "Decline once")
	next_day()
	resume()
	check(shop.data.fair_declines == 1 and shop.data.no_shows == 0 and shop.data.broken == 0,
		"Voluntary decline is separate from a missed pickup")


func demo_callback(appears: bool) -> void:
	# Isolate the no-show policy. The earned booth path runs in simulate_weeks.py.
	fresh()
	shop.data.seed = 23 if appears else 7
	shop.data.day = 6
	shop.data.cash = 40000
	shop.data.opening_cash = 40000
	shop.data.rep = 16
	check(shop.order("gx", 1) and shop.receive() and shop.open(), "Order demo hardware")
	next_day()
	check(shop.upgrade("demo") and shop.order("street", 1) and shop.receive()
		and shop.assign_demo(), "Real GX and racer assigned")
	display("8", 3200, 0)
	check(shop.open(), "Open with no spare racer displayed")
	step(17)
	check(shop.scan("day7-01") and shop.sale("day7-01"), "Sell Street")
	step(60)
	check(shop.data.stockouts == 1 and shop.pin("Sid") and shop.data.hold.unit == "4",
		"Offer spare racer for tomorrow")
	next_day()
	resume()
	var rep: int = shop.data.rep
	display("4", 2000, 0)
	check(shop.open() and shop.data.customers.has("day8-return") == appears, "Seeded appointment")
	step(80)
	if appears:
		check(shop.data.customers.values().any(func(c):
			return c.name != "Sid" and c.product == "curb" and c.budget >= 2000 \
				and c.decision == "unavailable"), "Protect hold from a competing buyer")
		check(shop.data.queue == ["day8-return"] and shop.scan("day8-return")
			and shop.sale("day8-return"), "Deliver the promised copy to Sid")
	else:
		check(shop.data.queue.is_empty() and shop.data.items["4"].location == "shelf",
			"Leave the absent buyer's unit reserved until close")
	next_day()
	resume()
	check(shop.data.broken == 0 and shop.data.hold.is_empty(), "Release callback")
	if appears:
		check(shop.data.no_shows == 0 and shop.data.kept == 1
			and not shop.data.items.has("4"), "Keep appointment once")
	else:
		check(shop.data.no_shows == 1 and shop.data.rep == rep
			and shop.pick("4"), "No penalty for no-show")


func checkpoint_boundaries():
	fresh()
	check(shop.receive() and shop.pin("Blair"), "Blair wants a tested used game")
	display("1",2000,0)
	display("2",2600,1)
	check(shop.open(),"Open")
	step(17)
	check(shop.data.queue.size()==2 and shop.scan("day1-00"),"Unpaid queue")
	var baseline: Dictionary = shop.data.duplicate(true)
	# Reject impossible reservations, including a syntactically valid wrong SKU.
	for mutation in ["new_game","wrong_product","back_scan","unsettled"]:
		var bad := baseline.duplicate(true)
		match mutation:
			"new_game": bad.hold.unit = "4"
			"wrong_product": bad.hold.product = "tide"
			"back_scan": bad.customers["day1-01"].scanned = 1
			"unsettled": bad.customers["day1-00"].settled = false
		check(not shop._parse(JSON.stringify(bad)), "Reject "+mutation)

	# Simulate v2 before the service and event extensions, and each extension alone.
	for service in [true,false]:
		for events in [true,false]:
			if events and not baseline.has("event"): continue
			var old := baseline.duplicate(true)
			if not service:
				for field in ["fair_declines","no_shows","demo_wait","reorder"]: old.erase(field)
				old.seller.erase("unsafe")
				old.seller.erase("parts")
			if not events:
				for field in ["event","event_done","attendance","event_income","events_hosted","cups"]: old.erase(field)
			var source = JSON.stringify(old,"",false,true)
			var file = path+str(service)+str(events)
			var restored = Store.new()
			check(shop._write(file,"",source) and restored.load_from(file), "Read v2 variant")
			check(restored.data.items==baseline.items and restored.data.hold==baseline.hold,"Keep holds")
			check(restored.sale("day1-00") and not restored.sale("day1-00"), "Charge once")
			check(restored.save_to(file) and restored._read(file,".bak")==source, "Retain original v2")
			check(restored.load_from(file) and restored.data.cash==9500 and restored.data.queue==["day1-01"],"Next buyer")

	# Storage failure after backup and before replacement leaves the unpaid checkpoint.
	resume()
	var prior = shop._read(path)
	check(DirAccess.make_dir_absolute(path+".tmp")==OK,"Block staging")
	check(shop.sale("day1-00") and not shop.save_to(path),"Simulate a failed payment save")
	check(shop._read(path)==prior and shop._read(path,".bak")==prior,"Both copies still unpaid")
	check(DirAccess.remove_absolute(path+".tmp")==OK,"Restore storage")
	check(shop.save_to(path) and shop.load_from(path) and shop.data.cash==9500,"Retry without recharging")
	check(shop._write(path,"","{") and not shop.load_from(path) and shop.has_backup,"Detect torn file")
	check(shop.recover(path) and shop._read(path,".damaged")=="{" and shop.data.cash==7500,"Preserve damage")
	check(shop.sale("day1-00") and not shop.sale("day1-00") and shop.data.cash==9500,"Settle from backup")


func used_miss(wait_for_jo: bool) -> void:
	fresh()
	check(shop.receive() and shop.open(), "Receive opening stock")
	next_day()
	display("1", 1600, 0)
	check(shop.open(), "Open with a new Curb at Blair’s limit")
	step(17 if wait_for_jo else 8)
	check(shop.data.customers["day2-00"].decision == "unavailable", "Blair needs a used copy")
	next_day()
	resume()
	check(shop.data.history.Blair == "unavailable" and shop.data.missed == 0, "Keep history, reset shift")
	if wait_for_jo:
		check(shop.data.reorder == "fury", "Keep Jo’s actionable supplier request")
		check(shop.order("fury", 1) and not shop.data.reorder, "Clear the request on ordering")
	else:
		check(not shop.data.reorder, "A new supplier copy cannot meet a used-only request")


func _initialize() -> void:
	used_miss(false)
	used_miss(true)
	checkpoint_boundaries()
	payment_limit(false)
	payment_limit(true)
	retrieve_during_scan()
	var kept := blair("kept")
	var missed := blair("miss")
	check(kept != missed, "Blair remembers previous outcome")
	blair("early")
	optional_pad(1800)
	optional_pad(2100)
	optional_pad(2101)
	required_pad()
	counter_quote()
	fair_decline()
	demo_callback(true)
	demo_callback(false)
	print("Service: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
