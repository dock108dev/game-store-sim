extends SceneTree
## Synthetic unlock fixture. Progression and conversion are separate economy checks.
## Run with --fixed-fps 30. Optional -- --shots captures the real kiosk UI.
const Shop = preload("res://first_person/shop.tscn")
const Demo = preload("res://first_person/demo.gd")
var failures := 0
var shop
var shots := false


func _initialize():
	shots = DisplayServer.get_name() != "headless" and "--shots" in OS.get_cmdline_user_args()
	call_deferred("run")


func check(ok: bool, reason: String):
	if not ok:
		failures += 1
		push_error(reason)


func view(label: String):
	if shots:
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://lap-" + label + ".png")
		RenderingServer.render_loop_enabled = false


func press(code: Key):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func click(button: Button):
	var p := button.get_global_transform_with_canvas() * (button.size / 2)
	check(root.get_visible_rect().has_point(p), "Kiosk control on screen")
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = p
		root.push_input(event, true)


func action(cmd: String, arg := ""):
	shop.act(cmd, arg)
	for i in 300:
		if shop.pending.is_empty():
			break
		await process_frame
	check(shop.pending.is_empty() and not shop.failed_save, cmd + " completed and saved")


func play_lap(game, boost: bool):
	press(KEY_SPACE)
	check(game.race == Demo.Race.RUNNING, "Start a lap")
	for frame in 900:
		if game.race != Demo.Race.RUNNING:
			break
		# Only steer and boost through public inputs. Never write score or time.
		if game.traffic[game.score] == game.target:
			press(KEY_RIGHT if game.target <= 0 else KEY_LEFT)
		if boost and game.boosts and game.boost_left == 0:
			click(game.start)
		if boost and frame == 14:
			await view("compact")
			shop._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			var frozen = [game.distance, game.score, game.target, game.elapsed, game.boost_left]
			root.size = Vector2i(1024, 700)
			press(KEY_LEFT)
			press(KEY_ESCAPE)
			for i in 4: await process_frame
			check(shop.demo == game and frozen == [game.distance, game.score, game.target, game.elapsed, game.boost_left],
					"Suspended controls, clock and boost stay frozen across resize")
			shop._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			await process_frame
			check(game.size == shop.hud.size and game.distance > frozen[0], "Resume expanded lap")
			await view("expanded")
			root.size = Vector2i(390, 844)
		await process_frame
	check(game.race == Demo.Race.WIN and game.score == Demo.GOAL, "Pass all twelve cars")
	return roundi(game.elapsed * 1000)


func run():
	if shots: await process_frame
	Engine.max_fps = 60
	Engine.time_scale = 2
	root.size = Vector2i(390, 844)
	shop = Shop.instantiate()
	shop.save_path = "user://lap-%d.json" % Time.get_ticks_usec()
	root.add_child(shop)
	var store = shop.store
	var d = store.data
	d.seed = 7
	d.settings.mute = true # Accelerated frames outrun device audio playback.
	d.day = 5
	d.cash = 30000
	d.opening_cash = d.cash
	d.rep = 16
	check(store.order("gx", 1) and store.receive(), "Order a real GX")
	check(store.open() and store.close() and store.finalize() and store.advance(), "Wait for delivery")
	await action("receive")
	await action("upgrade", "demo")
	await action("setup_demo")
	check(d.demo == ["7", "1"] and d.cash == 13700, "GX and Curb assigned once")
	await action("pick", "4")
	await action("stock")
	await action("open")
	for i in 360:
		if d.queue and d.customers[d.queue.front()].settled:
			break
		await process_frame
	check(d.queue.front() == "day6-00", "Alex queued for the spare copy")
	await action("scan", "day6-00")
	await action("demo")
	var game = shop.demo
	if not game:
		push_error("Unable to enter booth")
		quit(1)
		return
	var before = d.duplicate(true)
	var normal = await play_lap(game, false)
	var cold = shop.Store.new()
	check(cold.load_from(shop.save_path) and cold.data.best == normal, "Durable before leaving first result")
	var fast = await play_lap(game, true)
	check(fast < normal and game.best_ms == fast and game.record, "Boost beats the original lap")
	check(cold.load_from(shop.save_path) and cold.data.best == fast, "Improved record written before pause")
	shop._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	root.size = Vector2i(1024,700)
	await process_frame
	check(cold.load_from(shop.save_path) and cold.data.best == fast and cold.data.demo == before.demo,
			"Cold read during suspended results keeps best time and equipment")
	shop._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	root.size = Vector2i(390,844)
	await process_frame
	await view("finish")
	check(await play_lap(game,false) > fast and game.best_ms == fast and not game.record, "Slower finish keeps best")
	click(game.start)
	for i in 120:
		if game.race == Demo.Race.CRASH:
			break
		await process_frame
	check(game.race == Demo.Race.CRASH and game.best_ms == fast, "Crash keeps best time")
	before.best = fast
	check(d == before, "Owner lap cannot change the queue, clock, stock or money")
	click(game.leave)
	check(shop.demo == null and shop.hud.main.visible and d.best == fast, "Exit back to the shop")
	shop.end_demo(0)
	var saved = shop.Store.new()
	check(saved.load_from(shop.save_path) and saved.data.best == fast and saved.data.queue == before.queue
			and saved.data.customers["day6-00"].scanned == 1, "Reload best time and unpaid queue")
	await action("sale", "day6-00")
	check(d.cash == 15700 and d.receipts.size() == 1 and d.demo == before.demo and d.clock > before.clock,
			"Resume the queue and collect only the spare copy payment")
	print("Kiosk fixture: %d ms, boosted %d ms, failures %d" % [normal, fast, failures])
	quit(int(failures > 0))
