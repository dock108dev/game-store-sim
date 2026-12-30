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
const STEP := .56
var hand := Node3D.new()
var two_hands := false
var reduced_motion := false
var _support := 1
var _browse := 0.0
var _contact := 0.0
var _playing := 0.0
var _look: int
var _style := 0
var _casual := false
var _pom := false
var _height: float
var _time: float
var _phase := 0.0
var _stride := 0.0
var _reach := 0.0
var _hold := [0.0,0.0]
var _grasp := [Vector3.ZERO,Vector3.ZERO]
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
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func mount(parent: Node3D, material: Material, width := 1.0):
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = vertices
		surface[Mesh.ARRAY_NORMAL] = normals
		surface[Mesh.ARRAY_COLOR] = colors
		surface[Mesh.ARRAY_INDEX] = indices
		var geometry := ArrayMesh.new()
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		var mesh := MeshInstance3D.new()
		mesh.name = "Surface"
		mesh.mesh = geometry
		mesh.material_override = material
		mesh.scale.x = width
		parent.add_child(mesh)

	# Height, X/Z radii, optional forward offset and optional tint. Write each
	# ring once. The two profile tangents give smooth normals without rebuilding
	# and welding thousands of faces each time a customer enters.
	func shape(color: Color, profile: Array, offset := Vector3.ZERO, sides := 10, basis := Basis.IDENTITY):
		var previous := 0
		var last_size := 0
		for i in profile.size():
			var row: Array = profile[i]
			var lower: Array = profile[maxi(0,i-1)]
			var upper: Array = profile[mini(profile.size()-1,i+1)]
			var dx: float = upper[1]-lower[1]
			var dz: float = upper[2]-lower[2]
			var dy: float = upper[0]-lower[0]
			var shift: float = (upper[3] if upper.size()>3 else 0.0)-(lower[3] if lower.size()>3 else 0.0)
			var start := vertices.size()
			var count := 1 if row[1]==0 and row[2]==0 else sides
			var z: float = row[3] if row.size()>3 else 0.0
			for j in count:
				var angle := TAU*j/sides
				var x := sin(angle)
				var f := cos(angle)
				vertices.append(offset + basis * Vector3(x*row[1], row[0], f*row[2]+z))
				var normal := Vector3.DOWN if i==0 else Vector3.UP
				if count>1:
					normal = Vector3(f*row[1],0,-x*row[2]).cross(Vector3(x*dx,dy,f*dz+shift)).normalized()
				normals.append(basis*normal)
				colors.append(row[4] if row.size()>4 else color)
			if i:
				for j in sides:
					var k := (j+1)%sides
					if last_size>1:
						indices.append(previous+j)
						indices.append(start+j%count)
						indices.append(previous+k)
					if count>1:
						indices.append(previous+k%last_size)
						indices.append(start+j)
						indices.append(start+k)
			previous = start
			last_size = count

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


func _init(appearance: int, customer := "", guest_meshes = null):
	var outfit: Array = WARDROBE.get(customer, [])
	if outfit:
		appearance = outfit[0]
		# Permanent appearance accents for each of the returning walk-ins.
		# Keep the same face even if this visit has a different saved role.
		_style = customer.hash()
		_casual = customer in ["Morgan","Rae","Jamie","Nell","Max","Jo","Lou","Chris","Drew","Mari"]
		_pom = customer in ["June","Charlie","Vida","Kit"]
	_look = appearance
	var palette = LOOKS[appearance]
	var skin := Color(palette[0])
	var hair := Color(palette[1])
	if outfit:
		hair = hair.lightened(.05*(_style%4)) if _style%2 else hair.darkened(.09*(_style%5))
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
	_head.position = Vector3(0, .701 if appearance==0 else .715, .013)
	# Preserve each silhouette and posture even when the player returns on a later day.
	_head.scale = [Vector3(.94,1.025,1),Vector3(1.025,.96,1),Vector3(.95,1,1),
		Vector3.ONE,Vector3.ONE,Vector3.ONE,Vector3(1.065,1.015,1)][appearance]
	_head.scale *= Vector3(.80,.84,.82)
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
	var joints := [_head,_eyes,_body]+_arms+_forearms+_grips+_thighs+_shins+_feet
	if guest_meshes:
		for i in joints.size():
			var visual := MeshInstance3D.new()
			visual.mesh = guest_meshes[i]
			visual.material_override = mat
			joints[i].add_child(visual)
	else:
		_face(appearance,skin,hair,top,trim,mat)
		_shirt(appearance,skin,top,trim,denim,mat,width)
		for i in 2:
			_limbs(i,appearance,skin,top,trim,denim,mat)
		if guest_meshes!=null:
			for joint in joints:
				guest_meshes.append(joint.get_node("Surface").mesh)
	_grips[1].add_child(hand)
	hand.position = Vector3(-.083, .048, .022)
	hand.scale = Vector3.ONE/_height
	pose(0, false, false)


