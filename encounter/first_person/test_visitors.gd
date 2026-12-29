extends SceneTree
## Headless, synthetic shop. Run in an isolated project with
## --script res://first_person/test_visitors.gd.

const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
var store = Store.new()
var visitors = Visitors.new(store)
var path := "user://shop-test-%d.json" % Time.get_ticks_usec()
var checks := 0
var failures := 0


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description + " " + store.error)


func resume() -> void:
	var restored = Store.new()
	var before: Array = visitors.people()
	check(store.save_to(path), "Save " + store.data.phase)
	check(restored.load_from(path), "Reload " + restored.error)
	check(is_equal_approx(restored.data.clock, store.data.clock), "Clock precision")
	var expected: Dictionary = store.data.duplicate()
	expected.clock = restored.data.clock
	check(restored.data == expected, "Preserve copies, money and travel")
	store = restored
	visitors = Visitors.new(store)
	check(visitors.people() == before, "Resume visitors in the same places")


func display(id: String) -> void:
	var item: Dictionary = store.data.items[id]
	check(store.pick(id) and store.price(store.resale(item.product, item.condition)), "Price copy")
	check(store.stock() and not store.stock(), "Stock once")


func first_shift() -> void:
	check(store.data.items.size() == 6 and store.capacity() == 8, "Two starter packs")
	check(not store.open() and store.receive() and not store.receive(), "Receive once")
	check(store.demand() == ["curb", "tide", "orbit"], "Day one interests")
	check(not store.order("gx", 1) and not store.upgrade("rack"), "Locks")
	check(store.pick("1") and not store.open() and not store.stock(), "Carrying and unpriced")
	resume()
	check(store.price(2000) and store.stock(), "Price and stock held copy")
	display("2")
	display("3")
	check(store.open(), "Open")
	visitors.step(4.5)
	check(store.free_slot() == 3 and store.data.queue.size() == 1, "Reserve slot in transit")
	resume()
	visitors.step(2.0)
	var ids: Array = store.data.customers.keys()
	check(store.data.customers[ids[0]].settled, "First buyer at register")
	visitors.step(18.0)
	check(store.data.queue == ids and store.data.cash == 7500, "No auto-sales")
	check(not store.sale(ids[1]), "Cannot skip the line")
	check(store.sale(ids[0]) and not store.sale(ids[0]), "First payment once")
	visitors.step(0.2)
	check(not store.sale(ids[1]), "Next customer is still walking")
	check(store.offer(100) and store.data.seller.status == "counter", "Day one counteroffer")
	resume()
	check(store.offer(store.data.seller.floor), "Agree trade")
	check(store.purchase_used() and not store.purchase_used(), "Pay trade once")
	check(store.close() and not store.can_finalize(), "Admitted visitors finish")
	resume()
	for i in [1, 2]:
		visitors.step(0.6)
		check(store.sale(ids[i]), "Serve during closing")
	visitors.step(3.0)
	check(store.finalize() and not store.finalize(), "Close once")
	check(store.data.cash == 12700 and store.data.margin == 3500 and store.data.rep == 7,
		"$75 + $60 sales - $8 trade, $35 merchandise margin")
	resume()
	check(store.advance() and not store.advance(), "Advance once")
	check(store.upgrade("rack") and not store.upgrade("rack") and store.capacity() == 16, "Real capacity")
	check(store.pick("7") and store.data.items["7"].kind == "used", "Trade-in available")
	check(store.price(1600) and store.stock(), "Display used copy")


