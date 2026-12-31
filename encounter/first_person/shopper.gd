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
const Part = preload("res://first_person/shopper_part.gd")
const INK = Color("231e2a")
const CREAM = Color("fff4e0")
const HIP_HEIGHT = .844
const LEG = .382
const STEP := .56
const HEAD_TILT := [.06,-.11,-.05,0.0,0.0,0.0,.045]
var hand := Node3D.new()
var two_hands := false
var reduced_motion := false
var _support := 1
var _browse := 0.0
var _contact := 0.0
var _playing := 0.0
var _look: int
var _guest := false
var _expression_mesh: MeshInstance3D
var _expression_weights := Vector2.ZERO
var _style := 0
var _casual := false
var _pom := false
var _height: float
var _time: float
var _phase := 0.0
var _stride := 0.0
var _planted := false
var _reach := 0.0
var _hold := [0.0,0.0]
var _grasp := [Vector3.ZERO,Vector3.ZERO]
var _reach_target: Array[Vector3] = [Vector3.INF,Vector3.INF]
var _shoulder_goal: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]
var _elbow_goal: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]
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


# All skin, clothing and hair colours are in the per-vertex data.
static var _surface_material: StandardMaterial3D


static func surface_material() -> StandardMaterial3D:
	if not _surface_material:
		_surface_material = StandardMaterial3D.new()
		_surface_material.vertex_color_use_as_albedo = true
		_surface_material.vertex_color_is_srgb = true
		_surface_material.roughness = .79
	return _surface_material


func _init(appearance: int, customer := "", guest_meshes = null):
	var outfit: Array = WARDROBE.get(customer, [])
	if outfit:
		appearance = outfit[0]
		# Permanent appearance accents for each of the returning walk-ins.
		# Keep the same face even if this visit has a different saved role.
		_style = customer.hash()
		_casual = customer in ["Morgan","Rae","Jamie","Nell","Max","Jo","Lou","Chris","Drew","Mari"]
		_pom = customer in ["June","Charlie","Vida","Kit"]
	_guest = guest_meshes != null
	_look = appearance
	var palette = LOOKS[appearance]
	var skin := Color(palette[0])
	var hair := Color(palette[1])
	if outfit:
		hair = hair.lightened(.05*(_style%4)) if _style%2 else hair.darkened(.09*(_style%5))
	var top := Color(outfit[1] if outfit else palette[2])
	var trim := Color(outfit[2] if outfit else palette[3])
	var denim := Color(palette[4])
	var mat := surface_material()
	_time = appearance*.731
	_phase = appearance*1.87
	_height = outfit[3] if outfit.size()>3 else [1.0, 1.025, .975, 1.04, .99, .986, 1.018][appearance]
	# Widen just the shirt mesh. Scaling the skeleton here would stretch
	# merchandise and move the wrists off the edges of the console.
	var width: float = outfit[4] if outfit.size()>4 else [1.0,.96,.962,1.0,1.075,1.0,1.09][appearance]
	add_child(_hips)
	_hips.scale = Vector3.ONE*_height
	_hips.add_child(_body)
	_body.add_child(_head)
	_head.position = Vector3(0, .701 if appearance==0 else .715, .013)
	# Preserve each silhouette and posture even when the player returns on a later day.
	_head.scale = [Vector3(.793,.848,.815),Vector3(.82,.84,.82),
		Vector3(.762,.863,.82),Vector3(.806,.85,.824),
		Vector3(.846,.818,.835),Vector3(.796,.84,.82),Vector3(.87,.854,.834)][appearance]
	if outfit:
		_head.scale.x *= .92+.04*(_style%5)
		_head.scale.y *= .96+.02*((_style>>4)%5)
	_head.add_child(_eyes)
	_eyes.position.y = -.016
	for side in [-1,1]:
		var arm := _joint(_body,_arms,Vector3(.199*side,.416,0))
		var elbow := _joint(arm,_forearms,Vector3(0,-.267,0))
		_joint(elbow,_grips,Vector3(0,-.273,0))
		var thigh := _joint(_hips,_thighs,Vector3(.093*side,0,0))
		var shin := _joint(thigh,_shins,Vector3(0,-LEG,0))
		_joint(shin,_feet,Vector3(0,-LEG,0))
	var joints := [_head,_eyes,_body]+_arms+_forearms+_grips+[_hips]
	if guest_meshes:
		for i in joints.size():
			var visual := MeshInstance3D.new()
			visual.mesh = guest_meshes[i]
			if joints[i]==_body:
				visual.scale.x = width
			visual.material_override = mat
			joints[i].add_child(visual)
	else:
		_face(appearance,skin,hair,top,trim,mat)
		_shirt(appearance,skin,top,trim,denim,mat,width)
		for i in 2:
			_limbs(i,appearance,skin,top,trim,denim,mat)
	_grips[1].add_child(hand)
	hand.position = Vector3(-.083, .048, .022)
	hand.scale = Vector3.ONE/_height
	pose(0, false, false)
	if _guest and not guest_meshes:
		# Drivers and spectators keep their feet planted all night. Batch
		# the six stationary pieces per look after solving the resting pose.
		var legs := Part.new(true)
		for i in 2:
			_event_jeans(i,denim,top,legs)
		legs.mount(_hips,mat)
		for joint in joints:
			guest_meshes.append(joint.get_node("Surface").mesh)