func _face(look: int, skin: Color, hair: Color, top: Color, trim: Color, mat: Material):
	var head := Part.new()
	var eyes := Part.new()
	var brow := hair.darkened(.28)
	var cheek := skin.lerp(Color("df745b"),.15)
	var jaw := .119 if look==6 else .098 if look in [0,2] else .108
	if _style:
		jaw = .09+.005*((_style>>2)%7)
	# Narrow temples, a brow ridge and a warmer cheek over a recessed jaw.
	head.shape(skin, [
		[-.158,0,0,.079],[-.148,.051,.059,.061,skin.darkened(.14)],
		[-.122,jaw,.104,.032],[-.092,.124,.124,.018],
		[-.049,.143,.139,.006,cheek],[-.025,.144,.14,.001,cheek],
		[.001,.143,.139,0,skin.darkened(.035)],[.027,.145,.145],
		[.081,.14,.137],[.129,.115,.114],[.166,.068,.066],[.183,0,0]
	], Vector3.ZERO, 24)
	for s in [-1,1]:
		var ear := Vector3(.142*s,-.033,0)
		head.bead(cheek,ear,Vector3(.026,.04,.023))
		head.bead(skin.darkened(.27),ear+Vector3(.006*s,.002,.012),Vector3(.015,.024,.012))
		head.bead(skin,ear+Vector3(.003*s,-.007,.023),Vector3(.009,.013,.006))
		var gaze := Basis(Vector3.UP,s*.35)
		var point := Vector3(s*.055,0,.131)
		var iris := Color("487173") if look==2 else Color("755036") if look==0 else Color("493233")
		eyes.bead(CREAM,point,Vector3(.026,.015,.009),gaze)
		eyes.bead(iris,point+Vector3(0,.001,.008),Vector3(.014,.014,.006),gaze)
		eyes.bead(INK,point+Vector3(0,.002,.012),Vector3(.009,.011,.004),gaze)
		eyes.bead(Color.WHITE,point+Vector3(-.004,.007,.016),Vector3(.0038,.0038,.002))
		# The lids blink with the eyes. Their inner corners hug the bridge.
		var arch := point+Vector3(.002*s,.015,.007)
		eyes.line(brow,point+Vector3(-.023*s,.002,.009),arch,.0015,.003)
		eyes.line(brow,arch,point+Vector3(.028*s,.005,-.006),.003,.002)
		var arch_height: float = .024+(s*.004 if look==0 else 0.0)
		if _style: arch_height = .015+.004*((_style>>5)%5)
		var peak := Vector3(.066*s,arch_height,.131)
		head.line(brow,Vector3(.027*s,.014,.142),peak,.007,.008)
		head.line(brow,peak,Vector3(.091*s,.013,.11),.008,.002)
		if look==2:
			for j in 3:
				head.bead(skin.darkened(.4),Vector3((.054+j*.011)*s,-.05-.007*(j%2),.134-j*.007),Vector3(.0028,.003,.003))
		if look in [1,2,5]:
			head.bead(trim,ear+Vector3(.011*s,-.026,.012),Vector3(.009,.01,.009))
		if look in [3,6] or _style%4==1:
			_spectacles(head,s,trim,look==6 or _style%8==1)
		# Slightly upturned corners over the rounder lower lip.
		var smile := .012 if look in [0,1] else .006
		if _style: smile = .002+.003*((_style>>3)%5)
		var mouth := skin.darkened(.63)
		head.line(mouth,Vector3(0,-.094,.145),Vector3(.018*s,-.092,.144),.0034,.0038)
		head.line(mouth,Vector3(.018*s,-.092,.144),Vector3(.036*s,-.094+smile,.139),.0037,.0015)
		head.bead(cheek,Vector3(.011*s,-.061,.151),Vector3(.01,.007,.009))
		head.bead(skin.darkened(.55),Vector3(.011*s,-.066,.156),Vector3(.004,.0025,.003))
	head.bead(cheek.darkened(.12),Vector3(0,-.099,.141),Vector3(.023,.006,.005))
	head.shape(skin, [[-.069,0,0,.151],[-.061,.014,.017,.153,cheek],
		[-.051,.012,.018,.154],[-.021,.009,.01,.143],[.02,0,0,.139]],Vector3.ZERO,10)
	_hair(head,look,hair,top,trim)
	head.mount(_head,mat)
	eyes.mount(_eyes,mat)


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
		var crown := Vector3(0,.213,-.095)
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
			head.bead(hair,Vector3(0,.083,.162),Vector3(.07,.044,.021))
			head.line(trim,Vector3(-.064,.084,.18),Vector3(.064,.084,.18),.011)
			head.bead(trim,Vector3(0,.239,0),Vector3(.015,.007,.015))
			for i in 5:
				head.bead(INK,Vector3((i-2)*.018,.084,.191),Vector3(.003,.003,.001))
		elif look == 2:
			# Casey's shoulder-length bob, parted to one side and pinned.
			var length := .185 if _style%2 else .235
			head.bead(hair,Vector3(0,-.058,-.101),Vector3(.184,length,.11))
			for s in [-1,1]:
				head.shape(hair,[[-length,0,0,-.016],[-length+.029,.034,.057,-.026],
					[-.087,.035,.084],[.056,.034,.071,.009],[.123,0,0]],
					Vector3(.144*s,-.01,.021),12)
				head.line(shade,Vector3(.141*s,.082,.089),Vector3(.15*s,-.133,.091),.009,.002)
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


