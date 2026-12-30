extends RefCounted
## Grip coordinates are relative to the right edge of the front cover.
const Part = preload("res://first_person/shopper.gd").Part
const SKIN = Color("d8905e")


static func attach(package: Node3D, console: bool, sleeve := Color("243550"), scanning := false, left := false, paired := true):
	var depth: float = package.get_meta("half_depth",.06 if console else .0095)
	var hands := Node3D.new()
	hands.name = "Grip"
	hands.scale.x = -1 if left else 1
	package.add_child(hands)
	var hand := CheckoutHand.new() if scanning else Node3D.new()
	hands.add_child(hand)
	hand.position = Vector3(.145 if console else .0725, -.046 if console else -.055, depth)
	var part := Part.new()
	var wrist := Basis(Vector3.BACK, .34 if console else .54)
	var heel := Vector3(.038, -.032, .002)
	# Forearm and ribbed staff jacket cuff.
	part.shape(SKIN, [[-.067,.036,.032],[-.04,.032,.028],[-.014,.029,.026],
		[.002,.03,.024],[.02,.022,.019],[.034,0,0]], heel, 12, wrist)
	if scanning:
		_checkout_sleeve(part, heel, wrist, sleeve)
	else:
		part.shape(sleeve, [[-.69,.082,.077],[-.43,.068,.061],[-.11,.05,.047],[-.097,.055,.053],
			[-.083,.051,.049],[-.078,.056,.051],[-.062,.042,.04]], heel, 12, wrist)
	part.shape(sleeve.darkened(.31), [[-.068,.044,.042],[-.042,.04,.038],[-.038,.036,.034],[-.038,0,0]], heel, 12, wrist)
	part.shape(Color("e99739"), [[-.056,.043,.041],[-.051,.043,.041]], heel, 12, wrist)
	# Knit ribs on the cuff follow the wrist even when the package turns.
	for i in 22:
		var radial := wrist*Vector3(cos(i*TAU/22),0,sin(i*TAU/22))
		part.line(sleeve.darkened(.16),heel+radial*.042-wrist.y*.065,
			heel+radial*.039-wrist.y*.041,.001)
	# Palm outside the edge. Fingers wrap behind the thin case or along the carton.
	var base := Vector3(.022,.0,-.004)
	part.shape(SKIN, [
		[-.045,0,0],[-.033,.019,.018],[-.022,.025,.024],[.016,.024,.021],
		[.03,.019,.017],[.036,.015,.014],[.04,.01,.012],[.041,0,0]
	], base, 12, Basis(Vector3.BACK,.23))
	# Taper each finger as one skin surface. Depth is measured from the
	# cover, so a thin guide, clamshell and pad box need different curls.
	var pad := depth > .02
	for i in 4:
		var y := .034 - i*.018
		var r := .0095 - i*.00055
		var tone := SKIN.darkened(.028*i)
		var reach: float = [.042,.047,.044,.036][i]
		var bend := Basis(Vector3.BACK,PI/2+.06*(i-1))
		var base_joint := Vector3(.012,y,-.008 if pad else -2*depth-r)
		if pad:
			bend = Basis(Vector3.RIGHT,-PI/2)*Basis(Vector3.BACK,.09)
			reach += .018 if console else .006
		else:
			part.bead(tone,Vector3(.012,y,-depth),Vector3(r,r,depth+.009))
		part.shape(tone, [
			[-.009,0,0],[-.005,r*.91,r], [.002,r,r*1.08],
			[reach*.34,r*.94,r], [reach*.39,r*.91,r*.94],
			[reach*.46,r*.95,r], [reach*.68,r*.88,r*.9],
			[reach*.74,r*.82,r*.86], [reach*.85,r*.85,r*.87],
			[reach*.93,r*.69,r*.7], [reach,0,0]
		],base_joint,12,bend)
		if not pad:
			# Nails face out on the reverse and follow the fingertip fan.
			part.bead(Color("edac86"),base_joint+bend*Vector3(0,reach*.826,-r*.83),
				Vector3(r*.59,.0056,.0011),bend)
	# Bent thumb rests above the price sticker. The nail follows the thumb tip.
	var bend := Basis(Vector3.BACK, .66 if console else .79)
	var knuckle := Vector3(.008, .012, .014)
	part.bead(SKIN, Vector3(.019, -.003, .014), Vector3(.017,.027,.015), wrist)
	part.shape(SKIN.lightened(.045), [
		[-.014,0,0],[-.008,.014,.011],[0,.014,.013],[.009,.012,.011],
		[.015,.011,.012,-.001],[.021,.0115,.011,-.002],[.027,.0105,.010,-.003],
		[.031,.0085,.009,-.003],[.034,.005,.006,-.003],[.035,0,0,-.003]
	], knuckle, 12, bend)
	var nail := knuckle + bend * Vector3(0,.024,.008)
	part.bead(Color("efac86"), nail, Vector3(.0077,.0085,.0022), bend * Basis(Vector3.RIGHT,-.18))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .83
	part.mount(hand, mat)
	if scanning:
		_upper_arm(hand, heel, wrist, sleeve, mat)
	if console and paired:
		# Mirror the same mesh on the other short end of the heavy GX set.
		var support := hand.duplicate() as Node3D
		support.position.x = -hand.position.x
		support.scale.x = -1
		hands.add_child(support)


