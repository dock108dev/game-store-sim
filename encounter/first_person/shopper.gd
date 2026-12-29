extends Node3D
## Articulated customers. Origin at shoe soles, looking down +Z. All lengths in metres.

# Skin, hair, outer layer, trim, denim. Order follows the authored visitor roster,
# with the trade-in seller last.
const LOOKS = [
	["d89566", "582e1b", "b52e27", "ffe7bc", "2e4054"],
	["97502f", "261820", "307586", "efcf64", "314866"],
	["eeaf85", "bd602e", "555696", "e5eeff", "454664"],
	["c8885b", "251c20", "286c57", "d5f6df", "333546"],
	["8f4a35", "251c27", "c4812a", "2a3444", "314f65"],
	["e7a379", "463329", "314161", "e46538", "446482"],
	["ae6942", "392525", "74334e", "f8c48d", "343746"],
]
# Keep the same silhouette and jacket across visits, including older saves
# and the same person arriving on the other side of the trade counter.
# Base look, jacket, trim and optional stature / jacket width. These are
# visual choices only. Saved appearance remains the fallback for walk-ins.
const WARDROBE = {
	"June":[4,"923456","ffd395",.99,.95],
	"Rory":[1,"383a62","f8b74c",1.04,1.1],
	"Lena":[3,"245748","c3ec84",.975,.97],
	"Hal":[0,"733f2a","e0cfa6",1.04,1.1],
	"Mari":[5,"92632d","bde8ef",1.025,1.01],
	"Gus":[2,"404754","f9efbf",.95,1.09],
	"Vida":[4,"6a4489","ffd48a",1.04,.94],
	"Belle":[1,"ba4636","dee4f0",.998,.96],
	"Max":[5,"366b7d","b8e2cb",1.025,1.08],
	"Devon":[4, "c4812a", "2a3444", 1.043, 1.09],
	"Frankie":[5, "314161", "e46538", .965, .93],
	"Taylor":[3, "3b4868", "e3c05b", .962, 1.04],
	"Kai":[2, "175b68", "a5dfd2", 1.026, 1.09],
	"Lee":[0, "725885", "fedbb2", .984, .94],
	"Sunny":[1, "e17032", "fff2a3", .957, .96],
	"Robin":[5, "3a6364", "dae4b4", 1.05, 1.07],
	"Pat":[3, "6c3b71", "f0b590", 1.013, 1.1],
	"River":[0, "225bab", "eef3ff", 1.036, 1.06],
	"Lou":[4, "683e38", "efaf67", .97, .96],
	"Jules":[2, "ab3452", "ffe68f", 1.02, .94],
	"Ty":[3, "336676", "e2adb3", 1.05, .98],
	"Harper":[1, "407649", "efe9bd", 1.034, 1.08],
	"Sid":[5, "b04b25", "faf0b3", .954, 1.07],
	"Pip":[3, "374186", "b6f6ed", .96, .93],
	"Em":[1, "914853", "f4a378", .99, 1.08],
	"Jax":[0, "245344", "c7dc55", 1.042, 1.1],
	"Nico":[2, "93612b", "b2e4fc", 1.012, .93],
	"Kit":[4, "236ba1", "f8dc62"], "Dale":[5, "763332", "f6b067"],
	"Jo":[4, "245e56", "e9f7dc", .965, .94], "Quinn":[5, "6d5493", "d4cdf2", 1.045, 1.1],
	"Morgan":[5, "385570", "f8b058"], "Nell":[5, "ad3155", "f2dfc8"],
	"Chris":[4, "453472", "b9b5eb"], "Jamie":[5, "145465", "e7af3d"],
	"Drew":[4, "773622", "edc28e"], "Leon":[4, "3b4658", "b4cfdf"],
	"Rae":[5, "8c5425", "f8eeca"], "Charlie":[4, "345387", "e4edfa", 1.021, 1.035]
}
const INK = Color("231e2a")
const CREAM = Color("fff4e0")
const HIP_HEIGHT = .844
const LEG = .382
var hand := Node3D.new()
var two_hands := false
var _browse := 0.0
var _contact := 0.0
var _playing := 0.0
var _look: int
var _height: float
var _time: float
var _phase := 0.0
var _stride := 0.0
var _reach := 0.0
var _hips := Node3D.new()
var _body := Node3D.new()
var _head := Node3D.new()
var _eyes := Node3D.new()
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _grips: Array[Node3D] = []