func _shirt(look: int, skin: Color, top: Color, trim: Color, denim: Color, mat: Material, width: float):
	var part := Part.new()
	part.bead(denim, Vector3(0, .01, 0), Vector3(.178, .087, .114))
	part.shape(skin.darkened(.12),[[.45,.074,.064],[.54,.059,.056],[.63,.06,.061,.014,skin.darkened(.28)]])
	part.shape(top, [
		[-.024,0,0],[-.018,.203,.135],[.021,.198,.135],[.045,.205,.14],
		[.071,.19,.127,0,top.darkened(.1)],[.138,.18,.115],[.209,.179,.112],
		[.33,.198,.127],[.398,.208,.12],[.452,.211,.109],[.484,.174,.095],[.51,.077,.076]
	], Vector3.ZERO, 16)
	part.shape(trim, [[.484,.098,.093],[.517,.079,.076],[.517,0,0]],Vector3.ZERO,16)
	if look in [0,3,6]:
		var rib := top.darkened(.2)
		part.shape(rib,[[-.021,.206,.138],[.017,.205,.139],[.029,.199,.135]],Vector3.ZERO,16)
		var zipper := [Vector3(0,-.018,.14),Vector3(0,.044,.143),Vector3(0,.148,.117),
			Vector3(0,.218,.116),Vector3(0,.337,.13),Vector3(0,.454,.113)]
		for j in zipper.size()-1:
			part.line(INK,zipper[j],zipper[j+1],.005)
		if look == 6:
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
		else:
			# The hood folds back at the neck, framing an inset T-shirt.
			part.bead(rib,Vector3(0,.44,-.091),Vector3(.166,.122,.112))
			part.bead(CREAM,Vector3(0,.477,.097),Vector3(.064,.039,.016))
			part.line(trim,Vector3(0,.441,.125),Vector3(0,.408,.135),.007)
			for side in [-1,1]:
				var seam := Vector3(side*.121,.508,.029)
				var eyelet := Vector3(side*.059,.469,.111)
				part.line(rib,Vector3(.08*side,.54,-.082),seam,.055,.048)
				part.line(top,seam,eyelet,.047,.036)
				part.line(top,eyelet,Vector3(0,.443,.108),.036,.011)
				part.bead(INK,eyelet+Vector3.BACK*.035,Vector3(.011,.011,.004))
				var tip := Vector3(side*.048,.326+side*.016,.129)
				part.line(trim,eyelet+Vector3.BACK*.038,tip,.004)
				part.line(INK,tip,tip-Vector3.UP*.015,.005)
			if look==0:
				for r in 3:
					for c in 4:
						var pos := Vector3(.066+.018*c,.365-.018*r,.123-.005*c)
						part.line(CREAM if (r+c)%2==0 else INK,pos,pos-Vector3.UP*.018,.01)
		for side in [-1,1]:
			part.line(rib,Vector3(.126*side,.059,.112),Vector3(.08*side,.161,.109),.009)
			part.line(trim if look==6 else top,Vector3(.12*side,.06,.117),Vector3(.074*side,.16,.115),.004)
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
				part.shape(top.darkened(.2),[[.478,.12,.1],[.507,.092,.085],[.53,.074,.076]],Vector3.ZERO,16)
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


