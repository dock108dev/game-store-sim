extends "res://scripts/profile_entry.gd"

# Same script as the exported shop scene. Time only the close checkpoint
# and refresh, before the league is attached to the floor.
class TimedShop extends "res://first_person/shop.gd":
	var close_save_us := 0
	var saving := 0
	var refreshing := 0
	var building_hud := 0
	var close_refresh_us := 0
	var close_hud_builds := 0
	var hud_us := PackedInt64Array()
	var previous_draw := 0
	var switch_us := -1
	var initial_msaa := -1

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
		if initial_msaa < 0:
			initial_msaa = get_viewport().msaa_3d
		if get_viewport().msaa_3d == Viewport.MSAA_DISABLED:
			if previous_draw: switch_us = now - previous_draw
			RenderingServer.frame_post_draw.disconnect(_watch_sampling)
		previous_draw = now

	func save_progress():
		var closing: bool = store.event_active() and not shop.league
		var begin := Time.get_ticks_usec()
		super.save_progress()
		saving += Time.get_ticks_usec()-begin
		if closing:
			close_save_us = Time.get_ticks_usec() - begin

	func refresh():
		var closing: bool = store.event_active() and not shop.league
		var count := hud_us.size()
		var begin := Time.get_ticks_usec()
		super.refresh()
		refreshing += Time.get_ticks_usec()-begin
		if closing:
			close_refresh_us = Time.get_ticks_usec() - begin
			close_hud_builds = hud_us.size() - count

	func refresh_hud():
		var begin := Time.get_ticks_usec()
		super.refresh_hud()
		hud_us.append(Time.get_ticks_usec() - begin)
		building_hud += hud_us[-1]


var probe
var phase := "startup"
var pre_draw := 0
var process_start := 0
var planned_pause := false
var submit_us := PackedInt64Array()


func mark_process():
	process_start = Time.get_ticks_usec()


func before_draw():
	pre_draw = Time.get_ticks_usec()


func after_draw():
	if probe.active and not planned_pause:
		submit_us.append(Time.get_ticks_usec() - pre_draw)


func before_entry():
	print("PROFILE PRE-ENTRY ",probe.snapshot())


func after_entry(result: Dictionary, start: int):
	result.until_pre_draw_us = pre_draw - start
	result.draw_us = start + result.entry_us - pre_draw
	print("PROFILE ENTRY ",probe.snapshot())


func interruption() -> String:
	if session.failed_save:
		return "persistence failure"
	if probe.fault:
		return "unexpected lifecycle transition: " + str(probe.fault)
	if session.page_hidden:
		return "rendering unavailable or interrupted"
	if session.paused:
		return "simulation paused"
	if not root.has_focus():
		return "lost focus"
	return ""


func wait_for_input() -> bool:
	# The native snapshot can arrive later than the first Godot draw.
	# Never resume a paused game here. Wait for the host to restore it.
	var deadline := Time.get_ticks_usec() + 30 * SECOND
	while not probe.ready() or interruption():
		if session.failed_save or Time.get_ticks_usec() >= deadline:
			return false
		await RenderingServer.frame_post_draw
	print("PROFILE READY ",Time.get_ticks_usec()," us ",probe.snapshot())
	probe.active = true
	return true