# Batch details in a single opaque mesh per articulated part.
class Part:
	var tool := SurfaceTool.new()
	func _init():
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(0)

	func mount(parent: Node3D, material: Material, width := 1.0):
		tool.generate_normals()
		tool.index()
		var mesh := MeshInstance3D.new()
		mesh.mesh = tool.commit()
		mesh.material_override = material
		mesh.scale.x = width
		parent.add_child(mesh)

	# Each cross-section gives height, X/Z radii and optional forward offset.
	func shape(color: Color, profile: Array, offset := Vector3.ZERO, sides := 10, basis := Basis.IDENTITY):
		var previous := PackedVector3Array()
		tool.set_color(color)
		for row in profile:
			var ring := PackedVector3Array()
			for j in sides:
				var angle := TAU*j/sides
				var z: float = row[3] if row.size() > 3 else 0.0
				ring.append(offset + basis * Vector3(sin(angle)*row[1], row[0], cos(angle)*row[2]+z))
			if not previous.is_empty():
				for j in sides:
					var k := (j+1)%sides
					if previous[j] != previous[k]:
						tool.add_vertex(previous[j])
						tool.add_vertex(ring[j])
						tool.add_vertex(previous[k])
					if ring[j] != ring[k]:
						tool.add_vertex(previous[k])
						tool.add_vertex(ring[j])
						tool.add_vertex(ring[k])
			previous = ring

	func bead(color: Color, center: Vector3, radius: Vector3, basis := Basis.IDENTITY):
		var x := radius.x
		var y := radius.y
		var z := radius.z
		shape(color, [[-y, 0, 0], [-y*.65, x*.76, z*.76], [0, x, z], [y*.65, x*.76, z*.76], [y, 0, 0]], center, 8, basis)

	func line(color: Color, start: Vector3, end: Vector3, width: float, tip := -1.0):
		var delta := end-start
		var axis := delta.normalized()
		var side := Vector3.BACK if absf(axis.z)<.9 else Vector3.RIGHT
		var across := axis.cross(side).normalized()
		var basis := Basis(across, axis, across.cross(axis))
		if tip < 0: tip = width
		var length := delta.length()
		shape(color, [[0, 0, 0], [0, width, width], [length, tip, tip], [length, 0, 0]], start, 6, basis)


func _init(appearance: int, customer := ""):
	var outfit: Array = WARDROBE.get(customer, [])
	if outfit: appearance = outfit[0]
	_look = appearance
	var palette = LOOKS[appearance]
	var skin := Color(palette[0])
	var hair := Color(palette[1])
	var top := Color(outfit[1] if outfit else palette[2])
	var trim := Color(outfit[2] if outfit else palette[3])
	var denim := Color(palette[4])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .79
	_time = appearance*.731
	_phase = appearance*1.87
	_height = outfit[3] if outfit.size()>3 else [1.0, 1.025, .975, 1.04, .99, .986, 1.018][appearance]
	# Widen just the shirt mesh. Scaling the skeleton here would stretch
	# merchandise and move the wrists off the edges of the console.
	var width: float = outfit[4] if outfit.size()>4 else 1.0
	add_child(_hips)
	_hips.scale = Vector3.ONE*_height
	_hips.add_child(_body)
	_body.add_child(_head)
	_head.position = Vector3(0, .71, .013)
	# Preserve each silhouette and posture even when the player returns on a later day.
	_head.scale = [Vector3(.94,1.025,1),Vector3(1.025,.96,1),Vector3(.95,1,1),
		Vector3.ONE,Vector3.ONE,Vector3.ONE,Vector3(1.065,1.015,1)][appearance]
	_head.add_child(_eyes)
	_eyes.position.y = -.016
	_face(appearance, skin, hair, top, trim, mat)
	_shirt(appearance, skin, top, trim, denim, mat, width)
	for side in [-1, 1]:
		_limbs(side, appearance, skin, top, trim, denim, mat)
	_grips[1].add_child(hand)
	hand.position = Vector3(-.083, .048, .022)
	hand.scale = Vector3.ONE/_height
	pose(0, false, false)


