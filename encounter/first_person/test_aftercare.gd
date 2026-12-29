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
	print("Aftercare ",checks," failures ",failures)
	quit(int(failures>0))