func _limbs(index: int, look: int, skin: Color, top: Color, trim: Color, denim: Color, mat: Material):
	var side := -1 if index==0 else 1
	var arm := _arms[index]
	var elbow := _forearms[index]
	var thigh := _thighs[index]
	var shin := _shins[index]
	var foot := _feet[index]
	var shirt := Part.new()
	var long_sleeve := look in [0, 3, 6]
	var sleeve_color := CREAM if look == 6 else top
	shirt.shape(sleeve_color, [
		[-.264,0,0],[-.253,.065,.067],[-.231,.068,.068],[-.179,.071,.076],
		[-.083,.076,.085],[-.012,.078,.09],[.028,.069,.081],[.058,.044,.06],[.066,0,0]
	],Vector3.ZERO,12)
	if not long_sleeve:
		shirt.shape(trim,[[-.253,.067,.069],[-.229,.071,.073]])
	if look==0:
		for y in [-.166,-.134]:
			shirt.shape(trim,[[y,.076,.082],[y+.013,.077,.084]])
	shirt.mount(arm,mat)
	var sleeve := Part.new()
	var fabric := sleeve_color if long_sleeve else (CREAM if look==5 else skin)
	sleeve.shape(fabric,[[-.244,0,0],[-.24,.039,.038],[-.179,.045,.045],
		[-.115,.056,.057],[-.04,.063,.066],[.009,.066,.066],[.046,.052,.053],[.06,0,0]])
	if long_sleeve:
		sleeve.shape(fabric,[[-.195,.048,.047],[-.177,.057,.056],[-.149,.05,.053,0,fabric.darkened(.16)],
			[-.128,.063,.063],[-.11,.057,.057]])
		sleeve.shape(top.darkened(.2),[[-.239,.043,.044],[-.19,.052,.053]])
		if look==6:
			for y in [-.232,-.209]:
				var radius: float = .046+(y+.232)*.18
				sleeve.shape(trim,[[y,radius,radius],[y+.01,radius+.002,radius+.002]])
	elif side==-1:
		sleeve.shape(INK,[[-.231,.043,.045],[-.199,.05,.051]])
	sleeve.mount(elbow, mat)
	var grip := _grips[index]
	var fingers := Part.new()
	fingers.bead(skin, Vector3.ZERO, Vector3(.033, .053, .031))
	for i in 4:
		var start := Vector3(.009*side, .027-i*.018, .023)
		var length: float = [.026,.032,.028,.02][i]
		var tip := Vector3(-length*side,.024-i*.018,.042)
		var tone := skin.darkened(i*.025)
		fingers.line(tone,start,tip,.011,.008)
		fingers.bead(tone,tip,Vector3(.009,.008,.008))
		fingers.bead(tone.lightened(.2),tip+Vector3(.002*side,0,.007),Vector3(.006,.005,.0015))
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
	shoe.shape(top.darkened(.26),[[-.088,.08,.147,.05],[-.082,.081,.15,.05]],Vector3.ZERO,12)
	shoe.shape(CREAM, [[-.095, 0, 0, .05], [-.094, .078, .146, .05], [-.069, .081, .149, .05]], Vector3.ZERO, 12)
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