func _face(look: int, skin: Color, hair: Color, top: Color, trim: Color, mat: Material):
	var head := Part.new()
	var eyes := Part.new()
	var mouth := skin.darkened(.55)
	# Tapered jaw, slightly full cheeks and a distinct chin in profile.
	head.shape(skin, [
		[-.156, 0, 0, .044], [-.15, .061, .066, .039], [-.119, .112, .115, .022],
		[-.070, .139, .138, .006], [.031, .149, .146], [.101, .131, .123], [.147, .086, .09], [.173, 0, 0]
	], Vector3.ZERO, 16)
	for s in [-1, 1]:
		var ear := Vector3(.142*s, -.035, 0)
		head.bead(skin, ear, Vector3(.023, .036, .021))
		head.bead(skin.darkened(.17), ear+Vector3(.008*s, 0, .011), Vector3(.014, .018, .011))
		var gaze := Basis(Vector3.UP, s*.31)
		var point := Vector3(s*.058, 0, .131)
		eyes.bead(CREAM, point, Vector3(.026, .020, .009), gaze)
		eyes.bead(INK, point+Vector3(0, 0, .007), Vector3(.013, .019, .006), gaze)
		eyes.bead(Color.WHITE, point+Vector3(-.004, .007, .013), Vector3(.004, .004, .003))
		head.line(hair.darkened(.23), Vector3(.029*s, .021, .145), Vector3(.065*s, .029, .134), .006, .007)
		head.line(hair.darkened(.23), Vector3(.065*s, .029, .134), Vector3(.088*s, .02, .115), .007, .002)
		var grin := .035 if look in [0,1] else .026
		head.line(mouth, Vector3(0, -.093, .141), Vector3(grin*s, -.085, .137), .0038, .0028)
		# A warmer cheek plane and an upper eyelid keep the face readable at till distance.
		eyes.line(hair.darkened(.25), point+Vector3(-.022,.01,.002), point+Vector3(0,.019,.006), .002, .003)
		eyes.line(hair.darkened(.25), point+Vector3(0,.019,.006), point+Vector3(.022,.01,.002), .003, .002)
		if look==2:
			for j in 3:
				head.bead(skin.darkened(.4), Vector3((.054+j*.011)*s,-.05-.007*(j%2),.134-j*.007),Vector3(.0028,.003,.003))
		if look in [1, 2, 5]:
			head.bead(trim, ear+Vector3(.011*s, -.026, .012), Vector3(.009, .01, .009))
		if look in [3,6]:
			var center := Vector3(.061*s, -.014, .147)
			for j in 10:
				var a := TAU*j/10
				var b := TAU*(j+1)/10
				head.line(INK, center+Vector3(cos(a)*.047, sin(a)*.035, 0), center+Vector3(cos(b)*.047, sin(b)*.035, 0), .005)
			head.line(INK, center+Vector3(s*.047, 0, 0), Vector3(.157*s, .001, .002), .004)
			head.line(INK, center-Vector3(s*.014, 0, 0), Vector3(0, -.011, .156), .004)
	head.shape(skin.darkened(.055), [[-.069, 0, 0, .146], [-.06, .017, .018, .151], [.004, 0, 0, .138]], Vector3.ZERO, 6)
	_hair(head, look, hair, top, trim)
	head.mount(_head, mat)
	eyes.mount(_eyes, mat)


