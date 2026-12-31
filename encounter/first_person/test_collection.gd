extends "res://first_person/test_commerce.gd"
const Collection = preload("res://first_person/collection.gd")


func _initialize():
	collection()
	pass_or_cancel()
	missed_race_offer()
	older_rory_pickup()
	launch()
	referral()
	peripheral()
	shoppers()
	released_demo()
	for route in ["ordinary", "shelf", "delivery", "express", "empty"]:
		rally_sale(route)
	print("Collection ",checks," failures ",failures)
	quit(int(failures>0))


func race_disc() -> String:
	path = "user://race-disc-%d.json" % Time.get_ticks_usec()
	store = Store.new()
	var d = store.data
	d.day = 4
	d.seed = 7
	d.cash = 39000
	d.opening_cash = d.cash
	d.rep = 45
	check(store.order("gx",1) and store.receive() and store.open() and store.close(),"Order system")
	check(store.finalize() and store.advance() and store.receive(),"Receive system")
	check(store.upgrade("demo") and store.assign_demo() and store.schedule_event("qualifier"),"Book race")
	var disc = d.demo[1]
	check(not Collection.move(store,disc,true),"Protect gear")
	check(store.open() and store.close() and store.finish_event() and store.finalize() and store.advance(),"Finish event")
	check(Collection.can_offer(d,disc) and "day 8" in Collection.clue(d,d.items[disc]), "Time to decide")
	return disc


func collection():
	var disc := race_disc()
	var d = store.data
	var cash = d.cash
	var basis = d.items[disc].cost
	check(cash < store.upgrades.rack.cost + store.upgrades.expand.cost, "Expansion out of reach")
	check(Collection.move(store,disc,true) and not Collection.move(store,disc,true),"Display exact disc once")
	check(not store.pick(disc) and not store.stock(),"Cannot sell display")
	check(store.load_stack() and disc not in d.stack and d.carried != disc and store.pick(""),"Exclude from tray")
	resume()
	d = store.data
	check(Collection.displayed(d)==[disc] and d.cash == cash and d.margin == 0 and d.items[disc].cost == basis,"Unrealized")
	check(Collection.move(store,disc,false) and Collection.move(store,disc,true),"Reversible")
	check(Collection.invite(store,disc) and not Collection.invite(store,disc) and not Collection.move(store,disc,true),"Protect Rory pickup")
	check(not store.pick(disc) and store.load_stack() and disc not in d.stack and d.carried != disc
		and store.pick("") and d.items[disc].location == "shelf", "Protect signed pickup from hand and tray")
	check(not Collection.decline(store,disc) and d.hold.unit == disc, "A pass cannot undo an agreement")
	check(d.cash == cash and store.open(),"No advance payout")
	Visitors.new(store).step(7)
	var buyer = d.queue.front()
	check(d.customers[buyer].name=="Rory" and store.scan(buyer),"Scan exact disc")
	resume()
	d = store.data
	check(store.sale(buyer) and not store.sale(buyer),"One real sale")
	check(d.cash == cash+21000 and d.margin == 21000-basis and d.archive[disc].owner=="Rory","Expansion funded")
	resume()
	check(store.close(), "Stop admission after payment")
	Visitors.new(store).step(6)
	check(store.finalize() and store.advance() and store.upgrade("rack") and store.upgrade("expand"),
		"Paid sale funds the neighboring unit")
	resume()


func pass_or_cancel():
	for accepted in [false, true]:
		var disc := race_disc()
		var d = store.data
		var cash = d.cash
		if accepted:
			check(Collection.invite(store,disc) and store.open(), "Start Rory’s visit")
			Visitors.new(store).step(7)
			var buyer = d.queue.front()
			check(store.cancel_sale(buyer) and store.close(), "Release the unpaid copy")
			Visitors.new(store).step(6)
			check(store.finalize() and store.advance() and d.broken == 1, "Missed accepted visit")
		else:
			check(Collection.move(store,disc,true) and Collection.decline(store,disc), "Pass and keep on display")
			check(d.items[disc].location == "collection" and not d.broken, "No unmade promise")
		resume()
		d = store.data
		var before = d.duplicate(true)
		check(not Collection.decline(store,disc) and not Collection.invite(store,disc) and d == before,
			"No repeated decision even before the deadline")
		check(d.cash == cash and not d.hold and not d.archive[disc].owner, "No sale, no payout")


