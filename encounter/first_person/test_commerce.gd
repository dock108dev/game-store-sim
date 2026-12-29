extends SceneTree
## Public Store / Visitors commands, with disposable checkpoints and seed 7.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
const Regulars = preload("res://first_person/regulars.gd")
var store
var path := "user://commerce-%d.json" % Time.get_ticks_usec()
var failures := 0
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("%s %s" % [message, store.error])


func resume() -> void:
	var copy = Store.new()
	check(store.save_to(path), "Save")
	check(copy.load_from(path), "Reload " + copy.error)
	check(copy.data == store.data, "Resume the same inventory, reservations and ledger")
	store = copy


func catalog() -> void:
	store = Store.new()
	var counts := {}
	var names := {}
	var art := {}
	for id in store.catalog:
		var product: Dictionary = store.catalog[id]
		counts[product.type] = counts.get(product.type, 0) + 1
		check(product.name != "" and not names.has(product.name), "Unique name " + id)
		check(product.art != "" and not art.has(product.art), "Unique art key " + id)
		check(product.cost > 0 and product.reference > product.cost and product.release in range(1, 28),
			"Wholesale, margin and launch " + id)
		for part in product.accessories:
			check(store.catalog[part].platform == product.platform
				and store.catalog[part].type == "Accessory", "Accessory fits " + id)
		names[product.name] = true
		art[product.art] = true
	check(counts == {"Game":24, "Console":3, "Accessory":15, "Print":4, "Care":2}, "Assortment")
	check(store.catalog.gx.contents == ["pad", "power", "av"] and store.catalog.gx.width == 2,
		"GX standard box and footprint")
	check("pad" in store.catalog.gx.accessories and "apad" not in store.catalog.gx.accessories
		and "apad" in store.catalog.arc.accessories and "pad" not in store.catalog.arc.accessories
		and "link" in store.catalog.zip.accessories, "Model compatibility")
	check(not store.trade_value("cells", "good", 0) and not store.trade_value("cloth", "good", 0)
		and not store.trade_value("guide", "good", 0), "Nontradeable supplies and print")
	var products := []
	var basis := 0
	for item in store.data.items.values():
		products.append(item.product)
		basis += item.cost
		check(item.location == "box" and item.slot == -1, "Nothing displayed at launch")
	check(products == ["curb","tide","orbit","curb","tide","orbit"]
		and basis == 5000 and store.data.cash == 7500, "Paid cartons")
	check(not store.order("gx", 1) and not store.order("pad", 1), "No premature order")
	check(Regulars.profile("Blair", "sold").reply != Regulars.profile("Blair", "unavailable").reply,
		"Remember a missed request")


func display(id: String, cents: int, slot: int) -> void:
	check(store.pick(id) and store.price(cents) and store.stock(slot), "Place " + id)


func friday() -> void:
	path = "user://test_commerce.gd-%d.json" % Time.get_ticks_usec()
	store = Store.new()
	store.data.seed = 7
	check(store.receive(), "Receive starter cartons")
	display("1", 2000, 0)
	check(store.open(), "Grand opening")
	Visitors.new(store).step(7)
	var alex: String = store.data.queue.front()
	check(store.scan(alex) and store.data.cash == 7500, "Scan without payment")
	resume()
	check(store.sale(alex) and not store.sale(alex) and store.data.cash == 9500, "One sale")
	check(store.close(), "Close Wednesday")
	Visitors.new(store).step(4)
	check(store.finalize() and store.advance(), "Thursday")
	check(store.order("gx", 1) and not store.order("gx", 1) and store.order("pad", 1)
		and store.receive(), "One allocation, pad arrives now")
	check(not store.pick("7") and store.data.items["7"].location == "transit", "No early sale")
	resume()
	check(store.open() and store.close() and store.finalize() and store.advance(), "Friday")
	check(store.receive() and not store.receive() and store.data.cash == 1900, "Receive GX once")
	display("7", 11000, 0)
	display("8", 1800, 2)
	display("2", 2600, 3)


