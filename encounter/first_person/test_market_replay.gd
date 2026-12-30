extends "res://scripts/fair_market.gd"
## Challenge the first post-January week through the actual checkpoint writer.
## godot --headless --path encounter --script res://first_person/test_market_replay.gd


func reopen(path: String) -> bool:
	var restored = Store.new()
	if not check(shop.save_to(path) and restored.load_from(path), "save and reopen"):
		return false
	shop = restored
	return true


func notices() -> Dictionary:
	var visible := {}
	for product in shop.catalog:
		if shop.catalog[product].type == "Game":
			visible[product] = Market.public_quote(shop.data, product)
	return visible


func exercise() -> void:
	policy = "guide"
	run(2001, 28, false)
	if failed or not check(shop.advance() and shop.data.day == 29, "earned month"):
		return
	var path := "user://market-replay-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not reopen(path):
		return
	var start: Dictionary = shop.data.duplicate(true)
	var ads := notices()
	prepare()
	var shelf: String = shop.data.items.keys().filter(
		func(id): return shop.data.items[id].location == "shelf").front()
	var unit: Dictionary = shop.data.items[shelf]
	var price: int = unit.price
	var slot: int = unit.slot
	for step in [100, 0, -100, 0]:
		check(shop.pick(shelf) and shop.price(price + step) and shop.stock(slot), "reprice")
		check(notices() == ads, "sticker and research do not redraw rivals")
	if not reopen(path):
		return
	check(notices() == ads and shop.data.items[shelf].price == price, "same morning")
	check(not shop.retry_week(path), "cannot replay a solvent morning")
	# Tie up real cash in physical copies, then miss a week of service.
	while shop.data.cash >= shop.RENT:
		if not check(shop.order("curb", 1), "overbuy Curb"):
			return
	for day in range(29, 36):
		if shop.data.items.values().any(func(item): return item.location == "box"):
			check(shop.receive(), "receive surplus")
		if not check(shop.open() and shop.close() and shop.finalize(), "close without service"):
			return
		if day < 35:
			check(shop.advance(), "advance")
	if not check(shop.data.phase == "bankrupt" and not shop.advance(), "unpaid close freezes time"):
		return
	print("Failed day 35 with ", shop.data.cash, " cents and ", inventory(), " cents in stock")
	if not reopen(path) or not check(shop.retry_week(path), "replay week"):
		return
	check(shop.data == start and notices() == ads, "full rollback including offers and money")
	if not reopen(path):
		return
	check(shop.data == start and not shop.retry_week(path), "cannot stack weekly resets")
	# The recovered path and an uninterrupted opening must earn identical results.
	for day in range(29, 36):
		prepare()
		if not check(shop.open(), "admit"):
			return
		accelerated()
		if not shop.data.hold and shop.request_name():
			check(shop.pin(shop.request_name()), "pickup")
		if not check(shop.close() and shop.finalize() and shop.advance(), "paid close"):
			return
	if not reopen(path):
		return
	var recovered: Dictionary = shop.data.duplicate(true)
	var saved_shop = shop
	run(2001, 35, false)
	check(shop.advance() and shop.data == recovered, "same exact shop after uninterrupted service")
	shop = saved_shop
	prepare()
	check(shop.data.day == 36 and shop.open(), "receive and admit")
	accelerated()
	check(shop.data.sold > 0, "next sale")
	print("Recovered day 36 with ", recovered.cash, " cents and ", recovered.total_sold, " units sold")


func pricing_rules() -> void:
	shop = Store.new()
	var d: Dictionary = shop.data
	for rule in ["pricing", "selective"]:
		policy = rule
		quotes = {"curb":{"featured":true,"mainstream":1400,"signal":"wanted","cause":"Weekend clearance"}}
		d.day = 28
		check(sticker("1") == 2000, "protect January")
		d.day = 29
		check(sticker("1") == 2200, "test interest on an unreserved copy")
		d.hold = {"unit":"1"}
		check(sticker("1") == 2000 and sticker("4") == 2200, "protect the promised unit only")
		d.hold = {}
		quotes.curb.featured = false
		quotes.curb.mainstream = 0
		quotes.curb.specialist = 1300
		check(sticker("1") == 2200, "used ad is not a competing new box")
		quotes.curb.mainstream = 1450
		check(sticker("1") == 1400, "match clearance in reachable dollar steps")
		quotes.curb.mainstream = 1300
		check(sticker("1") == 2000, "protect half the guide spread")


func _initialize() -> void:
	pricing_rules()
	exercise()
	print("Market replay ", "FAIL" if failed else "PASS")
	quit(int(failed))
