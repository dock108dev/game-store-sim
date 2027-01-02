extends RefCounted
## Isolated working copy. Only Store.install can commit a design.
const Floor = preload("res://first_person/floor.gd")
const Interior = preload("res://first_person/interior.gd")
const Plan = Interior.Plan
const FINISHES = ["cobalt","jade","plum","orange"]
const OPTIONS = {"window":["gx","zip"],"walls":["cream","cobalt"],"floor":["blue","charcoal"],"lights":["warm","cool"]}

var id := ""
var model: Floor
var design := {}
var plan := {}
var owned := []
var previous := []
var bay := 0
var close := false
var facade := false


func start(game, option: String, tier := "") -> bool:
	var d: Dictionary = game.store.data
	if d.phase != "prep": return false
	if option != "layout" and (not game.store.upgrades.has(option) or (option in d.upgrades and (option!="rack" or not tier))):
		return false
	if id == option: return true
	cancel(game)
	id = option
	design = d.design.duplicate(true)
	plan = d.plan.duplicate(true)
	if id=="rack" and tier: design.model = tier
	bay = 1 if id=="rack" else 0
	facade = id=="signs"
	close = id not in ["layout","rack","expand","remodel"]
	previous.clear()
	owned = d.upgrades.duplicate()
	# Locked previews include prerequisites without granting ownership.
	if id in ["expand","booth"] and "rack" not in owned: owned.append("rack")
	if id=="booth":
		for required in ["expand","demo"]:
			if required not in owned: owned.append(required)
	if id!="layout" and id not in owned: owned.append(id)
	game.shop.hide()
	model = Floor.new()
	game.add_child(model)
	model.camera.make_current()
	redraw(game)
	return true


func edit(game, cmd: String):
	if cmd=="view":
		close = not close
		facade = id=="signs"
	elif cmd=="next" and id=="layout":
		bay = (bay+1)%(game.store._capacity(owned)/8)
	elif cmd=="undo":
		if not previous: return
		var state = previous.pop_back()
		plan = state[0]
		design = state[1]
		bay = state[2]
	else:
		var before = [plan.duplicate(true),design.duplicate(true),bay]
		if cmd in OPTIONS and (cmd=="window" or "remodel" in owned):
			var values = OPTIONS[cmd]
			design[cmd] = values[1-values.find(design[cmd])]
			close = cmd=="window"
			facade = close
		elif id in ["rack","layout"]:
			if cmd in FINISHES:
				design.finishes[str(bay)] = cmd
			else:
				var p = plan.get(str(bay),[0,0,0]).duplicate()
				match cmd:
					"left": p[0] -= 1
					"right": p[0] += 1
					"up": p[1] -= 1
					"down": p[1] += 1
					"rotate": p[2] = (p[2]+1)%4
					"reset": p = [0,0,0]
					_: return
				if absi(p[0])>3 or absi(p[1])>2: return
				plan[str(bay)] = p
				close = false
		else: return
		if before[0]==plan and before[1]==design: return
		previous.append(before)
		if previous.size()>64: previous.pop_front()
	redraw(game)


func redraw(game):
	var d: Dictionary = game.store.data
	var render = design.duplicate(true)
	render.cutaway = not close
	model.rebuild(owned,plan,d.walnut,d.plaque,render)
	model.owner(game.shop.badge.text,game.shop.sleeve,game.shop.sign_board.text)
	model.terminal.text = game.shop.terminal.text
	var scene = d.duplicate()
	scene.plan = plan
	model.sync(scene)
	if model.held: model.held.hide()
	if not close and id in ["rack","layout"]:
		var marker = Interior.new(model.room)
		var pose = Plan.transform(bay,plan)
		marker.local = pose * Transform3D(Basis.IDENTITY,Plan.BAYS[bay]+Vector3(0,.025,.04))
		var tint = Color("fb4123") if Plan.problem(plan,owned) else Color("23ef8f")
		for side in [-1,1]:
			marker.box(Vector3(side*.51,0,0),Vector3(.045,.025,.84),tint)
			marker.box(Vector3(0,0,side*.4),Vector3(1.02,.025,.045),tint)
			marker.box(Vector3(.09*side,0,.59),Vector3(.24,.025,.065),tint,Basis(Vector3.UP,side*.66))
		marker.finish()
	resize(game)


func resize(game):
	if not id: return
	var view: Vector2 = game.get_viewport().get_visible_rect().size
	var camera := model.camera
	camera.environment.background_color = Color("456bbc") if not close else Color("ddedff")
	var aspect = view.aspect()
	var narrow = aspect < .92
	var back := model.bounds.position.y
	var eye := Floor.HOME
	var target := Vector3(0,1.48,back)
	var height: float
	if not close:
		target = Vector3(0,1.25,.52 if back > -4 else -1.03)
		eye = target + Vector3(0,8.4,11.2)
		height = maxf(12.3/aspect,26 if back < -4 else 21) if narrow else maxf(19/aspect,13.8 if back < -4 else 11.4)
	else:
		match "signs" if facade else id:
			"rack","hooks","cabinet","bin","layout":
				var focus = model.targets["rack"+str(Plan.EXTRAS.get(id,bay))]
				target = focus[1] - Vector3.UP*.29
				eye = focus[0] + (focus[0]-focus[1]).normalized()*.47
			"plants":
				target = Vector3(-3.84,1.15,back+.24)
				eye = Vector3(-3.22,Floor.EYE,back+3.5) if back < -4 else Vector3(-1.32,Floor.EYE,back+1.93)
			"posters":
				eye = Vector3(1.55,Floor.EYE,back+3.38)
				target = Vector3(-.45,1.60,back)
			"signs":
				eye = Vector3(0,1.59,10.1)
				target = Vector3(0,1.7,4.8)
			"demo":
				eye = Vector3(1.64,Floor.EYE,-.37)
				target = Interior.DEMO + Vector3.UP*1.18
			"booth":
				eye = Vector3(.92,2.28,-1.68)
				target = Interior.SECOND_BOOTH + Vector3(0,1.06,1.67)
		height = eye.distance_to(target)*(2.3 if narrow else 1.41)
		if facade: height = 10.2/aspect if narrow else maxf(15.0/aspect,6.8)
	camera.position = eye
	camera.look_at(target)
	# Shift the projection, not the eye. Translating a portrait camera down
	# to avoid the controls could put it below the shop or the mall floor.
	var offset = Vector2(0,-.23) if narrow else Vector2(.16*aspect,-.04)
	var span = .05*height/eye.distance_to(target)
	camera.set_frustum(span,offset*span,.05,120)


func cancel(game):
	if not id: return
	id = ""
	game.shop.show()
	game.shop.camera.make_current()
	model.free()
	model = null
