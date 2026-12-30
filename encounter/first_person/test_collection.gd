extends "res://first_person/test_commerce.gd"
const Collection = preload("res://first_person/collection.gd")


func _initialize():
	collection()
	launch()
	referral()
	peripheral()
	shoppers()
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
