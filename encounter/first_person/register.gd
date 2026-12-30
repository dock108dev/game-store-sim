extends RefCounted
## Moulded POS equipment. All opaque parts share the shop's existing mesh batch.
const Art = preload("res://first_person/fixtures.gd")
const CREAM = Color("dfdac8")
const GREY = Color("aaa99e")
const DARK = Color("42434c")
const LED = Color("7dff8b")
var art
var surface: SurfaceTool
var laser: Node3D
var slip: Node3D
var reader: Label3D
var feed: Tween


func build(shop) -> Label3D:
	art = shop
	surface = art.surface(null)
	_cash_drawer()
	_keyboard()
	_printer()
	_scanner()
	_wiring()
	var screen := _monitor()
	art = null
	surface = null
	return screen


# One display on the scanner stays in view when portrait cuts off the CRT.
# None of these meshes or transitions feed back into the sale.
func feedback(scanned: bool, paid: bool, reduced_motion: bool):
	laser.visible = scanned
	reader.text = "SCANNED" if scanned else "PAID" if paid else "READY"
	reader.modulate = Art.YELLOW if scanned else LED if paid else Color("92cff1")
	if slip.visible == paid: return
	slip.visible = paid
	if feed: feed.kill()
	slip.scale.y = 1.0
	if paid and not reduced_motion:
		slip.scale.y = .05
		feed = slip.create_tween()
		feed.tween_property(slip,"scale:y",1.0,.18)


func _triangle(a: Vector3, b: Vector3, c: Vector3):
	surface.set_normal((c-a).cross(b-a).normalized())
	surface.set_uv(Vector2.ZERO)
	surface.add_vertex(a)
	surface.set_uv(Vector2.UP)
	surface.add_vertex(b)
	surface.set_uv(Vector2.RIGHT)
	surface.add_vertex(c)


# Rounded rectangular sections from rear to front, with depth, width, height and radius.
func _shell(center: Vector3, color: Color, sections: Array, rotation := Basis.IDENTITY):
	surface.set_color(color)
	var prev := PackedVector3Array()
	for section in sections:
		var points := PackedVector3Array()
		var r: float = section[3]
		for corner in 4:
			var x: float = (section[1]*.5-r) * (1 if corner in [0,3] else -1)
			var y: float = (section[2]*.5-r) * (1 if corner < 2 else -1)
			for step in 4:
				var angle := (corner+step/3.0)*PI*.5
				var p := Vector3(x+cos(angle)*r, y+sin(angle)*r, section[0])
				points.append(art.local * (center+rotation*p))
		var cap: Vector3 = art.local * (center + rotation.z*section[0])
		for i in 16:
			var j := (i+1)%16
			if prev.is_empty():
				_triangle(cap, points[i], points[j])
			else:
				_triangle(prev[i], points[i], prev[j])
				_triangle(prev[j], points[i], points[j])
			if section == sections.back():
				_triangle(cap, points[j], points[i])
		prev = points


