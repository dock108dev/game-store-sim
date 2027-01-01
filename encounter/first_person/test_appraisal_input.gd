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
	await shop_floor()
	await legacy_pickup()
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


func reveal_label(fragment: String):
	for label in s.hud.list.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and fragment in label.text:
			s.hud.scroll.ensure_control_visible(label)
			await frames(4)
			return
	await need(false,"missing "+fragment)


func shortage():
	var d: Dictionary = s.store.data
	var title := ""
	for product in s.store.catalog:
		if s.store.supply_status(product):
			title = product
			break
	await need(title != "", "day 30 supplier shortage")
	var status: String = s.store.supply_status(title)
	var previous = d.duplicate(true)
	await tap("page_Supplier")
	var order = button(s.hud,"order_" + title)
	await need(panel_fits() and order and order.disabled and shows(status), "dated shortage blocks order")
	s.hud.scroll.ensure_control_visible(order)
	await frames(4)
	await capture("shortage")
	await tap("back_")
	await tap("page_Market notes")
	if title != s.store.Market.featured(d):
		await tap("research_" + title)
	await need(shows(status) and d == previous, "research confirms shortage without spending")
	await tap("back_")


func shop_floor():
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
	await need(s.store.receive() and s.store.pick("1") and s.store.price(2000) and s.store.stock(),
		"older shelf copy")
	root.add_child(s)
	await frames(10)
	await tap("page_Desk")
	await need(not button(s.hud,"page_Requests"), "no standing pickup program")
	await tap("page_Pocket")
	await need(not button(s.hud,"page_Requests") and button(s.hud,"page_Weekly books"),
		"pocket summary leads to books")
	await tap("back_")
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
	await tap("page_Stock")
	await need(panel_fits() and shows("Bought 28 days ago") and shows("change its sticker"),
		"older shelf stock and repricing hint")
	await capture("old-stock")
	await tap("pick_1")
	await tap("page_Case")
	await tap("research_curb")
	await need(shows("printed ads") and shows("Second Spin"), "check printed competition")
	await reveal_label("Second Spin  •")
	await capture("ads")
	await tap("page_Case")
	await tap("adjust_-1")
	await tap("back_")
	await capture("markdown")
	await tap("stock_")
	await need(d.items["1"].price == 1900 and d.items["1"].location == "shelf"
		and d.items["4"].price == 0, "markdown only one copy")
	await tap("page_Desk")
	await tap("page_Supplier")
	var cash: int = d.cash
	await tap("order_" + pick)
	await tap("pay_order_")
	await need(d.cash == cash - quote.wholesale and d.items["7"].location == "transit"
		and d.items["7"].available_day == 30, "normal delivery prepayment")
	await capture("restock")
	await restart()
	d = s.store.data
	await need(d.cash == cash - quote.wholesale and d.items["7"].cost == quote.wholesale
		and d.items["1"].price == 1900, "sticker and order survive reopening")
	await need(s.store.open() and s.store.close() and s.store.finalize() and s.store.advance(), "next morning")
	s.refresh()
	await tap("receive_")
	await tap("page_Desk")
	await shortage()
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
	await need(d.items["7"].price == guide + 100 and d.items["1"].price == 1900 and not d.hold,
		"separate stickers after restart")


func legacy_pickup():
	# Old businesses can finish a promise made before the shop stopped taking these orders.
	s.queue_free()
	await frames()
	s = Shop.instantiate()
	s.touch = true
	s.save_path = out.path_join("legacy.json")
	var d: Dictionary = s.store.data
	d.day = 29
	d.seed = 7
	d.settings.mute = true
	d.settings.large = true
	d.hold = {"name":"Pip","product":"orbit","unit":"3","day":30}
	await need(s.store.receive() and s.store.save_to(s.save_path), "old reservation")
	root.add_child(s)
	await frames(10)
	d = s.store.data
	await tap("page_Desk")
	await tap("page_Requests")
	var terms := "Orbit Orchard for $14"
	await need(panel_fits() and shows(terms) and d.hold.unit == "3", "existing pickup recap")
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
	var cash: int = d.cash
	await tap("sale_" + buyer)
	await restart()
	await need(s.store.data.cash == cash + 1400 and s.store.data.kept == 1 and not s.store.data.hold,
		"one payment and one kept pickup after restart")
	await capture("paid")
