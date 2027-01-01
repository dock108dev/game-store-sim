extends Node3D
## The room and its movable objects. Positions in metres, eyes at 1.59 m.
const Interior = preload("res://first_person/interior.gd")
const Art = preload("res://first_person/fixtures.gd")
const Register = preload("res://first_person/register.gd")
const EYE = 1.59
const HOME = Vector3(-.10,EYE,4.05)
var camera := Camera3D.new()
var room: Node3D
var stock: Node3D
var held: Node3D
var lift = 0.0
var carry_height := 0.0
var hand_tween: Tween
var terminal: Label3D
var register: Register
var reduced_motion := false
var badge: Label3D
var sign_board: Label3D
var sleeve := Color("243550")
var highlight_mesh: MeshInstance3D
var flipped := false
var left_grip := false
var turn: Tween
var lights := DirectionalLight3D.new()
var obstacles: Array[Rect2] = []
var bounds := Rect2()
var initial_angle := Vector3(-.105,.018,0)
var path := PackedVector3Array()
var look_at_end: Vector3
var carrying_key := ""
var slots := {}
var display_models := {}
var tray := {}
var movement_time := 0.0
var targets := {}
var nav: AStarGrid2D
var guests: Array[Rect2] = []
var league: Node3D
var _reserved: Node3D
var _booking := []
var overheads: Array[Light3D] = []
var _vinyl: ShaderMaterial


# A software WebGL renderer can spend much of a frame resolving 3D MSAA.
# Check consecutive active draws only, ignoring startup and interruptions.
class WebFrameBudget:
	const REDUCED_MSAA := &"_replay_reduced_msaa"

	var previous_draw := -1
	var previous_us := 0
	var warmup := 5
	var samples := 0
	var late := 0
	var reduced := false

	# Scene replacement keeps the viewport. Re-enabling MSAA there
	# needlessly rebuilds a framebuffer already known to miss budget.
	static func start_sampling(target: Viewport, simulator: bool) -> bool:
		var sample := not simulator and not target.has_meta(REDUCED_MSAA)
		target.msaa_3d = Viewport.MSAA_2X if sample else Viewport.MSAA_DISABLED
		return sample

	static func reduce_sampling(target: Viewport):
		target.set_meta(REDUCED_MSAA,true)
		target.msaa_3d = Viewport.MSAA_DISABLED

	func observe(active: bool, frame: int, now_us: int) -> bool:
		if reduced:
			return false
		var elapsed := now_us - previous_us
		var continuous := active and previous_draw >= 0 and frame == previous_draw + 1
		previous_us = now_us
		previous_draw = frame if active else -1
		if not continuous or elapsed <= 0 or elapsed >= 1000000:
			samples = 0
			late = 0
			return false
		if warmup:
			warmup -= 1
			return false
		samples += 1
		late += int(elapsed > 33300)
		if samples == 30:
			reduced = late >= 24
			samples = 0
			late = 0
		return reduced


var _web_budget: WebFrameBudget
var _active_draw := false


func _web_draw():
	var active := (_active_draw and is_visible_in_tree() and get_window().has_focus()
		and Engine.time_scale == 1.0)
	_active_draw = false
	if _web_budget.observe(active,Engine.get_process_frames(),Time.get_ticks_usec()):
		# Leave the HUD, render resolution and both live screens unchanged.
		RenderingServer.frame_post_draw.disconnect(_web_draw)
		WebFrameBudget.reduce_sampling(get_viewport())


# Recheck after camera and customer motion, before this frame is drawn.
func _update_print():
	if not camera.is_inside_tree(): return
	var eye := Vector3.INF
	if camera.current and camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		eye = camera.get_camera_transform().origin
	for id in display_models:
		display_models[id].update_print(eye)


