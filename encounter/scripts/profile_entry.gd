extends "res://scripts/profile_shop.gd"

# Repeat the identical synthetic workload in one process. Include closing,
# the three settlements, checkpoint and first cup draw in the entry time.
func run():
	if DisplayServer.get_name() == "headless":
		return fail("Run this probe with a rendering display.")
	for n in 6:
		output = ProjectSettings.globalize_path("user://cup-trial-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
		DirAccess.make_dir_absolute(output)
		session = Shop.instantiate()
		session.save_path = output.path_join("synthetic.json")
		if not prepare():
			return fail("Cannot prepare queue.")
		var t0 := Time.get_ticks_usec()
		root.add_child(session)
		await RenderingServer.frame_post_draw
		var first := Time.get_ticks_usec() - t0
		for i in 60: await RenderingServer.frame_post_draw
		if session.paused or not root.has_focus():
			return fail("Lost focus before run")
		var memory := OS.get_static_memory_usage()
		var stock = session.shop.stock
		var start := Time.get_ticks_usec()
		if not start_cup(): return fail("Missing guests")
		var built := Time.get_ticks_usec() - start
		if session.shop.stock != stock: return fail("Rebuilt unchanged display during payment")
		for id in session.store.data.items:
			if (session.store.data.items[id].location == "shelf") != session.shop.slots.has(id):
				return fail("Invalid floor stock after checkout")
		session.save_progress()
		await RenderingServer.frame_post_draw
		var elapsed := Time.get_ticks_usec() - start
		if session.paused or session.failed_save:
			return fail("Focus or save failure.")
		print("TRIAL ",n," start_us ",first," close_us ",built," entry_us ",elapsed,
			" bytes ",memory," ",OS.get_static_memory_usage()," ",session.shop.league.build_us)
		var st = session.store
		var gear = st.data.demo.duplicate()
		for i in 30: await RenderingServer.frame_post_draw
		if session.shop.league._feeds[0].distance <= 0.0:
			return fail("Stalled event")
		if not st.finish_event() or st.finish_event() or not st.finalize():
			return fail("Payout failed")
		for id in gear:
			if st.data.items[id].location!="backroom": return fail("Gear missing")
		session.refresh()
		if not next_sale(st):
			return fail("Could not resume and serve the next buyer")
		session.queue_free()
		for i in 5: await RenderingServer.frame_post_draw
	print("Six cup entries completed")
	quit()


func next_sale(store) -> bool:
	if not store.advance() or not store.save_to(session.save_path):
		return false
	var resumed := Store.new()
	if not resumed.load_from(session.save_path) or not resumed.open():
		return false
	var visitors := Visitors.new(resumed)
	var day := resumed.data
	for tick in 240:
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