# Test export only. Never overwrite a business on the wrong origin.
func run():
	var storage := Store.new()
	if not await storage.acquire_web() or JavaScriptBridge.eval("localStorage.length") != 0:
		return fail("Use a fresh isolated browser profile or simulator identity.")
	probe = JavaScriptBridge.get_interface("window").profileProbe
	RenderingServer.frame_pre_draw.connect(before_draw)
	RenderingServer.frame_post_draw.connect(after_draw)
	var config = JavaScriptBridge.get_interface("window").profileConfig
	print("PROFILE START ",Engine.get_version_info().string," ",OS.get_name()," ",root.size," ",RenderingServer.get_video_adapter_name())
	if config.mode == "busy":
		await sustained(int(config.seconds))
		return
	var original: String = config.earned
	var previous := ""
	for n in 6:
		phase = "earned-" + str(n)
		submit_us.clear()
		session = TimedShop.new()
		if previous and storage._web("") != previous:
			return fail("Profile changed between trials.")
		if not storage._write(session.save_path, "", original):
			return fail("Cannot seed earned checkpoint.")
		if not await measure_controls(n, true) or interruption():
			return fail("Earned trial failed " + str(n))
		probe.active = false
		previous = storage._web("")
		var shop = JSON.parse_string(previous)
		if shop.day != 67 or shop.receipts.size()!=1:
			return fail("Expected a following sale.")
		print("PROFILE OUTCOME ",JSON.stringify({"trial":n,"day":shop.day,
			"receipts":shop.receipts.size(),"close_save_us":session.close_save_us,
			"close_refresh_us":session.close_refresh_us,"close_hud_builds":session.close_hud_builds,
			"switch_us":session.switch_us,"initial_msaa":session.initial_msaa,"final_msaa":root.msaa_3d,
			"draw":distribution(submit_us),"hud":distribution(session.hud_us)}))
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
	if session and probe != null:
		print("PROFILE DIVERGENCE ",JSON.stringify({"phase":phase,"us":Time.get_ticks_usec(),
			"fault":interruption(),"focus":root.has_focus(),"paused":session.paused,
			"hidden":session.page_hidden,"failed_save":session.failed_save,
			"viewport":str(root.size),"frame":Engine.get_process_frames(),
			"host":JSON.parse_string(probe.snapshot())}))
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
	if not await wait_for_input():
		return fail("Could not establish active shop")
	phase = "store"
	var demo_start := -1
	var demo_end := -1
	var checkout := -1
	var till := []
	var slowest := {}
	var last_sale_draw := -1
	var responses := PackedInt64Array()
	var times := PackedInt64Array()
	var gaps := PackedInt64Array()
	var updates := PackedInt64Array()
	process_frame.connect(mark_process)
	var split := -1
	var next_walk := 8 * SECOND
	var next_save := 0
	var stops := ["rack0","booth","rack3","trade","home","register"]
	var stop := 0
	var views := {}
	var leg := "opening"
	var duration := seconds * SECOND
	var interrupted := false
	var start := Time.get_ticks_usec()
	var previous := start
	var transition := -1
	while previous-start<duration:
		var elapsed := previous-start
		var failure := interruption()
		if failure:
			return fail(failure)
		if not interrupted and elapsed >= duration/4:
			# Exercise the same pause/resume handler as visibilitychange.
			# Exclude only the planned pause. Include the first resumed draw.
			planned_pause = true
			var clock = d.clock
			session.set_page_hidden(true)
			if session.failed_save: return fail("Pause checkpoint failed")
			while Time.get_ticks_usec() - previous < 2*SECOND:
				await RenderingServer.frame_post_draw
			if not session.paused or d.clock!=clock:
				return fail("Clock advanced during interruption.")
			var pause := Time.get_ticks_usec() - previous
			planned_pause = false
			session.set_page_hidden(false)
			print("PROFILE PAUSE ",pause," us")
			start += pause
			previous += pause
			interrupted = true
			continue
		var action := 0
		var command := ""
		var before := [session.saving,session.refreshing,session.building_hud]
		# Drive a real kiosk lap while the three customers hold their
		# baskets. Keep opening, steering, every demo draw and exit timed.
		if demo_start < 0 and elapsed >= SECOND:
			demo_start = times.size()
			phase = "demo"
			action = Time.get_ticks_usec()
			session.dispatch("demo","")
			if not session.demo or not session.demo.is_visible_in_tree():
				return fail("Demo unavailable")
		elif phase == "demo":
			if not session.demo or elapsed >= duration/4:
				return fail("Demo did not advance")
			if session.demo.race == session.Demo.Race.READY:
				action = Time.get_ticks_usec()
				press(KEY_LEFT)
			elif session.demo.score > 0:
				print("PROFILE DEMO ",session.demo.distance," passed ",session.demo.score)
				action = Time.get_ticks_usec()
				press(KEY_ESCAPE)
				if session.demo or d.queue.size()!=3 or d.items.size()!=40:
					return fail("Wrong shop after demo")
				demo_end = times.size()
				phase = "store"
		elif transition<0 and elapsed>=duration/2:
			transition = elapsed
			phase = "checkout"
			checkout = times.size()
			action = Time.get_ticks_usec()
			command = "close"
			session.dispatch(command,"")
		elif transition<0 and elapsed>=next_walk:
			leg = stops[stop%stops.size()]
			session.shop.travel(leg)
			stop += 1
			next_walk = elapsed + 8*SECOND
		elif transition>=0 and d.queue:
			var id: String = d.queue.front()
			var buyer: Dictionary = d.customers[id]
			if buyer.settled:
				action = Time.get_ticks_usec()
				command = "sale" if session.scan_ready() else "scan"
				session.dispatch(command, id)
		var dispatched := Time.get_ticks_usec()
		if session.failed_save: return fail("Action checkpoint failed")
		if session.shop.league and split<0:
			if d.receipts.size()!=3 or session.shop.league.positions.size()!=12 or session.shop.league._feeds.size()!=2:
				return fail("Wrong service or race workload.")
			phase = "cup"
			split = times.size()
			print("PROFILE HANDOFF ",elapsed-transition," us")
			next_save = elapsed
		if elapsed>=next_save:
			var sample_start := Time.get_ticks_usec()
			session.save_progress()
			saves.append(Time.get_ticks_usec()-sample_start)
			var point := budget()
			point.phase = phase
			point.elapsed_us = elapsed
			point.save_us = saves[-1]
			point.queue = d.queue.size()
			point.stock = d.items.size()
			point.allocated = d.demo.size()
			point.racers = 12 if session.shop.league else 0
			if session.shop.league:
				point.feed_distances = session.shop.league._feeds.map(func(feed): return feed.distance)
			point.process_seconds = Performance.get_monitor(Performance.TIME_PROCESS)
			print("PROFILE SAMPLE ",JSON.stringify(point))
			if session.failed_save or point.stock<32 or point.allocated!=4:
				return fail("Invalid shop sample.")
			next_save = elapsed+10*SECOND
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if action: responses.append(now-action)
		if checkout >= 0 and (split < 0 or command):
			var detail := {"command":command,"elapsed_us":elapsed,"interval_us":now-previous,
				"to_process_us":process_start-previous,"draw_us":now-pre_draw,
				"save_us":session.saving-before[0],"refresh_us":session.refreshing-before[1],
				"hud_us":session.building_hud-before[2],"queue":d.queue.size(),
				"receipts":d.receipts.size(),"copies":d.items.size()}
			if command:
				detail.dispatch_us = dispatched-action
				detail.input_to_draw_us = now-action
				till.append(detail)
				if command=="sale": last_sale_draw = times.size()
			if split < 0 and now-previous > slowest.get("interval_us",0):
				slowest = detail
		times.append(now-previous)
		# Include the approach, turns and arrival in each guided view.
		if phase=="store":
			if not views.has(leg):
				views[leg] = PackedInt64Array()
			views[leg].append(now-previous)
		# Splits for diagnosis only. The full draw-to-draw interval above
		# includes browser scheduling, engine physics and any long stalls.
		gaps.append(process_start-previous)
		updates.append(pre_draw-process_start)
		previous = now
	if interruption(): return fail(interruption())
	probe.active = false
	if demo_start<0 or demo_end<=demo_start or checkout<=demo_end or split<=checkout or split>=times.size() or not session.shop.league.is_processing():
		return fail("Insufficient frames.")
	process_frame.disconnect(mark_process)
	for target in views:
		views[target] = frames(views[target])
	var summary := {"views":views,"to_process":distribution(gaps),"process_to_draw":distribution(updates),
		"demo":frames(times.slice(demo_start,demo_end)),"store":frames(times.slice(0,split)), "cup":frames(times.slice(split)),
		"checkout_through_sale":frames(times.slice(checkout,last_sale_draw+1)),
		"checkout_actions":till,"checkout_slowest":slowest,
		"checkout":frames(times.slice(checkout,split)), "shopping":frames(times.slice(0,checkout)),
		"action_to_draw":distribution(responses), "draw":distribution(submit_us),
		"overall":frames(times), "saves":distribution(saves), "hud":distribution(session.hud_us),
		"switch_us":session.switch_us,"initial_msaa":session.initial_msaa,"final_msaa":root.msaa_3d}
	print("PROFILE SUMMARY ",JSON.stringify(summary))
	print("PROFILE COMPLETE")
