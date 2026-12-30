extends "res://first_person/test_commerce.gd"
const Collection = preload("res://first_person/collection.gd")


func _initialize():
	collection()
	launch()
	referral()
	peripheral()
	shoppers()
	pickup_limits()
	released_demo()
	for choice in ["hold", "overnight", "inbound", "rush", "late"]:
		pickup_route(choice)
	print("Collection ",checks," failures ",failures)
	quit(int(failures>0))


func collection():
	store = Store.new()
	var d = store.data
	d.day = 4
	d.seed = 7
	d.cash = 60000
	d.opening_cash = d.cash
	d.rep = 45
	check(store.order("gx",1) and store.receive() and store.open() and store.close(),"Order system")
	check(store.finalize() and store.advance() and store.receive(),"Receive system")
	check(store.upgrade("demo") and store.assign_demo() and store.schedule_event("qualifier"),"Book race")
	var disc = d.demo[1]
	check(not Collection.move(store,disc,true),"Protect gear")
	check(store.open() and store.close() and store.finish_event() and store.finalize() and store.advance(),"Finish event")
	var cash = d.cash
	var basis = d.items[disc].cost
	check(Collection.move(store,disc,true) and not Collection.move(store,disc,true),"Display exact disc once")
	check(not store.pick(disc) and not store.stock(),"Cannot sell display")
	check(store.load_stack() and disc not in d.stack and d.carried != disc and store.pick(""),"Exclude from tray")
	resume()
	d = store.data
	check(Collection.displayed(d)==[disc] and d.cash == cash and d.margin == 0 and d.items[disc].cost == basis,"Unrealized")
	check(Collection.move(store,disc,false) and Collection.move(store,disc,true),"Reversible")
	check(Collection.invite(store,disc) and not Collection.invite(store,disc) and not Collection.move(store,disc,true),"Protect Rory pickup")
	check(d.cash == cash and store.open(),"No advance payout")
	Visitors.new(store).step(7)
	var buyer = d.queue.front()
	check(d.customers[buyer].name=="Rory" and store.scan(buyer),"Scan exact disc")
	resume()
	d = store.data
	check(store.sale(buyer) and not store.sale(buyer),"One real sale")
	check(d.cash == cash+21000 and d.margin == 21000-basis and d.archive[disc].owner=="Rory","Expansion funded")
	resume()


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


func refuse_cover(who: String, why: String):
	var before = store.data.duplicate(true)
	check(not store.cover(who) and store.data == before, why)


func pickup_sale(who: String, unit: String):
	var d = store.data
	check(d.queue.size() == 1, "One buyer for " + unit)
	if d.queue.is_empty():
		return
	var buyer = d.queue.front()
	check(d.customers[buyer].name == who and d.customers[buyer].basket == [unit], "Chosen copy for " + who)
	var cash = d.cash
	var cost = d.items[unit].cost
	check(store.scan(buyer) and d.cash == cash, "Scanned once, still unpaid")
	resume()
	d = store.data
	check(store.sale(buyer) and not store.sale(buyer), "Exactly one payment from " + who)
	check(d.cash == cash + 2400 and d.margin == 2400 - cost and d.receipts[0].lines[0].id == unit,
		"Exact basis and receipt for " + who)


