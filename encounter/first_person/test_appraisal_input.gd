extends "res://first_person/test_week_input.gd"
## Replay both the compact trade counter and post-January research with real clicks.
## Use --fixed-fps 30. Add -- --shots on a rendered run for review frames.
const Visitors = preload("res://first_person/visitors.gd")


func thursday() -> bool:
	# Earn a disposable checkpoint with only the original inventory and Sam's disc.
	var store = s.store
	var d: Dictionary = store.data
	d.seed = 7
	d.settings.mute = true
	check(store.receive() and store.pin("Blair"), "opening")
	for id in ["1", "2", "3"]:
		check(store.pick(id) and store.price(store.catalog[d.items[id].product].reference)
			and store.stock(), "opening display")
	check(store.open(), "admit")
	var walk = Visitors.new(store)
	for tick in 1000:
		walk.step(0.25)
		if d.seller.status == "ready":
			check(store.inspect_trade() and 800 in store.bid_choices() and store.offer(800)
				and store.purchase_used(), "buy for Blair")
		if d.queue and d.customers[d.queue.front()].settled:
			check(store.scan(d.queue.front()) and store.sale(d.queue.front()), "sell")
		if d.customers.values().all(func(c): return c.state == "gone"):
			break
	check(store.close(), "close")
	walk.step(5.0)
	check(store.finalize() and store.advance() and d.cash == 12700, "Wednesday result")
	check(store.pick("7") and store.price(1600) and store.stock() and store.open(), "Thursday")
	walk.step(11)
	return not failures and store.save_to(s.save_path)


func capture(label: String):
	if captures:
		await shot(label)


func run():
	Engine.time_scale = 4
	root.size = Vector2i(390,844)
	s = Shop.instantiate()
	s.touch = true
	out = ProjectSettings.globalize_path("user://appraisal-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	await need(DirAccess.make_dir_absolute(out) == OK, "fresh output directory")
	print("OUTPUT ", out)
	s.save_path = out.path_join("counter.json")
	await need(thursday(), "Thursday checkpoint")
	root.add_child(s)
	await frames(10)
	await need("guide" in s.hud.pickup_terms("Rae") and "guide" in s.hud.pickup_terms("Ellis"),
		"flexible requests cite guide rather than a binding amount")
	await tap("trade_")
	await capture("seller")
	await tap("compare_first")
	await capture("first")
	await tap("page_Market notes")
	await capture("market")
	await need(shows("$23") and shows("SOLD") and shows("$59") and shows("ASK")
		and not shows("Club pick through"), "dated evidence before the club column")
	await tap("page_Trade-in")
	await need(s.store.data.seller.variant.printing == 1, "selected copy survived research")
	await tap("offer_1080")
	await capture("counter")
	await tap("offer_1200")
	await tap("purchase_")
	await need(s.store.data.items["8"].cost == 1200 and s.store.data.items["8"].variant.manual,
		"one complete first printing")
	var paid: int = s.store.data.cash
	await restart()
	await need(s.store.data.cash == paid and s.store.data.items["8"].cost == 1200
		and s.store.data.items["8"].variant.manual, "paid copy after restart")
	await club_pickup()
	await pickup_order()
	await incoming_first()
	await pickup_rescue()
	print("Appraisal clicks ", pressed, " failures ", failures)
	quit(int(failures > 0))

func shows(fragment: String) -> bool:
	for label in s.hud.list.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and fragment in label.text:
			return true
	return false


func panel_fits() -> bool:
	var panel = s.hud.scroll
	var rect = panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, panel.size)
	return s.hud.list.size.x <= panel.size.x and root.get_visible_rect().grow(1).encloses(rect)


func club_pickup():
	# Isolate a post-January shift. No assumed buyers for the club pick.
	s.queue_free()
	await frames()
	s = Shop.instantiate()
	s.touch = true
	s.save_path = out.path_join("club.json")
	var d: Dictionary = s.store.data
	d.seed = 7
	d.day = 29
	d.settings.mute = true
	d.settings.large = true
	root.add_child(s)
	await frames(10)
	await tap("page_Desk")
	await tap("page_Market notes")
	var pick: String = s.store.Market.featured(d)
	var quote: Dictionary = s.store.Market.public_quote(d, pick)
	await need(panel_fits() and shows("Club pick through day 35") and shows(s.store.catalog[pick].name)
		and quote.bulletin != "" and shows(quote.bulletin), "weekly clue in compact layout")
	await capture("club-paper")
	var other := "curb" if pick != "curb" else "orbit"
	await tap("research_" + other)
	await need(shows(s.store.catalog[other].name + "  /  Day 29"), "check another title")
	await tap("research_" + pick)
	await need(shows(quote.bulletin), "shortcut back to this week's evidence")
	await tap("back_")
	await tap("page_Requests")
	var terms := "Orbit Orchard for $14"
	await need(shows(terms), "Pip states pickup price")
	await tap("pin_Pip")
	await need(panel_fits() and shows(terms) and d.hold.unit == "3", "public pickup recap")
	await capture("promise")
	await leave()
	await tap("page_Desk")
	await tap("page_Supplier")
	var cash: int = d.cash
	await tap("rush_" + pick)
	await need(cash - d.cash == quote.wholesale + s.store.EXPRESS_FEE, "express cost matches quote plus rush fee")
	await leave()
	await tap("receive_")
	await tap("page_Desk")
	await tap("page_Stock")
	await tap("pick_7")
	await tap("page_Case")
	await need(panel_fits() and shows("Club pick through day 35"), "club cue on the exact case")
	await capture("club-copy")
	await tap("research_" + pick)
	await tap("page_Case")
	var guide: int = d.items["7"].price
	await tap("adjust_1")
	await tap("back_")
	await tap("stock_")
	await need(d.items["7"].location == "shelf" and d.items["7"].price == guide + 100, "premium sticker")
	await capture("premium")
	await restart()
	d = s.store.data
	await need(d.items["7"].price == guide + 100 and d.hold.unit == "3", "separate stickers after restart")
	await tap("page_Desk")
	await tap("page_Stock")
	await tap("pick_3")
	await tap("page_Case")
	await need(shows(terms) and d.items["3"].price == 1400, "promise on held copy")
	await tap("back_")
	await tap("stock_")
	await need(s.store.open() and s.store.close() and s.store.finalize() and s.store.advance(), "pickup day")
	s.refresh()
	await tap("open_")
	var buyer := ""
	for tick in 2400:
		await process_frame
		if d.queue and d.customers[d.queue.front()].settled:
			buyer = d.queue.front()
			if d.customers[buyer].name == "Pip":
				break
			for unit in d.customers[buyer].basket:
				check(s.store.scan(buyer), "other scan")
			check(s.store.sale(buyer), "other payment")
			s.refresh()
	await need(buyer != "" and d.customers[buyer].name == "Pip" and d.customers[buyer].basket == ["3"],
		"Pip reaches the counter with the reserved copy")
	await tap("page_Desk")
	await tap("page_Requests")
	await need(shows("At checkout") and shows(terms), "no stale stocking advice")
	await capture("pickup")
	await leave()
	await tap("scan_" + buyer)
	cash = d.cash
	await tap("sale_" + buyer)
	await restart()
	await need(s.store.data.cash == cash + 1400 and s.store.data.kept == 1 and not s.store.data.hold,
		"one payment and one kept pickup after restart")
	await capture("paid")


