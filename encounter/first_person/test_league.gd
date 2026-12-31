extends SceneTree
## Synthetic day-five cash and reputation isolate the equipment and event rules.
## Every console and extra copy still goes through a paid order and delivery.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
var shop
var path: String
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("%s (%s)" % [label, shop.error])


func resume() -> void:
	var restored := Store.new()
	check(shop.save_to(path), "Save event state")
	check(restored.load_from(path), "Resume event")
	var expected: Dictionary = shop.data.duplicate()
	check(is_equal_approx(restored.data.clock, expected.clock), "Keep the clock")
	expected.clock = restored.data.clock
	check(restored.data == expected, "Preserve money, gear, queue and event state")
	shop = restored


func prepare(rep: int, consoles: int, funding := 110000) -> void:
	path = "user://league-%d.json" % Time.get_ticks_usec()
	shop = Store.new()
	var d: Dictionary = shop.data
	d.day = 5
	d.seed = 7
	d.rep = rep
	d.cash = funding
	d.opening_cash = d.cash
	check(shop.order("gx", consoles) and shop.order("curb", 1), "Order consoles and a spare game")
	check(shop.receive() and shop.open() and shop.close() and shop.finalize(), "Close before delivery")
	check(shop.advance() and shop.receive(), "Receive on Monday")
	check(shop.upgrade("demo"), "Buy the booth")
	if rep >= 52:
		check(not shop.upgrade("booth"), "Second booth requires more space")
		check(shop.upgrade("rack") and shop.upgrade("expand"), "Make room for a second booth")
		var cash: int = d.cash
		check(shop.upgrade("booth") and d.cash == cash - 14500, "Buy the second booth once")


func option(id: String) -> Dictionary:
	for row in shop.event_options():
		if row.id == id:
			return row
	check(false, "Missing event option " + id)
	return {}


func reject(id: String, label: String) -> void:
	var before: Dictionary = shop.data.duplicate(true)
	check(not option(id).get("reason", "").is_empty(), label + " explained")
	check(not shop.schedule_event(id) and shop.data == before, label + " leaves shop intact")


func prerequisites() -> void:
	# Reserve the lone Friday allocation before delivery. No replacement unit exists.
	shop = Store.new()
	shop.data.day = 2
	shop.data.rep = 16
	shop.data.cash = 16300
	shop.data.opening_cash = 16300
	check(shop.pin("Casey") and shop.order("gx", 1) and shop.receive(), "Promise Friday's GX")
	check(shop.open() and shop.close() and shop.finalize() and shop.advance() and shop.receive(),
		"Receive reserved console")
	check(shop.upgrade("demo") and not shop.assign_demo() and shop.data.demo.is_empty()
		and shop.data.hold.unit == "7", "First booth cannot borrow a held console")
	prepare(52, 1)
	reject("qualifier", "Unassigned booth")
	check(shop.assign_demo(), "Set aside first GX and Curb")
	reject("league", "Only one console")
	prepare(52, 2)
	check(shop.assign_demo(), "First booth ready")
	reject("cup", "Low reputation")
	check(shop.pick("8"), "Carry the second GX")
	reject("league", "Second GX in hand")
	check(shop.pick(""), "Return the second GX")
	shop.data.hold = {"name":"Casey", "product":"gx", "unit":"8", "day":7}
	reject("league", "Second GX promised to a buyer")
	shop.data.hold = {}
	shop.data.cash = 2499
	shop.data.opening_cash = shop.data.cash + shop.data.spent
	reject("league", "Cannot borrow against ticket receipts")