# Keep the skull, hair and ears static. Blinks and expression keys each
# operate on a small area of the face, without a second animation clock.
func _face(look: int, skin: Color, hair: Color, top: Color, trim: Color, mat: Material):
	var head := Part.new(_guest)
	var eyes := Part.new(_guest)
	var warm := skin.lerp(Color("e66650"),.23)
	var shadow := skin.darkened(.13)
	var jaw: float = [.107,.109,.099,.103,.114,.1,.12][look]
	var iris: Color = [Color("844329"),Color("57322d"),Color("346264"),
		Color("674029"),Color("3d2621"),Color("54624e"),Color("372323")][look]
	if _style:
		jaw += .004*((_style>>2)%5-2)
	head.shape(skin, [
		[-.167,0,0,.078],[-.158,.048,.058,.069,shadow],
		[-.144,.077,.086,.053],[-.131,jaw*.9,.1,.039],[-.119,jaw,.109,.031],
		[-.095,.126,.127,.017],[-.079,.132,.13,.014],[-.057,.143,.136,.008,warm],
		[-.034,.148,.142,.002,warm],[-.01,.144,.136,0,shadow],
		[.018,.145,.146],[.051,.148,.144],[.098,.14,.135],[.159,0,0]
	],Vector3.ZERO,28)
	head.shape(skin,[[-.071,0,0,.155],[-.064,.016,.017,.154,warm],
		[-.054,.015,.019,.156],[-.041,.011,.016,.153],
		[-.021,.011,.012,.141],[.013,0,0,.135]],Vector3.ZERO,12)
	for side in [-1.0,1.0]:
		var ear := Vector3(.146*side,-.032,-.009)
		head.bead(warm,ear,Vector3(.026,.039,.024))
		head.bead(shadow,ear+Vector3(.005*side,.003,.01),Vector3(.018,.026,.016))
		head.bead(skin,ear+Vector3(.005*side,-.01,.024),Vector3(.01,.011,.006))
		head.bead(warm,Vector3(.014*side,-.062,.152),Vector3(.009,.008,.01))
		head.bead(skin.darkened(.4),Vector3(.012*side,-.066,.16),Vector3(.004,.002,.003))
		# Set the outer corners back into the temples instead of letting
		# the sclera stand proud of the face when viewed in profile.
		var gaze := Basis(Vector3.UP,side*.36)
		var eye := Vector3(.055*side,0,.128)
		eyes.bead(CREAM,eye,Vector3(.032,.016,.011),gaze)
		eyes.bead(iris,eye+Vector3(0,.001,.009),Vector3(.016,.015,.006),gaze)
		eyes.bead(INK,eye+Vector3(0,.002,.013),Vector3(.01,.011,.005),gaze)
		eyes.bead(Color.WHITE,eye+Vector3(-.005,.007,.017),Vector3(.004,.004,.002))
		var lid := eye+Vector3(-.012*side,.013,.011)
		var crest := eye+Vector3(.012*side,.014,.003)
		eyes.line(INK,eye+Vector3(-.029*side,.001,.01),lid,.0015,.003)
		eyes.line(INK,lid,crest,.003,.0035)
		eyes.line(INK,crest,eye+Vector3(.034*side,.004,-.009),.0035,.0016)
		head.line(shadow,Vector3(.046*side,-.034,.138),Vector3(.077*side,-.032,.124),.001,.002)
		if look == 2:
			for j in 3:
				head.bead(skin.darkened(.4),Vector3((.054+j*.011)*side,-.05-.007*(j%2),.134-j*.007),Vector3(.0028,.003,.003))
		if look in [1,2,5]:
			head.bead(trim,ear+Vector3(.011*side,-.026,.012),Vector3(.009,.01,.009))
		if look in [3,6] or _style%4==1:
			_spectacles(head,int(side),trim,look==6 or _style%8==1)
		if _guest:
			# The race booking shares seven meshes and independent poses.
			# No price decisions are made while watching or driving.
			head.line(hair.darkened(.25),Vector3(.024*side,.018,.145),Vector3(.076*side,.024,.127),.006)
			head.line(skin.darkened(.6),Vector3(0,-.097,.147),Vector3(.037*side,-.09,.139),.003)
	_hair(head,look,hair,top,trim)
	head.mount(_head,mat)
	eyes.mount(_eyes,mat)
	if _guest:
		return
	# Same topology in each pose. One small draw call, no mesh edits on tick.
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Interested")
	mesh.add_blend_shape("Declined")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_expression(skin,hair,0),[
		_expression(skin,hair,1),_expression(skin,hair,-1)])
	_expression_mesh = MeshInstance3D.new()
	_expression_mesh.mesh = mesh
	_expression_mesh.material_override = mat
	_head.add_child(_expression_mesh)


func _expression(skin: Color, hair: Color, mood: int) -> Array:
	var face := Part.new(_guest)
	var brows := hair.darkened(.24)
	var lip := skin.lerp(Color("a03d2e"),.43)
	var mouth := skin.darkened(.68)
	var ease: float = [.004,.01,.006,.002,.003,.008,.005][_look]
	if _style:
		ease = .001+.003*((_style>>3)%5)
	for side in [-1.0,1.0]:
		var lift := .01 if mood<0 else .005*mood
		var inner := Vector3(.024*side,.016+lift,.145)
		var high := Vector3(.052*side,.023+.002*side+.008*mood,.138)
		var arch := Vector3(.072*side,.022+.003*side+.009*mood,.128)
		var tail := Vector3(.095*side,.013+.006*mood,.11)
		face.line(brows,inner,high,.005,.0065)
		face.line(brows,high,arch,.0065,.005)
		face.line(brows,arch,tail,.005,.001)
		# Lift one corner first. Keep the centre of the lip stationary so
		# that a slight smile doesn't imply talking.
		var bend: float = ease + .012*mood + .002*side
		var last := Vector3(0,-.097,.147)
		for i in range(1,5):
			var t := .25*i
			var point := Vector3((.039+.006*mood)*side*t,-.097+bend*t*t,.147-.008*t*t)
			face.line(lip,last,point,.006-.0007*i,.0056-.0007*i)
			face.line(mouth,last+Vector3.BACK*.003,point+Vector3.BACK*.003,.0035-.0004*i,.0031-.0004*i)
			last = point
	face.bead(lip,Vector3(0,-.102,.144),Vector3(.022,.006,.004))
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = face.vertices
	surface[Mesh.ARRAY_NORMAL] = face.normals
	if mood==0:
		surface[Mesh.ARRAY_COLOR] = face.colors
		surface[Mesh.ARRAY_INDEX] = face.indices
	return surface


func react_to_price(interest: float, decline: float):
	if not _expression_mesh:
		return
	# Let a doubtful look replace curiosity even if their cues overlap.
	var disappointment := clampf(decline,0,1)
	var curiosity := clampf(interest,0,1)*(1.0-disappointment)
	if _expression_weights == Vector2(curiosity,disappointment):
		return
	_expression_weights = Vector2(curiosity,disappointment)
	_expression_mesh.set_blend_shape_value(0,curiosity)
	_expression_mesh.set_blend_shape_value(1,disappointment)
	_eyes.position = Vector3(.003*disappointment,-.016-.003*curiosity+.001*disappointment,0)


func _spectacles(head: Part, side: int, trim: Color, square: bool):
	# Build each rim outwards from the nose. The bridge ends at the inner
	# edge rather than crossing the pupils, even in a three-quarter view.
	var lens := Vector3(.058*side,-.013,.161)
	var edge := Vector3.ZERO
	for j in 17:
		var a := TAU*j/16
		var x := cos(a)
		var y := sin(a)
		if square:
			x = signf(x)*pow(absf(x),.67)
			y = signf(y)*pow(absf(y),.67)
		var next := lens+Vector3(.043*x*side,(.031 if square else .037)*y,-.008*x)
		if j: head.line(INK,edge,next,.0046 if square else .0035)
		edge = next
	head.line(INK,edge,Vector3(.156*side,.001,-.018),.005,.003)
	head.line(INK,lens+Vector3(-.043*side,.005,.008),Vector3(0,-.003,.17),.004)
	head.bead(trim,edge+Vector3(0,0,.003),Vector3(.004,.003,.003))