func _ready():
	RenderingServer.frame_pre_draw.connect(_update_print)
	add_child(camera)
	camera.current = true
	camera.near = .04
	camera.far = 38
	camera.position = HOME
	camera.rotation = initial_angle
	camera.fov = 66
	# A Simulator can lose WebGL on the very first draw, before the
	# adaptive sampler has any evidence. Avoid its multisample allocation.
	# The Web bridge returns integer 0 or 1 for a JS Boolean.
	var simulator := OS.has_feature("web") and bool(JavaScriptBridge.eval("window.replaySimulator === true"))
	var sample := WebFrameBudget.start_sampling(get_viewport(),simulator)
	if OS.has_feature("web") and sample:
		_web_budget = WebFrameBudget.new()
		RenderingServer.frame_post_draw.connect(_web_draw)
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("ddedff")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f4f3ff")
	env.ambient_light_energy = .39
	camera.environment = env
	# A cool skylight from the mall separates skin and hair from the walls.
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-27,132,0)
	rim.light_color = Color("b8d9ff")
	rim.light_energy = .28
	add_child(rim)
	add_child(lights)
	lights.rotation_degrees = Vector3(-55,-24,0)
	lights.light_color = Color("fff3de")
	lights.light_energy = .21
	lights.shadow_enabled = false
	lights.directional_shadow_max_distance = 14
	lights.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL


const Plan = preload("res://first_person/floor_plan.gd")
var plan := {}
var bays := []


func rebuild(upgrades: Array, layout := {}, wood := false, plaque := false, design := {}):
	plan = layout.duplicate(true)
	bays = Plan.fixtures(upgrades)
	if room:
		room.queue_free()
	room = Node3D.new()
	add_child(room)
	var interior = Interior.new(room)
	interior.build(upgrades,plan,wood,plaque,design)
	_vinyl = interior.polish
	var props = preload("res://first_person/props.gd").new()
	room.add_child(props)
	props.build(upgrades)
	overheads.clear()
	for p in [Vector3(0,3.19,.01),Vector3(-2.47,2.82,2.45),Vector3(2,2.89,2.36),Vector3(.3,2.55,-2.5),Vector3(.3,2.52,-5.25)]:
		if p.z < -4 and "expand" not in upgrades:
			continue
		var lamp: Light3D
		if is_equal_approx(p.z,.01):
			# The central diffuser throws light down. Only one shadow frustum
			# covers its pool instead of rendering the whole shop around it.
			var downlight := SpotLight3D.new()
			downlight.rotation.x = -PI/2
			downlight.spot_angle = 64
			downlight.spot_angle_attenuation = 2.0
			downlight.spot_range = 5
			downlight.shadow_enabled = not OS.has_feature("mobile")
			lamp = downlight
		else:
			var fill := OmniLight3D.new()
			fill.omni_range = 5
			lamp = fill
		lamp.position = p
		lamp.light_color = Color("fff2dd") if p.z>1 else Color("e1efff")
		if design.get("lights")=="cool": lamp.light_color = Color("c4eaff")
		elif wood: lamp.light_color = Color("ffcb89")
		lamp.light_energy = .75 if p.z>=0 else (.52 if "posters" in upgrades else .24)
		lamp.visible = not is_instance_valid(league)
		room.add_child(lamp)
		overheads.append(lamp)
	terminal = interior.screen
	register = interior.register
	badge = interior.badge
	sign_board = interior.sign
	lights.light_color = Color("cbecff") if "remodel" in upgrades else Color("fff3de")
	var far_z = -6.35 if "expand" in upgrades else -3.18
	bounds = Rect2(-4.16,far_z,8.32,10.31-far_z)
	obstacles = [Rect2(-3.29,-1.06,1.54,4.31),Rect2(.51,.46,2.04,1.4)]
	# Endcaps and glass project into the mall. Keep the central doorway open.
	obstacles.append(Rect2(-4.5,4.51,3.62,1.39))
	obstacles.append(Rect2(.88,4.51,3.62,1.39))
	if "plants" in upgrades:
		for x in [-3.84,3.84]:
			obstacles.append(Rect2(x-.5,far_z-.2,1.0,1.05))
	targets = {
		"box": [Vector3(1.49,EYE,2.36),Vector3(1.49,1.045,1.16)],
		"register": [Vector3(-3.65,EYE,1.12),Vector3(-1.5,1.31,1.1)],
		"trade": [Vector3(-3.65,EYE,2.48),Vector3(-1.5,1.37,2.52)],
		"home": [HOME,HOME + Basis.from_euler(initial_angle)*Vector3.FORWARD]
	}
	for i in bays:
		var frame := Plan.transform(i,plan)
		var body := Plan.body(i,plan)
		obstacles.append(Rect2(body.position.x,body.position.z,body.size.x,body.size.z).grow(.265))
		var local: Vector3 = Interior.BAYS[i]
		targets["rack"+str(i)] = [frame*(local+Vector3(0,EYE,1.147)),frame*(local+Vector3(0,1.125,.307))]
	if "demo" in upgrades:
		obstacles.append(Rect2(3.21,-.72,1.3,1.44))
		targets.demo = [Vector3(2.44,EYE,0),Interior.DEMO+Vector3.UP*1.42]
	if "booth" in upgrades:
		obstacles.append(Rect2(3.21,Interior.SECOND_BOOTH.z-.72,1.3,1.44))
		targets.booth = [Vector3(2.44,EYE,Interior.SECOND_BOOTH.z),Interior.SECOND_BOOTH+Vector3.UP*1.42]
	_rebuild_routes()