func _monitor() -> Label3D:
	# Deep, tapered tube with a vented skirt and a rounded dark glass face.
	_shell(Vector3(.54,1.14,-.09), GREY, [[-.116,.23,.035,.012],[.205,.31,.038,.012]])
	_shell(Vector3(.54,1.333,0), CREAM, [
		[-.315,.238,.245,.041],[-.28,.28,.283,.037],[-.063,.405,.347,.03],
		[.08,.418,.354,.029],[.103,.397,.336,.022]])
	Art.shadow(art.parent, art.local*Vector3(.54,1.121,-.061), Vector2(.56,.45), .55)
	for i in 7:
		for side in [-1, 1]:
			art.box(Vector3(.54+.206*side,1.432,-.048+i*.018), Vector3(.008,.061,.005), DARK)
		art.box(Vector3(.61+i*.012,1.511,.015), Vector3(.005,.002,.072), DARK)
	_shell(Vector3(.54,1.349,0), DARK, [[.103,.374,.265,.023],[.111,.36,.251,.022]])
	_shell(Vector3(.54,1.349,0), Color("101d29"), [
		[.111,.351,.242,.024],[.119,.338,.231,.035],[.12,.27,.169,.036]])
	# Reflected tubes at the top of the convex glass, clear of both lines.
	for i in 2:
		art.face(surface,art.local*Vector3(.489,1.437-i*.009,.121),
			art.local.basis.x*.175,Vector3.UP*.004,Color("31495a"))
	# Injection-moulded join and the vent slots visible from the entrance.
	_shell(Vector3(.54,1.333,0), GREY, [[.054,.418,.355,.03],[.058,.419,.355,.03]])
	for n in 9:
		art.box(Vector3(.452+n*.022,1.389,-.316), Vector3(.008,.064,.003), DARK)
	art.box(Vector3(.54,1.306,-.316),Vector3(.137,.045,.003),GREY)
	art.box(Vector3(.54,1.306,-.318),Vector3(.108,.022,.002),DARK)
	for i in 5:
		art.box(Vector3(.524+i*.019,1.201,.106), Vector3(.013,.007,.008), GREY)
	_shell(Vector3(.684,1.201,0), DARK, [[.103,.031,.019,.008],[.11,.027,.016,.007]])
	art.box(Vector3(.654,1.201,.106), Vector3(.009,.005,.007), LED)
	art.sign_text(Vector3(.402,1.201,.105),"Nova / 15",.014,DARK,true)
	return art.sign_text(Vector3(.54,1.34,.122),"REPLAY POS\n READY",.042,Color("87ffab"))


func _cash_drawer():
	_shell(Vector3(.54,1.065,0), GREY, [[-.318,.54,.112,.01],[.231,.54,.112,.01],[.246,.524,.104,.009]])
	art.box(Vector3(.54,1.066,.247), Vector3(.49,.074,.006), DARK)
	art.box(Vector3(.54,1.066,.25), Vector3(.48,.066,.01), CREAM)
	art.box(Vector3(.54,1.069,.256), Vector3(.243,.014,.004), Art.INK)
	_shell(Vector3(.744,1.068,0), DARK, [[.255,.031,.031,.015],[.26,.026,.026,.012]])
	art.box(Vector3(.744,1.068,.261), Vector3(.003,.015,.004), Art.INK)


func _keyboard():
	_shell(Vector3(.54,1.027,.36), CREAM, [[-.017,.46,.182,.017],[.017,.46,.182,.017],[.025,.449,.171,.015]], Basis(Vector3.RIGHT,-PI/2))
	art.box(Vector3(.54,1.053,.36), Vector3(.422,.004,.147), DARK)
	for row in 4:
		for i in 13:
			if row == 3 and i in [4,5,6,7]:
				continue
			var space := row == 3 and i == 3
			var w := .157 if space else .029
			var pos := Vector3(.348+i*.032+(.064 if space else 0),1.055,.306+row*.036)
			var color := Art.RED if i == 12 else GREY if row==3 and not space else Art.WHITE
			if i in [9,10,11]: color = Art.YELLOW if row==3 else Color("abcbd8")
			art.box(pos+Vector3.UP*.004, Vector3(w,.01,.033), color.darkened(.19))
			art.box(pos+Vector3.UP*.011, Vector3(w-.006,.006,.027), color)
			if not space:
				art.box(pos+Vector3(-.005,.0146,-.005), Vector3(.007,.001,.003), DARK)