func _hair(head: Part, look: int, hair: Color, top: Color, trim: Color):
	var shade := hair.lightened(.09)
	head.bead(hair, Vector3(0, .037, -.05), Vector3(.162, .16, .131))
	if look not in [0, 4]:
		head.bead(hair, Vector3(0, .106, .002), Vector3(.168, .101, .168))
	for s in [-1, 1]:
		head.line(hair, Vector3(.125*s, .084, .039), Vector3(.135*s, -.035, .053), .037, .018)
	if look in [1, 6]:
		for j in 10:
			var a := TAU*j/10
			head.bead(shade if j%2 else hair, Vector3(cos(a)*.109, .133+cos(a*4)*.017, sin(a)*.108), Vector3(.08, .084, .078))
		if look == 1:
			# Blair's yellow hair band and high puff are visible above the shelf.
			head.shape(trim, [[.078,.185,.183],[.104,.184,.187],[.121,.175,.177]],Vector3.ZERO,20)
			head.bead(hair, Vector3(0, .21, -.086), Vector3(.131, .107, .118))
		else:
			for s in [-1, 1]:
				head.line(hair, Vector3(.098*s, -.106, .087), Vector3(-.005*s, -.147, .105), .017, .026)
				head.line(hair, Vector3(.118*s, -.073, .057), Vector3(.098*s, -.106, .087), .009, .017)
	elif look == 4:
		head.shape(top, [[.047, .17, .17], [.092, .19, .18], [.17, .152, .148], [.222, .086, .09], [.229, 0, 0]])
		head.shape(trim, [[.042, .172, .17], [.048, .2, .193], [.117, .2, .194], [.123, .178, .17]])
		head.bead(CREAM, Vector3(.015, .079, .193), Vector3(.031, .022, .003))
	else:
		for j in 5:
			var x := (j-2)*.054
			var start := Vector3(x, .09, .099-absf(x)*.33)
			var sweep := .036*signf(x) if look == 2 else -.042
			var end := Vector3(x+sweep, .048+sin(j*4.1)*.018, .153-absf(x)*.21)
			head.line(hair if j%2 else shade, start, end, .049, .002)
		if look == 0:
			# Backwards ball cap.
			head.shape(top, [[.074, .15, .15], [.078, .182, .18], [.155, .173, .174], [.21, .123, .13], [.232, 0, 0]])
			head.bead(top, Vector3(.0, .085, -.165), Vector3(.141, .013, .112))
			head.line(trim, Vector3(-.064, .092, .173), Vector3(.064, .092, .173), .009)
			head.bead(trim, Vector3(0,.232,0),Vector3(.014,.006,.014))
			for i in 5:
				head.bead(INK,Vector3((i-2)*.018,.092,.182),Vector3(.003,.003,.001))
		elif look == 2:
			head.bead(hair, Vector3(0, -.064, -.108), Vector3(.189, .228, .091))
			for s in [-1, 1]:
				head.bead(shade, Vector3(.145*s, -.042, .022), Vector3(.04, .163, .065))
		elif look == 5:
			for s in [-1, 1]:
				head.line(INK, Vector3(s*.167, .001, 0), Vector3(s*.14, .18, 0), .016)
				head.line(INK, Vector3(s*.14, .18, 0), Vector3(-s*.005, .224, 0), .016)
				head.bead(INK, Vector3(s*.171, -.025, 0), Vector3(.046, .077, .068))
				head.bead(trim, Vector3(s*.203, -.025, 0), Vector3(.021, .058, .048))