func host(id: String, rep: int, fee: int, attendance: int, payout: int) -> void:
	var consoles := 1 if id == "qualifier" else 2
	prepare(rep, consoles)
	check(shop.assign_demo(), "Prepare the first booth")
	var row := option(id)
	check(row.reason.is_empty() and row.cost == fee and row.attendance == attendance
		and row.income == payout, "Quote " + id)
	var cash: int = shop.data.cash
	var spent: int = shop.data.spent
	check(shop.schedule_event(id), "Book " + id)
	resume()
	var gear: Array = shop.data.demo.duplicate()
	check(gear.size() == 2 * consoles and shop.data.event == id, "Reserve all equipment")
	for unit in gear:
		check(gear.count(unit) == 1 and shop.data.items[unit].location == "demo"
			and not shop.pick(unit), "Protect each allocated copy")
	check(not shop.schedule_event(id) and not shop.finish_event(), "No duplicate booking or early payout")
	check(shop.data.cash == cash - fee and shop.data.spent == spent + fee
		and shop.data.event_income == 0 and shop.data.events_hosted == 0, "Pay fee once")
	var spare := str(7 + consoles)
	check(shop.pick(spare) and shop.price(2000) and shop.stock(0) and shop.open(), "Stock only a spare")
	Visitors.new(shop).step(7)
	check(shop.scan("day6-00") and shop.close(), "Close with Alex scanned but unpaid")
	resume()
	check(not shop.event_active() and not shop.finish_event() and not shop.finalize(),
		"Alex must be served before the race")
	check(shop.sale("day6-00") and not shop.sale("day6-00"), "Pay for spare exactly once")
	Visitors.new(shop).step(5)
	resume()
	check(shop.event_active() and not shop.finalize(), "Hold the room for the race")
	check(shop.finish_event(), "Collect admissions after play")
	resume()
	var cups := int(id == "cup")
	var balance := cash - fee + 2000 + payout
	check(not shop.event_active() and not shop.finish_event() and shop.data.cash == balance,
		"No repeat admissions after reload")
	check(shop.data.event_income == payout and shop.data.attendance == attendance
		and shop.data.revenue == 2000 and shop.data.margin == 1200 and shop.data.receipts.size() == 1,
		"Admissions separate from the $20 sale")
	check(shop.data.demo == gear and shop.finalize() and not shop.finalize(), "Return gear once")
	resume()
	check(shop.data.demo.is_empty() and not shop.data.items.has(spare), "Only the spare sold")
	for unit in gear:
		check(shop.data.items[unit].location == "backroom", "Return the same unit " + unit)
	check(shop.advance(), "Next morning")
	resume()
	var d: Dictionary = shop.data
	check(d.day == 7 and d.opening_cash == balance and d.cash == balance and d.events_hosted == 1
		and d.cups == cups and not d.event and d.event_income == 0 and d.attendance == 0,
		"Keep results and clear daily booking")
	check(shop.assign_demo(), "Returned gear is available again")


class CupShop extends "res://first_person/shop.gd":
	var hud_builds := 0

	func refresh_hud():
		hud_builds += 1
		super.refresh_hud()


func _initialize():
	call_deferred("check_admission")


func check_spectator():
	const League = preload("res://first_person/league.gd")
	var shared := []
	var fan := League.Fan.new(2,"",shared)
	var reference := League.Fan.new(2,"",shared)
	var legs := fan._hips.get_node_or_null("Surface") as MeshInstance3D
	check(legs and legs.mesh in shared, "A stationary guest shares its planted stance")
	for reduced in [false,true,false]:
		fan.reduced_motion = reduced
		reference.reduced_motion = reduced
		for wave in [0.0,.34,1.0,.52,0.0]:
			var cheer: float = 0.0 if reduced else wave
			fan.watch(.075,cheer)
			reference.pose(.075,false,false)
			reference._head.rotation.x -= .24+.07*cheer
			reference._arms[0].rotation.x -= 1.9*cheer
			reference._forearms[0].rotation.x -= .86*cheer
			var before := [reference._body,reference._head,reference._eyes]+reference._arms+reference._forearms
			var after := [fan._body,fan._head,fan._eyes]+fan._arms+fan._forearms
			for j in before.size():
				check(before[j].transform.is_equal_approx(after[j].transform),
					"Spectators keep their gaze, breathing, blinking and cheer")
	fan.free()
	reference.free()


