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
	check(shop._parse(JSON.stringify(old)) == d,"Upgrade an older v2 shop")
	reject_change({"best":1})
	check(shop.order("zip",2) and shop.order("link",1) and shop.receive(), "Order two Zips & one lead")
	check(not shop.can_fly() and not shop.reserve_toast(), "No early play")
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
	check(shop.order("toast",2) and shop.receive(),"Buy both launch cartridges")
	var before = shop.data.cash
	check(shop.pick("7") and not shop.reserve_toast() and shop.pick(""), "Exclude carried Zips")
	check(shop.reserve_toast() and not shop.reserve_toast(),"Reserve only once")
	resume()
	d = shop.data
	var gear = d.handheld.gear.duplicate()
	check(gear == ["7","11","8","12","9"], "Exact copies and lead")
	check(not shop.open() and not shop.pick("7"),"No shop or shelf transfer while allocated")
	for bad in [gear.slice(0,4), ["7","11","7","12","9"], ["9","11","8","12","7"], [], ["7","1","8","12","9"]]:
		reject_change({"gear":bad})
	for bad in [{"rival":13},{"rematch":55},{"round":1},{"best":2.5},{"round":8}]:
		reject_change(bad)
	check(shop.cancel_toast() and not shop.finish_toast(6) and d.cash == before,"Abort without payout")
	check(shop.reserve_toast() and not shop.finish_toast(7) and shop.finish_toast(4),"Play a four-point round")
	check(d.cash == before + 500 and not shop.finish_toast(4),"Pay once")
	resume()
	d = shop.data
	check(d.cash == before + 500 and not shop.reserve_toast() and not shop.finish_toast(4),"Reopen paid")
	for id in gear:
		check(d.items[id].location == "backroom","Return exact unit " + id)
	check(shop.pick("11") and shop.price(2000) and shop.stock() and shop.open(), "Open for ordinary trade")
	var visitors = Visitors.new(shop)
	for tick in 180:
		visitors.step(1)
		if d.queue and d.customers[d.queue.front()].settled:
			var buyer = d.queue.front()
			check(shop.scan(buyer) and shop.sale(buyer) and not shop.sale(buyer),"Next transaction only once")
			break
	check(d.sold == 1 and d.cash == before + 2500, "Sell returned Toast copy")
	visitors.step(180)
	check(shop.close(), "Close")
	visitors.step(12)
	check(shop.finalize() and d.books.back().tickets == 500, "Reconcile tickets")
	resume()
	check(shop.advance() and shop.data.handheld.round == 0, "New shift clears daily settlement")
	print("Handhelds ",checks," failures ",failures)
	quit(int(failures>0))
