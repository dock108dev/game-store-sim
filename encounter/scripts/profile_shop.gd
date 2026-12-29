extends SceneTree
## Render a reproducible synthetic sales floor and linked community cup.
## Run from source without --headless, --fixed-fps or --write-movie.

const Shop = preload("res://first_person/shop.tscn")
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
const LIMIT_US := 33300
const SECOND := 1000000
var output: String
var session
var saves := PackedInt64Array()
var samples: FileAccess


func _initialize():
	call_deferred("run")


func fail(reason: String):
	push_error(reason)
	quit(1)


func prepare() -> bool:
	var store := Store.new()
	var d := store.data
	# Only the starting date, budget, reputation and visitor seed are synthetic.
	d.day = 5
	d.seed = 7
	d.rep = 95
	d.cash = 300000
	d.opening_cash = d.cash
	for item in ["gx","curb","tide","orbit","fury","signal","pad","card"]:
		if not store.order(item,2 if item=="gx" else 4):
			return false
	if not (store.receive() and store.open() and store.close() and store.finalize()
			and store.advance() and store.order("rally",4) and store.receive()):
		return false
	for id in ["rack","posters","plants","signs","demo","expand","link","remodel"]:
		if not store.upgrade(id):
			return false
	if not (store.assign_demo() and store.schedule_event("cup") and d.demo.size()==4):
		return false
	# Stock the launch first. Extra paid units remain in back.
	var ids: Array = d.items.keys()
	ids.reverse()
	for id in ids:
		if d.items[id].location!="backroom" or store.free_slot()<0:
			continue
		if not (store.pick(id) and store.price(1000) and store.stock()):
			return false
	if store.free_slot()>=0 or not store.open():
		return false
	Visitors.new(store).step(45.0)
	return d.queue.size()==3 and d.seller.status=="ready" and store.save_to(session.save_path)


func start_cup() -> bool:
	var store = session.store
	var d: Dictionary = store.data
	if not store.close():
		return false
	# Accelerate only the handoff between the two workloads. Keep its wall cost.
	for i in 20:
		session.visitors.step(2.0)
		if store.event_active():
			break
		if d.queue:
			var id: String = d.queue.front()
			if d.customers[id].settled:
				for unit in d.customers[id].basket:
					if not store.scan(id):
						return false
				if not store.sale(id):
					return false
	session.refresh()
	var league = session.shop.league
	return store.event_active() and d.items.size()>=32 and league and league.positions.size()==12 \
		and league.find_children("*","SubViewport",false,false).size()==2


func sample(elapsed: int, phase: String) -> bool:
	var start := Time.get_ticks_usec()
	session.save_progress()
	var latency := Time.get_ticks_usec()-start
	saves.append(latency)
	var d: Dictionary = session.store.data
	samples.store_csv_line([elapsed,phase,d.items.size(),d.queue.size(),d.demo.size(),
		12 if session.shop.league else 0,latency,OS.get_static_memory_usage(),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.TIME_PROCESS)])
	samples.flush()
	return not session.failed_save and samples.get_error()==OK and d.items.size()>=32 and d.demo.size()==4


func distribution(values: PackedInt64Array) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var n := sorted.size()
	return {"samples":n,"p50_ms":sorted[ceili(n*.5)-1]/1000.0,
		"p95_ms":sorted[ceili(n*.95)-1]/1000.0,"max_ms":sorted[-1]/1000.0}


func frames(values: PackedInt64Array) -> Dictionary:
	var result := distribution(values)
	var on_time := 0
	var total := 0
	for value in values:
		on_time += int(value<=LIMIT_US)
		total += value
	result.seconds = total/float(SECOND)
	result.percent_within_33_3_ms = on_time * 100.0 / values.size()
	return result


