extends SceneTree
## Synthetic pre-launch shop, real orders and inputs. Use --fixed-fps 30.
const Shop = preload("res://first_person/shop.tscn")
var failures := 0
var scores := []
var exits := 0
var game


func _initialize():
	call_deferred("run")


func check(ok: bool, reason: String):
	if not ok:
		failures += 1
		push_error(reason)


func shot(label: String):
	if DisplayServer.get_name() != "headless" and "--shots" in OS.get_cmdline_user_args():
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://finch-" + label + ".png")
		RenderingServer.render_loop_enabled = false


func tap(button: Button):
	var bounds := button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,button.size)
	check(root.get_visible_rect().encloses(bounds), "Target visible")
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = bounds.get_center()
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func key(code: Key):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func run():
	if "--shots" in OS.get_cmdline_user_args(): RenderingServer.render_loop_enabled = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(390, 844)
	var shop = Shop.instantiate()
	shop.save_path = "user://finch-%d.json" % Time.get_ticks_usec()
	root.add_child(shop)
	var st = shop.store
	var d = st.data
	d.seed = 7
	d.settings.mute = true
	d.day = 19
	d.cash = 32000
	d.opening_cash = d.cash
	check(st.receive() and st.order("zip", 1) and not st.order("turbo", 1), "Order Zip before launch")
	check(st.open() and st.close() and st.finalize() and st.advance(), "Wait for delivery")
	check(st.order("turbo", 1) and st.receive() and st.can_fly(), "Launch day cartridge")
	shop.save_progress()
	shop.refresh()
	shop.act("page", "Handhelds")
	await shot("board")
	var untouched = d.duplicate(true)
	for stale in ["", "unknown", "FINCH"]:
		shop.act("handheld", stale)
	shop.act("outdated_action", "")
	shop.finch_result(12, null)
	shop.leave_finch(null)
	check(shop.demo == null and shop.hud.page == "Handhelds" and d == untouched, "Stale actions leave the shop and board unchanged")
	shop.act("handheld", "finch")
	game = shop.demo
	if not game:
		push_error("Could not start Turbo Finch")
		quit(1)
		return
	game.completed.connect(func(points): scores.append(points))
	game.finished.connect(func(): exits += 1)
	for i in 3: await process_frame
	await shot("ready")
	tap(game.launch)
	tap(game.launch)
	check(game.running and game.hits.is_empty(), "Double start does not cost a ring")
	for frame in 900:
		if not game.running: break
		if game.progress >= .58 and game.hits.size() == game.gate:
			if game.gate == 0:
				await shot("boost")
				shop._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
				var before: float = game.progress
				tap(game.launch)
				await process_frame
				check(game.progress == before and game.score == 0, "Paused input ignored")
				shop._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			if game.gate == 2:
				tap(game.launch)
				await shot("hit")
			if game.gate == 4:
				root.size = Vector2i(850, 412)
				await process_frame
				await shot("wide")
			tap(game.launch)
			key(KEY_SPACE)
		await process_frame
	check(scores == [12] and game.best == 12 and not game.running, "One perfect result")
	await shot("results")
	var cold = shop.Store.new()
	check(cold.load_from(shop.save_path) and cold.data.handheld.best == 12 and cold.data.best == 0
			and cold.data.handheld.rematch == 21, "Durable Finch result before leaving. Curb unchanged")
	key(KEY_SPACE)
	for frame in 900:
		if not game.running: break
		if game.gate == 0 and game.progress >= .25 and game.hits.is_empty():
			key(KEY_SPACE)
			check(game.hits == [false], "Early attempt costs the ring")
		await process_frame
	check(scores == [12, 0] and game.best == 12, "Missed rings keep the best score")
	tap(game.launch)
	await process_frame
	key(KEY_ESCAPE)
	check(exits == 1 and scores == [12, 0], "Cancelled attempt does not post a result")
	check(shop.demo == null and shop.hud.page == "Handhelds", "Back to the board")
	await shot("rematch")
	check(cold.load_from(shop.save_path) and cold.data.handheld.best == 12, "Lesser score cannot replace best")
	print("Turbo Finch scores ", scores, " exits ", exits, " failures ", failures)
	quit(int(failures > 0))
