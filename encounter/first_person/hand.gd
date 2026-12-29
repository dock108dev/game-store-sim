extends RefCounted
## Grip coordinates are relative to the right edge of the front cover.
const Part = preload("res://first_person/shopper.gd").Part
const SKIN = Color("d8905e")


static func attach(package: Node3D, console: bool, sleeve := Color("243550"), scanning := false):
	var depth: float = package.get_meta("half_depth",.06 if console else .0095)
	var hands := Node3D.new()
	hands.name = "Grip"
	package.add_child(hands)
	var hand := Node3D.new()
	hands.add_child(hand)
	hand.position = Vector3(.145 if console else .0725, -.046 if console else -.055, depth)
	var part := Part.new()
	var wrist := Basis(Vector3.BACK, .34 if console else .54)
	var heel := Vector3(.038, -.032, .002)
	# Forearm and ribbed staff jacket cuff.
	part.shape(SKIN, [[-.067,.036,.032],[-.04,.032,.028],[-.014,.029,.026],
		[.002,.03,.024],[.02,.022,.019],[.034,0,0]], heel, 12, wrist)
	part.shape(sleeve, [[-1.26 if scanning else -.69,.082,.077],[-.43,.068,.061],[-.11,.05,.047],[-.097,.055,.053],
		[-.083,.051,.049],[-.078,.056,.051],[-.062,.042,.04]], heel, 12, wrist)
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
		# The pad carton is thick enough to hook the tips just over the rear lip.
		var joint := Vector3(.012,p.y,-.046) if depth>.02 else Vector3(-.004,p.y,-.029)
		var tip := Vector3(-.031,p.y+.002,-.028)
		if depth>.02:
			tip = Vector3(.008,p.y,-.081) if console else Vector3(.003,p.y,-.068)
		var tone := SKIN.darkened(.035*i)
		part.bead(tone, p, Vector3(.012,.0095,.012))
		part.line(tone, p, joint, .01, .009)
		part.line(tone, joint, tip, .009, .008)
		part.bead(tone, joint, Vector3(.009,.009,.009))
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
	if console:
		# Mirror the same mesh on the other short end of the heavy GX set.
		var support := hand.duplicate() as Node3D
		support.position.x = -hand.position.x
		support.scale.x = -1
		hands.add_child(support)
