extends "res://first_person/test_commerce.gd"

func _initialize():
	store = Store.new()
	store.data.seed = 7
	check(store.receive() and store.open(),"Opening")
	Visitors.new(store).step(11)
	check(store.inspect_trade() and store.offer(800),"Sam quote")
	check(store.purchase_used(true) and not store.purchase_used(true),"One credit")
	check(store.data.cash==7500 and store.data.service.balances.Sam==960 and store.data.items["7"].cost==960,"Deferred $9.60 cost")
	resume()
	check(store.close(),"Close")
	Visitors.new(store).step(8)
	check(store.finalize() and store.advance(),"Overnight")
	display("3",1400,0)
	display("6",1400,1)
	check(store.open(),"Credit holder returns")
	# Isolate the real account from customers arriving before Sam.
	for c in store.data.customers.values():
		if c.name != "Sam": c.arrival = 180.0
		else: c.arrival = 0.0
	Visitors.new(store).step(7)
	var receipt = store.data.queue.front()
	check(store.scan(receipt) and store.sale(receipt),"Accept split tender")
	check(store.data.cash==7940 and store.data.service.credit_used==960 and store.data.service.balances.Sam==0,"$4.40 cash")
	resume()
	# A corrupt tender split would refund $14 cash instead of $4.40 the next day.
	var paid = store.data.duplicate(true)
	for change in [{"credit":0}, {"buyer":"Pat"}, {"receipt":"day2-01"}, {"day":1},
			{"product":"curb"}, {"price":1500}, {"cost":600}]:
		var damaged = paid.duplicate(true)
		damaged.service.sales["3"].merge(change,true)
		check(store._parse(JSON.stringify(damaged)).is_empty(),"Reject inconsistent return right " + str(change))
	store.data.service.sales.clear()
	check(not store.save_to(path),"Block writing missing credit record")
	check(store.load_from(path) and store.data == paid,"Keep paid checkpoint including original credit")
	if failures:
		quit(1)
		return
	check(store.close(),"Finish")
	Visitors.new(store).step(8)
	check(store.finalize() and store.advance(),"Returns open")
	check(store.pick("6") and store.pick(""),"Spare in back")
	var snapshot = store.data.duplicate(true)
	check(Store.Service.exchange(store,"3",receipt,"6") and not Store.Service.exchange(store,"3",receipt,"6"),"One replacement")
	check(store.data.items["3"].location=="quarantine" and store.data.cash==7940 and store._parse(JSON.stringify(store.data)).service.sales["6"].credit==960,"Replacement carries original tender")
	store.data = snapshot.duplicate(true)
	check(not Store.Service.refund(store,"3","other") and snapshot==store.data,"Wrong receipt")
	check(Store.Service.refund(store,"3",receipt) and not Store.Service.refund(store,"3",receipt),"One return")
	resume()
	check(store.data.cash==7500 and store.data.service.balances.Sam==960 and store.data.items["3"].location=="quarantine" and not store.pick("3"),"Original tender restored, stock isolated")
	store.data.day = 8
	store.data.rep = 30
	store.data.cash += 15000
	store.data.opening_cash += 15000
	check(store.upgrade("bench") and store.upgrade("mat"),"Equip service station")
	check(Store.Service.repair(store,"3") and not Store.Service.repair(store,"3") and not Store.Service.retest(store,"3"),"Pay once for overnight repair")
	resume()
	check(store.open() and store.close() and store.finalize() and store.advance(),"Morning")
	check(Store.Service.retest(store,"3") and not Store.Service.retest(store,"3") and store.pick("3"),"Clear quarantine after retest")
	resume()
	for day in [25,26]:
		store = Store.new()
		store.data.day = day
		store.data.rep = 30
		check(store.upgrade("mat") and store.receive() and store.open(),"Hardware desk")
		Visitors.new(store).step(11)
		check(store.inspect_trade(),"Bench check")
		var row = store.data.seller
		if day == 25:
			var prior = store.data.cash
			check(row.product=="arc" and row.parts==200 and store.offer(row.floor) and store.purchase_used(),"Replace Arc AV lead")
			check(store.data.cash==prior-row.floor-200 and store._parse(JSON.stringify(store.data)).items[row.unit].cost==row.floor+200,"One cable cost")
		else:
			check(row.product=="apad" and row.unsafe and not store.offer(400) and store.refuse(),"Reject faulty pad")
	for exchange in [false,true]:
		opened_return(exchange)
	print("Aftercare ",checks," failures ",failures)
	quit(int(failures>0))


# Seed 6 brings Lou for a magazine. Start with rent set aside to exercise
# all seven shifts in quarantine, the next rent and the eventual write-off.
func opened_return(exchange: bool):
	store = Store.new()
	path = "user://opened-return-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	store.data.day = 8
	store.data.seed = 6
	store.data.cash = 22500
	store.data.opening_cash = 22500
	check(store.order("zine",2) and store.receive(),"Buy two magazines")
	display("7",500,0)
	check(store.open(),"Open for Lou")
	var visitors = Visitors.new(store)
	visitors.step(90)
	if not store.data.queue:
		check(false,"Expected a magazine customer")
		return
	var receipt = store.data.queue.front()
	check(store.scan(receipt) and store.sale(receipt) and store.close(),"One sale")
	var legacy = store.data.duplicate(true)
	legacy.erase("service")
	var migrated = store._parse(JSON.stringify(legacy))
	check(not migrated.is_empty() and migrated.service.sales.is_empty(),"Pre-service receipt gains no return right")
	visitors.step(12)
	check(store.finalize() and store.advance(),"Return window opens")
	resume()
	var previous = store.data.duplicate(true)
	previous.service.erase("discarded")
	check(store._parse(JSON.stringify(previous)) == store.data,"Read prior service saves")
	if exchange:
		check(Store.Service.exchange(store,"7",receipt,"8"),"Exchange opened magazine")
	else:
		check(Store.Service.refund(store,"7",receipt),"Refund opened magazine")
	check(DirAccess.make_dir_absolute(path+".tmp")==OK and not store.save_to(path),"Interrupted return")
	check(DirAccess.remove_absolute(path+".tmp")==OK,"Storage restored")
	resume()
	var till := 22600 if exchange else 22100
	check(store.data.cash==till and not Store.Service.refund(store,"7",receipt),"No duplicate refund")
	check(not store.pick("7") and not Store.Service.repair(store,"7"),"Opened copy stays off sale")
	var invalid = store.data.duplicate(true)
	invalid.items["7"].location = "backroom"
	check(store._parse(JSON.stringify(invalid)).is_empty(),"Reject opened print in saleable stock")
	for day in range(9,16):
		check(store.data.items["7"].location=="quarantine" and not store.data.service.discarded,"Keep ID during review")
		check(store.open() and store.close() and store.finalize(),"Paid close")
		if day == 9:
			var week = store.data.books.back()
			check(week.closing==till and week.returned_cost==0 and Store.Campaign.profit(week)==(100 if exchange else -200),"No salvage value")
		check(store.advance(),"Advance toward disposal")
	resume()
	var d = store.data
	check(d.cash==till-15000 and d.service.discarded==1 and not d.items.has("7"),"One disposal and one rent")
	check(d.next_id==9 and d.total_sold==int(exchange) and store.order("orbit",1) and d.items.has("9"),"ID never reused or booked as sale")
	resume()
