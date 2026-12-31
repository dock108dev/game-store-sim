extends RefCounted
## Temporary view while the desk is open. The live Floor keeps its camera,
## route, collisions, selection and held case. Never call Store.upgrade here.
const Floor = preload("res://first_person/floor.gd")
const Interior = preload("res://first_person/interior.gd")

var id := ""
var model: Floor


func start(game, option: String) -> bool:
	var d: Dictionary = game.store.data
	if d.phase != "prep" or option in d.upgrades or not game.store.upgrades.has(option):
		return false
	if id == option:
		return true
	cancel(game)
	id = option
	var layout: Array = d.upgrades.duplicate()
	# Include the prerequisite fixtures so even a new shop can see where
	# the second booth goes. An unassigned cabinet stays on standby.
	if id in ["expand","booth"] and "rack" not in layout:
		layout.append("rack")
	if id == "booth":
		for required in ["expand","demo"]:
			if required not in layout:
				layout.append(required)
	layout.append(id)
	model = Floor.new()
	game.add_child(model)
	model.rebuild(layout,d.plan,d.walnut,d.plaque)
	model.owner(game.shop.badge.text,game.shop.sleeve,game.shop.sign_board.text)
	model.terminal.text = game.shop.terminal.text
	model.sync(d)
	if model.held:
		model.held.hide()
	game.shop.hide()
	model.camera.make_current()
	resize(game)
	return true


func resize(game):
	if not id:
		return
	var camera := model.camera
	var narrow: bool = game.get_viewport().get_visible_rect().size.aspect() < .8
	camera.fov = 88 if narrow else 65
	var back := model.bounds.position.y
	var eye := Floor.HOME
	var target := Vector3(0,1.48,back)
	match id:
		"rack","hooks","cabinet","bin":
			var focus = model.targets["rack"+str(Interior.Plan.EXTRAS.get(id,1))]
			target = focus[1]
			eye = focus[0]
		"plants":
			target = Vector3(-3.84,1.15,back+.24)
			eye = Vector3(-3.22,Floor.EYE,back+3.5) if back < -4 else Vector3(-1.32,Floor.EYE,back+1.93)
		"posters":
			eye = Vector3(1.55,Floor.EYE,back+3.38)
			target = Vector3(-.45,1.60,back)
		"signs":
			target.y = 2.36
			if narrow:
				eye.z = 4.32
				camera.fov = 100
		"demo":
			eye = Vector3(1.64,Floor.EYE,-.37)
			target = Interior.DEMO + Vector3.UP*1.18
		"expand":
			eye = Vector3(1.46,Floor.EYE,-.63)
			target = Vector3(0,1.0,back+1.6)
		"booth":
			eye = Vector3(.82,Floor.EYE,-2.45) if narrow else Vector3(.92,2.28,-1.68)
			target = Interior.SECOND_BOOTH + Vector3(0,1.06,.1 if narrow else 1.67)
		"remodel":
			target.y = .85
	camera.position = eye
	camera.look_at(target)


func cancel(game):
	if not id:
		return
	id = ""
	game.shop.show()
	game.shop.camera.make_current()
	model.free()
	model = null