func growth() -> void:
	# Fulfil the actual forecast using shelf stock, starter leftovers or orders.
	for day in range(2, 13):
		var wanted: Array = store.demand()
		var used := []
		for product in wanted:
			var found := false
			for id in store.data.items:
				var item: Dictionary = store.data.items[id]
				if id not in used and item.product == product:
					used.append(id)
					if item.location != "shelf":
						display(id)
					found = true
					break
			if not found:
				var copy_id := str(store.data.next_id)
				check(store.order(product, 1) and store.receive(), "Restock " + product)
				if failures > 0:
					return
				used.append(copy_id)
				display(copy_id)
		check(store.open(), "Open day %d" % day)
		for product in wanted:
			visitors.step(9.0)
			if store.data.queue.is_empty():
				check(false, "Buyer for " + product)
				return
			var id: String = store.data.queue.front()
			check(store.data.customers[id].product == product and store.sale(id), "Sales follow forecast")
		check(store.close(), "Cancel unresolved trade")
		visitors.step(4.0)
		var cash: int = store.data.cash
		check(store.finalize() and store.data.cash == cash - (15000 if day == 7 else 0), "Weekly rent")
		resume()
		check(store.advance(), "Continue past day seven")
		for key in store.upgrades:
			if key not in store.data.upgrades and store.data.rep >= store.upgrades[key].rep \
					and store.data.cash >= store.upgrades[key].cost + 22000:
				var count: int = store.demand().size()
				check(store.upgrade(key), "Purchase " + key)
				if key == "demo":
					check(store.demand().size() == count + 2, "Demo attracts more shoppers")
	check(store.data.day == 13 and store.capacity() == 32 and store.data.rep == 100, "Mature store")
	check(not store.data.items.has("7"), "Used copy actually sold")


func losses() -> void:
	store = Store.new()
	visitors = Visitors.new(store)
	store.receive()
	store.pick("1")
	store.price(99999)
	store.stock()
	store.open()
	visitors.step(13.5)
	check(store.data.missed == 2 and store.data.items["1"].location == "shelf",
		"Missing stock and overpricing both cost sales")
	store.close()
	visitors.step(5.0)
	check(store.finalize(), "Drain after cancellations")
	for day in range(2, 8):
		check(store.advance() and store.open() and store.close() and store.finalize(), "Empty day")
	check(store.data.phase == "bankrupt" and store.data.cash == 7500 and store.data.rent == 15000,
		"Unpaid rent and cash preserved")
	resume()
	var bad := path + ".broken"
	var output := FileAccess.open(bad, FileAccess.WRITE)
	output.store_string('{"version":1}')
	output.close()
	var before: Dictionary = store.data.duplicate(true)
	check(not store.load_from(bad) and store.data == before and not store.save_to(bad),
		"Reject malformed checkpoint without overwriting")


func capacity_and_recovery() -> void:
	store = Store.new()
	visitors = Visitors.new(store)
	check(not store.order("tide", 12) and store.data.cash == 7500, "No partial order")
	check(store.order("tide", 1) and store.order("curb", 2) and store.receive(),
		"Multiple deliveries during prep")
	for i in range(1, 9):
		display(str(i))
	check(store.pick("9") and store.price(1800) and not store.stock()
		and store.data.carried == "9", "Full shelf retains held case")
	resume()
	check(store.pick("") and store.pick("1") and store.pick("")
		and store.pick("9") and store.stock() and store.data.items["9"].slot == 0,
		"Replace one copy without losing its price or reusing a full slot")
	var bad := path + ".duplicate"
	var edited: Dictionary = store.data.duplicate(true)
	edited.items["9"].slot = edited.items["2"].slot
	var file := FileAccess.open(bad, FileAccess.WRITE)
	file.store_string(JSON.stringify(edited))
	file.close()
	check(not store.load_from(bad) and store.data.items["9"].slot == 0,
		"Reject duplicate shelf slots without changing live state")
	check(store.open(), "Open after failed load")
	visitors.step(8.0)
	check(store.data.seller.status == "arriving" and store.close(), "Close during trade arrival")
	resume()
	visitors.step(4.0)
	check(store.data.seller.t == 0 and not store.offer(500), "Dismissed seller leaves")


func _initialize() -> void:
	first_shift()
	if failures == 0:
		growth()
	losses()
	capacity_and_recovery()
	print("First-person shop: %d checks, %d failed" % [checks, failures])
	quit(int(failures > 0))
