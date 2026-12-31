extends Node3D
## A visitor's saved route and progress determine their position. The mall
## opening has separate lanes for arriving shoppers, departures and trades.
const Interior = preload("res://first_person/interior.gd")
const Visitors = preload("res://first_person/visitors.gd")
const BOOTH := Interior.DEMO - Vector3.RIGHT*.96
const LAP_TIME := 2.2
const TRIAL_INSPECTION := .76
const PAID_RETURN := .14
const Art = preload("res://first_person/fixtures.gd")
const Shopper = preload("res://first_person/shopper.gd")
const TILL_LINE = Interior.TILL + Vector3(.97, 0, 0)
const QUEUE_GAP = .71
const INTAKE = TILL_LINE + Vector3(0, 0, 1.42)
const FRONT = Interior.FRONT
const NO_LINES := []
const NO_VARIANT := {}
var reduced_motion := false
var scanning_id := ""
var actors := {}
var _racks := []
var _trade: Curve3D
var _exit: Curve3D
var _trial: Curve3D


var plan := {}
var _floor: Node3D
var _rest := {}
var _paid := {}


func _init():
	configure(null)


func configure(floor_node):
	_restore_display()
	_floor = floor_node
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
			var t := clampf((v.t*duration-LAP_TIME)/(duration-LAP_TIME-TRIAL_INSPECTION),0,1)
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


# Only one buyer browses at once. Keep the shelf model in its stock node
# until Store decides. A cancelled or interrupted visit cannot strand it.
func _restore_display():
	for model in _rest:
		if is_instance_valid(model):
			model.transform = _rest[model]
	_rest.clear()


func _shelf_copy(id: String) -> Node3D:
	return _floor.display_models.get(id) if _floor else null


func _align(v: Dictionary, pos: Vector3, spot: Vector3, progress: float) -> Vector3:
	match v.route:
		"in": return pos.lerp(spot,smoothstep(.82,1,v.t))
		"browse": return pos.lerp(spot,smoothstep(-.16,0,progress))
		"out":
			var path: Curve3D = _racks[v.fixture].out
			var t := clampf((v.t-.18)/.82,0,1)
			return spot.lerp(path.sample_baked(path.get_baked_length()*t,true),smoothstep(0,.15,t))
		"to_counter":
			var path: Curve3D = _racks[v.fixture].to_counter
			var ease := smoothstep(0,.62,v.t)
			var walk := path.sample_baked(path.get_baked_length()*v.t*lerpf(.38,1,ease),true)
			return walk+(spot-_racks[v.fixture].browse)*(1.0-ease)
	return pos


func _spot(frame: Transform3D, wide: bool) -> Vector3:
	var offset := 0.0 if wide else .0895
	return frame.origin+frame.basis*Vector3(offset,-frame.origin.y,.444)


# Settlement already succeeded. Only the initial pose is transient, so a
# restart during this return simply shows the paid order in the buyer's hands.
func paid_order(id: String, scanner: Node3D):
	if scanner and not reduced_motion:
		_paid[id] = scanner.get_children().map(func(m): return m.global_transform)


func people(visitors: Array, delta: float):
	_restore_display()
	var active := []
	for v in visitors:
		var spawned := not actors.has(v.id)
		if spawned:
			var person = Shopper.new(v.appearance, v.get("name",""))
			add_child(person)
			Art.shadow(person, Vector3.ZERO, Vector2(1.05, .66))
			actors[v.id] = person
		var actor: Shopper = actors[v.id]
		active.append(v.id)
		var pos := _position(v)
		if v.route=="out" and v.carrying and not reduced_motion:
			var walk := maxf(0,(v.t-PAID_RETURN)/(1.0-PAID_RETURN))
			pos = _exit.sample_baked(walk*_exit.get_baked_length(),true)
		var progress: float = v.t
		if v.get("demo",false) and v.route=="browse":
			progress = 1.0-(1.0-v.t)*Visitors.DEMO_BROWSE[v.fixture]/TRIAL_INSPECTION
		var model: Node3D
		var extra: Node3D
		if not reduced_motion and v.get("preview",NO_LINES) and progress>=-.16:
			model = _shelf_copy(v.preview[0])
			if model:
				_rest[model] = model.transform
				pos = _align(v,pos,_spot(model.transform,model.has_meta("console")),progress)
				if v.preview.size()>1:
					extra = _shelf_copy(v.preview[1])
					if extra: _rest[extra] = extra.transform
		var taking: bool = not reduced_motion and v.route=="to_counter" and v.get("lines",NO_LINES).size()>0
		if taking:
			var line: Dictionary = v.lines[0]
			var frame := Interior.Plan.transform(v.fixture,plan)
			var width := Art.footprint(line.product)
			frame.origin = frame*Interior.slot_position(line.slot,width)
			pos = _align(v,pos,_spot(frame,width==2),progress)
		var shift: Vector3 = pos - actor.position
		var distance := shift.length()
		var moving := not spawned and distance > .0001
		var playing: bool = v.get("demo",false) and v.route=="browse" and pos.is_equal_approx(BOOTH)
		var angle := _direction(v,moving,shift,playing,taking,model)
		# Compare at Node3D precision so settled visitors don't invalidate
		# their entire hierarchy while the independent pose keeps animating.
		var facing: Vector3 = actor.rotation
		var previous_yaw := facing.y
		facing.y = lerp_angle(previous_yaw,angle,1.0 if spawned else 1.0-exp(-delta*13))
		if facing.y != previous_yaw:
			actor.rotation = facing
		if shift != Vector3.ZERO:
			actor.position = pos
		var scanning: bool = v.route == "queue" and v.id == scanning_id
		# Draw only outstanding lines. Previously scanning one item hid the
		# entire basket. Reloading midway derives the same pose from the scan.
		var lines: Array = NO_LINES
		if v.carrying:
			if v.has("lines"):
				lines = v.lines if v.scanned == 0 else v.lines.slice(v.scanned)
			elif not scanning:
				lines = [v.unit]
				if v.has("extra") and v.extra:
					lines.append(v.extra)
		_basket(actor,lines,taking)
		var browsing: bool = v.route == "browse" and not playing
		var contact: bool = (v.route == "queue" and v.line == 0) or (v.route == "seller" and v.t == 1)
		actor.reduced_motion = reduced_motion
		if lines:
			actor.support_pad(lines.size()==1 and v.get("scanned",0)>0 and Art.footprint(v.lines[0].product)==2)
		var departure := 0.0
		if v.route=="out":
			departure = sin(PI*minf(v.t/.33,1))*(1.0 if v.carrying else -1.0)
		actor.pose(delta,moving,not lines.is_empty(),browsing and not model,contact,playing,spawned,
			distance if moving else 0.0,departure)
		if model and v.route in ["browse","out"]:
			actor.examine_case(model,extra,progress,v.route=="out")
		elif taking:
			actor.leave_shelf(v.t)
			actor.set_meta("turning",true)
		elif lines and actor.get_meta("turning",false):
			for unit in actor.hand.get_children():
				unit.rotation.y = 0
			actor.remove_meta("turning")
		match v.get("trade_status",""):
			"counter": actor.react_to_price(0,.48)
			"refused": actor.react_to_price(0,.9)
			"accepted","completed": actor.react_to_price(.75,0)
		_return_order(actor,v)
	for id in actors.keys():
		if id not in active:
			actors[id].queue_free()
			actors.erase(id)
			_paid.erase(id)


