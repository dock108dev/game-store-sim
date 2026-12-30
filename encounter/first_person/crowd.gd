extends Node3D
## A visitor's saved route and progress determine their position. The mall
## opening has separate lanes for arriving shoppers, departures and trades.
const Interior = preload("res://first_person/interior.gd")
const Visitors = preload("res://first_person/visitors.gd")
const BOOTH := Interior.DEMO - Vector3.RIGHT*.96
const LAP_TIME := 2.2
const Art = preload("res://first_person/fixtures.gd")
const Shopper = preload("res://first_person/shopper.gd")
const TILL_LINE = Interior.TILL + Vector3(.97, 0, 0)
const QUEUE_GAP = .71
const INTAKE = TILL_LINE + Vector3(0, 0, 1.42)
const FRONT = Interior.FRONT
var reduced_motion := false
var scanning_id := ""
var actors := {}
var _racks := []
var _trade: Curve3D
var _exit: Curve3D
var _trial: Curve3D


var plan := {}


func _init():
	configure(null)


func configure(floor_node):
	plan = floor_node.plan if floor_node else {}
	_racks.clear()
	var entry := [Vector3(.59, 0, FRONT + 1.2), Vector3(.56, 0, FRONT),
		Vector3(.2, 0, 2.08), Vector3(.2, 0, .26)]
	var departure := [Vector3(-.57, 0, 2.2), Vector3(-.17, 0, FRONT),
		Vector3(-.17, 0, FRONT + 1.2)]
	_exit = _curve([TILL_LINE, Vector3(-.78, 0, 1.57)] + departure)
	_trade = _curve([Vector3(-.87, 0, FRONT + 1.2), Vector3(-.87, 0, FRONT - .4),
		Vector3(-1.55, 0, 3.64), INTAKE])

	_trial = _curve(entry.slice(0,2) + [Vector3(2.87,0,2.38), BOOTH])
	for index in 7:
		if floor_node and index in floor_node.bays and (plan or floor_node.bays.back()>=4):
			var spot := Interior.Plan.transform(index,plan)*Interior.browsing_point(index)
			var to_desk := TILL_LINE - Vector3.BACK * 2 * QUEUE_GAP
			_racks.append({
				"trial":_curve(_route(floor_node,BOOTH,spot)),
				"browse":spot,
				"in":_curve(entry + _route(floor_node,entry.back(),spot)),
				"to_counter":_curve(_route(floor_node,spot,to_desk)),
				"out":_curve(_route(floor_node,spot,Vector3(-.66,0,-.59)) + departure),
			})
			continue
		var browse := Interior.browsing_point(index)
		var inbound := []
		var outbound := []
		if index == 1:
			inbound = [Vector3(.68, 0, -.22)]
		elif index >= 2:
			# Enter the annex via the gap between the two front racks and
			# return down the till-side aisle, away from the incoming lane.
			inbound = [Vector3(1.33, 0, -.54), Vector3(1.33, 0, -2.57)]
			outbound = [Vector3(-1.43, 0, -2.77), Vector3(-1.43, 0, -.98)]
		var trial_route := [BOOTH, Vector3(2.67,0,-.32)]
		if index>=2:
			trial_route += inbound
		_racks.append({
			"trial": _curve(trial_route + [browse]),
			"browse": browse,
			"in": _curve(entry + inbound + [browse]),
			"to_counter": _curve([browse] + outbound + [TILL_LINE - Vector3.BACK * 2 * QUEUE_GAP]),
			"out": _curve([browse] + outbound + [Vector3(-.66, 0, -.59)] + departure),
		})


func _route(floor_node, start: Vector3, end: Vector3) -> Array:
	var points = [start]
	var path = floor_node.nav.get_point_path(Vector2i(roundi(start.x*10),roundi(start.z*10)),Vector2i(roundi(end.x*10),roundi(end.z*10)))
	for p in path:
		points.append(Vector3(p.x,0,p.y))
	points.append(end)
	return points


func _curve(points: Array) -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = .06
	for point in points:
		curve.add_point(point)
	return curve


func _position(v: Dictionary) -> Vector3:
	var path: Curve3D
	match v.route:
		"in": path = _trial if v.get("demo",false) else _racks[v.fixture]["in"]
		"browse":
			if not v.get("demo",false):
				return _racks[v.fixture].browse
			var duration: float = Visitors.DEMO_BROWSE[v.fixture]
			var t := clampf((v.t*duration-LAP_TIME)/(duration-LAP_TIME),0,1)
			path = _racks[v.fixture].trial
			return path.sample_baked(path.get_baked_length()*t,true)
		"queue": return TILL_LINE - Vector3.BACK * QUEUE_GAP * v.line
		"seller": path = _trade
		"out": path = _exit if v.get("from_till",v.carrying) else _racks[v.fixture].out
		_: path = _racks[v.fixture][v.route]
	return path.sample_baked(path.get_baked_length() * v.t, true)


