extends "res://first_person/test_commerce.gd"

const P = preload("res://first_person/provenance.gd")

func _initialize():
	tender()
	editions()
	inaugural()
	print("Provenance ", checks, " failures ", failures)
	quit(int(failures > 0))


func tender():
	friday()
	store.data.service.balances["Casey"] = 960
	store.data.service.opening_credit = 960
	check(store.open(), "Friday credit")
	Visitors.new(store).step(7)
	var id = store.data.queue.front()
	check(store.scan(id) and store.scan(id) and store.sale(id), "Casey's set")
	resume()
	var d = store.data
	var changed = d.duplicate(true)
	changed.service.sales["7"].credit = 0
	changed.service.sales["8"].credit = 960
	check(store._parse(JSON.stringify(changed)).is_empty(), "Reject reassigned credit on paid GX + pad")
	changed.service.sales["7"].credit_left = 0
	changed.service.sales["8"].credit_left = 960
	check(store._parse(JSON.stringify(changed)).is_empty(), "Validate allocation order independently of individual evidence")
	var legacy = d.duplicate(true)
	legacy.erase("archive")
	legacy.erase("market")
	legacy.seller.erase("variant")
	legacy.seller.erase("terms")
	for unit in legacy.items.values() + legacy.service.sales.values() + legacy.receipts.front().lines:
		unit.erase("variant")
		unit.erase("acquired")
		unit.erase("credit_left")
		unit.erase("cash_paid")
	var converted = store._parse(JSON.stringify(legacy))
	check(converted and converted.service.sales["7"].credit == 960 and converted.cash == d.cash, "Older paid business retains tender")
	legacy.service.sales["7"].credit = 0
	legacy.service.sales["8"].credit = 960
	check(store._parse(JSON.stringify(legacy)).is_empty(), "Refuse damaged legacy receipt while line order survives")
	check(store.close(), "Finish Friday")
	Visitors.new(store).step(16)
	check(store.finalize() and store.advance(), "Saturday returns")
	var inflated = store.data.duplicate(true)
	inflated.service.sales["7"].price += 5000
	check(store._parse(JSON.stringify(inflated)).is_empty(),"Reject inflated cash after close")
	var next = store.data.duplicate(true)
	next.service.sales["7"].credit = 0
	next.service.sales["8"].credit = 960
	check(store._parse(JSON.stringify(next)).is_empty(), "Reject reassigned credit after close")
	var cash = store.data.cash
	check(Store.Service.refund(store,"8",id) and store.data.cash == cash - 1800, "Pad gets cash")
	resume()
	check(Store.Service.refund(store,"7",id) and store.data.cash == cash - 11840, "Console gets split")
	check(store.data.service.balances.Casey == 960, "Restore exactly one credit")
	resume()


func editions():
	store = Store.new()
	path = "user://editions-%d.json" % Time.get_ticks_usec()
	var d = store.data
	d.seed = 7
	d.items["1"].variant = P.variant(1,true,false)
	d.items["4"].variant = P.variant(2,true,true)
	check(P.numbered(d,"1",7), "Number the opened first print")
	check(not P.numbered(d,"4",7) and not P.numbered(d,"4",13), "No duplicate or invalid number")
	check(P.describe(d.items["4"].variant).contains("Factory sealed"), "Sealed reissue")
	check(store.receive(), "Receive editions")
	display("1",2000,0)
	check(store.open(), "Open shelf")
	Visitors.new(store).step(7)
	var id = d.queue.front()
	check(d.customers[id].basket == ["1"], "Reserve exact edition")
	resume()
	var pending = store.data.duplicate(true)
	check(store.cancel_sale(id) and store.data.items["1"].variant.serial == 7, "Cancel to shelf")
	store.data = pending
	check(store.scan(id) and store.sale(id), "Sell numbered copy")
	resume()
	check(store.close(), "Close sale")
	Visitors.new(store).step(8)
	check(store.finalize() and store.advance(), "Next day")
	check(Store.Service.exchange(store,"1",id,"4"), "Exchange for sealed reissue")
	resume()
	d = store.data
	check(d.items["1"].condition == "worn" and d.items["1"].variant.serial == 7 and not d.archive["1"].owner, "Same damaged first print")
	check(d.service.sales["4"].variant.seal and d.service.sales["4"].variant.printing == 2, "Reissue with buyer")
	check(Store.Service.refund(store,"4",id) and not d.items["4"].variant.seal, "Returned reissue opened")
	resume()
	d = store.data
	d.day = 8
	d.rep = 30
	d.cash += 20000
	d.opening_cash += 20000
	check(store.upgrade("bench") and store.upgrade("mat"), "Bench and test mat")
	check(Store.Service.repair(store,"1") and Store.Service.repair(store,"4"), "Repair both")
	check(store.open() and store.close() and store.finalize() and store.advance(), "Complete jobs")
	check(Store.Service.retest(store,"1") and Store.Service.retest(store,"4"), "Retest each")
	resume()
	d = store.data
	check(d.items["1"].variant.serial == 7 and not d.items["4"].variant.seal, "No lost number or new seal")
	var damaged = d.duplicate(true)
	damaged.items["4"].variant = damaged.items["1"].variant.duplicate()
	damaged.archive["4"] = damaged.archive["1"].duplicate(true)
	check(store._parse(JSON.stringify(damaged)).is_empty(), "Duplicate serial rejected on restore")
	damaged.items["4"].variant.serial = 13
	damaged.archive["4"].variant.serial = 13
	check(store._parse(JSON.stringify(damaged)).is_empty(), "Number beyond run rejected on restore")