func _hair(head: Part, look: int, hair: Color, top: Color, trim: Color):
	var shade := hair.lightened(.09)
	head.bead(hair, Vector3(0, .037, -.05), Vector3(.162, .16, .131))
	if look not in [0, 4]:
		head.bead(hair, Vector3(0, .106, .002), Vector3(.168, .101, .168))
	for s in [-1, 1]:
		head.line(hair, Vector3(.125*s, .084, .039), Vector3(.135*s, -.035, .053), .037, .018)
	if look == 6:
		# Sam's short curls follow the hairline. Keep the temples open for frames.
		for j in 12:
			var a := TAU*j/12
			var p := Vector3(sin(a)*.121,.119+sin(3*a)*.014,cos(a)*.116)
			head.bead(hair if j%2 else hair.lightened(.05),p,Vector3(.053,.059,.055))
			head.bead(shade,p+Vector3(.018,.045,.002),Vector3(.035,.032,.035))
		head.bead(hair,Vector3(.014,.167,-.004),Vector3(.137,.06,.115))
		# A shaped beard follows the cheek, then wraps under the chin.
		head.shape(hair,[[-.172,0,0,.064],[-.158,.062,.074,.052],
			[-.132,.111,.107,.028],[-.119,.112,.118,.018],[-.116,.086,.108,.019]],Vector3.ZERO,18)
		for s in [-1,1]:
			head.line(hair,Vector3(.134*s,-.035,.042),Vector3(.115*s,-.098,.066),.012,.021)
			head.line(hair,Vector3(.115*s,-.098,.066),Vector3(.054*s,-.135,.122),.021,.021)
			head.line(hair,Vector3(.056*s,-.136,.122),Vector3(0,-.138,.136),.021,.017)
			head.line(hair,Vector3(.002*s,-.077,.145),Vector3(.033*s,-.08,.141),.006,.003)
	elif look == 1:
		# A broad elastic holds Blair's curls behind the temples.
		for j in 11:
			var a := TAU*j/11
			head.bead(hair if j%2 else shade,Vector3(cos(a)*.113,.128,sin(a)*.095),Vector3(.062,.07,.057))
		head.shape(trim,[[.069,.157,.162],[.075,.177,.174],[.116,.176,.175],[.12,.158,.166]],Vector3.ZERO,20)
		head.shape(top,[[.084,.179,.176],[.094,.179,.177]],Vector3.ZERO,20)
		for side in [-1,1]:
			head.bead(hair,Vector3(.139*side,.032,.052),Vector3(.024,.049,.027))
			head.bead(shade,Vector3(.143*side,.004,.055),Vector3(.017,.024,.02))
		var crown := Vector3(.016,.211,-.104)
		head.bead(hair,crown,Vector3(.131,.107,.118))
		for j in 9:
			var a := TAU*j/9
			var curl := Vector3(.105*cos(a),.052*sin(a)+.034,.046*cos(3*a))
			head.bead(shade if j%3==0 else hair,crown+curl,Vector3(.054,.055,.057))
	elif look==4 and _casual:
		head.shape(hair,[[.031,.146,.144],[.088,.16,.153],[.14,.142,.134],
			[.192,.102,.106],[.202,0,0]],Vector3.ZERO,16)
		for j in 7:
			var a := TAU*j/7
			head.bead(shade,Vector3(.092*cos(a),.15,.086*sin(a)),Vector3(.06,.054,.058))
	elif look == 4:
		if _pom:
			head.bead(trim,Vector3(0,.233,-.033),Vector3(.058,.055,.057))
		var slouch := -.033 if _style%3 else .0
		head.shape(top,[[.047,.17,.17],[.092,.19,.18],[.17,.152,.148,slouch],
			[.222,.086,.09,slouch],[.229,0,0,slouch]],Vector3.ZERO,18)
		head.shape(trim,[[.042,.172,.17],[.048,.19,.183],[.107,.19,.184],[.113,.173,.17]],Vector3.ZERO,18)
		head.shape(top,[[.055,.191,.185],[.065,.191,.186]],Vector3.ZERO,18)
		head.bead(CREAM,Vector3(.015,.079,.182),Vector3(.031,.022,.004))
		head.line(top,Vector3(.001,.078,.186),Vector3(.028,.078,.186),.005)
	else:
		for j in 5:
			var x := (j-2)*.054
			var start := Vector3(x, .09, .099-absf(x)*.33)
			var sweep := .036*signf(x) if look == 2 else -.042
			var end := Vector3(x+sweep, .048+sin(j*4.1)*.018, .153-absf(x)*.21)
			if look == 0:
				# Sweep the fringe around the temples under the cap rim.
				var angle := .335*(j-2)
				var base := Basis(Vector3.UP,angle)
				head.shape(hair if j%2 else shade,[
					[.034+sin(j*2.7)*.009,0,0,.007],[.056,.024,.013],
					[.071,.031,.011],[.092,0,0]],
					base*Vector3(-.021,0,.144),10,base*Basis(Vector3.BACK,-.21))
			else:
				head.line(hair if j%2 else shade, start, end, .049, .002)
		if look == 0:
			# Alex's backwards six-panel cap has a dark underbill and snap strap.
			head.shape(top,[[.066,.148,.15],[.074,.173,.175],[.124,.174,.172],
				[.17,.155,.154],[.211,.113,.111],[.23,.062,.063],[.239,0,0]],Vector3.ZERO,24)
			head.shape(top.darkened(.24),[[.064,.158,.156],[.069,.175,.176],[.081,.175,.177]],Vector3.ZERO,24)
			head.shape(top,[[.07,0,0,0,INK],[.077,.144,.123,0,INK],[.087,.14,.119],[.09,0,0]],Vector3(0,0,-.169),16)
			for i in 6:
				var a := i*TAU/6+PI/6
				var panel := Vector3(sin(a),0,cos(a))
				head.line(top.darkened(.18),panel*.172+Vector3.UP*.124,panel*.112+Vector3.UP*.211,.003)
				head.line(top.darkened(.18),panel*.112+Vector3.UP*.211,Vector3.UP*.239,.003)
				head.bead(INK,panel.rotated(Vector3.UP,PI/6)*.128+Vector3.UP*.198,Vector3.ONE*.005)
			head.bead(hair,Vector3(0,.091,.161),Vector3(.065,.032,.022))
			for side in [-1.0,1.0]:
				head.line(hair,Vector3(side*.134,.048,.058),Vector3(side*.134,-.049,.045),.025,.008)
			head.line(trim,Vector3(-.064,.084,.18),Vector3(.064,.084,.18),.011)
			head.bead(trim,Vector3(0,.239,0),Vector3(.015,.007,.015))
			for i in 5:
				head.bead(INK,Vector3((i-2)*.018,.084,.191),Vector3(.003,.003,.001))
		elif look == 2:
			# Casey's shoulder-length bob, parted to one side and pinned.
			var length := .185 if _style%2 else .235
			head.shape(hair,[[-length-.025,0,0],[-length,.132,.073],
				[-.145,.179,.112],[-.075,.176,.101],[.06,.164,.085],[.16,0,0]],Vector3(0,0,-.102),16)
			for s in [-1,1]:
				head.shape(hair,[[-length,0,0,.049],[-length+.029,.037,.048,.019],
					[-.087,.035,.084],[.056,.034,.071,.009],[.123,0,0]],
					Vector3(.144*s,-.01,.021),12)
				head.line(shade,Vector3(.141*s,.082,.089),Vector3(.15*s,-.133,.099),.009,.002)
				head.line(hair,Vector3(.139*s,-.061,.092),Vector3(.126*s,-length+.014,.121),.022,.002)
			head.line(trim,Vector3(.091,.078,.138),Vector3(.137,.04,.105),.007)
		elif look==5 and _casual:
			for j in 5:
				var x := (j-2)*.049
				head.line(shade if j%2 else hair,Vector3(x,.134,.043),Vector3(x+.04,.224-absf(x)*.48,.069),.053,.006)
		elif look == 5:
			for s in [-1, 1]:
				head.line(INK, Vector3(s*.167, .001, 0), Vector3(s*.14, .18, 0), .016)
				head.line(INK, Vector3(s*.14, .18, 0), Vector3(-s*.005, .224, 0), .016)
				head.bead(INK, Vector3(s*.171, -.025, 0), Vector3(.046, .077, .068))
				head.bead(trim, Vector3(s*.203, -.025, 0), Vector3(.021, .058, .048))
				head.bead(INK,Vector3(s*.219,-.025,0),Vector3(.009,.035,.033))