func pickup_fixture(filename: String, stock_rally := false):
	# These branches start on rent day, before Nico asks for tomorrow’s Rally.
	s.queue_free()
	await frames()
	s = Shop.instantiate()
	s.touch = true
	s.save_path = out.path_join(filename)
	var d: Dictionary = s.store.data
	d.seed = 7
	d.day = 35
	d.cash = 17000
	d.opening_cash = d.cash
	d.settings.mute = true
	d.settings.large = true
	check(s.store.receive(), "unpack original stock")
	if stock_rally:
		await need(s.store.rush("rally") and s.store.receive() and s.store.pick("7")
			and s.store.price(s.store.catalog.rally.reference) and s.store.stock(),
			"one available Rally on the shelf")
	root.add_child(s)
	await frames(10)


func pickup_order():
	await pickup_fixture("prepay.json",true)
	var d: Dictionary = s.store.data
	var cash: int = d.cash
	var cost: int = s.store.wholesale("rally")
	await tap("page_Requests")
	await need(panel_fits() and shows("Last copy") and shows("short of $150 rent due day 35")
		and button(s.hud,"pin_Nico") and button(s.hud,"cover_Nico"), "last copy and rent exposure")
	await capture("pickup-options")
	await tap("cover_Nico")
	await need(d.hold.unit == "8" and d.items["7"].location == "shelf" and d.items["8"].location == "transit"
		and shows("Arrives day 36") and not button(s.hud,"cover_Nico"), "sellable stock and incoming promise")
	await restart()
	d = s.store.data
	await need(d.hold.unit == "8" and d.cash == cash-cost and d.items["8"].cost == cost,
		"prepaid copy and original cost survive reopening")


func incoming_first():
	await pickup_fixture("truck.json",true)
	await need(s.store.order("rally",1), "prepaid Rally arriving tomorrow")
	s.refresh()
	var cash: int = s.store.data.cash
	await tap("page_Requests")
	await need(shows("already on the truck") and shows("stays available")
		and not button(s.hud,"cover_Nico"), "use the truck without a second charge")
	await capture("free-inbound")
	await tap("pin_Nico")
	await restart()
	var d: Dictionary = s.store.data
	await need(d.hold.unit == "8" and d.cash == cash and d.items["7"].location == "shelf",
		"free pin keeps shelf stock available")


func pickup_rescue():
	await pickup_fixture("rush.json")
	var d: Dictionary = s.store.data
	await tap("page_Requests")
	await need(shows("No copy yet") and button(s.hud,"cover_Nico"), "offer a truck before promising")
	await tap("pin_Nico")
	await need(not d.hold.unit and button(s.hud,"cover_Nico"), "no automatic purchase")
	await leave()
	await need(s.store.open() and s.store.close() and s.store.finalize() and s.store.advance(),
		"rent paid without a Rally")
	s.refresh()
	var cash: int = d.cash
	var total: int = s.store.wholesale("rally") + s.store.EXPRESS_FEE
	await tap("page_Requests")
	await need(panel_fits() and shows("$4 fee") and shows("gross profit")
		and shows(s.hud.money(total)+" total cost"), "one-day rush cost and conditional profit")
	await capture("pickup-rush")
	await tap("cover_Nico")
	await need(d.hold.unit == "7" and d.items["7"].location == "box" and shows("At receiving.")
		and not button(s.hud,"cover_Nico"), "rush arrives before opening")
	await restart()
	d = s.store.data
	await need(d.cash == cash-total and d.items["7"].cost == total and d.rush_day == d.day,
		"one paid delivery after restart")
	await tap("receive_")
	await tap("page_Desk")
	await tap("page_Stock")
	await tap("pick_7")
	await tap("stock_")
	await need(d.hold.unit == "7" and d.items["7"].location == "shelf", "exact rushed copy ready for Nico")