func missed_race_offer():
	var disc := race_disc()
	check(Collection.move(store,disc,true), "Keep the signed copy behind the counter")
	for day in range(6,9):
		check(Collection.can_offer(store.data,disc), "Open offer on day %d" % day)
		if day == 6:
			check(store.assign_demo() and store.data.demo[1] == "4" and store.schedule_event("qualifier"),
				"Run a second race with the other copy")
		check(store.open() and store.close(), "Keep the disc another day")
		if day == 6:
			check(store.finish_event() and store.data.archive.keys() == [disc], "Only the inaugural disc is unique")
		check(store.finalize() and store.advance(), "The second race does not extend the offer")
	resume()
	var d = store.data
	var before = d.duplicate(true)
	check(d.day == 9 and not Collection.invite(store,disc) and not Collection.decline(store,disc)
		and d == before and "visit is over" in Collection.clue(d,d.items[disc]), "The chance passed")
	check(not d.broken and not d.kept and Collection.move(store,disc,false), "No promise to break")
	display(disc,2100,0)
	display("4",2000,1)
	check(store.open(), "Offer two copies of Curb")
	Visitors.new(store).step(96)
	check(d.queue.size() == 1 and d.customers[d.queue.front()].name == "Harper"
		and d.customers[d.queue.front()].basket == ["4"], "Ordinary copy wins")
	var buyer = d.queue.front()
	check(store.scan(buyer) and store.sale(buyer), "Sell the ordinary copy")
	check(store.close(), "End the shift")
	Visitors.new(store).step(6)
	check(store.finalize() and d.sold == 1 and d.margin == 1200 and d.items[disc].location == "shelf",
		"No premium buyer for the signed copy")
	check(store.advance() and Collection.move(store,disc,true), "Return the same unsold disc to display")
	resume()
	check(store.data.archive[disc].variant.inaugural == 5 and not Collection.can_offer(store.data,disc),
		"The story outlasts the offer")


func older_rory_pickup():
	var disc := race_disc()
	var d = store.data
	for day in range(6,10):
		check(store.open() and store.close() and store.finalize() and store.advance(), "Advance to day ten")
	# Earlier builds allowed a visit this late. An agreed pickup survives the upgrade.
	display(disc,21000,0)
	d.hold = {"name":"Rory","product":"curb","unit":disc,"day":10}
	resume()
	check(not Collection.decline(store,disc) and store.open(), "Honor existing terms after the deadline")
	Visitors.new(store).step(7)
	var key = store.data.queue.front()
	var cash = store.data.cash
	check(store.scan(key), "Scan older pickup")
	resume()
	check(store.sale(key) and not store.sale(key) and store.data.cash == cash + 21000
		and store.data.archive[disc].owner == "Rory", "One paid legacy handoff")


func launch():
	path = "user://collection-launch-%d.json" % Time.get_ticks_usec()
	store = Store.new()
	var d = store.data
	d.day = 8
	check(store.order("glass",2) and store.receive(),"Launch pair")
	check(d.items["7"].variant.serial and not d.items["8"].variant.serial,"One numbered jacket")
	check(Collection.move(store,"7",true) and Collection.move(store,"8",true),"Display both")
	check(store.pin("Sunny") == false or d.hold.unit != "7","No pickup claim")
	resume()


func referral():
	for advise in [true,false]:
		path = "user://referral-%d.json" % Time.get_ticks_usec()
		store = Store.new()
		store.data.day = 2
		check(store.order("curb",1) and store.receive() and store.open(),"Reorder a standard copy and meet Sam")
		store.data.seller.status = "ready"
		check(not store.advise_sam() and store.inspect_trade() and store.compare_trade(true),"Inspect map first")
		check(store.advise_sam() if advise else store.refuse(),"Two ways to pass")
		check(not store.advise_sam() and not store.offer(1200),"Advice ends the negotiation")
		resume()
		check(store.close() and store.finalize() and store.advance() and store.receive() and store.open(),"Following day")
		resume()
		check(store.data.customers.values().any(func(c): return c.name == "June") == advise,"Only advice introduces June without a purchase")


