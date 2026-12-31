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
		and "stand" in store.catalog.zip.accessories, "Model compatibility")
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


func casey_return() -> void:
	# Continue the paid Friday fixture. Sunday brings an unrelated Save 8 visit.
	Visitors.new(store).step(12)
	check(store.finalize() and store.advance(), "Saturday after the set sale")
	for day in range(4,9):
		check(store.open() and store.close() and store.finalize() and store.advance(), "Skip day "+str(day))
	resume()
	var d = store.data
	check(d.day==9 and d.history.get("Casey")=="cancelled", "Missed Sunday card after paid GX")
	var wants_set = func(): return Regulars.roster(store).any(func(row): return row.name=="Casey" and row.product=="gx")
	check(not wants_set.call(), "A failed card pickup cannot undo a paid console")
	# Isolate ownership from refund liquidity after Tuesday rent.
	d.cash += 11000
	d.opening_cash += 11000
	check(Store.Service.refund(store,"7","day3-00"), "Return the GX to the store")
	resume()
	check(wants_set.call(), "Unresolved GX need can return without a retained console")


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


# Match a real seeded single-item buyer after release for every line. Isolate
# each shelf with a funded synthetic prior day. No admission depends on stock.
func restock_matrix() -> void:
	var matches := {}
	store = Store.new()
	store.data.day = 28
	store.data.rep = 40
	for seed_value in range(1, 801):
		store.data.seed = seed_value
		store.data.day = 28 + seed_value % 14
		for row in Regulars.roster(store):
			if row.addon or row.used_only or row.product in matches or row.budget < store.catalog[row.product].reference:
				continue
			matches[row.product] = [store.data.day, seed_value, row.name]
		if matches.size() == 48:
			break
	for product in store.catalog:
		check(matches.has(product), "A real repeat buyer for " + product)
		if product not in matches:
			continue
		store = Store.new()
		var d: Dictionary = store.data
		var match_row: Array = matches[product]
		d.seed = match_row[1]
		d.day = match_row[0] - 1
		d.rep = 40
		d.cash = 50000
		d.opening_cash = d.cash
		var title: Dictionary = store.catalog[product]
		check(store.order(product, 1) and store.receive() and store.open(), "Reorder " + product)
		# Release-day stock comes on the launch truck. Other lines arrive tomorrow.
		var launch: bool = title.release == d.day
		check(d.items["7"].location == ("backroom" if launch else "transit"), "Delivery window " + product)
		check(store.close() and store.finalize() and store.advance(), "Next day " + product)
		if not launch:
			check(store.receive(), "Truck arrives " + product)
		display("7",title.reference,0)
		check(store.open(), "Open for refill buyer")
		var key := ""
		for buyer in d.customers:
			var c = d.customers[buyer]
			if c.product == product and c.name == match_row[2] and not c.used_only and not c.addon:
				key = buyer
				break
		check(not key.is_empty(), "Stable need " + product)
		if not key:
			continue
		var customer = d.customers[key]
		customer.state = "browsing"
		check(store.reserve(key), "Reserve " + product)
		customer.t = 1.0
		customer.line = 0.0
		customer.settled = true
		check(store.scan(key) and store.sale(key) and not store.sale(key), "Pay " + product)
		check(d.receipts.size() == 1 and d.receipts[0].lines[0].id == "7" and d.margin == title.reference-title.cost, "Reconcile " + product)
		check(not store._parse(JSON.stringify(d)).is_empty(), "Reopen " + product)
		print("REORDER ",[product, d.day, d.seed, customer.name, title.width, title.cost, title.reference])


