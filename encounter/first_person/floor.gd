extends Node3D
## The room and its movable objects. Positions in metres, eyes at 1.59 m.
const Interior = preload("res://first_person/interior.gd")
const Art = preload("res://first_person/fixtures.gd")
const EYE = 1.59
const HOME = Vector3(.06,EYE,3.24)
var camera := Camera3D.new()
var room: Node3D
var stock: Node3D
var held: Node3D
var lift = 0.0
var hand_tween: Tween
var terminal: Label3D
var lights := DirectionalLight3D.new()
var obstacles: Array[Rect2] = []
var bounds := Rect2()
var initial_angle := Vector3(-.145,-.025,0)
var path := PackedVector3Array()
var look_at_end: Vector3
var carrying_key := ""
var slots := {}
var tray := {}
var movement_time := 0.0
var targets := {}
var nav: AStarGrid2D


func _ready():
	add_child(camera)
	camera.current = true
	camera.near = .04
	camera.far = 38
	camera.position = HOME
	camera.rotation = initial_angle
	camera.fov = 66
	get_viewport().msaa_3d = Viewport.MSAA_2X
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("ddedff")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f4f3ff")
	env.ambient_light_energy = .56
	camera.environment = env
	add_child(lights)
	lights.rotation_degrees = Vector3(-55,-24,0)
	lights.light_color = Color("fff3de")
	lights.light_energy = .23
	lights.shadow_enabled = false
	lights.directional_shadow_max_distance = 14
	lights.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL


func rebuild(upgrades: Array):
	if room:
		room.queue_free()
	room = Node3D.new()
	add_child(room)
	var interior = Interior.new(room)
	interior.build(upgrades)
	var props = preload("res://first_person/props.gd").new()
	room.add_child(props)
	props.build(upgrades)
	for p in [Vector3(0,3.19,.01),Vector3(-2.47,2.82,2.45),Vector3(2,3.22,2.36),Vector3(.3,2.55,-2.5),Vector3(.3,2.52,-5.25)]:
		if p.z < -4 and "expand" not in upgrades:
			continue
		var lamp = OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color("fff2dd") if p.z>=0 else Color("fffaff")
		lamp.omni_range = 5
		lamp.light_energy = .74 if p.z>=0 else .54
		lamp.shadow_enabled = p.z == .01
		room.add_child(lamp)
	terminal = interior.screen
	lights.light_color = Color("cbecff") if "remodel" in upgrades else Color("fff3de")
	var far_z = -6.35 if "expand" in upgrades else -3.18
	bounds = Rect2(-4.16,far_z,8.32,4.51-far_z)
	obstacles = [Rect2(-3.29,-1.06,1.54,4.31),Rect2(.51,.46,2.04,1.4)]
	for x in [-3.84,3.84]:
		obstacles.append(Rect2(x-.5,far_z-.2,1.0,1.05))
	targets = {
		"box": [Vector3(1.49,EYE,2.36),Vector3(1.49,1.045,1.16)],
		"register": [Vector3(-3.65,EYE,1.12),Vector3(-1.5,1.31,1.1)],
		"trade": [Vector3(-3.65,EYE,2.48),Vector3(-1.5,1.37,2.52)],
		"home": [HOME,HOME + Basis.from_euler(initial_angle)*Vector3.FORWARD]
	}
	var count = 4 if "expand" in upgrades else (2 if "rack" in upgrades else 1)
	for i in count:
		var center = (Interior.slot_position(i*8)+Interior.slot_position(i*8+3))*.5
		obstacles.append(Rect2(center.x-1.09,center.z-.827,2.18,1.205))
		targets["rack"+str(i)] = [Vector3(center.x,EYE,center.z+1.15),center-Vector3.UP*.15]
	if "demo" in upgrades:
		obstacles.append(Rect2(3.21,-.72,1.3,1.44))
		targets.demo = [Vector3(2.44,EYE,0),Interior.DEMO+Vector3.UP*1.42]
	# Share a collision map between walking and optional tap-to-travel.
	nav = AStarGrid2D.new()
	nav.region = Rect2i(-42,-64,85,110)
	nav.cell_size = Vector2(.1,.1)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for x in range(-42,43):
		for y in range(-64,46):
			var id = Vector2i(x,y)
			nav.set_point_solid(id,not clear(nav.get_point_position(id)))
	if not clear(Vector2(camera.position.x,camera.position.z)):
		camera.position = HOME
		camera.rotation = initial_angle


func clear(point: Vector2) -> bool:
	if not bounds.has_point(point):
		return false
	for rect in obstacles:
		if rect.has_point(point):
			return false
	return true


func travel(key: String):
	var start = Vector2(camera.position.x,camera.position.z)
	var to: Vector3 = targets[key][0]
	look_at_end = targets[key][1]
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
	camera.v_offset = lerpf(camera.v_offset,.016*sin(movement_time) if walking else 0.0,minf(delta*12,1))
	if held:
		held.rotation.z = -.11 + camera.v_offset*.65
		held.position.y = -.023 + camera.v_offset*.4 - lift


func look(relative: Vector2):
	path.clear()
	camera.rotation.y -= relative.x*.005
	camera.rotation.x = clampf(camera.rotation.x-relative.y*.005,-1.27,1.15)


func sync(data: Dictionary):
	if stock:
		stock.queue_free()
	stock = Node3D.new()
	add_child(stock)
	slots.clear()
	tray.clear()
	var boxes = data.items.values().filter(func(i): return i.location=="box").size()
	var back = 0
	var art = Art.new(stock)
	for id in data.items:
		var item = data.items[id]
		if item.location=="shelf":
			var game = Art.make_case(item.product,"$%.2f"%(item.price*.01),item.kind=="used")
			stock.add_child(game)
			game.position = Interior.slot_position(item.slot)
			slots[id] = game.position
			art.sign_text(game.position+Vector3(0,-.11,.164),"$%.2f"%(item.price*.01),.024,Art.INK)
		if item.location=="backroom" and id!=data.carried and back<(3 if boxes else 9):
			var copy = Art.make_case(item.product,"USED" if item.kind=="used" else "")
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
	if not art.batches.is_empty():
		art.finish()
	var key = data.carried
	if key != "":
		key += ":" + str(data.items[key].price)
	if key != carrying_key:
		var pickup = carrying_key==""
		carrying_key = key
		if held:
			held.queue_free()
			held = null
		if key != "":
			var item = data.items[data.carried]
			held = Art.make_case(item.product,"$%.2f"%(item.price*.01) if item.price else "",item.kind=="used")
			camera.add_child(held)
			add_hand(item.product=="gx")
			frame_hand()
			if hand_tween: hand_tween.kill()
			lift = .18 if pickup else 0
			hand_tween = create_tween()
			hand_tween.tween_property(self,"lift",0.0,.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func add_hand(console: bool):
	preload("res://first_person/hand.gd").attach(held, console)


func frame_hand():
	if held:
		var aspect = get_viewport().get_visible_rect().size.aspect()
		var console = held.has_meta("console")
		held.position = Vector3(.119 if aspect>1.2 else 0,-.023,-.41*maxf(1,.72/aspect) if console else -.36)
		held.rotation = Vector3(-.15,-.33 if aspect>1.2 else -.1,-.11)