func checkout() -> void:
	friday()
	check(store.occupied_spaces() == 4, "GX occupies two spaces beside pad and Tide")
	check(store.open(), "Welcome Casey")
	Visitors.new(store).step(4.5)
	var casey: String = store.data.queue.front()
	check(store.data.customers[casey].basket == ["7", "8"] and not store.scan(casey),
		"Reserve both units before reaching till")
	resume()
	Visitors.new(store).step(13)
	check(store.data.queue.size() == 2, "Next customer waits")
	var next: String = store.data.queue.back()
	check(not store.scan(next) and store.scan(casey) and not store.sale(casey), "No partial charge")
	resume()
	check(store.close() and store.scan(casey) and not store.scan(casey), "Scan each physical unit once")
	resume()
	store.data.items["8"].price += 100
	check(not store.sale(casey) and store.data.queue.front() == casey and store.data.cash == 1900,
		"Changed total denies payment without partial sale")
	store.data.items["8"].price -= 100
	check(store.sale(casey) and store.data.cash == 14700 and store.data.margin == 5200,
		"GX and pad earn $52")
	resume()
	check(not store.sale(casey) and store.data.receipts.size() == 1
		and store.data.receipts[0].cost == 7600 and store.data.receipts[0].total == 12800
		and store.data.receipts[0].lines.map(func(i): return i.id) == ["7","8"], "Paid resume")
	check(not store.scan(next), "Wait for next shopper")
	Visitors.new(store).step(1)
	check(store.scan(next) and store.sale(next), "Serve next shopper during close")


func conflicts() -> void:
	friday()
	check(store.open(), "Friday conflict setup")
	var start: Dictionary = store.data.duplicate(true)
	var ids: Array = store.data.customers.keys()
	var casey: String = ids[0]
	# Vary only one input per rejection fixture.
	for variant in ["missing", "arc", "budget"]:
		store.data = start.duplicate(true)
		var buyer: Dictionary = store.data.customers[casey]
		buyer.state = "browsing"
		match variant:
			"missing": store.data.items.erase("8")
			"arc":
				buyer.addon = "apad"
				store.data.items["8"].product = "apad"
			"budget": buyer.budget = 12799
		var before: Dictionary = store.data.items.duplicate(true)
		check(not store.reserve(casey) and store.data.items == before and store.data.queue.is_empty(),
			"Reject " + variant + " with no partial reservation")
		check(buyer.reason == {"missing":"absent", "arc":"incompatible", "budget":"budget"}[variant], "Specific cause " + variant)
		if variant == "missing":
			store.data.items["8"] = start.items["8"].duplicate()
			check(store.miss_text(buyer) == "Missing GX Twin Pad", "Later refill cannot rewrite Casey’s reason")
			check(store._parse(JSON.stringify(store.data)).customers[casey].missing == "pad", "Missing line survives reload")
	store.data = start.duplicate(true)
	Visitors.new(store).step(7)
	var rival: Dictionary = store.data.customers[ids[1]]
	rival.product = "pad"
	rival.budget = 1800
	rival.state = "browsing"
	check(not store.reserve(ids[1]) and store.data.items["8"].location == "customer",
		"Only one buyer gets the last pad")
	check(store.scan(casey) and store.cancel_sale(casey), "Cancel partial scan")
	resume()
	check(not store.sale(casey) and store.data.receipts.is_empty() and store.data.cash == 1900
		and store.data.items["7"].slot == 0 and store.data.items["8"].slot == 2
		and store.data.items["7"].location == "shelf" and store.data.items["8"].location == "shelf",
		"Both units returned to original slots")


func _initialize() -> void:
	catalog()
	for test in [["hardware",5800,"$32.00"],["both",12700,"$10.00"]]:
		store = Store.new()
		store.data.day = 2
		store.data.cash = test[1]
		store.data.rep = 4
		var before = store.data.duplicate(true)
		check(not store.invest(test[0]) and test[2] in store.error and store.data == before, "Whole cart shortfall " + test[2])
	checkout()
	conflicts()
	print("Commerce: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