func inaugural():
	store = Store.new()
	path = "user://inaugural-%d.json" % Time.get_ticks_usec()
	var d = store.data
	d.day = 4
	d.seed = 7
	d.rep = 30
	d.cash = 110000
	d.opening_cash = d.cash
	check(store.order("gx",1) and store.receive() and store.open() and store.close(), "Order race kit")
	check(store.finalize() and store.advance() and store.receive(), "Receive race kit")
	check(store.upgrade("demo") and store.assign_demo() and store.schedule_event("qualifier"), "Host first tournament")
	var disc = d.demo[1]
	check(store.open() and store.close(), "Close for tournament")
	resume()
	var checkpoint = JSON.stringify(store.data)
	check(store.finish_event() and not store.finish_event(), "Inaugural event once")
	check(store.data.items[disc].variant.inaugural == 5 and store.data.archive.size()==1, "Actual tournament disc")
	var settled = store.data.duplicate(true)
	store.data = store._parse(checkpoint)
	check(store.finish_event() and store.data == settled, "Replay yields the same single artifact")
	check(store.finalize() and store.advance(), "Booth release")
	display(disc,2000,0)
	check(store.open(), "Offer souvenir")
	Visitors.new(store).step(7)
	var buyer = store.data.queue.front()
	check(store.scan(buyer) and store.sale(buyer), "Alex takes tournament disc")
	resume()
	check(store.close(), "Close on Monday")
	Visitors.new(store).step(12)
	check(store.finalize() and store.advance(), "Return window")
	check(not P.buyback_quote(store.data,disc), "No simultaneous refund and buyback")
	var owned = store.data.duplicate(true)
	check(Store.Service.refund(store,disc,buyer) and store.data.items[disc].variant.inaugural == 5, "Refund retains history")
	resume()
	store.data = owned
	for day in range(7,15):
		check(store.open() and store.close() and store.finalize() and store.advance(), "Wait past return right")
	resume()
	d = store.data
	check(d.archive[disc].owner == "Alex" and not disc in d.service.sales and not disc in d.items, "Only custody remains")
	# Accelerate the clock after the true return boundary.
	d.day += 365 * 3
	var cash = d.cash
	check(P.buyback_quote(d,disc) == 1200 and not P.buyback(store,disc,100), "Confirmed dealer terms")
	check(P.buyback(store,disc,1200) and not P.buyback(store,disc,1200), "Buy back once")
	resume()
	d = store.data
	check(d.cash == cash - 1200 and d.items[disc].cost == 1200 and d.items[disc].acquired == d.day, "New basis")
	check(d.archive[disc].history.front().basis == 800 and d.items[disc].variant.inaugural == 5, "Original basis and event")
	check(store.open() and store.close() and store.finalize() and store.advance() and store.pick(disc), "Ready for resale")
	resume()