# Alex's zip-up pools at the waistband. The dropped shoulders continue
# into the oversized sleeves, without widening the skeleton or hand span.
func _hoodie(part: Part, top: Color, trim: Color):
	var rib := top.darkened(.24)
	part.shape(top, [
		[-.041,0,0],[-.039,.196,.13,0,rib],[.002,.198,.132,0,rib],
		[.011,.212,.143],[.035,.219,.15],[.061,.214,.145],
		[.073,.207,.139,0,top.darkened(.09)],[.089,.209,.141],
		[.21,.184,.119],[.315,.194,.13],[.391,.217,.136],
		[.427,.232,.127],[.46,.22,.115],[.487,.183,.105],
		[.513,.119,.087],[.526,.072,.071]
	],Vector3.ZERO,20)
	part.shape(CREAM,[[.423,0,0,.121],[.489,.089,.11,.017],[.507,.084,.093,.012],
		[.522,.074,.072],[.522,0,0]],Vector3.ZERO,16)
	# Gathered hood with a rolled edge. Tuck the cords through brass eyelets.
	part.shape(rib,[[.3,0,0],[.33,.094,.066],[.399,.157,.094],
		[.491,.178,.11],[.529,.153,.102],[.547,.115,.087],[.549,0,0]],
		Vector3(0,0,-.096),16)
	for side in [-1.0,1.0]:
		var shoulder := Vector3(.112*side,.495,.007)
		var eyelet := Vector3(.063*side,.455,.124)
		part.line(top,Vector3(.069*side,.515,-.072),shoulder,.051,.05)
		part.bead(top,shoulder,Vector3(.055,.055,.057))
		part.line(top,shoulder,eyelet,.051,.035)
		part.bead(top,eyelet,Vector3(.035,.035,.035))
		part.line(top,eyelet,Vector3(0,.423,.126),.036,.009)
		part.line(rib,Vector3(.112*side,.482,.091),Vector3(.157*side,.372,.11),.003)
		part.bead(Color("c49b60"),eyelet+Vector3.BACK*.033,Vector3(.011,.011,.005))
		part.bead(INK,eyelet+Vector3.BACK*.036,Vector3(.007,.007,.004))
		var knot := Vector3(.044*side,.323+side*.012,.14)
		part.line(trim,eyelet+Vector3.BACK*.041,knot,.004)
		part.line(INK,knot,knot-Vector3.UP*.017,.005)
		# Angled handwarmer openings follow the folds down toward the hem.
		part.line(rib,Vector3(.136*side,.058,.114),Vector3(.069*side,.171,.119),.011)
		part.line(top,Vector3(.126*side,.058,.124),Vector3(.062*side,.173,.124),.007)
	var zip := [Vector3(0,-.038,.134),Vector3(0,.01,.146),Vector3(0,.037,.153),
		Vector3(0,.089,.144),Vector3(0,.213,.122),Vector3(0,.316,.133),
		Vector3(0,.391,.139),Vector3(0,.429,.132)]
	for i in zip.size()-1:
		part.line(INK,zip[i],zip[i+1],.0045)
	part.line(trim,zip.back(),Vector3(.012,.391,.148),.006,.008)
	if _look != 0:
		return
	for row in 3:
		for col in 4:
			var badge := Vector3(.068+.017*col,.368-.017*row,.132-.006*col)
			part.line(CREAM if (row+col)%2==0 else INK,badge,badge-Vector3.UP*.017,.009)


