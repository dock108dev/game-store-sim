extends SceneTree
## Matched stationary view, outside the shipped pack. No fixed FPS, movie or headless driver.
const Shop = preload("res://first_person/shop.tscn")
var game


func _initialize():
	call_deferred("run")


func sample(label: String):
	for n in 12: await RenderingServer.frame_post_draw
	var times := []
	var start := Time.get_ticks_usec()
	for n in 60:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-start)*.001)
		start = now
	times.sort()
	print("PROFILE ",JSON.stringify({"scene":label,"slots":game.shop.slots.size(),
		"median_ms":(times[29]+times[30])*.5,"p95_ms":times[56],
		"static_bytes":OS.get_static_memory_usage(),
		"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}))


func run():
	game = Shop.instantiate()
	game.save_path = "user://profile-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	var s = game.store
	var d = s.data
	await sample("empty")
	d.rep = 90
	d.day = 5
	d.opening_cash = 300000
	d.cash = d.opening_cash
	for id in ["rack","posters","signs","plants","expand","remodel"]:
		assert(s.upgrade(id))
	for id in ["curb","tide","signal","orbit","fury","pad","card"]:
		assert(s.order(id,4))
	assert(s.receive() and s.open() and s.close() and s.finalize() and s.advance() and s.receive())
	for id in d.items:
		if s.free_slot()<0: break
		assert(s.pick(id) and s.price(s.catalog[d.items[id].product].reference) and s.stock())
	assert(s.free_slot()<0)
	game.rebuild_floor()
	game.apply_owner()
	game.refresh()
	await sample("stocked")
	quit()