# The scanner takes the pose of the exact line being scanned. A resumed
# checkout may have no shopper model yet, so it starts on the scanner.
func presented(id: String, unit_id: String) -> Node3D:
	if actors.has(id):
		for model in actors[id].hand.get_children():
			if model.get_meta("unit_id") == unit_id:
				return model
	return null


func people(visitors: Array, delta: float):
	var active := []
	for v in visitors:
		var spawned := not actors.has(v.id)
		if spawned:
			var person = Shopper.new(v.appearance, v.get("name",""))
			add_child(person)
			Art.shadow(person, Vector3.ZERO, Vector2(1.05, .66))
			actors[v.id] = person
		var actor = actors[v.id]
		active.append(v.id)
		var pos := _position(v)
		var shift: Vector3 = pos - actor.position
		var moving := not spawned and shift.length() > .0001
		var playing: bool = v.get("demo",false) and v.route=="browse" and pos.is_equal_approx(BOOTH)
		var angle := PI
		if moving:
			angle = atan2(shift.x, shift.z)
		elif playing:
			angle = PI/2
		elif v.route=="browse":
			angle += Interior.Plan.transform(v.fixture,plan).basis.get_euler().y
		elif v.route == "queue" or (v.route == "seller" and v.t == 1.0):
			angle = 0.0 if v.line > 0.0 else -PI / 2
		elif v.route == "out":
			angle = 0.0
		# Begin turning toward the destination before stopping. Position stays
		# on the visitor's path and no payment waits for the turn.
		if moving and v.route=="in" and not v.get("demo",false):
			var rack_angle := PI+Interior.Plan.transform(v.fixture,plan).basis.get_euler().y
			angle = lerp_angle(angle,rack_angle,smoothstep(.88,1,v.t))
		if moving and v.route=="queue":
			angle = lerp_angle(angle,-PI/2,1.0-smoothstep(0,.7,v.line))
		actor.rotation.y = lerp_angle(actor.rotation.y,angle,1.0 if spawned else 1.0-exp(-delta*13))
		actor.position = pos
		var scanning: bool = v.route == "queue" and v.id == scanning_id
		# Draw only outstanding lines. Previously scanning one item hid the
		# entire basket. Reloading midway derives the same pose from the scan.
		var lines: Array = []
		if v.carrying:
			if v.has("lines"):
				lines = v.lines.slice(v.scanned)
			elif not scanning:
				lines.append(v.unit)
				if v.get("extra",{}):
					lines.append(v.extra)
		var identity := lines.map(func(line): return [line.get("id",""),line.product,line.price,line.get("condition",""),line.get("variant",{})])
		if identity != actor.get_meta("basket",[]):
			actor.set_meta("basket",identity.duplicate(true))
			for child in actor.hand.get_children():
				child.free()
			var stack := 0.0
			actor.two_hands = lines.size()>0 and Art.footprint(lines[0].product)==2
			for i in lines.size():
				var model := Art.unit(lines[i])
				model.set_meta("unit_id",lines[i].get("id",""))
				actor.hand.add_child(model)
				var depth: float = model.get_meta("half_depth")
				if i:
					stack += depth + .003
					# The spare pad rests across the corner instead of hiding
					# the system name on the face of the console.
					model.position = Vector3(-.201 if actor.two_hands else -.029*i,-.014*i,stack)
					model.rotation.z = .025*i
				stack += depth
		var browsing: bool = v.route == "browse" and not playing
		var contact: bool = (v.route == "queue" and v.line == 0) or (v.route == "seller" and v.t == 1)
		actor.reduced_motion = reduced_motion
		if lines:
			actor.support_pad(lines.size()==1 and v.get("scanned",0)>0 and Art.footprint(v.lines[0].product)==2)
		var departure := 0.0
		if v.route=="out":
			departure = sin(PI*minf(v.t/.17,1))*(1.0 if v.carrying else -1.0)
		actor.pose(delta,moving,not lines.is_empty(),browsing,contact,playing,spawned,
			shift.length() if moving else 0.0,departure)
	for id in actors.keys():
		if id not in active:
			actors[id].queue_free()
			actors.erase(id)