func _shirt(look: int, skin: Color, top: Color, trim: Color, denim: Color, mat: Material, width: float):
	var part := Part.new(_guest)
	part.bead(denim, Vector3(0, .01, 0), Vector3(.178, .087, .114))
	part.shape(skin.darkened(.12),[[.45,.074,.064],[.54,.059,.056],[.63,.06,.061,.014,skin.darkened(.28)]])
	if look in [0,3]:
		_hoodie(part,top,trim)
		part.mount(_body,mat,width)
		return
	part.shape(top, [
		[-.024,0,0],[-.018,.203,.135],[.018,.198,.135],[.036,.204,.139],[.045,.205,.14],
		[.059,.19,.13,0,top.darkened(.16)],[.084,.196,.131],[.138,.18,.115],[.209,.179,.112],
		[.33,.198,.127],[.398,.217,.122],[.44,.226,.116],[.463,.213,.107],[.49,.174,.095],[.516,.077,.076]
	], Vector3.ZERO, 16)
	part.shape(trim, [[.484,.098,.093],[.517,.079,.076],[.517,0,0]],Vector3.ZERO,16)
	if look == 6:
		var rib := top.darkened(.2)
		part.shape(rib,[[-.021,.206,.138],[.017,.205,.139],[.029,.199,.135]],Vector3.ZERO,16)
		var zipper := [Vector3(0,-.018,.14),Vector3(0,.044,.143),Vector3(0,.148,.117),
			Vector3(0,.218,.116),Vector3(0,.337,.13),Vector3(0,.454,.113)]
		for j in zipper.size()-1:
			part.line(INK,zipper[j],zipper[j+1],.005)
		# Sam's varsity jacket. Knit stand collar, brass snaps and a
		# piped, stitched patch on one side of the chest.
		part.shape(rib,[[.472,.126,.107],[.505,.097,.093],[.544,.081,.08],[.544,.055,.05]],Vector3.ZERO,16)
		for y in [.507,.528]:
			var r: float = .1-(y-.5)*.42
			part.shape(trim,[[y,r,.096-(y-.5)*.33],[y+.007,r-.002,.094-(y-.5)*.33]],Vector3.ZERO,16)
		part.shape(trim,[[-.006,.208,.14],[.006,.207,.141]],Vector3.ZERO,16)
		for button in zipper:
			part.bead(trim,button,Vector3(.01,.01,.007))
		var patch := Vector3(-.084,.34,.114)
		part.bead(trim,patch,Vector3(.047,.05,.012))
		part.bead(rib,patch+Vector3.BACK*.005,Vector3(.038,.041,.01))
		for side in [-1,1]:
			part.line(trim,Vector3(-.102,.34,.136),Vector3(-.082,.34+.018*side,.136),.006)
			part.line(trim,Vector3(-.087,.34,.136),Vector3(-.067,.34+.018*side,.136),.006)
		for side in [-1,1]:
			part.line(rib,Vector3(.126*side,.059,.112),Vector3(.08*side,.161,.109),.009)
			part.line(trim,Vector3(.12*side,.06,.117),Vector3(.074*side,.16,.115),.004)
	else:
		if look == 2:
			# Casey keeps a cross-body bag on during quick pickups.
			part.line(INK,Vector3(.162,.462,.099),Vector3(-.151,.092,.164),.022)
			part.line(trim,Vector3(.162,.462,.12),Vector3(-.151,.092,.185),.005)
			part.bead(INK,Vector3(-.172,.08,.121),Vector3(.109,.097,.058))
			part.line(trim,Vector3(-.24,.118,.17),Vector3(-.1,.118,.17),.008)
			part.line(trim,Vector3(-.119,.115,.17),Vector3(-.11,.086,.184),.006)
		# Printed graphic tees.
		match look:
			4,5 when _casual:
				# Contrast raglan seams with a small two-tone chest emblem.
				for side in [-1,1]:
					part.line(trim,Vector3(side*.068,.497,.076),Vector3(side*.177,.362,.068),.009)
				part.bead(trim,Vector3(-.082,.354,.117),Vector3(.036,.041,.006))
				part.line(top,Vector3(-.102,.341,.123),Vector3(-.062,.367,.123),.006)
			1:
				part.shape(top.darkened(.24),[[.478,.12,.105],[.507,.101,.088],
					[.543,.081,.079],[.553,.063,.068]],Vector3.ZERO,16)
				part.shape(top,[[.528,.094,.085],[.549,.088,.081],[.553,.067,.066]],Vector3.ZERO,16)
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


# Soft knees and stacked hems follow the existing leg joints. Keep the
# sole at the planted foot height used by the stride solver.
func _skate_jeans(index: int, denim: Color, top: Color, mat: Material):
	var worn := denim.lightened(.07)
	var seam := denim.darkened(.25)
	var jeans := Part.new(_guest)
	jeans.shape(denim, [
		[-.458,0,0],[-.431,.062,.068],[-.402,.078,.089,.006,worn],
		[-.365,.084,.095,.009,worn],[-.332,.077,.084],
		[-.312,.084,.09],[-.29,.079,.085],[-.24,.085,.094],
		[-.1,.098,.108],[.017,.092,.093],[.04,0,0]
	],Vector3.ZERO,12)
	jeans.mount(_thighs[index],mat)
	var leg := Part.new(_guest)
	leg.shape(denim, [
		[-.394,0,0],[-.39,.079,.084,0,seam],[-.363,.084,.084],
		[-.351,.09,.092],[-.342,.086,.087],[-.328,.09,.093],
		[-.305,.085,.09],[-.279,.079,.082],[-.25,.081,.084],
		[-.19,.075,.084,-.008],[-.126,.077,.087,-.012],
		[-.046,.074,.08],[.009,.076,.082],[.05,0,0]
	],Vector3.ZERO,12)
	leg.mount(_shins[index],mat)
	var shoe := Part.new(_guest)
	shoe.shape(CREAM, [[-.095,0,0,.053],[-.094,.073,.14,.053],
		[-.085,.077,.145,.053],[-.061,.077,.146,.053],[-.056,.072,.144,.053]],Vector3.ZERO,16)
	shoe.shape(INK, [[-.065,.077,.146,.053],[-.052,.076,.145,.053],
		[-.036,.075,.139,.052],[-.026,.071,.13,.045],
		[-.014,.07,.1,.027],[.024,.069,.079],[.03,0,0]],Vector3.ZERO,16)
	shoe.line(INK,Vector3(0,-.023,.144),Vector3(0,-.005,.08),.021,.024)
	for z in [.093,.11,.127,.144]:
		var y: float = .009-(z-.085)*.39
		shoe.line(CREAM,Vector3(-.029,y-.005,z),Vector3(.029,y+.003,z),.005)
		shoe.line(CREAM,Vector3(.029,y-.005,z),Vector3(-.029,y+.003,z),.005)
	for side in [-1,1]:
		shoe.line(top,Vector3(.075*side,-.046,.083),Vector3(.074*side,-.018,.008),.009)
		shoe.line(worn,Vector3(.069*side,-.048,.119),Vector3(.071*side,-.026,.056),.005)
	shoe.mount(_feet[index],mat)