func _same_basket(previous: Array, lines: Array) -> bool:
	if previous.size() != lines.size():
		return false
	for i in lines.size():
		var old: Dictionary = previous[i]
		var line: Dictionary = lines[i]
		if old.get("id","") != line.get("id","") or old.product != line.product or old.price != line.price \
				or old.get("condition","") != line.get("condition","") \
				or old.get("variant",NO_VARIANT) != line.get("variant",NO_VARIANT):
			return false
	return true


func _basket(actor: Shopper, lines: Array, taking: bool):
	if not _same_basket(actor.get_meta("basket",NO_LINES),lines):
		# Variants can change in place, including the seal on a seller's copy.
		actor.set_meta("basket",lines.duplicate(true))
		for child in actor.hand.get_children():
			child.free()
		var stack := 0.0
		actor.two_hands = lines.size()>0 and Art.footprint(lines[0].product)==2
		for i in lines.size():
			var model: Node3D
			if taking:
				model = _shelf_copy(lines[i].id)
			if model:
				_floor.display_models.erase(lines[i].id)
				model.get_parent().remove_child(model)
				model.transform = Transform3D.IDENTITY
			else:
				model = Art.unit(lines[i])
			model.set_meta("unit_id",lines[i].get("id",""))
			actor.hand.add_child(model)
			var depth: float = model.get_meta("half_depth")
			if i:
				stack += depth + .003
				# The spare pad rests across the corner instead of hiding
				# the system name on the face of the console.
				model.position = Shopper.stack_offset(actor.two_hands,stack,i)
			stack += depth


func _return_order(actor: Shopper, v: Dictionary):
	if _paid.has(v.id):
		if reduced_motion or v.t>=PAID_RETURN or v.route!="out":
			for model in actor.hand.get_children():
				if model.has_meta("grip"):
					model.transform = model.get_meta("grip")
					model.remove_meta("grip")
					if model.has_node("Grip"):
						model.get_node("Grip").free()
			_paid.erase(v.id)
		else:
			var origins: Array = _paid[v.id]
			for i in mini(origins.size(),actor.hand.get_child_count()):
				var model: Node3D = actor.hand.get_child(i)
				if not model.has_meta("grip"):
					model.set_meta("grip",model.transform)
				var goal: Transform3D = actor.hand.global_transform*model.get_meta("grip")
				var progress: float = v.t/PAID_RETURN
				var t := smoothstep(.15,.85,progress)
				model.global_transform = origins[i].interpolate_with(goal,t)
				model.global_position.y += sin(PI*t)*.12
				if actor.two_hands and origins.size()>1:
					# Clear the glass with the GX before the smaller pad crosses its face.
					var arc := Vector3(.125,0,.086) if i==0 else Vector3(-.16,.112,-.086)
					model.global_position += arc*sin(PI*t)
				# One palm per parcel for the two-stop GX checkout.
				if _floor and (i==0 or i==origins.size()-1):
					var single := origins.size()==1
					var left: bool = _floor.left_grip if single else i>0
					preload("res://first_person/hand.gd").pass_back(model,_floor.sleeve,left,single,progress)


func _direction(v: Dictionary, moving: bool, shift: Vector3, playing: bool,
		taking: bool, model: Node3D) -> float:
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
	if taking:
		var start := Interior.Plan.transform(v.fixture,plan).basis.get_euler().y+PI
		angle = lerp_angle(start,angle,smoothstep(0,.4,v.t))
	if model and v.route=="out":
		angle = lerp_angle(model.basis.get_euler().y+PI,angle,smoothstep(.18,.31,v.t))
	if v.route=="out" and v.carrying and not reduced_motion:
		angle = lerp_angle(-PI/2,angle,smoothstep(PAID_RETURN,.29,v.t))
	return angle
