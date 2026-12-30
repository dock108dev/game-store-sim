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
	d.cash = 69500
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
	var damaged = store.data.duplicate(true)
	damaged.archive["4"] = damaged.archive[disc].duplicate(true)
	damaged.items["4"].variant = damaged.items[disc].variant.duplicate()
	check(not store._parse(JSON.stringify(damaged)), "No second inaugural disc in a restored shop")
	damaged = store.data.duplicate(true)
	damaged.archive[disc].history[1].day -= 1
	check(not store._parse(JSON.stringify(damaged)), "Race date must match the marked copy")
	for mutation in [[0,"basis",10000],[1,"amount",50],[1,"party","cup"]]:
		damaged = store.data.duplicate(true)
		damaged.archive[disc].history[mutation[0]][mutation[1]] = mutation[2]
		check(not store._parse(JSON.stringify(damaged)), "Reject inconsistent invoice or tournament " + mutation[1])
	damaged = store.data.duplicate(true)
	var entries: Array = damaged.archive[disc].history
	entries.insert(1,entries[0].duplicate())
	check(not store._parse(JSON.stringify(damaged)), "A single origin cannot be recorded twice")
	entries.remove_at(1)
	entries.append({"day":damaged.day,"action":"Bought back","party":"Ghost","basis":800,"amount":800})
	check(not store._parse(JSON.stringify(damaged)), "A buyback needs a preceding sale")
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
	check(not Store.Service.refund(store,disc,buyer), "No duplicate return")
	resume()
	repaired_resale(disc)
	# Compare leaving the same disc with Alex beyond the return window.
	path = "user://inaugural-alex-%d.json" % Time.get_ticks_usec()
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


func repaired_resale(disc: String):
	check(store.upgrade("bench") and store.upgrade("mat") and Store.Service.repair(store,disc), "Pay once for a new case")
	check(store.open() and store.close() and store.finalize() and store.advance(), "Overnight repair")
	check(Store.Service.retest(store,disc) and store.data.items[disc].cost == 1000, "Repair enters basis")
	check(store.open() and store.close() and store.finalize() and store.advance(), "Next shift")
	display(disc,1600,0)
	check(store.open(), "Resell the repaired racer")
	Visitors.new(store).step(96)
	var buyer = store.data.queue.front()
	check(store.data.customers[buyer].basket == [disc] and store.scan(buyer) and store.sale(buyer), "Resell the same disc")
	var owner = store.data.customers[buyer].name
	check(owner == "Harper" and store.data.margin == 600 and store.data.archive[disc].owner == owner, "Record the new owner and basis")
	resume()
	var paid = store.data.duplicate(true)
	check(store.save_to(path) and store._write(path,"","{"), "Simulate interrupted primary in disposable storage")
	store = Store.new()
	check(not store.load_from(path) and store.has_backup and store.recover(path), "Recover paid resale")
	check(store.data == paid and not store.sale(buyer) and store._read(path,".damaged") == "{", "Exact paid state")
	check(store.close(), "End resale shift")
	Visitors.new(store).step(6)
	check(store.finalize() and store.advance(), "Finish shift")
	for day in range(10,15):
		check(store.open() and store.close() and store.finalize() and store.advance(), "Next week")
	resume()
	var start = store.data.duplicate(true)
	check(start.day == 15 and start.archive[disc].owner == owner and disc not in start.items, "Offsite at week start")
	var acquired := {}
	for attempt in 2:
		for day in [15,16]:
			check(not P.buyback_quote(store.data,disc), "Wait out the return right")
			check(store.open() and store.close() and store.finalize() and store.advance(), "End return day")
		check(P.buyback(store,disc,960) and not P.buyback(store,disc,960), "Single new acquisition")
		resume()
		var d = store.data
		var h = d.archive[disc].history
		check(d.items[disc].cost == 960 and d.items[disc].seller == owner and h.size() == 7, "New invoice and custody")
		check(h[0].basis == 800 and h[1].action == "First tournament" and h[2].party == "Alex"
			and h[3].action == "Refund" and h[4].action == "Repair" and h[5].basis == 1000
			and h[6].action == "Bought back", "One dated ownership chain")
		for mutation in [[3,"amount",1999],[4,"amount",201],[6,"party","Alex"],[6,"amount",1200]]:
			var wrong = d.duplicate(true)
			wrong.archive[disc].history[mutation[0]][mutation[1]] = mutation[2]
			check(not store._parse(JSON.stringify(wrong)), "Reject changed handoff " + mutation[1])
		if attempt == 1:
			check(d == acquired, "Replaying the week restores one identical history")
			break
		acquired = d.duplicate(true)
		for day in range(17,22):
			check(store.open() and store.close() and store.finalize(), "Close toward rent")
			if day < 21:
				check(store.advance(), "Open tomorrow")
		resume()
		check(store.data.phase == "bankrupt" and store.offer_replay(path), "Second purchase ties up rent cash")
		check(store.retry_week(path) and store.data == start, "Roll back sale history and cash together")
		resume()
	check(store.open() and store.close() and store.finalize() and store.advance() and store.pick(disc), "Handle the same copy")
	resume()
	bounded_history(disc)


func bounded_history(disc: String):
	# Isolate the archive writer from the till. Three more ownership cycles
	# take this seven-entry record one event beyond the rolling limit.
	var d = store.data.duplicate(true)
	var first_sale = d.archive[disc].history[2]
	for i in 3:
		P.sold(d,disc,"Alex",960,1600)
		d.day += 1
		P.returned(d,disc,"Refund",1600)
		d.day += 1
	var history = d.archive[disc].history
	check(history.size() == P.HISTORY and history[0].basis == 800 and history[1].action == "First tournament"
		and history[1].day == 5 and P.valid(store,d), "Keep the original basis and tournament in a full archive")
	var broken = d.duplicate(true)
	broken.archive[disc].history.back().party = "Other buyer"
	check(not P.valid(store,broken), "A trimmed archive still checks later owners")
	history[1] = first_sale
	check(P.valid(store,d) and d.archive[disc].variant.inaugural == 5, "Older full record keeps the race date")
