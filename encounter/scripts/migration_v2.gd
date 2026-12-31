extends "res://first_person/test_commerce.gd"
## Runs against an archived model or the current reader in disposable projects.
var folder: String


func capture(label: String):
	check(store.save_to(folder.path_join(label + ".json")), "Capture " + label)


func create_previous():
	store = Store.new()
	store.data.seed = 7
	capture("initial")
	store.data.day = 2
	store.data.rep = 16
	store.data.cash = 16300
	store.data.opening_cash = 16300
	check(store.pin("Casey") and store.order("gx", 1) and store.receive(), "Promise a paid delivery")
	check(store.open() and store.close() and store.finalize() and store.advance() and store.receive(), "Receive GX")
	capture("promised")

	store = Store.new()
	store.data.merge({"day": 5, "seed": 7, "rep": 52, "cash": 110000, "opening_cash": 110000}, true)
	check(store.order("gx", 2) and store.order("curb", 1) and store.receive(), "Order spare equipment")
	check(store.open() and store.close() and store.finalize() and store.advance() and store.receive(), "Monday")
	for upgrade in ["demo", "rack", "expand", "link"]:
		check(store.upgrade(upgrade), "Purchase " + upgrade)
	check(store.assign_demo(), "Assign booth")
	capture("booths")
	check(store.schedule_event("lan"), "Book eight seats")
	capture("booked")
	check(store.pick("9") and store.price(2000) and store.stock(0) and store.open(), "Open")
	Visitors.new(store).step(7)
	check(store.scan("day6-00") and store.close(), "Scan without charging")
	capture("unpaid")
	check(store.sale("day6-00"), "Sell spare")
	Visitors.new(store).step(5)
	capture("race")
	check(store.finish_event(), "Collect tickets")
	capture("settled")
	check(store.finalize(), "Return gear")
	capture("returned")

	# Historical writer only. Record both interrupted and already-paid states.
	store = Store.new()
	store.data.seed = 7
	store.data.day = 19
	store.data.cash = 50000
	store.data.opening_cash = 50000
	check(store.order("zip", 2) and store.order("link", 1) and store.receive(), "Order handhelds")
	for day in range(19, 24):
		check(store.open() and store.close() and store.finalize() and store.advance(), "Advance")
		if day == 19:
			check(store.order("turbo", 1) and store.receive(), "Receive game")
	check(store.order("toast", 2) and store.receive() and store.reserve_toast(), "Reserve five copies")
	capture("reserved")
	check(store.finish_toast(4), "Receive $5")
	capture("ticketed")

	store = Store.new()
	store.data.seed = 7
	check(store.receive() and store.open(), "Open for trades")
	Visitors.new(store).step(11)
	check(store.inspect_trade() and store.offer(800) and store.purchase_used(true), "Issue Sam $9.60")
	capture("credit")
	check(store.close(), "Close")
	Visitors.new(store).step(8)
	check(store.finalize() and store.advance(), "Next day")
	check(store.pick("3") and store.price(1400) and store.stock(0) and store.open(), "Offer Orbit")
	for customer in store.data.customers.values():
		customer.arrival = 0.0 if customer.name == "Sam" else 180.0
	Visitors.new(store).step(7)
	var buyer = store.data.queue.front()
	check(store.scan(buyer) and store.sale(buyer), "Sam spends $9.60 credit and $4.40 cash")
	capture("split")
	check(store.close(), "Finish")
	Visitors.new(store).step(8)
	check(store.finalize() and store.advance(), "Open for returns")
	capture("refundable")


func exercise(name: String):
	var d = store.data
	var cash = d.cash
	match name:
		"promised":
			check(d.hold.unit == "7" and store.upgrade("demo") and not store.assign_demo(), "Keep Casey's GX")
		"unpaid":
			check(store.sale("day6-00") and not store.sale("day6-00") and d.cash == cash + 2000, "Pay once")
		"race":
			check(d.demo == ["7","1","8","4"] and store.finish_event() and not store.finish_event()
				and d.cash == cash + 4000, "Retain four allocated IDs and pay once")
		"settled":
			check(not store.finish_event() and store.finalize() and d.cash == cash, "Keep paid tickets")
		"reserved":
			check(store.pick("11") and store.price(2000) and store.stock(),
				"Restock a released copy")
		"ticketed":
			check(d.bonus_tickets == 500 and store.open() and store.close() and store.finalize()
				and d.books.back().tickets == 500 and d.cash == cash, "Count old tickets once")
		"refundable":
			var receipt = d.service.sales["3"].receipt
			check(cash == 7940 and Store.Service.refund(store, "3", receipt)
				and not Store.Service.refund(store, "3", receipt) and d.cash == 7500
				and d.service.balances.Sam == 960, "Restore original cash and credit once")


func _initialize():
	var args = OS.get_cmdline_user_args()
	folder = args[1]
	if args[0] == "create":
		create_previous()
	else:
		for name in args.slice(2):
			path = folder.path_join(name + ".json")
			store = Store.new()
			if not store.load_from(path):
				check(false, "Load " + name)
				continue
			if args[0] == "convert":
				resume()
				resume()
				exercise(name)
	if failures == 0:
		print("PASS " + args[0])
	quit(int(failures > 0))