func register_feedback(scanned: bool, paid: bool):
	register.feedback(scanned,paid,reduced_motion)


func _rebuild_routes():
	# Share a collision map between walking and optional tap-to-travel.
	nav = AStarGrid2D.new()
	nav.region = Rect2i(-42,-64,85,169)
	nav.cell_size = Vector2(.1,.1)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	_refresh_cells(nav.region)
	_check_camera()


func _refresh_cells(area: Rect2i):
	for x in range(area.position.x,area.end.x):
		for y in range(area.position.y,area.end.y):
			var id := Vector2i(x,y)
			nav.set_point_solid(id,not clear(nav.get_point_position(id)))


func _check_camera():
	if not clear(Vector2(camera.position.x,camera.position.z)):
		camera.position = HOME
		camera.rotation = initial_angle


func clear(point: Vector2) -> bool:
	if not bounds.has_point(point):
		return false
	for rect in guests:
		if rect.has_point(point):
			return false
	for rect in obstacles:
		if rect.has_point(point):
			return false
	return true


func show_league(attendance: int, two_booths: bool, cup: bool, booked := 0):
	# Exactly one set of screens per paid booking, including cold resumes.
	var details := [maxi(booked,attendance), two_booths, cup]
	var was_live := is_instance_valid(league)
	if _booking != details:
		if _reserved:
			league = null
			_reserved.free()
			_reserved = null
		_booking = details
		if details[0]:
			_reserved = preload("res://first_person/league.gd").new()
			add_child(_reserved)
			_reserved.reduced_motion = reduced_motion
			_reserved.build(details[0],two_booths,cup)
			if OS.has_feature("web") and not attendance and _vinyl:
				_reserved.prepare_lighting(_vinyl)
	if _reserved: _reserved.reduced_motion = reduced_motion
	if (attendance and league == _reserved) or (not attendance and not was_live):
		return
	path.clear()
	var departing := guests
	guests = []
	# Dimming the diffuser still renders its shadow map for every spectator.
	# Switch off the ceiling circuit entirely during the CRT light show.
	for lamp in overheads:
		lamp.visible = attendance == 0
	lights.light_energy = .08 if attendance else .21
	var env = camera.environment
	env.ambient_light_color = Color("a3bafa") if attendance else Color("f4f3ff")
	env.ambient_light_energy = .31 if attendance else .39
	if attendance:
		league = _reserved
		league.admit()
		for point in league.positions:
			guests.append(Rect2(point.x-.32,point.z-.32,.64,.64))
		camera.position = Vector3(.83,EYE,-.55)
		camera.look_at(Vector3(4.04,1.85,-1.5 if two_booths else -.78))
	else:
		league = null
	# Furniture stays put. Include boundary cells, then use the same metre-space
	# test as walking so overlapping guests and fixtures still block the aisle.
	for footprint: Rect2 in departing + guests:
		var first := Vector2i((footprint.position / nav.cell_size).floor())
		var last := Vector2i((footprint.end / nav.cell_size).ceil())
		_refresh_cells(Rect2i(first,last-first+Vector2i.ONE).intersection(nav.region))
	_check_camera()


func travel(key: String):
	var start = Vector2(camera.position.x,camera.position.z)
	var to: Vector3 = targets[key][0]
	look_at_end = targets[key][1]
	# On portrait screens the case sits below the shelf. Aim a little lower
	# on guided approaches so that even the bottom price rail clears it.
	if key.begins_with("rack"):
		var aspect := get_viewport().get_visible_rect().size.aspect()
		if aspect < .8:
			look_at_end.y -= .14
		else:
			# Offset the guided gaze in shelf space, also for rotated fixtures.
			# Look toward the occupied hand to keep both rows in the clear.
			var right := (look_at_end-to).cross(Vector3.UP).normalized()
			var wide := held and held.has_meta("console")
			var shift := minf(.28,.18*aspect) if wide else .09
			look_at_end += right*(-shift if held and left_grip else shift)
	path.clear()
	var nearest = Vector2i((start*10).round())
	if nav.is_point_solid(nearest):
		for n in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if nav.is_in_boundsv(nearest+n) and not nav.is_point_solid(nearest+n):
				nearest += n
				break
	var route = nav.get_point_path(nearest,Vector2i(roundi(to.x*10),roundi(to.z*10)))
	for p in route.slice(1):
		path.append(Vector3(p.x,EYE,p.y))
	if not route.is_empty():
		path.append(to)


