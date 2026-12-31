extends "res://scripts/profile_shop.gd"

# Repeat the identical synthetic workload in one process. Include closing,
# the three settlements, checkpoint and first cup draw in the entry time.
func run():
	if DisplayServer.get_name() == "headless":
		return fail("Run this probe with a rendering display.")
	var args := OS.get_cmdline_user_args()
	if args and not (args.size()==1 and args[0]=="--opening" or args.size()==2 and args[0]=="--earned"):
		return fail("Use no options, --opening or --earned <absolute pre-cup.json path>.")
	for n in 6:
		output = ProjectSettings.globalize_path("user://cup-trial-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
		if DirAccess.make_dir_absolute(output)!=OK:
			return fail("Cannot create a fresh trial directory.")
		session = Shop.instantiate()
		session.save_path = output.path_join("synthetic.json")
		if args:
			if args[0]=="--earned" and DirAccess.copy_absolute(args[1],session.save_path)!=OK:
				return fail("Cannot copy the earned checkpoint.")
			if not await measure_controls(n,args[0]=="--earned"):
				return fail("Failed control, checkpoint, outcome or focus check in trial "+str(n))
		elif not await measure_busy(n):
			return fail("Busy trial failed: "+str(n))
		session.queue_free()
		for i in 5: await RenderingServer.frame_post_draw
	print("Six trials completed")
	quit()


func measure_busy(n: int) -> bool:
	if not prepare():
		return reject("Cannot prepare queue.")
	var t0 := Time.get_ticks_usec()
	root.add_child(session)
	await RenderingServer.frame_post_draw
	var first := Time.get_ticks_usec() - t0
	for i in 60: await RenderingServer.frame_post_draw
	if session.paused or not root.has_focus():
		return reject("Lost focus before run")
	var memory := OS.get_static_memory_usage()
	var stock = session.shop.stock
	var start := Time.get_ticks_usec()
	if not start_cup(): return reject("Missing guests")
	var built := Time.get_ticks_usec() - start
	if session.shop.stock != stock: return reject("Rebuilt unchanged display during payment")
	for id in session.store.data.items:
		if (session.store.data.items[id].location == "shelf") != session.shop.slots.has(id):
			return reject("Invalid floor stock after checkout")
	session.save_progress()
	await RenderingServer.frame_post_draw
	var elapsed := Time.get_ticks_usec() - start
	if session.paused or session.failed_save:
		return reject("Focus or save failure.")
	print("TRIAL ",n," start_us ",first," close_us ",built," entry_us ",elapsed,
		" bytes ",memory," ",OS.get_static_memory_usage()," ",session.shop.league.build_us)
	for i in 30: await RenderingServer.frame_post_draw
	return settle(session.store)


func next_sale(store) -> bool:
	if not store.advance() or not store.save_to(session.save_path):
		return false
	var resumed := Store.new()
	if not resumed.load_from(session.save_path):
		return false
	if resumed.data.items.values().any(func(x): return x.location == "box") and not resumed.receive():
		return false
	if not resumed.open():
		return false
	var visitors := Visitors.new(resumed)
	var day := resumed.data
	for tick in 1200:
		visitors.step(0.25)
		if day.queue:
			var id: String = day.queue.front()
			var customer = day.customers[id]
			if customer.settled:
				for unit in customer.basket:
					if not resumed.scan(id):
						return false
				return resumed.sale(id) and day.receipts.size() == 1 and resumed.save_to(session.save_path)
	return false


func reject(reason: String) -> bool:
	push_error(reason)
	return false


func press(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func budget() -> Dictionary:
	return {"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"texture_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"static_bytes":OS.get_static_memory_usage()}


func wait_for_input() -> bool:
	return not session.paused and not session.failed_save


func before_entry():
	pass


func after_entry(_result: Dictionary, _start: int):
	pass


func intervals(count: int) -> Dictionary:
	var times := PackedInt64Array()
	var previous := Time.get_ticks_usec()
	for i in count:
		await RenderingServer.frame_post_draw
		var frame := Time.get_ticks_usec()
		times.append(frame-previous)
		previous = frame
	return frames(times)


# The earned fixture is saved after the last visitor leaves. Use the visible
# Close shop shortcut so its checkpoint, UI and first draw are all on the clock.
func measure_controls(n: int, earned: bool) -> bool:
	var start := Time.get_ticks_usec()
	root.add_child(session)
	await RenderingServer.frame_post_draw
	var first := Time.get_ticks_usec()
	if not await wait_for_input() or session.store.needs_load(session.save_path):
		return false
	var result := {"trial":n,"first_us":first-start}
	if n==0:
		result.engine_to_draw_us = first
	result.shop = await intervals(60)
	result.budget = budget()
	if not root.has_focus() or session.paused or not session.hud.primary:
		return false
	if earned:
		var d = session.store.data
		if d.event!="cup" or d.booked!=12 or d.demo.size()!=4 or session.hud.primary.text!="Close shop":
			return reject("Expected a fully attended cup, ready to close.")
		result.prepared_us = session.shop._reserved.build_us.duplicate()
		before_entry()
		var t := Time.get_ticks_usec()
		press(KEY_E)
		result.handler_us = Time.get_ticks_usec()-t
		await RenderingServer.frame_post_draw
		result.entry_us = Time.get_ticks_usec()-t
		after_entry(result,t)
		if not session.shop.league or not session.store.event_active():
			return false
		var primary = session.hud.primary
		if not primary or primary.text!="Race a lap" or not primary.is_visible_in_tree() or primary.disabled:
			return reject("Lap unavailable on the first race frame.")
		result.total_build_us = session.shop.league.build_us
	elif session.store.data.day!=1 or session.store.data.cash!=7500:
		return false
	var response := Time.get_ticks_usec()
	press(KEY_ESCAPE)
	await RenderingServer.frame_post_draw
	result.desk_us = Time.get_ticks_usec()-response
	if session.hud.page!="Desk" or not root.has_focus():
		return reject("Desk did not respond.")
	press(KEY_ESCAPE)
	await RenderingServer.frame_post_draw
	if session.hud.page:
		return false
	if earned:
		result.cup = await intervals(30)
		result.event_budget = budget()
		if not settle(session.store):
			return false
	if session.paused or session.failed_save or not root.has_focus():
		return false
	print("ROUTE ",JSON.stringify(result))
	return true


func settle(st) -> bool:
	var gear = st.data.demo.duplicate()
	var before = st.data.cash
	var league = session.shop.league
	if league.positions.size()!=12 or league._feeds.size()!=2:
		return reject("Incomplete cup.")
	for feed in league._feeds:
		if feed.distance<=0.0:
			return reject("Stalled event.")
	if not st.finish_event() or st.data.cash!=before+8400 or st.finish_event() or not st.finalize():
		return reject("Payout failed.")
	for id in gear:
		if st.data.items[id].location!="backroom":
			return reject("Gear missing.")
	session.refresh()
	if not next_sale(st):
		return reject("Could not resume and serve the next buyer.")
	return true