func run():
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or (args.size() and (args.size()!=2 or args[0]!="--seconds"
			or not args[1].is_valid_int() or int(args[1])<4)):
		return fail("Use a rendering display. Optional arguments: -- --seconds 10 (minimum 4).")
	var seconds := int(args[1]) if args.size() else 600
	output = ProjectSettings.globalize_path("user://shop-profile-%d-%d" % [Time.get_unix_time_from_system(),Time.get_ticks_usec()])
	if DirAccess.make_dir_absolute(output)!=OK:
		return fail("Cannot create a fresh profile directory.")
	print("Profile output ",output)
	samples = FileAccess.open(output.path_join("samples.csv"),FileAccess.WRITE)
	if not samples:
		return fail("Cannot write samples.")
	samples.store_csv_line(["elapsed_us","phase","owned","queue","allocated","racers","save_us",
		"static_bytes","video_bytes","texture_bytes","draw_calls","primitives","process_seconds"])
	session = Shop.instantiate()
	session.save_path = output.path_join("synthetic.json")
	if not prepare():
		return fail("Could not prepare a full shop, three buyers and a seller.")
	var load_start := Time.get_ticks_usec()
	root.add_child(session)
	await RenderingServer.frame_post_draw
	var loading_ms := (Time.get_ticks_usec()-load_start)/1000.0
	if session.failed_save or session.store.data.queue.size()!=3:
		return fail("Opening checkpoint failed.")
	# Exclude initial shader work. Do include the change to the race scene.
	for i in 5:
		await RenderingServer.frame_post_draw
	var deadline := Time.get_ticks_msec()+5000
	while session.paused or not root.has_focus():
		if Time.get_ticks_msec()>=deadline:
			return fail("Window unavailable at startup.")
		await RenderingServer.frame_post_draw
	var times := PackedInt64Array()
	var split := -1
	var handoff := {}
	var next_save := 0
	var next_walk := 8 * SECOND
	var stops := ["rack0","link","rack3","trade","home","register"]
	var stop := 0
	var phase := "store"
	var duration := seconds * SECOND
	var start := Time.get_ticks_usec()
	var previous := start
	while previous-start<duration:
		var elapsed := previous-start
		if session.paused:
			return fail("Lost focus. Rerun with the window active.")
		if split<0 and elapsed>=duration/2:
			if not start_cup():
				return fail("Missing race, guests or equipment after closing.")
			handoff = session.shop.league.build_us.duplicate()
			handoff.close_to_refresh = Time.get_ticks_usec()-previous
			split = times.size()
			phase = "cup"
			next_save = elapsed
		if elapsed>=next_save:
			if not sample(elapsed,phase):
				return fail("Invalid workload or failed checkpoint.")
			next_save = elapsed+10*SECOND
		if split<0 and elapsed>=next_walk:
			session.shop.travel(stops[stop%stops.size()])
			stop += 1
			next_walk = elapsed+8*SECOND
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(now-previous)
		previous = now
	samples.close()
	if split<=0 or split>=times.size() or not session.shop.league.is_processing():
		return fail("Insufficient frames in one of the two workloads.")
	var trace := FileAccess.open(output.path_join("frames.csv"),FileAccess.WRITE)
	if not trace:
		return fail("Cannot create frame trace.")
	trace.store_csv_line(["phase","frame_us"])
	for i in times.size():
		trace.store_csv_line(["store" if i<split else "cup",times[i]])
	trace.close()
	var result := {"engine":Engine.get_version_info().string,"os":OS.get_name(),
		"gpu":RenderingServer.get_video_adapter_name(),"viewport":str(root.size),
		"handoff_us":handoff,"cup_entry_ms":times[split]/1000.0,
		"first_frame_ms":loading_ms,"store":frames(times.slice(0,split)),
		"cup":frames(times.slice(split)),"overall":frames(times),"saves":distribution(saves)}
	var report := FileAccess.open(output.path_join("profile.json"),FileAccess.WRITE)
	if not report:
		return fail("Cannot write summary.")
	report.store_string(JSON.stringify(result,"  "))
	report.close()
	print("SYNTHETIC SHOP PROFILE ",JSON.stringify(result))
	quit(0)
