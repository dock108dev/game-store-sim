extends "res://first_person/test_league.gd"

func next_day():
	check(shop.open() and shop.close() and shop.finalize() and shop.advance(), "Close a quiet shift")


func reject_change(change: Dictionary):
	var bad = shop.data.duplicate(true)
	bad.handheld.merge(change,true)
	check(shop._parse(JSON.stringify(bad)).is_empty(),"Reject invalid handheld record " + str(change))


func _initialize():
	path = "user://handheld-%d.json" % Time.get_ticks_usec()
	shop = Store.new()
	var d = shop.data
	d.seed = 7
	d.day = 19
	d.cash = 50000
	d.opening_cash = d.cash
	var old = d.duplicate(true)
	old.erase("handheld")
	check(not shop._parse(JSON.stringify(old)), "Missing score record on a current shop")
	old.erase("bonus_tickets")
	check(not shop._parse(JSON.stringify(old)), "No silent reset of a missing score record")
	old.erase("market")
	old.erase("archive")
	for unit in old.items.values():
		unit.erase("variant")
		unit.erase("acquired")
	var restored = shop._parse(JSON.stringify(old))
	check(restored and restored.handheld == d.handheld and restored.cash == d.cash,"Upgrade an older v2 shop")
	reject_change({"best":1})
	check(shop.order("zip",2) and shop.order("stand",1) and shop.receive(), "Order two Zips & one stand")
	check(not shop.can_fly(), "No early play")
	next_day()
	check(shop.order("turbo",1) and shop.receive(), "Buy launch cartridge")
	check(shop.can_fly() and not shop.record_finch(13) and shop.record_finch(9), "Earn a real rematch")
	check(shop.record_finch(2) and d.handheld.best == 9 and not d.best,"Keep separate best")
	resume()
	next_day()
	resume()
	d = shop.data
	check(d.handheld.rematch == 21 and d.handheld.rival == 10, "Kit returns and raises the target")
	for target in [6,7]:
		reject_change({"rival":target})
	check(shop.record_finch(11) and d.handheld.rematch == 21, "Keep today’s visit after winning again")
	check(shop.pick("10") and shop.price(2500) and shop.stock() and shop.open(), "Stock yesterday’s demo")
	check(d.customers.values().filter(func(c): return c.name == "Kit" and c.product == "turbo").size() == 1, "One returning rival")
	check(shop.close() and shop.finalize() and shop.advance(),"Keep rent and books")
	check(d.handheld.rematch == 22 and d.handheld.rival == 12,"Another win brings Kit back tomorrow")
	resume()
	next_day()
	check(not shop.data.handheld.rematch,"No further return without a win")
	next_day()
	check(shop.order("comet",2) and shop.receive(),"Buy both launch cartridges")
	for bad in [{"rival":13},{"rematch":55},{"best":2.5}]:
		reject_change(bad)
	test_allocation()
	var before = shop.data.cash
	check(shop.pick("11") and shop.price(2000) and shop.stock() and shop.open(),"Offer one launch copy")
	var visitors = Visitors.new(shop)
	visitors.step(90)
	var buyer = shop.data.queue.front()
	check(shop.scan(buyer),"Interrupt after scan")
	resume()
	d = shop.data
	check(d.cash == before and d.items["11"].location == "customer","No payment before confirmation")
	check(shop.sale(buyer) and not shop.sale(buyer),"Charge once")
	resume()
	d = shop.data
	check(d.cash == before + 2000 and not shop.sale(buyer) and d.items["12"].location == "backroom",
		"Keep the second copy and reject duplicate payment")
	check(d.receipts.front().lines.front().id == "11" and d.service.sales["11"].cost == 1000,
		"Keep the exact sold ID and cost")
	check(shop.close(),"Close")
	Visitors.new(shop).step(12)
	check(shop.finalize() and d.books.back().tickets == 0, "No unearned tickets")
	resume()
	check(shop.advance() and shop.can_fly(), "Keep solo play available")
	test_upgrade()
	print("Handhelds ",checks," failures ",failures)
	quit(int(failures>0))


func test_upgrade():
	# The extension to earlier v2 records is atomic. Retain the original even
	# after the next sale rotates .bak, and never book paid tickets twice.
	shop = Store.new()
	path += ".previous"
	var old = shop.data.duplicate(true)
	old.day = 24
	old.erase("bonus_tickets")
	old.handheld.merge({"gear":[], "round":5})
	old.cash += 500
	var source = JSON.stringify(old)
	check(shop._write(path,"",source) and shop.load_from(path),"Read earlier tickets")
	check(shop.data.cash == 8000 and shop.data.bonus_tickets == 500 and shop.data.handheld == Store.NEW_DAY.handheld,
		"Carry received income without depositing twice")
	check(DirAccess.make_dir_absolute(path+".v2.tmp") == OK and not shop.save_to(path)
		and shop._read(path) == source,"Protect the original when backup fails")
	check(DirAccess.remove_absolute(path+".v2.tmp") == OK,"Retry storage")
	resume()
	check(shop.receive() and shop.open() and shop.close() and shop.finalize(),"Report earned income")
	resume()
	check(shop.data.books.back().tickets == 500 and shop.data.books.back().events == 1,
		"One historical event in the books")
	check(shop.advance() and shop.data.market.comet.club == 7 and not shop.data.bonus_tickets,
		"Apply overnight interest and clear daily tickets")
	resume()
	check(shop._read(path,".v2") == source and shop._read(path,".bak") != source,"Original survives backup rotation")
	for bad in [{"gear":["1"]},{"round":1.5},{"round":8},{"round":-1}]:
		var changed = old.duplicate(true)
		changed.handheld.merge(bad,true)
		changed.cash = changed.opening_cash + 100 * changed.handheld.round
		check(not shop._parse(JSON.stringify(changed)),"Reject ambiguous prior results")


func test_allocation():
	# Convert a copy of the current launch stock to the earlier save shape.
	# Keep the prices and costs of all five units independent of the till.
	var old = shop.data.duplicate(true)
	var ids := ["7","11","8","12","9"]
	old.erase("bonus_tickets")
	old.handheld.merge({"gear":ids, "round":0})
	old.market[Store.Catalog.PREVIOUS_IDS.find_key("comet")] = old.market.comet
	old.market.erase("comet")
	for id in ids:
		var item = old.items[id]
		item.location = "demo"
		if item.product != "zip":
			item.product = Store.Catalog.PREVIOUS_IDS.find_key(item.product)
	var converted = shop._parse(JSON.stringify(old))
	check(converted == shop.data, "Release exactly five units without changing price, basis, identity or income")
	check(shop._parse(JSON.stringify(converted)) == shop.data, "Reopen the released stock unchanged")
	for change in ["missing","duplicate","wrong","paid","shelf","carried","mixed"]:
		var invalid = old.duplicate(true)
		match change:
			"missing": invalid.handheld.gear.pop_back()
			"duplicate": invalid.handheld.gear[2] = "7"
			"wrong": invalid.handheld.gear.reverse()
			"paid":
				invalid.handheld.round = 1
				invalid.cash += 100
			"shelf": invalid.items["7"].location = "shelf"
			"carried": invalid.carried = "7"
			"mixed": invalid.market.comet = {}
		check(not shop._parse(JSON.stringify(invalid)),"Reject ambiguous allocation: " + change)