# Same shop and customer arrivals. Hal wants the last Rally today. Nico has asked
# for one tomorrow. A prepaid replacement and a rush order have different costs.
func pickup_route(choice: String):
	path = "user://rally-%s-%d.json" % [choice, Time.get_ticks_usec()]
	store = Store.new()
	var d = store.data
	d.seed = 21005
	d.day = 66
	check(store.order("rally", 1) and store.receive() and store.open() and store.close(), "Order Rally")
	check(store.finalize() and store.advance() and store.receive(), "Receive before Hal arrives")
	display("7", 2400, 0)
	var before = d.duplicate(true)
	var offer = store.pickup_plan()
	check(d == before and offer.name == "Nico" and offer.unit == "7" and offer.ready == 1 and offer.on_hand == 1
		and offer.day == 68 and offer.price == 2400 and offer.cost == store.wholesale("rally")
		and not offer.express and offer.available, "Read tomorrow's options without writing")
	refuse_cover("Pip", "Reject a stale request")
	if choice == "hold":
		check(store.pin("Nico") and d.hold.unit == "7" and d.cash == before.cash, "Free hold protects the shelf copy")
		refuse_cover("Nico", "Cannot replace a committed copy")
	elif choice == "overnight":
		check(store.cover("Nico") and d.hold.unit == "8" and d.items["7"] == before.items["7"], "Book inbound copy only")
		check(d.cash == before.cash - offer.cost and d.spent == offer.cost and not d.margin
			and d.items["8"].location == "transit" and d.items["8"].cost == offer.cost, "Prepayment buys stock")
		resume()
		d = store.data
		refuse_cover("Nico", "Reload cannot repeat prepayment")
		check(not store.pick("8"), "Cannot sell the truck copy early")
		var damaged = d.duplicate(true)
		damaged.hold.unit = "1"
		check(not store._parse(JSON.stringify(damaged)), "Reject a different title substituted into the hold")
	elif choice == "inbound":
		check(store.order("rally", 1), "A copy is already on the truck")
		var plan = store.pickup_plan()
		var cash = d.cash
		check(plan.ready == 2 and plan.on_hand == 1 and plan.unit == "8", "Offer the paid inbound copy first")
		refuse_cover("Nico", "Refuse a paid booking when stock is already inbound")
		check(store.pin("Nico") and d.hold.unit == "8" and d.cash == cash, "No second charge to reserve inbound")
	check(store.open(), "Open to Hal")
	refuse_cover("Nico", "Ordering closes before admission")
	Visitors.new(store).step(96)
	if choice == "hold":
		check(d.customers.values().any(func(c): return c.name == "Hal" and c.reason == "held")
			and not d.queue and d.items["7"].location == "shelf", "Hal cannot take Nico's unit")
	else:
		pickup_sale("Hal", "7")
		d = store.data
	if choice in ["rush", "late"]:
		check(store.pin("Nico") and not d.hold.unit, "Late promise after Hal bought the last copy")
	check(store.close(), "End day 67")
	Visitors.new(store).step(5)
	check(store.finalize() and store.advance(), "Pickup morning")
	if choice == "late":
		check(store.order("rally", 1) and not d.hold.unit, "Ordinary truck misses the cutoff")
		check(store.open(), "No delivery before pickup")
		Visitors.new(store).step(96)
		check(d.customers.values().any(func(c): return c.name == "Nico" and c.decision == "unavailable"),
			"Nico sees an empty shelf")
		check(store.close(), "Close without a sale")
		Visitors.new(store).step(5)
		check(store.finalize() and d.broken == 1 and not d.kept, "No undeserved credit")
		check(store.advance() and store.receive() and d.items["8"].location == "backroom", "Available the following day")
		return
	if choice == "rush":
		var rush = store.pickup_plan()
		var cash = d.cash
		check(rush.express and rush.available and rush.cost == store.wholesale("rally") + 400, "Today costs four dollars extra")
		check(store.cover("Nico") and d.hold.unit == "8" and d.cash == cash - rush.cost
			and d.items["8"].cost == rush.cost and d.rush_day == 68, "Rush charge enters basis once")
		resume()
		d = store.data
		refuse_cover("Nico", "A rush survives reload")
		check(not store.rush("curb"), "Daily express slot consumed")
	if choice != "hold":
		check(store.receive() and not Collection.move(store, "8", true), "Keep the delivered copy in circulation")
		display("8", 2400, 0)
	check(store.open(), "Open to Nico")
	Visitors.new(store).step(96)
	pickup_sale("Nico", "7" if choice == "hold" else "8")
	resume()
	check(store.data.kept == 1 and not store.data.hold and not store.data.broken, "One durable pickup")
	check(store.close(), "Close after pickup")
	Visitors.new(store).step(5)
	check(store.finalize() and store.advance() and store.order("orbit", 1), "Continue business")


func pickup_limits():
	store = Store.new()
	var d = store.data
	d.day = 28
	refuse_cover("Pip", "Preserve January and the ordinary free hold")
	d.day = 67
	check(store.pin("Nico") and not d.hold.unit, "An empty promise can be covered before opening")
	d.cash = store.wholesale("rally") - 1
	d.opening_cash = d.cash
	check(not store.pickup_plan().available, "Insufficient cash")
	refuse_cover("Nico", "Unaffordable replacement cannot spend or erase the hold")
	d.cash += 1
	d.opening_cash = d.cash
	check(store.cover("Nico") and d.hold.unit == "7" and d.cash == 0, "Exact available cash is the owner's decision")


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
	check(store.pin("Jax") and not d.hold.unit, "Neither personal nor demo copies can be promised yet")
	check(store.open() and store.close() and store.finalize() and store.advance(), "Release demo on pickup morning")
	resume()
	check(store.data.hold.unit == "1" and store.data.items["4"].location == "collection", "Reserve the released game")
	refuse_cover("Jax", "No needless rush when equipment came back")
	# Reopen a prior-version shop from before the release assigned a unit.
	store.data.hold.unit = ""
	resume()
	var plan = store.pickup_plan()
	check(plan.unit == "1" and not plan.available and plan.cost == 0, "Legacy release needs no spending")
	refuse_cover("Jax", "Protect the unassigned legacy pickup")
	display("1", 2000, 0)
	check(store.data.hold.unit == "1", "Stocking recovers the exact available copy")