# Take the order off the glass, then withdraw towards the till. Use the
# live tilt so even an immediate charge starts at the current scan pose.
static func pass_back(package: Node3D, sleeve: Color, left: bool, single: bool, t: float):
	if not package.has_node("Grip"):
		attach(package,package.has_meta("console"),sleeve,true,left,single)
	var grip := package.get_node("Grip") as Node3D
	# Approach low over the glass. Retreat along the upright cover.
	var approach := Vector3(0,-.24,.032)*(1.0-smoothstep(0,.15,t))
	grip.position = approach+Vector3(0,-.44,.32)*smoothstep(.64,1,t)
	for palm in grip.get_children():
		palm.rotation.x = -acos(clampf(package.global_basis.z.y,0,1))


# The scan already turns the hand through a quarter turn over the glass.
# Drive elbow flexion from that rotation, including the mirrored support arm.
# No second animation clock or per-frame mesh rebuild.
class CheckoutHand extends Node3D:
	func _ready():
		set_notify_local_transform(true)

	func _notification(what: int):
		if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and has_node("Elbow"):
			var reach := absf(basis.y.z)
			$Elbow.rotation = Vector3(lerpf(.46,.065,reach),0,lerpf(.47,.032,reach))


const FOREARM := Vector3(-.016,-.262,.06)


static func _checkout_sleeve(part: Part, heel: Vector3, wrist: Basis, cloth: Color):
	var crease := cloth.darkened(.28)
	var ridge := cloth.lightened(.09)
	var axis := -FOREARM.normalized()
	var side := axis.cross(Vector3.BACK).normalized()
	var frame := Basis(side,axis,side.cross(axis))
	# Loose fabric gathers against the ribbed cuff and inside the elbow.
	# Offset the folds across the arm so they compress more on one side.
	part.shape(cloth, [
		[-.306,0,0],[-.292,.049,.046],[-.269,.06,.057],
		[-.247,.056,.053,.004],[-.231,.052,.049,-.004,crease],
		[-.217,.056,.053,.004,ridge],[-.191,.054,.051,.003],
		[-.151,.051,.046,.001],[-.111,.047,.043,-.002],
		[-.09,.05,.046,-.003],[-.075,.048,.044,-.006,crease],
		[-.059,.052,.048,.004,ridge],[-.045,.048,.045,.006],
		[-.037,.044,.04,.001,crease],[-.027,.049,.046,-.003],
		[-.014,.05,.045],[-.004,.044,.041],[.004,.039,.037]
	], heel-wrist.y*.066, 14, frame)


static func _upper_arm(hand: Node3D, heel: Vector3, wrist: Basis, cloth: Color, mat: Material):
	var elbow := Node3D.new()
	elbow.name = "Elbow"
	elbow.position = heel-wrist.y*.066 + FOREARM
	hand.add_child(elbow)
	var upper := Part.new()
	var seam := cloth.darkened(.23)
	upper.shape(cloth, [
		[-.92,.076,.071],[-.39,.069,.065],[-.29,.067,.059,-.009],
		[-.21,.062,.058,-.012],[-.154,.059,.051,-.006],
		[-.13,.063,.058,.001],[-.116,.057,.049,.002,seam],
		[-.1,.066,.056,.005],[-.078,.063,.054,.007],
		[-.056,.053,.047,.002,seam],[-.044,.061,.055,.002],
		[-.024,.059,.052],[-.009,.056,.053],[.015,.053,.05],
		[.032,.038,.04],[.042,0,0]
	],Vector3.ZERO,14,Basis(Vector3.BACK,-.117))
	upper.mount(elbow,mat)