func check_broadcast(scene):
	var league = scene.shop.league
	var before = scene.store.data.duplicate(true)
	check(league._actors.size() == 12 and league.positions.size() == 12,
		"Both drivers and ten spectators admitted")
	if league._feeds.size() != 2:
		check(false, "Two feeds required")
		return
	var a = league._feeds[0]
	var b = league._feeds[1]
	check(a.get_viewport() != b.get_viewport(), "Each driver has a separate screen")
	var overhead := []
	for node in league.get_children():
		if node is MeshInstance3D and node.mesh is QuadMesh and node.position.y > 2:
			overhead.append(node.mesh.material.albedo_texture)
	check(overhead.size() == 2 and a.get_viewport().get_texture() in overhead
		and b.get_viewport().get_texture() in overhead, "Both live feeds above the crowd")
	for heat in 2:
		for i in 20: league._process(.1)
		# The driver who brakes early trails at the start and wins at the line.
		var winner = a if heat == 0 else b
		var runner_up = b if heat == 0 else a
		check(winner.distance > 0 and runner_up.distance > winner.distance,
			"Independent live driver positions in heat " + str(heat))
		for i in 140: league._process(.1)
		check(a.race == a.Race.WIN and b.race == b.Race.WIN and a.score == 12 and b.score == 12,
			"Both drivers finish all twelve passes")
		check(winner.elapsed < runner_up.elapsed, "Late charge wins heat " + str(heat))
		for i in 12: league._process(.1)
	check(scene.store.data == before, "Finishing heats cannot collect admission or move gear")


func check_admission():
	prepare(85, 2)
	check(shop.assign_demo() and shop.schedule_event("cup") and shop.open() and shop.save_to(path),
		"Open a booked cup")
	var scene := CupShop.new()
	scene.save_path = path
	root.add_child(scene)
	scene.hud.prepare_event_text()
	var atlas: RID = scene.hud.bold.get_rids()[0]
	var size := Vector2i(scene.hud.action_size(),0)
	var server := TextServerManager.get_primary_interface()
	var glyphs := server.font_get_glyph_list(atlas,size)
	for letter in "Race a lap Finish +$84":
		check(server.font_get_glyph_index(atlas,size.x,letter.unicode_at(0),0) in glyphs,
			"Race control glyph prepared before closing: "+letter)
	# Simulate Close arriving with a lighting draw queued. The stage
	# belongs only to this reservation and must not replace the shop view.
	var booking = scene.shop._reserved
	booking.prepare_lighting(scene.shop._vinyl)
	var lights = booking._lighting
	for i in 8: lights._process(0.016)
	check(lights.gui_disable_input and lights.own_world_3d and lights.surfaces.size()==2
		and lights.render_target_update_mode==SubViewport.UPDATE_ONCE
		and root.get_camera_3d()==scene.shop.camera,"Isolated lighting preparation")
	scene.pending = ["visit","register"]
	scene.looking[3] = Vector2.ONE
	scene.hud_builds = 0
	check(scene.store.close() and scene.store.event_active(), "Last customer has left")
	scene.refresh()
	check(scene.pending.is_empty() and scene.shop.path.is_empty() and scene.looking.is_empty(),
		"Cup cancels travel and held input")
	check(scene.hud_builds == 1 and scene.hud.primary and scene.hud.primary.text == "Race a lap"
		and not scene.hud.primary.disabled, "Build the usable race controls once")
	check(lights.is_queued_for_deletion() and not lights.is_processing()
		and lights.render_target_update_mode==SubViewport.UPDATE_DISABLED,
		"Immediate admission cancels pending lighting preparation")
	check_broadcast(scene)
	check_spectator()
	scene.free()
	prerequisites()
	host("qualifier", 16, 1000, 4, 1600)
	host("league", 52, 2500, 8, 4000)
	host("cup", 85, 6000, 12, 8400)
	print("League: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