func _limbs(index: int, look: int, skin: Color, top: Color, trim: Color, denim: Color, mat: Material):
	var side := -1 if index==0 else 1
	var arm := _arms[index]
	var elbow := _forearms[index]
	var shirt := Part.new(_guest)
	var long_sleeve := look in [0, 3, 6]
	var sleeve_color := CREAM if look == 6 else top
	if long_sleeve:
		shirt.shape(sleeve_color,[
			[-.272,0,0],[-.247,.071,.072],[-.206,.079,.08],
			[-.177,.078,.083],[-.087,.082,.093],[-.019,.087,.102],
			[.022,.079,.097],[.048,.062,.081],[.066,.04,.056],[.07,0,0]
		],Vector3.ZERO,16)
	else:
		shirt.shape(sleeve_color, [
			[-.264,0,0],[-.253,.065,.067],[-.231,.068,.068],[-.207,.074,.075],[-.179,.07,.075],
			[-.083,.076,.085],[-.012,.079,.093],[.028,.071,.082],[.058,.047,.06],[.068,0,0]
		],Vector3.ZERO,12)
		shirt.shape(trim,[[-.253,.067,.069],[-.229,.071,.073]])
	if look==0:
		for y in [-.166,-.134]:
			shirt.shape(trim,[[y,.081,.088],[y+.013,.083,.091]],Vector3.ZERO,16)
	shirt.mount(arm,mat)
	var sleeve := Part.new(_guest)
	var fabric := sleeve_color if long_sleeve else (CREAM if look==5 else skin)
	if long_sleeve:
		sleeve.shape(fabric,[[-.241,0,0],[-.238,.042,.044],[-.197,.049,.048],
			[-.187,.065,.064],[-.167,.067,.067],[-.152,.059,.06,0,fabric.darkened(.13)],
			[-.128,.069,.07],[-.051,.073,.075],[.006,.078,.077],[.039,.058,.062],[.062,0,0]],Vector3.ZERO,12)
	else:
		sleeve.shape(fabric,[[-.247,0,0],[-.239,.036,.035],[-.182,.044,.044],
			[-.112,.056,.057],[-.065,.063,.064],[-.027,.061,.062],[.009,.065,.064],[.046,.052,.053],[.06,0,0]])
	if long_sleeve:
		sleeve.shape(top.darkened(.2),[[-.239,.043,.044],[-.19,.052,.053]])
		if look==6:
			for y in [-.232,-.209]:
				var radius: float = .046+(y+.232)*.18
				sleeve.shape(trim,[[y,radius,radius],[y+.01,radius+.002,radius+.002]])
	elif side==-1:
		sleeve.shape(INK,[[-.231,.043,.045],[-.199,.05,.051]])
	sleeve.mount(elbow, mat)
	var grip := _grips[index]
	var fingers := Part.new(_guest)
	fingers.bead(skin, Vector3.ZERO, Vector3(.033, .053, .031))
	for i in 4:
		var start := Vector3(.009*side, .027-i*.018, .023)
		var length: float = [.026,.032,.028,.02][i]
		var tip := Vector3(-length*side,.024-i*.018,.042)
		var tone := skin.darkened(i*.025)
		if not _guest:
			# Keep fingertip contact fixed while wrapping at the second joint.
			var knuckle := start.lerp(tip,.53)+Vector3(.001*side,.002,.01)
			fingers.line(tone,start,knuckle,.01,.009)
			fingers.line(tone,knuckle,tip,.009,.007)
		else:
			fingers.line(tone,start,tip,.011,.008)
		fingers.bead(tone,tip,Vector3(.009,.008,.008))
		fingers.bead(tone.lightened(.2),tip+Vector3(.002*side,0,.007),Vector3(.006,.005,.0015))
	fingers.line(skin,Vector3(-side*.015,.016,-.009),Vector3(-side*.033,.042,-.004),.02,.013)
	fingers.bead(skin,Vector3(-side*.033,.045,-.003),Vector3(.013,.016,.013))
	fingers.mount(grip, mat)
	if not _guest:
		_skate_jeans(index,denim,top,mat)


# Racing guests stand in one spot. Use fewer rings for the pant cuffs
# and keep the same colour blocking and tread height as the daily cast.
func _event_jeans(index: int, denim: Color, top: Color, legs: Part):
	var joint := _thighs[index].transform
	var jeans := Part.new(_guest)
	jeans.shape(denim, [
		[-.446, 0, 0], [-.429, .064, .068], [-.374, .084, .096], [-.24, .085, .093], [-.086, .094, .101],
		[.017, .088, .084], [.04, 0, 0]
	])
	_merge_leg(legs,jeans,joint)
	joint *= _shins[index].transform
	var pants := Part.new(_guest)
	pants.shape(denim, [
		[-.397, 0, 0], [-.379, .089, .09], [-.333, .096, .094], [-.317, .085, .091],
		[-.21, .079, .089], [-.04, .075, .084], [.013, .075, .085], [.044, 0, 0]
	])
	pants.shape(denim.lightened(.11), [[-.37, .093, .094], [-.338, .097, .096]])
	_merge_leg(legs,pants,joint)
	joint *= _feet[index].transform
	var shoe := Part.new(_guest)
	shoe.shape(INK, [[-.093, .074, .143, .05], [-.056, .079, .148, .05], [.014, .073, .084], [.031, 0, 0]], Vector3.ZERO, 12)
	shoe.shape(top.darkened(.26),[[-.088,.08,.147,.05],[-.082,.081,.15,.05]],Vector3.ZERO,12)
	shoe.shape(CREAM, [[-.095, 0, 0, .05], [-.094, .078, .146, .05], [-.069, .081, .149, .05]], Vector3.ZERO, 12)
	for z in [.077, .102, .127]:
		shoe.line(CREAM, Vector3(-.032, -.01-(z-.077)*.6, z), Vector3(.032, -.01-(z-.077)*.6, z), .006)
	for s in [-1, 1]:
		shoe.line(top, Vector3(.077*s, -.052, .067), Vector3(.072*s, .003, .004), .011)
	_merge_leg(legs,shoe,joint)


func _merge_leg(legs: Part, piece: Part, joint: Transform3D):
	var first := legs.vertices.size()
	legs.vertices.append_array(joint*piece.vertices)
	legs.normals.append_array(Transform3D(joint.basis,Vector3.ZERO)*piece.normals)
	legs.colors.append_array(piece.colors)
	for index in piece.indices:
		legs.indices.append(first+index)


