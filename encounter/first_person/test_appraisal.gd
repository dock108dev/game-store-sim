extends SceneTree
## Independent seed-7 appraisal replay. Each interruption can start a new process.
## godot --headless --path encounter --script res://first_person/test_appraisal.gd -- --cold
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
const STAGES := ["counter", "agreement", "trade", "scan", "paid", "refund", "reopen"]
var shop
var failed := false
var early := true
var path: String


func check(ok: bool, action: String) -> bool:
	if not ok:
		push_error("Day %d %s %s" % [shop.data.day, action, shop.error])
		failed = true
	return ok


func stock(id: String, cents: int) -> void:
	check(shop.pick(id) and shop.price(cents) and shop.stock(), "display " + id)


func serve(stop_at := "") -> bool:
	var d: Dictionary = shop.data
	var crowd = Visitors.new(shop)
	for tick in 1200:
		crowd.step(0.25)
		if d.seller.status == "ready":
			if stop_at == "Sam":
				return true
			if d.day == 1:
				check(shop.inspect_trade() and 800 in shop.bid_choices() and shop.offer(800)
					and shop.purchase_used(), "Sam's opener")
			else:
				check(shop.refuse(), "decline")
		if d.queue:
			var id: String = d.queue.front()
			var visitor: Dictionary = d.customers[id]
			if visitor.settled:
				if visitor.name == stop_at:
					return true
				for unit in visitor.basket:
					check(shop.scan(id), "scan")
				check(shop.sale(id), "payment")
		if failed:
			return false
		if d.customers.values().all(func(c): return c.state == "gone"):
			if stop_at:
				return check(false, stop_at + " never arrived")
			check(shop.close(), "close")
			crowd.step(5)
			return check(shop.finalize() and shop.advance(), "overnight")
	return check(false, "stuck queue")


func start() -> void:
	shop.data.seed = 7
	check(shop.pin("Blair") and shop.receive(), "opening")
	stock("1", 2000)
	stock("2", 2600)
	stock("3", 1400)
	if not check(shop.open() and serve() and shop.data.cash == 12700, "first shift"):
		return
	stock("7", 1600)
	if not check(shop.open() and serve("Sam") and shop.inspect_trade(), "day two"):
		return
	var d: Dictionary = shop.data
	var quote: Dictionary = shop.Market.public_quote(d, "curb")
	check(quote.mainstream == 1400 and quote.specialist == 1600, "Thursday advertisement")
	check(shop.compare_trade(true) and d.seller.variant.printing == 1 and d.seller.variant.manual,
		"first print")
	check(shop.compare_trade(false) and d.seller.variant.printing == 2 and not d.seller.variant.manual,
		"missing booklet")
	check(shop.compare_trade(early), "select printing")
	check(quote == shop.Market.public_quote(d, "curb"), "research cannot redraw prices")
	var low: int = 1080 if early else 504
	check(low in shop.bid_choices() and shop.offer(low) and d.seller.status == "counter",
		"spoken counter")
	check(not shop.compare_trade(not early), "no swap under a pending offer")


func stage(name: String) -> void:
	shop = Store.new()
	if name == "counter":
		if not check(not shop.has_save(path), "disposable path already occupied"):
			return
		start()
	elif not check(shop.load_from(path) and shop.save_to(path), "reopen and autosave " + name):
		return
	var d: Dictionary = shop.data
	var agreed := 1200 if early else 600
	var basis := 1200 if early else 720
	var sticker := 2400 if early else 500
	var unit := "8"
	match name:
		"agreement":
			check(d.seller.status == "counter" and shop.bid_choices() == [agreed],
				"counter survives interruption")
			check(shop.offer(agreed) and d.seller.status == "accepted" and not shop.offer(agreed),
				"accept once")
		"trade":
			var before: int = d.cash
			check(d.seller.accepted == agreed and shop.purchase_used(not early), "resume accepted trade")
			check(not shop.purchase_used(not early) and not shop.offer(agreed), "no second trade")
			check(d.cash == before - (basis if early else 0) and d.seller.unit == unit,
				"settle one acquisition")
			check(d.items[unit].cost == basis and d.items[unit].variant.manual == early
				and shop.Service.outstanding(d.service) == (0 if early else basis), "cash or credit basis")
		"scan":
			if not serve():
				return
			check(d.day == 3 and d.kept == 1, "Blair served")
			var quote: Dictionary = shop.Market.public_quote(d, "curb")
			check(quote.mainstream == 0 and quote.specialist == 1600, "Friday sellout")
			stock("4", 2000)
			stock("6", 1200)
			stock(unit, sticker)
			if not check(shop.open() and serve("June"), "June reaches till"):
				return
			var buyer: String = d.queue.front()
			check(d.customers[buyer].basket == [unit] and d.items["4"].location == "shelf",
				"June picks exact offered copy with another Curb available")
			check(shop.scan(buyer) and not shop.scan(buyer), "one scan")
		"paid":
			var buyer: String = d.queue.front()
			var before: int = d.cash
			check(d.customers[buyer].scanned == 1 and shop.sale(buyer) and not shop.sale(buyer), "resume scan")
			check(d.cash == before + sticker and d.receipts.size() == 1 and unit not in d.items,
				"single settlement")
			var line: Dictionary = d.receipts.front().lines.front()
			check(line.id == unit and line.variant.manual == early and line.price == sticker
				and line.cost == basis and d.margin == (1200 if early else -220), "realized result")
			print("June #", unit, " paid ", sticker, " basis ", basis, " gross ", d.margin, " till ", d.cash)
		"refund":
			var receipt: String = d.receipts.front().id
			check(not shop.sale(receipt), "paid checkpoint blocks repayment")
			if not serve("Pip"):
				return
			var buyer: String = d.queue.front()
			check(d.customers[buyer].basket == ["6"] and shop.scan(buyer) and shop.sale(buyer),
				"Pip buys Orbit instead of Curb")
			if not serve():
				return
			var before: int = d.cash
			check(shop.Service.refund(shop, unit, receipt) and not shop.Service.refund(shop, unit, receipt),
				"refund once")
			check(d.cash == before - sticker and d.items[unit].location == "quarantine"
				and d.items[unit].variant.manual == early and d.items[unit].cost == basis, "refund original ID")
		"reopen":
			check(d.day == 4 and d.items[unit].location == "quarantine" and unit not in d.service.sales,
				"retire return right")
			check(shop.order("signal", 1) and shop.receive(), "place next launch order")
			print("Pip paid 1200 for Orbit. Refunded #", unit, " and received Signal. Till ", d.cash)
	if not failed:
		check(shop.save_to(path), "save " + name)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0].is_valid_int() and args[1] in ["early", "late"] and args[2] in STAGES:
		early = args[1] == "early"
		path = "user://appraisal-%s-%s.json" % [args[0], args[1]]
		stage(args[2])
		quit(int(failed))
		return
	var token := str(Time.get_ticks_usec()) + str(OS.get_process_id())
	for route in ["early", "late"]:
		early = route == "early"
		path = "user://appraisal-%s-%s.json" % [token, route]
		for name in STAGES:
			if "--cold" in args:
				var output := []
				var code := OS.execute(OS.get_executable_path(), ["--headless", "--path",
					ProjectSettings.globalize_path("res://"), "--script", "res://first_person/test_appraisal.gd",
					"--", token, route, name], output, true)
				var log := "".join(output)
				failed = code != 0 or "ERROR:" in log
				if failed or name in ["paid", "refund", "reopen"]:
					print(log)
			else:
				stage(name)
			if failed:
				quit(1)
				return
	print("Appraisal PASS · two purchases, seven stages each")
	quit(0)