func _shirt(look: int, skin: Color, top: Color, trim: Color, denim: Color, mat: Material, width: float):
	var part := Part.new()
	part.bead(denim, Vector3(0, .01, 0), Vector3(.178, .087, .114))
	part.line(skin.darkened(.13), Vector3(0, .461, 0), Vector3(0, .619, .012), .068)
	part.shape(top, [
		[-.024, 0, 0], [-.018, .215, .15], [.047, .198, .131], [.162, .17, .108],
		[.345, .2, .126], [.441, .219, .109], [.487, .173, .09], [.51, .078, .076]
	], Vector3.ZERO, 12)
	part.shape(trim, [[.484, .106, .088], [.515, .083, .081], [.515, 0, 0]], Vector3.ZERO, 12)
	if look in [0, 3, 6]:
		var zipper := [Vector3(0, -.012, .15), Vector3(0, .16, .113), Vector3(0, .345, .128), Vector3(0, .478, .1)]
		for j in zipper.size()-1:
			part.line(INK, zipper[j], zipper[j+1], .005)
		if look == 6:
			# The seller wears a varsity jacket with contrasting sleeves.
			for button in zipper:
				part.bead(trim, button, Vector3(.012, .012, .008))
			part.bead(trim, Vector3(-.085, .335, .111), Vector3(.043, .048, .018))
			part.line(top, Vector3(-.106, .337, .131), Vector3(-.062, .337, .131), .007)
			part.line(top, Vector3(-.084, .316, .131), Vector3(-.084, .358, .131), .007)
		else:
			if look == 0:
				# Embroidered racing checkerboard on Alex's zip hoodie.
				for row in 3:
					for col in 4:
						var pos := Vector3(.052+.018*col,.348-.019*row,.123-.005*col)
						part.bead(CREAM if (row+col)%2==0 else INK,pos,Vector3(.013,.013,.004))
			part.bead(top.darkened(.14), Vector3(0, .445, -.097), Vector3(.165, .12, .086))
			part.line(trim, Vector3(0, .454, .113), Vector3(0, .407, .122), .008)
			for side in [-1, 1]:
				part.line(trim, Vector3(.08*side, .48, .095), Vector3(.057*side, .293, .132), .005)
		for side in [-1, 1]:
			part.line(top.darkened(.33), Vector3(.123*side, .067, .11), Vector3(.077*side, .15, .106), .008)
	else:
		if look == 2:
			# Casey keeps a cross-body bag on during quick pickups.
			part.line(INK,Vector3(.162,.462,.083),Vector3(-.151,.092,.136),.019)
			part.line(trim,Vector3(.162,.462,.099),Vector3(-.151,.092,.152),.006)
			part.bead(INK,Vector3(-.172,.08,.121),Vector3(.109,.097,.058))
			part.line(trim,Vector3(-.24,.118,.17),Vector3(-.1,.118,.17),.008)
		# Printed graphic tees.
		match look:
			1:
				for offset in [0, .051]:
					for side in [-1, 1]:
						part.line(trim, Vector3(0, .262+offset, .124), Vector3(.076*side, .328+offset, .119), .016)
			2:
				part.bead(trim, Vector3(0, .317, .125), Vector3(.063, .063, .005))
				part.line(top, Vector3(-.091, .288, .133), Vector3(.091, .343, .133), .012)
			4:
				for offset in [0, .066]:
					part.shape(trim, [[.279+offset, .202, .129], [.312+offset, .207, .129]], Vector3.ZERO, 12)
			5:
				for i in 5:
					var h: float = [.044, .072, .051, .096, .034][i]
					part.line(trim, Vector3(.028*(i-2), .293, .126), Vector3(.028*(i-2), .293+h, .126), .01)
		part.shape(trim, [[-.018, .218, .152], [.009, .214, .149]], Vector3.ZERO, 12)
	part.mount(_body, mat, width)


func _joint(parent: Node3D, joints: Array[Node3D], offset: Vector3) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joints.append(joint)
	joint.position = offset
	return joint