# Solve the upper arm and forearm in the vertical plane from shoulder to grip.
# The palm target is in torso coordinates, after accounting for visitor height.
func _reach_for(i: int, target: Vector3, weight: float):
	var arm := _arms[i]
	var elbow := _forearms[i]
	# Bone lengths and shoulder offsets are fixed at construction. A shopper
	# holding the same target still blends from the live breathing pose.
	if _reach_target[i] != target:
		_reach_target[i] = target
		var delta := target-arm.position
		var distance := delta.length()
		var upper := -elbow.position.y
		var lower := -_grips[i].position.y
		var bend := acos(clampf((distance*distance-upper*upper-lower*lower)/(2*upper*lower),-1,1))
		var yaw := atan2(delta.x, delta.z)
		var pitch := atan2(Vector2(delta.x, delta.z).length(),-delta.y)
		var shoulder := -pitch+atan2(lower*sin(bend), upper+lower*cos(bend))
		_shoulder_goal[i] = Basis.from_euler(Vector3(shoulder,yaw,0))
		_elbow_goal[i] = Basis(Vector3.RIGHT,-bend)
	arm.basis = arm.basis.slerp(_shoulder_goal[i],weight)
	elbow.basis = elbow.basis.slerp(_elbow_goal[i],weight)


# A separate pad stays in the supporting hand when the console is scanned.
# Derive the wrist from the remaining basket, including on a cold resume.
func support_pad(separate: bool):
	var side := 0 if separate else 1
	if side!=_support:
		_support = side
		hand.reparent(_grips[side],false)


func _offset(wide: bool, depth: float, side: int) -> Vector3:
	var grip := (.145 if wide else .0725)/_height+.017
	return Vector3(-grip if side else grip,.032,.031-depth/_height)


# Stationary spectators keep their planted feet and empty hands.
# Their breathing, gaze and blinking follow the same clock as shoppers.
func _sway(motion: float, swing: float) -> float:
	var breath := sin(_time*1.85)*motion
	var idle := (1.0-_stride)*(1.0-_playing)
	_body.rotation = Vector3(.045*_stride+.011*breath, swing*.106 + idle*.095*motion,
		-.033*sin(_phase)*_stride*motion+.013*breath*idle)
	_head.rotation = Vector3(.012*breath,.072*sin(_time*1.2)*motion-_body.rotation.y,0)
	_eyes.scale.y = clampf(absf(fmod(_time, 3.87)-2.1)*15, .09, 1)
	return breath


func pose(delta: float, moving: bool, carrying: bool, browsing := false, contact := false,
		playing := false, restored := false, distance := 0.0, departure := 0.0):
	react_to_price(maxf(0,departure)*.82,maxf(0,-departure))
	_time += delta
	_stride = move_toward(_stride, 1.0 if moving else 0.0, delta*8)
	_phase = fposmod(_phase+distance*PI/(STEP*_height),TAU)
	var motion := 0.0 if reduced_motion else 1.0
	# A resumed basket starts in the shopper's hand, never down by their feet.
	if restored or reduced_motion:
		_browse = float(browsing)
		_reach = float(carrying)
		_contact = float(contact)
	# The shopper already has a hand raised at the rack or register. A new
	# parcel starts there, even on the frame payment returns the basket.
	if carrying and not hand.visible and (_browse>0 or _contact>0):
		_reach = 1.0
	_reach = move_toward(_reach, 1.0 if carrying else 0.0, delta*4.5)
	_browse = move_toward(_browse, 1.0 if browsing else 0.0, delta*4)
	_contact = move_toward(_contact, 1.0 if contact else 0.0, delta*2.75)
	_playing = move_toward(_playing, 1.0 if playing else 0.0, delta*4)
	hand.visible = carrying
	# Wrap the fingers over the front edge while the palm supports the side.
	var depth := .0095
	if hand.get_child_count():
		depth = hand.get_child(0).get_meta("half_depth",depth)
	hand.position = _offset(two_hands,depth,_support)
	var pad := hand.get_child(-1) as Node3D if hand.get_child_count()>1 else null
	var grip_x := absf(hand.position.x)
	# Lift the hips over a planted foot, lower them as the other heel lands.
	var swing := -cos(_phase)*_stride
	# At rest the feet and hips stay fixed through breathing and handoffs.
	# Replant on first pose, after walking or after leaning into a low shelf.
	var solve_legs := not _planted or _stride > 0
	if solve_legs:
		_hips.position.y = _height*(HIP_HEIGHT-.044*_stride*pow(cos(_phase),2))
		_planted = _stride == 0
	var breath := _sway(motion,swing)
	# Preserve each component's Vector3 rounding while applying the gaze
	# in one update, including contact with a moving camera.
	var gaze := _head.rotation
	if _browse > 0:
		gaze.x += (.41+.075*sin(_time*3.5)*motion)*_browse
		gaze.y += .29*cos(_time*2.8)*_browse*motion
	gaze.x += .18*_playing
	if _browse > 0 or _contact > 0:
		gaze.z = HEAD_TILT[_look]*_contact + .027*sin(_time*2.1)*_browse*motion
		gaze.x -= .04*_contact
		_body.rotation.x += .095*_browse + (.12 if _look==6 else .043)*_contact
	if _contact > 0.0:
		var camera := get_viewport().get_camera_3d()
		if camera:
			var aim := _body.to_local(camera.global_position) - _head.position
			gaze.y = lerp_angle(gaze.y,clampf(atan2(aim.x,aim.z),-.62,.62),_contact)
			gaze.x -= clampf(atan2(aim.y,aim.length()),-.32,.35)*_contact
	# Glance down as the parcel comes forward, then meet the owner's eyes.
	var offer := sin(PI*_contact)*_reach*motion if contact else 0.0
	gaze.x += .23*offer
	# A nod as a paid copy changes hands, a glance away when leaving empty.
	gaze.x += .18*maxf(0,departure)*motion
	gaze.y += .3*minf(0,departure)*motion
	_head.rotation = gaze
	for i in 2:
		var sign_x := -1.0 if i == 0 else 1.0
		var engaged := i==_support or two_hands or pad!=null
		_hold[i] = _reach if engaged else move_toward(_hold[i],0,delta*5)
		var reach := smoothstep(0,1,_hold[i])
		var rest := _contact*(.71 if i==0 else .48)
		_arms[i].rotation = Vector3(sign_x*.36*swing+.11,0,sign_x*.107)
		_forearms[i].rotation = Vector3(-.31-rest-.03*breath,0,0)
		if carrying and engaged:
			# Extend the elbows for the handoff. Reach around the second pad
			# when it is stacked on the front of the purchase.
			var x := grip_x if two_hands else .168-.055*_contact
			var target := Vector3(sign_x*x,.354-.07*_stride+.026*offer,.337+.094*_contact-.04*_stride)
			if i==0 and _support==0:
				target.x = -grip_x-.201/_height
				target.z += .063/_height
				target.y -= .014/_height
			if i==0 and pad:
				target.x = x + hand.position.x + (pad.position.x-.0725)/_height - .017
				target.z += (pad.position.z+float(pad.get_meta("half_depth"))-depth)/_height
				target.y += pad.position.y/_height
			_grasp[i] = target
		# Release the wrist from its own last target, never the other arm’s.
		if reach>0:
			_reach_for(i,_grasp[i],reach)
		if _playing>0:
			var controller := Vector3(sign_x*.113, 1.087, .462)/_height - Vector3.UP*HIP_HEIGHT
			_reach_for(i,controller,_playing)
		var hold := maxf(reach,_browse if i==1 else 0.0)
		var wrist := Basis.IDENTITY
		if hold>0 or _playing>0:
			var upright := (_arms[i].basis*_forearms[i].basis).inverse()
			if hold>0:
				wrist = wrist.slerp(upright,hold)
			if _playing>0:
				wrist = wrist.slerp(_controller_tap(upright,i,motion),_playing)
		_grips[i].basis = wrist
		if solve_legs: _step(i,sign_x)


