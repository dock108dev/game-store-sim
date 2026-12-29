extends RefCounted
## Local origin at the right edge of the package, on its front cover.
const Part = preload("res://first_person/shopper.gd").Part
const SKIN = Color("d8905e")


static func attach(package: Node3D, console: bool, sleeve := Color("243550")):
	var hand := Node3D.new()
	hand.name = "Grip"
	package.add_child(hand)
	hand.position = Vector3(.145, -.046, .06) if console else Vector3(.0725, -.055, .0095)
	var part := Part.new()
	var wrist := Basis(Vector3.BACK, .54)
	var heel := Vector3(.038, -.032, .002)
	# Forearm and ribbed staff jacket cuff.
	part.shape(SKIN, [[-.087,.039,.036],[-.04,.032,.028],[0,.031,.029],[.02,.024,.024],[.034,0,0]], heel, 12, wrist)
	part.shape(sleeve, [[-.33,.064,.056],[-.096,.055,.053],[-.077,.057,.05],[-.062,.042,.04]], heel, 12, wrist)
	part.shape(sleeve.darkened(.31), [[-.068,.044,.042],[-.042,.04,.038],[-.038,.036,.034],[-.038,0,0]], heel, 12, wrist)
	part.shape(Color("e99739"), [[-.056,.043,.041],[-.051,.043,.041]], heel, 12, wrist)
	# Palm outside the edge. Fingers wrap behind the thin case or along the carton.
	var base := Vector3(.022,.0,-.004)
	part.shape(SKIN, [
		[-.045,0,0],[-.033,.019,.018],[-.022,.025,.024],[.016,.024,.021],
		[.03,.019,.017],[.036,.015,.014],[.04,.01,.012],[.041,0,0]
	], base, 12, Basis(Vector3.BACK,.23))
	for i in 4:
		var p := Vector3(.012, .033-i*.018, -.016)
		var joint := p + (Vector3(.001,0,-.025) if console else Vector3(-.016,0,-.014))
		var tip := joint + (Vector3(0,0,-.027) if console else Vector3(-.028,.002,0))
		var tone := SKIN.darkened(.035*i)
		part.bead(tone, p, Vector3(.012,.0095,.012))
		part.line(tone, p, joint, .01, .009)
		part.line(tone, joint, tip, .009, .008)
		part.bead(tone, tip, Vector3(.008,.008,.008))
	# Bent thumb rests above the price sticker. The nail follows the thumb tip.
	var bend := Basis(Vector3.BACK, .66 if console else .79)
	var knuckle := Vector3(.007, .012, .017)
	part.bead(SKIN, Vector3(.019, -.003, .014), Vector3(.019,.031,.015), wrist)
	part.shape(SKIN.lightened(.045), [
		[-.014,0,0],[-.008,.014,.011],[0,.014,.013],[.009,.012,.011],
		[.022,.012,.011,-.003],[.029,.01,.01,-.005],[.033,.006,.007,-.005],[.035,0,0,-.005]
	], knuckle, 12, bend)
	var nail := knuckle + bend * Vector3(0,.023,.007)
	part.bead(Color("f6bc94"), nail, Vector3(.0077,.0085,.0022), bend * Basis(Vector3.RIGHT,-.18))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .83
	part.mount(hand, mat)