func walk(move: Vector2, delta: float):
	# Shop calls walk each active frame, even when standing still.
	_active_draw = true
	var walking = not path.is_empty() or move != Vector2.ZERO
	if move != Vector2.ZERO:
		path.clear()
		var shift = move.limit_length().rotated(-camera.rotation.y)*minf(delta,.05)*3.15
		var p = camera.position
		if clear(Vector2(p.x+shift.x,p.z)):
			p.x += shift.x
		if clear(Vector2(p.x,p.z+shift.y)):
			p.z += shift.y
		camera.position = p
	elif not path.is_empty():
		var distance = 5.0*delta
		while distance > 0 and not path.is_empty():
			var left = camera.position.distance_to(path[0])
			camera.position = camera.position.move_toward(path[0],distance)
			if left <= distance:
				path.remove_at(0)
			distance -= left
		var destination = path[-1] if path.size() else camera.position
		var goal = Basis.looking_at(look_at_end - destination).get_euler()
		var blend = 1.0 if path.is_empty() else minf(1,delta*maxf(6,5/maxf(.01,camera.position.distance_to(destination))))
		camera.rotation.y = lerp_angle(camera.rotation.y,goal.y,blend)
		camera.rotation.x = lerp_angle(camera.rotation.x,goal.x,blend)
	if walking:
		movement_time += delta*12.0
	if walking or camera.v_offset != 0:
		var bob := .016*sin(movement_time) if walking and not reduced_motion else 0.0
		var offset := lerpf(camera.v_offset,bob,minf(delta*12,1))
		camera.v_offset = 0.0 if not walking and is_zero_approx(offset) else offset
	if held:
		held.rotation.z = (.11 if left_grip else -.11) + camera.v_offset*.65
		held.position.y = carry_height + camera.v_offset*.4 - lift


func look(relative: Vector2):
	path.clear()
	camera.rotation.y -= relative.x*.005
	camera.rotation.x = clampf(camera.rotation.x-relative.y*.005,-1.27,1.15)