func peripheral():
	path = "user://collection-tap-%d.json" % Time.get_ticks_usec()
	store = Store.new()
	var d = store.data
	d.day = 365
	check(store.order("tap",1) and store.receive() and store.open() and store.close(),"Last Four Tap order")
	check(store.finalize() and store.advance() and store.receive(),"Last shipment arrives")
	check(not store.order("tap",1) and not store.wholesale("tap"),"No new run")
	check(Collection.move(store,"7",true),"Retain end-of-line accessory")
	resume()
	check(Collection.move(store,"7",false) and store.data.items["7"].cost == 700,"Return to stock at basis")


func shoppers():
	store = Store.new()
	var d = store.data
	d.day = 29
	check(store.receive(),"Market day")
	d.items["1"].variant = store.Provenance.variant(1,true,true)
	d.items["4"].variant = store.Provenance.variant(2,true,true)
	display("1",2100,0)
	display("4",1500,1)
	var buyer = store.CUSTOMER.duplicate(true)
	buyer.merge({"product":"curb","name":"Vida","budget":2500,"state":"browsing"},true)
	check(store.selection(buyer)==["1"],"Sealed original only")
	d.items["1"].variant.seal = false
	check(not store.selection(buyer),"Sealed reissue does not satisfy")
	buyer.name = "Hal"
	check(store.selection(buyer)==["1"],"Complete original wins")
	buyer.name = "Lena"
	check(store.selection(buyer)==["4"],"Price wins")
	check(store.open(),"Open for walk-ins")
	d.customers["probe"] = buyer
	d.market.curb = {"chain":0,"used":1,"club":0,"fulfilled":{}}
	d.items["4"].price = 1800
	buyer.product = "rally" # Lena prefers our cheaper substitute, then checks its rival price.
	check(not store.reserve("probe") and buyer.reason=="rival" and not d.market.curb.used,"Buy last rival copy")
	check(buyer.missing == "curb" and store.catalog.curb.name in store.miss_text(buyer),"Report the compared substitute")
	check(store._valid_visits(d),"Accept a legitimate substitute on reload")
	buyer.missing = "orbit"
	check(not store._valid_visits(d),"Reject an unrelated substitute")
	buyer.missing = "curb"
	check(not store.reserve("probe") and d.missed==1,"No replay")
	buyer.state = "browsing"
	check(store.reserve("probe") and buyer.basket==["4"],"Sellout releases opportunity")


func counter_sale(who: String, unit: String, cost: int):
	var d = store.data
	check(d.queue.size() == 1, "One buyer for " + unit)
	if d.queue.is_empty():
		return
	var buyer = d.queue.front()
	check(d.customers[buyer].name == who and d.customers[buyer].basket == [unit], "Chosen copy for " + who)
	var cash = d.cash
	var before = d.duplicate(true)
	check(not store.pick(unit) and not store.price(100) and d == before, "Cannot reprice a buyer's copy")
	check(store.scan(buyer) and d.cash == cash, "Scanned once, still unpaid")
	resume()
	d = store.data
	check(store.sale(buyer) and not store.sale(buyer), "Exactly one payment from " + who)
	check(d.cash == cash + 2400 and d.margin == 2400 - cost and d.receipts[0].lines[0].id == unit
		and d.receipts[0].lines[0].cost == cost and d.receipts[0].lines[0].price == 2400,
		"Exact basis and receipt for " + who)