func _limbs(side: int, look: int, skin: Color, top: Color, trim: Color, denim: Color, mat: Material):
	var arm := _joint(_body, _arms, Vector3(.204*side, .432, 0))
	var elbow := _joint(arm, _forearms, Vector3(0, -.267, 0))
	var thigh := _joint(_hips, _thighs, Vector3(.093*side, 0, 0))
	var shin := _joint(thigh, _shins, Vector3(0, -LEG, 0))
	var foot := _joint(shin, _feet, Vector3(0, -LEG, 0))
	var shirt := Part.new()
	var long_sleeve := look in [0, 3, 6]
	var sleeve_color := CREAM if look == 6 else top
	shirt.shape(sleeve_color, [
		[-.25, 0, 0], [-.249, .075, .077], [-.17, .078, .08],
		[.013, .074, .091], [.05, .046, .064], [.059, 0, 0]
	])
	shirt.shape(trim, [[-.249, .077, .079], [-.218, .08, .083]])
	shirt.mount(arm, mat)
	var sleeve := Part.new()
	var fabric := sleeve_color if long_sleeve else (CREAM if look == 5 else skin)
	sleeve.line(fabric, Vector3.ZERO, Vector3(0, -.238, 0), .061, .041)
	sleeve.bead(fabric, Vector3.ZERO, Vector3(.062, .056, .063))
	if long_sleeve or side == -1:
		sleeve.shape(trim if long_sleeve else INK, [[-.231, .043, .045], [-.199, .05, .051]])
	sleeve.mount(elbow, mat)
	var grip := _joint(elbow, _grips, Vector3(0,-.273,0))
	var fingers := Part.new()
	fingers.bead(skin, Vector3.ZERO, Vector3(.033, .053, .031))
	for i in 4:
		var start := Vector3(.009*side, .027-i*.018, .023)
		var tip := Vector3(-.026*side, .024-i*.018, .042)
		var tone := skin.darkened(i*.025)
		fingers.line(tone,start,tip,.011,.008)
		fingers.bead(tone,tip,Vector3(.009,.008,.008))
	fingers.bead(skin, Vector3(-side*.03, .026, -.004), Vector3(.019, .034, .016))
	fingers.mount(grip, mat)
	var jeans := Part.new()
	jeans.shape(denim, [
		[-.446, 0, 0], [-.429, .064, .068], [-.374, .084, .096], [-.24, .085, .093], [-.086, .094, .101],
		[.017, .088, .084], [.04, 0, 0]
	])
	jeans.mount(thigh, mat)
	var pants := Part.new()
	pants.shape(denim, [
		[-.397, 0, 0], [-.379, .089, .09], [-.333, .096, .094], [-.317, .085, .091],
		[-.21, .079, .089], [-.04, .075, .084], [.013, .075, .085], [.044, 0, 0]
	])
	pants.shape(denim.lightened(.11), [[-.37, .093, .094], [-.338, .097, .096]])
	pants.mount(shin, mat)
	var shoe := Part.new()
	shoe.shape(INK, [[-.093, .074, .143, .05], [-.056, .079, .148, .05], [.014, .073, .084], [.031, 0, 0]], Vector3.ZERO, 12)
	shoe.shape(CREAM, [[-.095, 0, 0, .05], [-.094, .078, .146, .05], [-.067, .082, .151, .05]], Vector3.ZERO, 12)
	for z in [.077, .102, .127]:
		shoe.line(CREAM, Vector3(-.032, -.01-(z-.077)*.6, z), Vector3(.032, -.01-(z-.077)*.6, z), .006)
	for s in [-1, 1]:
		shoe.line(top, Vector3(.077*s, -.052, .067), Vector3(.072*s, .003, .004), .011)
	shoe.mount(foot, mat)


# Solve the upper arm and forearm in the vertical plane from shoulder to grip.
# The palm target is in torso coordinates, after accounting for visitor height.
func _reach_for(i: int, target: Vector3, weight: float):
	var arm := _arms[i]
	var elbow := _forearms[i]
	var delta := target-arm.position
	var distance := delta.length()
	var upper := -elbow.position.y
	var lower := -_grips[i].position.y
	var bend := acos(clampf((distance*distance-upper*upper-lower*lower)/(2*upper*lower),-1,1))
	var yaw := atan2(delta.x, delta.z)
	var pitch := atan2(Vector2(delta.x, delta.z).length(),-delta.y)
	var shoulder := -pitch+atan2(lower*sin(bend), upper+lower*cos(bend))
	arm.basis = arm.basis.slerp(Basis.from_euler(Vector3(shoulder,yaw,0)),weight)
	elbow.basis = elbow.basis.slerp(Basis(Vector3.RIGHT,-bend),weight)