# A separate pad stays in the supporting hand when the console is scanned.
# Derive the wrist from the remaining basket, including on a cold resume.
func support_pad(separate: bool):
	var side := 0 if separate else 1
	if side!=_support:
		_support = side
		hand.reparent(_grips[side],false)


func pose(delta: float, moving: bool, carrying: bool, browsing := false, contact := false,
		playing := false, restored := false, distance := 0.0, departure := 0.0):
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
	var half := .145 if two_hands else .0725
	var pad := hand.get_child(-1) as Node3D if hand.get_child_count()>1 else null
	var grip_x := half/_height+.017
	hand.position = Vector3(-grip_x if _support else grip_x,.032,.031-depth/_height)
	# Lift the hips over a planted foot, lower them as the other heel lands.
	var swing := -cos(_phase)*_stride
	var breath := sin(_time*1.85)*motion
	var idle := (1.0-_stride)*(1.0-_playing)
	_hips.position.y = _height*(HIP_HEIGHT-.044*_stride*pow(cos(_phase),2))
	_body.rotation.y = swing*.106 + idle*.095*motion
	_body.rotation.z = -.033*sin(_phase)*_stride*motion+.013*breath*idle
	_body.rotation.x = .045*_stride+.011*breath
	_head.rotation = Vector3(.012*breath,.072*sin(_time*1.2)*motion-_body.rotation.y,0)
	_head.rotation.x += (.41+.075*sin(_time*3.5)*motion)*_browse
	_head.rotation.y += .29*cos(_time*2.8)*_browse*motion
	_head.rotation.x += .18*_playing
	var habit: float = [.06,-.11,-.05,0,0,0,.045][_look]
	_head.rotation.z = habit*_contact + .027*sin(_time*2.1)*_browse*motion
	_body.rotation.x += .095*_browse + (.12 if _look==6 else .043)*_contact
	_head.rotation.x -= .04*_contact
	if _contact > 0.0 and get_viewport().get_camera_3d():
		var aim := _body.to_local(get_viewport().get_camera_3d().global_position) - _head.position
		_head.rotation.y = lerp_angle(_head.rotation.y, clampf(atan2(aim.x,aim.z),-.62,.62), _contact)
		_head.rotation.x -= clampf(atan2(aim.y,aim.length()),-.32,.35)*_contact
	# Glance down as the parcel comes forward, then meet the owner's eyes.
	var offer := sin(PI*_contact)*_reach*motion if contact else 0.0
	_head.rotation.x += .23*offer
	# A nod as a paid copy changes hands, a glance away when leaving empty.
	_head.rotation.x += .18*maxf(0,departure)*motion
	_head.rotation.y += .3*minf(0,departure)*motion
	_eyes.scale.y = clampf(absf(fmod(_time, 3.87)-2.1)*15, .09, 1)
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
			if i==1 and _browse>0:
				target = target.lerp(Vector3(.087,.302,.483),_browse)
			_grasp[i] = target
		# Release the wrist from its own last target, never the other arm’s.
		if reach>0:
			_reach_for(i,_grasp[i],reach)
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
			var tap := .85+.11*sin(_time*13+i*2)*motion
			wrist = wrist.slerp(upright*Basis(Vector3.RIGHT,tap),_playing)
		_grips[i].basis = wrist
		_step(i,sign_x)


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