func sync(data: Dictionary):
	# Reprice or carry one copy without rebuilding every untouched jacket
	# and label in the shop. Keep only this frame's actual shelf units.
	var printed := {}
	var previous := stock
	var reuse := {}
	if previous:
		for node in previous.get_children():
			if node.has_meta("unit_id"):
				reuse[node.get_meta("unit_id")] = node
	stock = Node3D.new()
	add_child(stock)
	slots.clear()
	display_models.clear()
	tray.clear()
	var boxes = data.items.values().filter(func(i): return i.location=="box").size()
	var back = 0
	var art = Interior.new(stock)
	var display := preload("res://first_person/collection.gd").displayed(data)
	if display:
		# A small wooden ledge on the back wall, visible from the mall side.
		art.at(Vector3(-4.26,1.44,1.18),PI/2)
		art.box(Vector3.ZERO,Vector3(1.12,.045,.23),Color("8e573c"))
		art.box(Vector3(0,.16,-.096),Vector3(1.12,.32,.025),Color("315158"))
		art.sign_text(Vector3(0,.268,-.08),"PERSONAL   •   NOT FOR SALE",.043,Art.WHITE)
		for n in display.size():
			var copy := Art.unit(data.items[display[n]],false)
			copy.set_meta("display_id",display[n])
			stock.add_child(copy)
			copy.transform = art.local * Transform3D(Basis.IDENTITY,Vector3((n-(display.size()-1)*.5)*.244,.123,.02))
		art.at()
	if data.get("demo",[]):
		art.install_demo(data.items[data.demo[1]],Interior.DEMO)
		if data.demo.size()==4:
			art.install_demo(data.items[data.demo[3]],Interior.SECOND_BOOTH)
		art.at()
	if data.get("cups",0)>0:
		art.trophy(data.cups)
		art.at()
	for id in data.items:
		var item = data.items[id]
		if item.location=="shelf":
			var game: Node3D = reuse.get(id)
			if game and game.get_meta("snapshot")==item:
				game.reparent(stock,false)
			else:
				game = Art.unit(item)
				game.set_meta("unit_id",id)
				game.set_meta("snapshot",item.duplicate(true))
				stock.add_child(game)
			var width := Art.footprint(item.product)
			var frame := Plan.transform(item.slot/8,plan)
			game.transform = frame*Transform3D(Basis.IDENTITY,Interior.slot_position(item.slot,width))
			slots[id] = game.position
			display_models[id] = game
			game.rack = game.transform
			var price_pos := Interior.slot_position(item.slot,width)+Vector3(0,-.114,Interior.RAIL+.018)
			art.local = frame
			# One paper ticket per item, centred across both slots for a console.
			var price := preload("res://first_person/hud.gd").money(item.price)
			var paper_width := .107 if price.length()<=4 else .139
			art.box(price_pos-Vector3.BACK*.006,Vector3(paper_width+.013,.041,.003),Art.METAL)
			art.box(price_pos-Vector3.BACK*.004,Vector3(paper_width,.036,.005),Art.WHITE)
			for side in [-1,1]:
				art.box(price_pos+Vector3(side*paper_width*.5,0,-.002),Vector3(.005,.036,.004),Interior.SHELF)
			var ticket := art.sign_text(price_pos,price,.034 if price.length()<=4 else .026,Art.INK)
			ticket.name = "Ticket"+id
			# Keep each rack separately culled. Back labels have their own
			# view-dependent visibility and stay on the original case.
			var labels: Array = printed.get_or_add(item.slot/8,[])
			labels.append(ticket)
			for label in game.get_children():
				if label is Label3D and label.basis.z.z > -.01: labels.append(label)
			if data.get("hold",{}).get("unit")==id:
				var tab := price_pos+Vector3(0,.043,.004)
				art.box(tab,Vector3(.149,.036,.002),Art.YELLOW)
				art.sign_text(tab+Vector3(0,0,.002),"For "+data.hold.name,.020,Art.INK).name = "Pickup"
		if item.location=="backroom" and id!=data.carried and id not in data.get("stack",[]) and back<(3 if boxes else 9):
			var copy = Art.unit(item)
			stock.add_child(copy)
			copy.position = Interior.TABLE+Vector3(-.55+(back%3)*.325,1.068,.24-floorf(back/3.0)*.19)
			tray[id] = copy.position
			Art.shadow(stock,copy.position-Vector3.UP*.1,Vector2(.36,.154),.87)
			back += 1
	if boxes:
		for n in mini(2,ceili(boxes/3.0)):
			var position_on_table = Interior.TABLE+Vector3(-.02+n*.46,1.126,-.098)
			art.at(position_on_table,.19-.28*n)
			art.carton()
			Art.shadow(stock,Vector3(position_on_table.x,.968,position_on_table.z),Vector2(.86,.83),.85)
	if previous:
		previous.hide()
		previous.queue_free()
	if not art.batches.is_empty():
		art.finish()
	for labels in printed.values(): Art.print_labels(stock,labels)
	var key = data.carried
	if key != "":
		var copy = data.items[key]
		key += str([copy.price,copy.get("condition",""),copy.get("variant",{})])
	if key != carrying_key:
		var pickup = carrying_key==""
		var keep_reverse = held and held.get_meta("unit_id")==data.carried and flipped
		carrying_key = key
		if held:
			if turn: turn.kill()
			turn = null
			held.queue_free()
			held = null
		if key != "":
			var item = data.items[data.carried]
			flipped = keep_reverse
			held = Art.unit(item)
			held.set_meta("unit_id",data.carried)
			camera.add_child(held)
			add_hand(held.has_meta("console"))
			for mesh in held.find_children("*","GeometryInstance3D",true,false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			frame_hand()
			if hand_tween: hand_tween.kill()
			lift = .18 if pickup and not reduced_motion else 0
			hand_tween = create_tween()
			hand_tween.tween_property(self,"lift",0.0,.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func add_hand(console: bool):
	preload("res://first_person/hand.gd").attach(held, console, sleeve, false, left_grip)


func frame_hand():
	if held:
		var aspect := get_viewport().get_visible_rect().size.aspect()
		var console := held.has_meta("console")
		var distance := .45 if console else .39
		var offset := 0.0
		if aspect < .8:
			# Carry just below the second row, above the compact action strip.
			distance *= maxf(1.45,.72/aspect)
			carry_height = -.36*distance
		else:
			# Keep the label clear of the central action strip, including square windows.
			var projection := 2.0 * tan(deg_to_rad(camera.fov*.5)) * aspect
			distance = maxf(distance,(1.19 if console else .72)/projection)
			offset = projection*distance*(.274 if console else .29)
			carry_height = -.005 if aspect>1.75 else -.015
		var side := -1.0 if left_grip else 1.0
		held.position = Vector3(side*offset,carry_height,-distance)
		held.rotation = Vector3(-.15,side*(-.28 if aspect>=.8 else -.1),-.11*side)
		held.rotation.y += side*PI if flipped else 0.0


func handling(left: bool, slow: bool):
	if left_grip == left and reduced_motion == slow: return
	left_grip = left
	reduced_motion = slow
	if held:
		if turn: turn.kill()
		turn = null
		if hand_tween: hand_tween.kill()
		lift = 0
		held.get_node("Grip").scale.x = -1 if left else 1
		frame_hand()


func owner(name_tag: String, color: Color, shop_name: String):
	badge.text = name_tag
	Interior.name_shop(sign_board,shop_name)
	if color != sleeve:
		sleeve = color
		if held:
			held.get_node("Grip").free()
			add_hand(held.has_meta("console"))


func flip():
	if not held: return
	if turn and turn.is_valid() and turn.is_running(): return
	flipped = not flipped
	if reduced_motion:
		frame_hand()
		return
	turn = held.create_tween()
	turn.tween_property(held,"rotation:y",held.rotation.y+(PI if flipped != left_grip else -PI),.34).set_trans(Tween.TRANS_SINE)


func scan(package: Node3D, source: Node3D = null):
	# Take the front-facing copy from the customer's grip, then turn the
	# reverse barcode down over the laser. Timing never drives the ledger.
	var level := 1.102 + float(package.get_meta("half_depth",.0095))
	var on_glass := Interior.TILL+Vector3(0,level,0)
	var face_up := Basis.from_euler(Vector3(-PI/2,-PI/2,0))
	if not source or reduced_motion:
		# A load restores the result without replaying the customer's release.
		package.transform = Transform3D(face_up,on_glass)
		return
	package.global_transform = source.global_transform
	preload("res://first_person/hand.gd").attach(package,package.has_meta("console"),sleeve,true,left_grip)
	var pass_over := package.create_tween()
	var grip := package.get_node("Grip")
	# Rotate at the wrist so the sleeve extends back to the player through
	# the turn, rather than swinging down into the checkout counter.
	for hand in grip.get_children():
		hand.rotation.x = -PI/2
		pass_over.parallel().tween_property(hand,"rotation:x",0,.24).set_trans(Tween.TRANS_SINE)
	pass_over.parallel().tween_property(package,"position",Interior.TILL+Vector3(.12,level+.054,0),.24)
	pass_over.parallel().tween_property(package,"quaternion",face_up.get_rotation_quaternion(),.24).set_trans(Tween.TRANS_SINE)
	pass_over.tween_property(package,"position",on_glass,.14).set_trans(Tween.TRANS_SINE)
	# Both palms clear their own edge, including the mirrored checkout.
	pass_over.tween_property(grip,"position",Vector3(0,-.18,.032),.13)
	for hand in grip.get_children():
		var x: float = hand.position.x
		pass_over.parallel().tween_property(hand,"position:x",x+signf(x)*.04,.13)
	pass_over.tween_callback(grip.hide)


func highlight(slot: int, width := 1):
	if not highlight_mesh:
		highlight_mesh = MeshInstance3D.new()
		highlight_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Art.YELLOW
		highlight_mesh.mesh = BoxMesh.new()
		highlight_mesh.material_override = mat
		add_child(highlight_mesh)
	highlight_mesh.visible = slot >= 0
	if slot >= 0:
		var bounds := Interior.slot_bounds(slot,width)
		highlight_mesh.transform = Plan.transform(slot/8,plan)*Transform3D(Basis.IDENTITY,bounds.get_center()+Vector3(0,-.137,Interior.RAIL+.019))
		highlight_mesh.scale = Vector3(bounds.size.x,.012,.009)