func january() -> void:
	store = Store.new()
	store.data.seed = 7
	store.data.day = 10
	check(not store.order("worm",1) and not store.order("arc",1), "Reject premature releases")
	check(store.order("zip",1) and store.receive(), "Zip pocket launch")
	store.data.day = 11
	check(store.order("worm",2) and store.order("stand",1) and store.receive(), "Two games and a stand")
	display("8",2700,0)
	display("10",1100,1)
	var kit = Regulars.roster(store)[0]
	check(kit.name == "Kit" and not store.selection(kit), "One cartridge cannot fill both requests")
	display("9",2700,2)
	check(store.open(), "Meet Kit")
	Visitors.new(store).step(7)
	check(store.data.queue == ["day11-00"], "Reach the till")
	var buyer := "day11-00"
	check(store.data.customers[buyer].basket == ["8","9","10"], "Three distinct IDs")
	check(store.scan(buyer) and store.scan(buyer) and not store.sale(buyer), "Wait for the stand")
	check(not store._parse(JSON.stringify(store.data)).is_empty(), "Resume at the last item")
	check(store.scan(buyer) and store.sale(buyer) and not store.sale(buyer), "One $65 sale")
	check(store.data.revenue == 6500 and store.data.margin == 3400 and store.data.receipts[0].lines.size() == 3, "Kit receipt")
	check(not store._parse(JSON.stringify(store.data)).is_empty(), "Save three-line receipt")

	store = Store.new()
	store.data.day = 9
	check(store.receive(), "Budget alternative")
	display("1",2000,0)
	check(store.open(), "Visit a second time")
	var key: String = store.data.customers.keys().filter(func(k): return store.data.customers[k].name == "Harper")[0]
	var visitor = store.data.customers[key]
	check(visitor.name == "Harper" and visitor.product == "rally" and store.selection(visitor) == ["1"], "Cheaper GX racer")
	Visitors.new(store).step(18)
	check(store.scan(key) and store.sale(key) and store.data.receipts[0].lines[0].product=="curb","Accept Curb")
	check(not store._parse(JSON.stringify(store.data)).is_empty(), "Reopen substitute receipt")
	check(not store._compatible({"name":"Dale","product":"arc","addon":"pad","used_only":false},[{"product":"arc"},{"product":"pad"}]), "Arc rejects GX accessory")


func second_choice() -> void:
	store = Store.new()
	var d: Dictionary = store.data
	d.seed = 7
	d.day = 18
	d.cash = 50000
	d.opening_cash = d.cash
	d.rep = 40
	check(store.upgrade("mat") and store.order("arc",1) and store.order("gx",1) and store.receive() and store.open(), "Open a test mat")
	d.seller.status = "ready"
	check(store.inspect_trade() and store.offer(d.seller.floor) and store.purchase_used(), "Test Sam’s GX")
	check(store.close() and store.finalize() and store.advance(), "Next day")
	check(store.receive(), "Two new alternatives")
	display("9",8800,0)
	display("7",9500,2)
	display("8",8000,4)
	check(store.open(), "Welcome Quinn")
	var key := "day19-00"
	var c = d.customers[key]
	check(c.name=="Quinn" and store.selection(c)==["9"], "Only the used good GX qualifies")
	check(not store._compatible(c,[d.items["8"]]), "Reject discounted new GX")
	check(not store._compatible(c,[d.items["9"].merged({"condition":"fair"},true)]), "Reject worn set")
	d.items["7"].price = 8900
	check(store.selection(c)==["7"], "Affordable requested Arc wins")
	d.items["7"].price = 9500
	Visitors.new(store).step(7)
	check(store.scan(key), "Scan substitute")
	resume()
	check(store.sale(key) and store.data.receipts[0].lines[0].id=="9", "Ring up the exact GX")
	resume()
	var invitations := []
	for day in [29,31,33,35]:
		store.data.day = day
		invitations.append(Store.Campaign.poster(store))
	check(invitations==["TIME TRIAL\nASK JO","JO’S LEAGUE\nASK JO","MALL CUP\nASK JO","TIME TRIAL\nASK JO"] and not store.data.event, "Rotate invitations without booking")


func _initialize() -> void:
	second_choice()
	restock_matrix()
	january()
	catalog()
	for test in [["hardware",5800,"$32.00"],["both",12700,"$10.00"]]:
		store = Store.new()
		store.data.day = 2
		store.data.cash = test[1]
		store.data.rep = 4
		var before = store.data.duplicate(true)
		check(not store.invest(test[0]) and test[2] in store.error and store.data == before, "Whole cart shortfall " + test[2])
	checkout()
	casey_return()
	conflicts()
	print("Commerce: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