func _controller_tap(upright: Basis, i: int, motion: float) -> Basis:
	var tap := .85+.11*sin(_time*13+i*2)*motion
	return upright*Basis(Vector3.RIGHT,tap)


func _step(i: int, sign_x: float):
	# A planted foot travels backwards by exactly the distance moved along
	# the saved path. Ease the other forward, heel first, clear of the floor.
	var phase := fposmod(_phase/PI+i,2.0)
	var planted := phase<1.0
	var travel := .5-phase if planted else smoothstep(1,2,phase)-.5
	var forward := lerpf(sign_x*.038,travel*STEP,_stride)
	var lift := 0.0 if planted else .092*_stride*sin((phase-1.0)*PI)
	var down := _hips.position.y/_height-.095-lift
	var bend := acos(clampf(Vector2(down,forward).length()/(2*LEG),0,1))
	_thighs[i].rotation.x = -atan2(forward,down)-bend
	_shins[i].rotation.x = 2*bend
	_feet[i].rotation.x = -_thighs[i].rotation.x-2*bend+lift*2.3
	_feet[i].rotation.y = sign_x*.15*(1-_stride)


# The wrist is the endpoint of the two articulated bones. Align its grip
# with the package edge in world space, even on rotated and lower shelves.
func _grip_at(side: int, wrist: Vector3, facing: Basis, weight: float):
	_reach_for(side,_body.to_local(wrist),weight)
	var local := _forearms[side].global_basis.orthonormalized().inverse()*facing
	_grips[side].basis = _grips[side].basis.slerp(local,weight)


func _support_at(center: Vector3, facing: Basis, half: float, depth: float, weight: float):
	var offset := Vector3(-half-.017*_height,-.032*_height,depth-.031*_height)
	_grip_at(0,center+facing*offset,facing,weight)


func _reading_angle(wide: bool) -> Basis:
	return Basis.from_euler(Vector3(.18,.055,0) if wide else Vector3(.41,.17,-.07))


func examine_case(model: Node3D, extra: Node3D, t: float, returning: bool):
	var shelf := model.global_transform
	var wide := model.has_meta("console")
	var depth: float = model.get_meta("half_depth")
	var progress := 1.0-clampf(t/.18,0,1) if returning else t
	var reach := smoothstep(.015,.27,progress)
	var pull := smoothstep(.41,.8,progress)
	var lean := smoothstep(0,.3,progress)*(1.0-pull)
	var dip := clampf(1.24-shelf.origin.y,0,.32)*lean
	_planted = false
	_hips.position.y -= dip*.43
	_body.rotation.x += lean*.14+dip*.45
	_body.rotation.y -= .07*lean
	for i in 2:
		_step(i,i*2.0-1.0)
	# The carton sits lower against the chest. Lift over the rail before
	# drawing either product out of its slot.
	var height := 1.215 if wide else 1.32
	var lift := .046*smoothstep(.31,.47,progress)
	var center := shelf.origin+shelf.basis*Vector3(0 if wide else .06*pull,
		lift+(height-.046-shelf.origin.y)*pull,.155*pull)
	var forward := shelf.basis*Basis(Vector3.UP,PI)
	var facing := forward*Basis.IDENTITY.slerp(_reading_angle(wide),pull)
	var glance := smoothstep(0,.16,progress)
	_head.rotation.x += (.4+dip*.3)*glance
	_head.rotation.y += .15*glance
	var shake := sin(PI*minf(t/.33,1)) if returning else 0.0
	_head.rotation.y += .39*sin(t*TAU/.16)*shake
	_head.rotation.z -= .17*shake
	react_to_price(pull,shake)
	hand.position = _offset(wide,depth,1)
	_grip_at(1,center-facing*(hand.position*_height),facing,reach)
	var reverse := Basis(Vector3.UP,PI)
	if progress>.31:
		model.global_transform = Transform3D(facing*reverse,hand.global_position)
	if extra:
		var spare_depth: float = extra.get_meta("half_depth")
		var corner := stack_offset(wide,depth+spare_depth+.003,1)
		var start := extra.global_position + Vector3.UP*lift
		var spare := start.lerp(center+facing*corner,pull)
		_support_at(spare,facing,.0725,spare_depth,reach)
		if progress>.31:
			extra.global_transform = Transform3D(facing*reverse,spare)
	elif wide:
		_support_at(center,facing,.145,depth,reach)


static func stack_offset(wide: bool, stack: float, index: int) -> Vector3:
	return Vector3(-.201 if wide else -.029*index,-.014*index,stack)


func leave_shelf(t: float):
	# Roll the cover out for the clerk, supporting the lower edge during the
	# turn. Never change ownership or await a callback to start checkout.
	var turn := smoothstep(.29,.84,t)
	for product in hand.get_children():
		product.rotation.y = PI*(1.0-turn)
	var weight := 1.0-smoothstep(0,.39,t)
	if weight>0.0:
		_reach = 1.0
		_hold[1] = 1.0
		_head.rotation.x += weight*.4
		_head.rotation.y += weight*.15
		react_to_price(weight,0)
		var local := Vector3(0,1.215,.289) if two_hands else Vector3(.0295,1.32,.289)
		var facing := global_basis*_reading_angle(two_hands)
		var center := to_global(local)
		_grip_at(1,center-facing*(hand.position*_height),facing,weight)
		if hand.get_child_count()>1:
			var pad := hand.get_child(1) as Node3D
			_support_at(center+facing*pad.position,facing,.0725,pad.get_meta("half_depth"),weight)
		elif two_hands:
			_support_at(center,facing,.145,hand.get_child(0).get_meta("half_depth"),weight)
	if turn>0 and turn<1 and not two_hands and hand.get_child_count()==1:
		var cradle := hand.global_position-global_basis*Vector3(.025,.124,0)
		_reach_for(0,_body.to_local(cradle),sin(PI*turn))
