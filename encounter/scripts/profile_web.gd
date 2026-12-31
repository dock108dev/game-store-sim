extends "res://scripts/profile_entry.gd"

# Same script as the exported shop scene. Time only the close checkpoint
# and refresh, before the league is attached to the floor.
class TimedShop extends "res://first_person/shop.gd":
	var close_save_us := 0
	var close_refresh_us := 0
	var close_hud_builds := 0
	var hud_us := PackedInt64Array()
	var previous_draw := 0
	var switch_us := -1

	func _enter_tree():
		RenderingServer.frame_post_draw.connect(_watch_sampling)

	func _watch_sampling():
		# Registered before the floor. The first interval with MSAA off
		# includes the cost of changing the framebuffer.
		var now := Time.get_ticks_usec()
		if not shop.camera.environment or not shop.lights.is_inside_tree():
			RenderingServer.frame_post_draw.disconnect(_watch_sampling)
			print("PROFILE FAILED missing shop lighting")
			return
		if get_viewport().msaa_3d == Viewport.MSAA_DISABLED:
			if previous_draw: switch_us = now - previous_draw
			RenderingServer.frame_post_draw.disconnect(_watch_sampling)
		previous_draw = now

	func save_progress():
		var closing: bool = store.event_active() and not shop.league
		var begin := Time.get_ticks_usec()
		super.save_progress()
		if closing:
			close_save_us = Time.get_ticks_usec() - begin

	func refresh():
		var closing: bool = store.event_active() and not shop.league
		var count := hud_us.size()
		var begin := Time.get_ticks_usec()
		super.refresh()
		if closing:
			close_refresh_us = Time.get_ticks_usec() - begin
			close_hud_builds = hud_us.size() - count

	func refresh_hud():
		var begin := Time.get_ticks_usec()
		super.refresh_hud()
		hud_us.append(Time.get_ticks_usec() - begin)


# Test export only. Never overwrite a business on the wrong origin.
func run():
	var storage := Store.new()
	if not await storage.acquire_web() or JavaScriptBridge.eval("localStorage.length") != 0:
		return fail("Use a fresh isolated browser profile or simulator identity.")
	var config = JavaScriptBridge.get_interface("window").profileConfig
	print("PROFILE START ",Engine.get_version_info().string," ",OS.get_name()," ",root.size," ",RenderingServer.get_video_adapter_name())
	if config.mode == "busy":
		await sustained(int(config.seconds))
		return
	var original: String = config.earned
	var previous := ""
	for n in 6:
		session = TimedShop.new()
		if previous and storage._web("") != previous:
			return fail("Profile changed between trials.")
		if not storage._write(session.save_path, "", original):
			return fail("Cannot seed earned checkpoint.")
		if not await measure_controls(n, true):
			return fail("Earned trial failed " + str(n))
		previous = storage._web("")
		var shop = JSON.parse_string(previous)
		if shop.day != 67 or shop.receipts.size()!=1:
			return fail("Expected a following sale.")
		print("PROFILE OUTCOME ",JSON.stringify({"trial":n,"day":shop.day,
			"receipts":shop.receipts.size(),"close_save_us":session.close_save_us,
			"close_refresh_us":session.close_refresh_us,"close_hud_builds":session.close_hud_builds,
			"switch_us":session.switch_us,
			"hud":distribution(session.hud_us)}))
		# Keep a visible intermission for WebKit's display watchdog.
		var loading := ColorRect.new()
		loading.size = Vector2(root.size.x,root.size.y/2)
		loading.color = Color("122337")
		var status := Label.new()
		status.text = "Cup trial %d of 6 complete" % (n + 1)
		loading.add_child(status)
		root.add_child(loading)
		session.queue_free()
		for i in 5: await RenderingServer.frame_post_draw
		if n<5: loading.free()
	print("PROFILE COMPLETE")


func fail(reason: String):
	print("PROFILE FAILED ", reason)
	push_error(reason)


func sustained(seconds: int):
	session = TimedShop.new()
	if not prepare():
		return fail("Could not prepare the expanded shop.")
	var t := Time.get_ticks_usec()
	root.add_child(session)
	await RenderingServer.frame_post_draw
	var d: Dictionary = session.store.data
	if session.failed_save or d.queue.size()!=3 or d.seller.status!="ready" or d.items.size()!=40:
		return fail("Wrong starting shop.")
	print("PROFILE SHOP ",Time.get_ticks_usec()-t, " us")
	for i in 5: await RenderingServer.frame_post_draw
	var times := PackedInt64Array()
	var split := -1
	var next_walk := 8 * SECOND
	var next_save := 0
	var stops := ["rack0","booth","rack3","trade","home","register"]
	var stop := 0
	var duration := seconds * SECOND
	var interrupted := false
	var start := Time.get_ticks_usec()
	var previous := start
	var transition := -1
	while previous-start<duration:
		var elapsed := previous-start
		if session.paused or session.failed_save or not root.has_focus():
			return fail("Focus or save failure.")
		if not interrupted and elapsed >= duration/4:
			# Exercise the same pause/resume handler as visibilitychange.
			# Count neither pause nor resumption in active frame times.
			var clock = d.clock
			session.set_page_hidden(true)
			while Time.get_ticks_usec() - previous < 2*SECOND:
				await RenderingServer.frame_post_draw
			if not session.paused or d.clock!=clock:
				return fail("Clock advanced during interruption.")
			session.set_page_hidden(false)
			await RenderingServer.frame_post_draw
			var pause := Time.get_ticks_usec() - previous
			print("PROFILE PAUSE ",pause," us")
			start += pause
			previous += pause
			interrupted = true
			continue
		if transition<0 and elapsed>=duration/2:
			transition = elapsed
			session.dispatch("close","")
		if transition<0 and elapsed>=next_walk:
			session.shop.travel(stops[stop%stops.size()])
			stop += 1
			next_walk = elapsed + 8*SECOND
		elif transition>=0 and d.queue:
			var id: String = d.queue.front()
			var buyer: Dictionary = d.customers[id]
			if buyer.settled:
				session.dispatch("sale" if session.scan_ready() else "scan", id)
		if session.shop.league and split<0:
			if d.receipts.size()!=3 or session.shop.league.positions.size()!=12 or session.shop.league._feeds.size()!=2:
				return fail("Wrong service or race workload.")
			split = times.size()
			print("PROFILE HANDOFF ",elapsed-transition," us")
			next_save = elapsed
		if elapsed>=next_save:
			var sample_start := Time.get_ticks_usec()
			session.save_progress()
			saves.append(Time.get_ticks_usec()-sample_start)
			var point := budget()
			point.elapsed_us = elapsed
			point.save_us = saves[-1]
			point.queue = d.queue.size()
			point.stock = d.items.size()
			point.allocated = d.demo.size()
			point.racers = 12 if session.shop.league else 0
			point.process_seconds = Performance.get_monitor(Performance.TIME_PROCESS)
			print("PROFILE SAMPLE ",JSON.stringify(point))
			if session.failed_save or point.stock<32 or point.allocated!=4:
				return fail("Invalid shop sample.")
			next_save = elapsed+10*SECOND
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(now-previous)
		previous = now
	if split<=0 or split>=times.size() or not session.shop.league.is_processing():
		return fail("Insufficient frames.")
	var summary := {"store":frames(times.slice(0,split)), "cup":frames(times.slice(split)),
		"overall":frames(times), "saves":distribution(saves), "hud":distribution(session.hud_us),
		"switch_us":session.switch_us}
	print("PROFILE SUMMARY ",JSON.stringify(summary))
	print("PROFILE COMPLETE")