func pose(delta: float, moving: bool, carrying: bool, browsing := false, contact := false, playing := false, restored := false):
	_time += delta
	_stride = move_toward(_stride, 1.0 if moving else 0.0, delta*8)
	_phase += delta*TAU*1.06*_stride
	# A resumed basket starts in the shopper's hand, never down by their feet.
	if restored:
		_reach = float(carrying)
		_contact = float(contact)
	_reach = move_toward(_reach, 1.0 if carrying else 0.0, delta*4.5)
	_browse = move_toward(_browse, 1.0 if browsing else 0.0, delta*4)
	_contact = move_toward(_contact, 1.0 if contact else 0.0, delta*2.75)
	_playing = move_toward(_playing, 1.0 if playing else 0.0, delta*4)
	hand.visible = carrying
	# Wrap the fingers over the front edge while the palm supports the side.
	var depth := .0095
	if hand.get_child_count():
		depth = hand.get_child(0).get_meta("half_depth",depth)
	var half := .145 if two_hands else .0725
	var pad := hand.get_child(-1) as Node3D if hand.get_child_count()>1 else null
	hand.position = Vector3(-half/_height-.017, .032, .031-depth/_height)
	var swing := sin(_phase)*_stride
	_hips.position.y = _height*(HIP_HEIGHT - .015*_stride + .015*_stride*cos(_phase*2))
	_body.rotation.y = swing*.11
	_body.rotation.x = .035*_stride + .013*sin(_time*2)
	_head.rotation = Vector3(.015*sin(_time*2.13), .096*sin(_time*1.2)-swing*.11, 0)
	_head.rotation.x += (.45+.11*sin(_time*4))*_browse
	_head.rotation.y += .27*cos(_time*3)*_browse
	_head.rotation.x += .18*_playing
	var habit: float = [.06,-.11,-.05,0,0,0,.045][_look]
	_head.rotation.z = habit*_contact + .027*sin(_time*2.1)*_browse
	_body.rotation.x += .095*_browse + (.12 if _look==6 else .043)*_contact
	_head.rotation.x -= .04*_contact
	if _contact > 0.0 and get_viewport().get_camera_3d():
		var aim := _body.to_local(get_viewport().get_camera_3d().global_position) - _head.position
		_head.rotation.y = lerp_angle(_head.rotation.y, clampf(atan2(aim.x,aim.z),-.62,.62), _contact)
		_head.rotation.x -= clampf(atan2(aim.y,aim.length()),-.32,.35)*_contact
	# Glance down as the parcel comes forward, then meet the owner's eyes.
	var offer := sin(PI*_contact)*_reach if contact else 0.0
	_head.rotation.x += .23*offer
	_eyes.scale.y = clampf(absf(fmod(_time, 3.87)-2.1)*15, .09, 1)
	for i in 2:
		var sign_x := -1.0 if i == 0 else 1.0
		var reach := smoothstep(0,1,_reach) if (i == 1 or two_hands or pad) else 0.0
		_arms[i].rotation = Vector3(sign_x*.37*swing+.11, 0, sign_x*.105)
		_forearms[i].rotation = Vector3(-.29,0,0)
		if reach>0:
			# Extend the elbows for the handoff. Reach around the second pad
			# when it is stacked on the front of the purchase.
			var x := -hand.position.x if two_hands else .168-.055*_contact
			var target := Vector3(sign_x*x,.354-.07*_stride+.026*offer,.337+.094*_contact-.04*_stride)
			if i==0 and pad:
				target.x = x + hand.position.x + (pad.position.x-.0725)/_height - .017
				target.z += (pad.position.z+float(pad.get_meta("half_depth"))-depth)/_height
				target.y += pad.position.y/_height
			_reach_for(i,target,reach)
		# At the aisle extend the free palm toward the shelf before taking
		# the reserved copy. At the register relax as the clerk takes it.
		if i==1 and _browse>0 and not playing:
			_reach_for(i,Vector3(.087,.302,.483),_browse*(1.0-reach))
		if _playing>0:
			var controller := Vector3(sign_x*.113, 1.087, .462)/_height - Vector3.UP*HIP_HEIGHT
			_reach_for(i,controller,_playing)
		var upright := (_arms[i].basis*_forearms[i].basis).inverse()
		var wrist := Basis.IDENTITY.slerp(upright, maxf(reach,_browse if i==1 else 0.0))
		if _playing>0:
			var tap := .85+.11*sin(_time*13+i*2)
			wrist = wrist.slerp(upright*Basis(Vector3.RIGHT,tap),_playing)
		_grips[i].basis = wrist
		# Place each ankle, then solve the two equal bone lengths up to the hips.
		var forward := sign_x*(swing*.212+.038*(1-_stride))
		var lift := maxf(0, sign_x*cos(_phase))*.096*_stride
		var down := _hips.position.y/_height-.095-lift
		var bend := acos(clampf(Vector2(down, forward).length()/(2*LEG), 0, 1))
		_thighs[i].rotation.x = -atan2(forward, down)-bend
		_shins[i].rotation.x = 2*bend
		_feet[i].rotation.x = -_thighs[i].rotation.x-2*bend
		_feet[i].rotation.y = sign_x*.15*(1-_stride)