func _printer():
	Art.shadow(art.parent, art.local*Vector3(-.59,1.01,.09), Vector2(.44,.41))
	_shell(Vector3(-.59,1.105,.09), GREY, [[-.106,.205,.19,.022],[.094,.205,.19,.018],[.11,.184,.17,.014]])
	_shell(Vector3(-.59,1.169,.09), CREAM, [[-.109,.209,.09,.035],[.089,.209,.09,.027],[.115,.191,.061,.016]])
	art.sign_text(Vector3(-.596,1.167,.207),"T-90",.019,DARK,true)
	for i in 7:
		art.box(Vector3(-.622+i*.016,1.065,.201), Vector3(.007,.033,.004), DARK)
	art.box(Vector3(-.649,1.167,.207), Vector3(.014,.01,.006), LED)
	art.box(Vector3(-.52,1.167,.207), Vector3(.032,.016,.006), DARK)
	art.box(Vector3(-.59,1.213,.099), Vector3(.152,.007,.04), DARK)
	art.box(Vector3(-.59,1.217,.116),Vector3(.149,.004,.006),Art.METAL)
	# Paper rises out of the slot only after settlement.
	slip = Node3D.new()
	art.parent.add_child(slip)
	slip.transform = art.local.translated_local(Vector3(-.59,1.214,.091))
	slip.hide()
	var receipt := Art.new(slip)
	receipt.box(Vector3(0,.065,-.011),Vector3(.128,.132,.002),Art.WHITE,Basis(Vector3.RIGHT,-.17))
	receipt.box(Vector3(0,.141,-.023),Vector3(.128,.023,.002),Art.WHITE,Basis(Vector3.RIGHT,-.31))
	receipt.box(Vector3(0,.119,-.019),Vector3(.055,.008,.002),DARK)
	for i in 8:
		var pos := Vector3(0,.1-i*.011,-.015+i*.0019)
		receipt.box(pos+Vector3.LEFT*.014,Vector3(.068 if i<6 else .04,.003,.001),DARK)
		receipt.box(pos+Vector3.RIGHT*.043,Vector3(.018,.003,.001),DARK)
	receipt.finish()


func _scanner():
	Art.shadow(art.parent, art.local*Vector3(0,1.01,0), Vector2(.85,.63))
	_shell(Vector3(0,1.009,0), DARK, [[0,.426,.336,.039],[.052,.414,.32,.035],[.079,.38,.295,.032]], Basis(Vector3.RIGHT,-PI/2))
	art.box(Vector3(0,1.091,0), Vector3(.335,.008,.26), Art.METAL)
	art.box(Vector3(0,1.096,0), Vector3(.302,.004,.219), Art.INK)
	art.box(Vector3(0,1.098,0), Vector3(.286,.002,.205), Color("395263"))
	for side in [-1,1]:
		for edge in [-1,1]:
			art.box(Vector3(.155*edge,1.096,.118*side),Vector3(.009,.003,.009),DARK)
	art.box(Vector3(0,1.046,.168),Vector3(.201,.044,.008),Art.INK)
	reader = art.sign_text(Vector3(0,1.046,.173),"READY",.033,LED)
	laser = Node3D.new()
	art.parent.add_child(laser)
	laser.transform = art.local.translated_local(Vector3(0,1.10,0))
	laser.hide()
	var beam := Art.new(laser)
	beam.box(Vector3.ZERO, Vector3(.274,.001,.028), Color("b63842"))
	beam.box(Vector3.UP*.001, Vector3(.276,.001,.009), Color("ff7457"))
	beam.box(Vector3(0,-.027,.169),Vector3(.185,.005,.004),Color("ff7457"))
	beam.finish()
	for i in 3:
		art.box(Vector3(.098+i*.019,1.041,.166), Vector3(.011,.009,.004), LED if i==2 else Art.INK)


func _wiring():
	# Leads gather at a single grommet behind the scanner.
	var port := Vector3(-.23,1.016,-.309)
	art.box(port-Vector3.UP*.004,Vector3(.08,.006,.046),DARK)
	for cable in [
		[Vector3(.54,1.279,-.314),Vector3(.54,1.09,-.379),Vector3(.42,1.016,-.391)],
		[Vector3(-.59,1.059,-.02),Vector3(-.59,1.016,-.134),Vector3(-.49,1.016,-.277)],
		[Vector3(-.087,1.022,-.158),Vector3(-.115,1.016,-.241)]]:
		var last := port
		cable.reverse()
		for p in cable:
			var delta: Vector3 = p-last
			art.box(last+delta*.5,Vector3(.012,.012,delta.length()+.004),Art.INK,Basis.looking_at(delta))
			last = p
