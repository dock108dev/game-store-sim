extends "res://first_person/test_week_input.gd"
## Replay the compact counter UI with real clicks, scrolling and a scene restart.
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
	await tap("trade_")
	await capture("seller")
	await tap("compare_first")
	await capture("first")
	await tap("page_Market notes")
	await capture("market")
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
	print("Appraisal clicks ", pressed, " failures ", failures)
	quit(int(failures > 0))