# Same shop on day 67. Hal wants the last Rally on the shelf. The fixture
# injects only retired fields representing orders accepted in 79db00cc.
func rally_sale(route: String):
	path = "user://rally-%s-%d.json" % [route, Time.get_ticks_usec()]
	store = Store.new()
	var d = store.data
	d.seed = 21005
	d.day = 66
	check(store.order("rally", 1) and store.receive() and store.open() and store.close(), "Order Rally")
	check(store.finalize() and store.advance() and store.receive(), "Receive before Hal arrives")
	display("7", 2400, 0)
	var before = d.duplicate(true)
	check(not store.request_name() and not store.pin("Nico") and d == before, "No stale club booking")
	check(not store.has_method("rush") and not store.has_method("cover"), "No express checkout")
	if route == "delivery":
		check(store.order("rally", 1) and not store.pick("8"), "Truck copy cannot be sold today")
	if route in ["shelf", "delivery"]:
		d.hold = {"name":"Nico", "product":"rally", "day":68, "unit":"7" if route == "shelf" else "8"}
		resume()
		d = store.data
		var damaged = d.duplicate(true)
		damaged.hold.unit = "1"
		check(not store._parse(JSON.stringify(damaged)), "Reject substitution in an older promise")
	check(store.open(), "Open to Hal")
	Visitors.new(store).step(96)
	if route == "shelf":
		check(d.customers.values().any(func(c): return c.name == "Hal" and c.reason == "held")
			and not d.queue and d.items["7"].location == "shelf", "Hal cannot take Nico's unit")
	else:
		counter_sale("Hal", "7", 1000)
		d = store.data
	check(store.close(), "End day 67")
	Visitors.new(store).step(5)
	check(store.finalize() and store.advance(), "Next business day")
	if route == "ordinary":
		check(d.cash == 8900 and not d.hold and not d.broken and not d.kept, "Ordinary sale creates no debt")
		return
	if route == "express":
		# Restore a previous same-day invoice with the $4 fee paid into basis.
		check(store.order("rally", 1), "Seed exact unit")
		d.items["8"].location = "box"
		d.items["8"].available_day = d.day
		d.items["8"].cost += 400
		d.spent += 400
		d.cash -= 400
		d.rush_day = d.day
		d.hold = {"name":"Nico", "product":"rally", "day":68, "unit":"8"}
	elif route == "empty":
		d.hold = {"name":"Nico", "product":"rally", "day":68, "unit":""}
	resume()
	d = store.data
	if route in ["delivery", "express"]:
		check(d.hold.unit == "8" and store.receive() and not Collection.move(store, "8", true), "Protect legacy copy")
		display("8", 2400, 0)
	elif route == "empty":
		check(store.order("rally", 1) and not d.hold.unit, "Tomorrow's delivery misses today's cutoff")
	check(store.open(), "Open to Nico")
	Visitors.new(store).step(96)
	if route != "empty":
		counter_sale("Nico", "7" if route == "shelf" else "8", 1400 if route == "express" else 1000)
		resume()
		check(store.data.kept == 1 and not store.data.hold and not store.data.broken, "One durable pickup")
	check(store.close(), "Close after legacy visit")
	Visitors.new(store).step(5)
	check(store.finalize() and store.advance(), "Continue business")
	if route == "empty":
		check(store.data.broken == 1 and not store.data.kept and not store.data.hold and store.receive(),
			"Old unfilled promise clears once and the late truck still arrives")
	else:
		check(store.order("pad", 1), "Order after settlement")


func released_demo():
	path = "user://pickup-demo-%d.json" % Time.get_ticks_usec()
	store = Store.new()
	var d = store.data
	d.seed = 21005
	d.day = 32
	d.cash = 60000
	d.opening_cash = d.cash
	d.rep = 45
	check(store.order("gx", 1) and store.receive() and store.open() and store.close(), "Order demo console")
	check(store.finalize() and store.advance() and store.receive(), "Receive demo console")
	check(Collection.move(store, "4", true) and store.upgrade("demo") and store.assign_demo(), "Keep one, race one")
	d.hold = {"name":"Jax", "product":"curb", "day":34, "unit":""}
	resume()
	check(store.open() and store.close() and store.finalize() and store.advance(), "Release demo on pickup morning")
	resume()
	check(store.data.hold.unit == "1" and store.data.items["4"].location == "collection", "Reserve the released game")
	# Older saves could predate automatic assignment on equipment return.
	store.data.hold.unit = ""
	resume()
	display("1", 2000, 0)
	check(store.data.hold.unit == "1", "Stocking recovers the exact available copy")
