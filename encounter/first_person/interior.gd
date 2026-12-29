extends "res://first_person/fixtures.gd"

const BAY_ART = preload("res://first_person/bay.svg")
const BLUE = Color("1959bb")
const TEAL = Color("057573")
const TRIM = Color("c5c3bc")
const WOOD = Color("dc9f60")
const SHELF = Color("424960")
const FRONT = 4.8
const TILL = Vector3(-2.52,0,1.1)
const TABLE = Vector3(1.53,0,1.16)
const RACK = Vector3(0,0,-1.65)
const DEMO = Vector3(4.04,0,0)
const LINK = Vector3(4.04,0,-3.45)
var posters: bool
var signs: bool
var remodeled: bool
var screen: Label3D
var sign: Label3D
var badge: Label3D


func build(upgrades: Array):
	posters = "posters" in upgrades
	signs = "signs" in upgrades
	remodeled = "remodel" in upgrades
	var deep = "expand" in upgrades
	var back = -6.8 if deep else -3.6
	shell(back)
	at(Vector3(0,0,back))
	rear_wall()
	at(Vector3(-4.5,0,0),PI/2)
	side_wall(back,true)
	at(Vector3(4.5,0,0),-PI/2)
	side_wall(back,false,"demo" in upgrades)
	mall("demo" in upgrades)
	counter()
	receiving()
	rack(0,"NEW ARRIVALS",RED)
	if "rack" in upgrades:
		rack(1,"USED GAMES",TEAL)
	if deep:
		rack(2,"BACK CATALOG",BLUE)
		rack(3,"STAFF PICKS",RED)
	if "demo" in upgrades:
		kiosk(DEMO)
	if "link" in upgrades:
		kiosk(LINK)
		# The crossover cable is supplied with the second booth.
		at()
		for end in [DEMO, LINK]:
			box(end + Vector3(.37,.14,0),Vector3(.18,.022,.022),YELLOW)
		box(Vector3(4.435,.14,LINK.z*.5),Vector3(.023,.022,-LINK.z),YELLOW)
	finish()


# Centres are shared by inventory rendering, occlusion, touch targets and routes.
# Both rows face +Z. The bottom ledge projects past the upper one for visibility.
const PITCH := .17
const BAYS := [RACK, Vector3(2.7,0,-1.65), Vector3(-1.55,0,-4.9), Vector3(1.55,0,-4.9)]
const BAY_SIZE := Vector3(.76,1.59,.52)
const RAIL := .081


static func rack_bounds(index: int) -> AABB:
	return AABB(BAYS[index] - Vector3(BAY_SIZE.x*.5,0,.213), BAY_SIZE)


static func slot_position(slot: int, width := 1) -> Vector3:
	var column := slot % 4 - 1.5 + (width-1)*.5
	var upper := slot % 8 < 4
	return BAYS[slot/8] + Vector3(column*PITCH, 1.248 if upper else .945, .141 if upper else .212)


static func slot_bounds(slot: int, width := 1) -> AABB:
	var size := Vector3(PITCH*width-.004, .215, .14)
	return AABB(slot_position(slot,width) - size*.5, size)


static func browsing_point(index: int) -> Vector3:
	var point := rack_bounds(index).get_center()
	return Vector3(point.x,0,rack_bounds(index).end.z+.51)


func shell(back: float):
	at()
	box(Vector3(0,-.06,0),Vector3(16,.1,24),TRIM)
	var vinyl := SurfaceTool.new()
	vinyl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var polish := ShaderMaterial.new()
	polish.shader = preload("res://first_person/vinyl.gdshader")
	polish.set_shader_parameter("tiles", SURFACES)
	polish.set_shader_parameter("refinished", remodeled)
	vinyl.set_material(polish)
	batches[polish] = vinyl
	for x in [-3,0,3]:
		for z in [-5.7,-2.7,.3,3.3]:
			face(vinyl,Vector3(x,0,z),Vector3(3,0,0),Vector3(0,0,-3),Color("ffedd4"),Rect2(.003,.003,.494,.494))
	box(Vector3(0,3.54,0),Vector3(9.3,.12,14),Color("777985"))
	for i in range(-4,5):
		for j in range(int(back)-1,5):
			var lamp = i%3==0 and (j+1)%3==0
			box(Vector3(i,3.48,j+.5),Vector3(.984,.035,.984),Color("ebe9dd") if not lamp else METAL)
			if lamp:
				box(Vector3(i,3.435,j+.5),Vector3(.89,.035,.58),INK)
				for n in [-1,0,1]:
					face(surface(null),Vector3(i,3.414,j+.5+n*.175),Vector3(.85,0,0),Vector3(0,0,.158),Color.WHITE)
				var light = MeshInstance3D.new()
				light.mesh = BoxMesh.new()
				light.mesh.size = Vector3(.855,.01,.51)
				var mat = StandardMaterial3D.new()
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color = Color("fffef0")
				light.material_override = mat
				light.position = Vector3(i,3.408,j+.5)
				parent.add_child(light)
	for x in [-4.54,4.54]:
		box(Vector3(x,1.75,(back+FRONT)/2),Vector3(.08,3.5,FRONT-back),TRIM)
	box(Vector3(0,1.75,back-.05),Vector3(9,3.5,.1),WHITE)
	if remodeled:
		for x in [-4.1,4.1]:
			box(Vector3(x,.001,(back+FRONT)/2),Vector3(.06,.004,FRONT-back),TEAL)


func stripe(width: float, x: float):
	box(Vector3(x,2.73,.018),Vector3(width,.91,.035),INK)
	for h in [2.32,3.13]:
		box(Vector3(x,h,.04),Vector3(width,.053,.02),TEAL if remodeled else RED)
		box(Vector3(x,h-.055,.04),Vector3(width,.027,.02),YELLOW)
	box(Vector3(x,.13,.05),Vector3(width,.26,.1),INK)
	for i in 23:
		box(Vector3(x,.32+i*.085,.012),Vector3(width,.009,.02),Color("898581"))


func poster(x: float, idx: int, y := 1.48, w := .9):
	box(Vector3(x,y,.07),Vector3(w+.056,w*1.5+.056,.05),INK)
	print_face(Vector3(x,y,.097),Vector2(w,w*1.5),COVERS,cover(idx))


# A vacated mall unit still has skirting, sockets and joints in the panels.
func bare_wall(width: float, x: float):
	box(Vector3(x,.075,.021),Vector3(width,.15,.042),Color("5d6063"))
	box(Vector3(x,.152,.024),Vector3(width,.01,.049),METAL)
	box(Vector3(x,3.395,.017),Vector3(width,.06,.035),TRIM)
	for i in range(1,ceili(width/1.5)):
		box(Vector3(x-width*.5+i*1.5,1.76,.002),Vector3(.008,3.21,.005),Color("b7b5ac"))
	for offset in [-.31,.31]:
		var outlet := Vector3(x+width*offset,.37,.01)
		box(outlet,Vector3(.082,.134,.019),WHITE)
		for y in [-.027,.027]:
			for dx in [-.011,.011]:
				box(outlet+Vector3(dx,y,.01),Vector3(.004,.013,.003),INK)


func rear_wall():
	if remodeled:
		stripe(9,0)
	else:
		bare_wall(9,0)
	if posters:
		for i in 3:
			poster((i-1)*2.52,i,1.49,1.24)
	if signs:
		box(Vector3(0,2.99,.084),Vector3(9,.89,.152),INK)
		print_face(Vector3(0,2.99,.163),Vector2(9,.886),WALL,Rect2(0,0,1,.254))
		for y in [2.54,3.44]:
			box(Vector3(0,y,.133),Vector3(9,.024,.128),METAL)


func side_wall(back: float, left: bool, booth := false):
	var middle := (FRONT+back)*(-.5 if left else .5)
	if remodeled:
		stripe(FRONT-back,middle)
	else:
		bare_wall(FRONT-back,middle)
	if posters:
		for i in [-1,1]:
			poster(i*2.21,(4 if i==1 else 3) if left else (5 if i==1 else 0),1.41,1.04)
		if back < -4:
			poster(5 if left else -5,3 if left else 4,1.41,1.04)
	if signs:
		if booth: return
		print_face(Vector3(0,1.36,.06),Vector2(1.36,1.36),SURFACES,AD)
		box(Vector3(0,2.73,.026),Vector3(6,.58,.046),INK)
		sign_text(Vector3(0,2.73,.055),"BUY   •   SELL   •   TRADE" if left else "YOUR  LOCAL  GAME  STORE",.31,WHITE,true)


func mall(booth: bool):
	at(Vector3(0,0,FRONT),PI)
	box(Vector3(0,3.08,0),Vector3(9,.82,.14),INK if signs else SHELF)
	sign = sign_text(Vector3(0,3.06,.08),"REPLAY JUNCTION",.32,YELLOW,true)
	for x in [-4.4,-2.85,-1.24,1.24,2.85,4.4]:
		box(Vector3(x,1.32,0),Vector3(.078,2.7,.12),SHELF)
	for x in [-2.85,2.85]:
		box(Vector3(x,.17,0),Vector3(3.19,.34,.12),INK)
		box(Vector3(x,1.08,0),Vector3(3.19,.055,.12),SHELF)
		if signs:
			box(Vector3(x,1.79,0),Vector3(1.13,.75,.146),RED)
			sign_text(Vector3(x,1.9,.08),"TRADE",.235,WHITE,true)
			sign_text(Vector3(x,1.63,.08),"YOUR GAMES",.134,YELLOW)
	box(Vector3(0,.001,.46),Vector3(2.1,.006,.92),INK)
	concourse()
	if signs:
		hanging(-2.98,-.49,"TRADE IN",YELLOW)
		if not booth:
			hanging(2.98,-.49,"GX / 128",BLUE)


func concourse():
	# The neighboring facades sit behind the columns, outside the playable shop.
	var fronts = preload("res://first_person/concourse.png")
	box(Vector3(0,1.8,-6.46),Vector3(35,4,.1),Color("ffe4b7"))
	box(Vector3(0,3.63,-3.24),Vector3(35,.33,6.4),WHITE)
	box(Vector3(0,-.025,-3.24),Vector3(35,.032,6.5),METAL)
	for n in range(-24,24):
		for j in 9:
			var tile = Color("f8dec1") if (n+j)%2 else Color("faeee0")
			if j in [2,7]:
				tile = Color("4c9994") if n%2 else Color("27616c")
			face(surface(null),local*Vector3((n+.5)*.72,-.003,(-j-.5)*.72),
					-local.basis.x*.712,local.basis.z*.712,tile)
	for i in range(-3,4):
		var x = i*4.9
		var cell = [1,2,0,3][posmod(i,4)]
		# A projecting fascia and a recessed storefront for each shop.
		var u = (cell%2)*.5+.002
		var v = floorf(cell/2.0)*.5+.003
		print_face(Vector3(x,1.23,-6.28),Vector2(4.65,2.46),fronts,Rect2(u,v+.13,.496,.364))
		box(Vector3(x,2.91,-6.13),Vector3(4.68,.9,.36),INK)
		print_face(Vector3(x,2.91,-5.94),Vector2(4.66,.88),fronts,Rect2(u,v,.496,.13))
		var pillar = Vector3(x+2.45,0,-4.58)
		box(pillar+Vector3.UP*1.73,Vector3(.4,3.46,.4),Color("ffefd6"))
		for h in [.15,3.31]:
			box(pillar+Vector3.UP*h,Vector3(.56,.3,.56),TEAL)
			box(pillar+Vector3.UP*(.32 if h<1 else 3.14),Vector3(.55,.04,.55),Color("f0ba56"))
		for dx in [-1.6,0,1.6]:
			box(Vector3(x+dx,3.45,-2.55),Vector3(1.45,.04,.38),Color("ffefd8"))


func hanging(x: float, z: float, title: String, col: Color):
	at(Vector3(x,0,z))
	for dx in [-.52,.52]:
		box(Vector3(dx,3.082,0),Vector3(.008,.79,.008),INK)
	box(Vector3(0,2.51,0),Vector3(1.58,.465,.035),col)
	sign_text(Vector3(0,2.51,.023),title,.225,INK if col==YELLOW else WHITE,true)
	at(Vector3(x,0,z),PI)
	sign_text(Vector3(0,2.51,.023),title,.225,INK if col==YELLOW else WHITE,true)


func rack(index: int, title: String, col: Color):
	var origin: Vector3 = BAYS[index]
	at(origin)
	var width := BAY_SIZE.x
	shadow(parent,origin,Vector2(1.64,1.12),.47)
	shadow(parent,origin,Vector2(1.19,.78),.83)
	# Recessed plinth with a brushed, scuffed steel kick plate.
	box(Vector3(0,.055,.014),Vector3(width-.054,.11,.44),INK)
	box(Vector3(0,.411,.015),Vector3(width,.652,.456),SHELF)
	box(Vector3(0,.167,.247),Vector3(width-.004,.146,.012),METAL)
	print_face(Vector3(0,.167,.254),Vector2(.753,.144),BAY_ART,Rect2(.002,.803,.996,.193))
	if signs:
		box(Vector3(0,.492,.25),Vector3(.748,.484,.024),INK)
		print_face(Vector3(0,.492,.263),Vector2(.732,.47),BAY_ART,Rect2(.002,.002,.996,.64))
		sign_text(Vector3(0,.463,.265),"REPLAY",.117,WHITE,true)
		sign_text(Vector3(0,.386,.265),"J U N C T I O N",.047,YELLOW,true)
	for y in [.243,.735]:
		box(Vector3(0,y,.249),Vector3(width,.012,.042),METAL)
		box(Vector3(0,y+.005,.272),Vector3(width,.002,.005),WHITE)
	# Slotted steel upright and dark slatboard behind the actual inventory.
	box(Vector3(0,1.083,-.08),Vector3(.74,.74,.192),INK)
	for i in 15:
		var y := .753+i*.044
		box(Vector3(0,y,.018),Vector3(.713,.039,.016),Color("384455"))
		box(Vector3(0,y+.017,.027),Vector3(.71,.003,.005),Color("62758a"))
	for side in [-1,1]:
		var x: float = side*.36
		box(Vector3(x,1.083,-.042),Vector3(.04,.74,.286),METAL)
		box(Vector3(x,1.083,.082),Vector3(.036,.74,.041),SHELF)
		for n in 19:
			box(Vector3(x,.754+n*.035,.104),Vector3(.012,.017,.004),INK)
	# A laminated promo strip under a white fluorescent diffuser.
	box(Vector3(0,1.402,.014),Vector3(width,.046,.354),SHELF)
	box(Vector3(0,1.38,.135),Vector3(.68,.01,.064),WHITE)
	box(Vector3(0,1.502,0),Vector3(width,.176,.344),INK)
	box(Vector3(0,1.501,.17),Vector3(width-.016,.142,.029),col)
	print_face(Vector3(0,1.501,.186),Vector2(.74,.14),BAY_ART,Rect2(.002,.646,.996,.15),col)
	sign_text(Vector3(0,1.501,.188),title,.079,WHITE,true)
	for y in [1.414,1.585]:
		box(Vector3(0,y,.171),Vector3(width,.01,.035),METAL)
	for row in 2:
		var first := index*8+row*4
		var pos := slot_position(first)-origin
		var y := pos.y-.108
		var z := pos.z+RAIL
		box(Vector3(0,y,z*.5),Vector3(width-.013,.018,z),SHELF)
		box(Vector3(0,y+.011,z*.5),Vector3(.675,.004,z-.022),INK)
		# Continuous shelf, no centre dividers to intersect a double-width box.
		for n in 4:
			var x := (slot_position(first+n)-origin).x
			for dx in [-.056,.056]:
				box(Vector3(x+dx,y+.013,z-.083),Vector3(.005,.005,.143),METAL)
				box(Vector3(x+dx,y+.022,z-.012),Vector3(.005,.02,.005),METAL)
			box(Vector3(x,y+.032,z-.012),Vector3(.116,.005,.005),METAL)
			box(Vector3(x,y-.006,z+.007),Vector3(.153,.042,.012),INK)
			box(Vector3(x,y-.006,z+.014),Vector3(.147,.036,.005),WHITE)
			sign_text(Vector3(x-.056,y-.006,z+.017),str(row*4+n+1),.016,INK)
		for dy in [-.029,.018]:
			box(Vector3(0,y+dy,z+.006),Vector3(width,.006,.02),METAL)
		box(Vector3(0,y-.038,z+.003),Vector3(width,.01,.008),col)


func receiving():
	at(TABLE)
	shadow(parent,TABLE,Vector2(2.9,1.87))
	box(Vector3(0,.44,0),Vector3(1.46,.88,.79),SHELF)
	box(Vector3(0,.45,.4),Vector3(1.36,.75,.028),INK)
	sign_text(Vector3(0,.57,.42),"DELIVERIES",.163,WHITE,true)
	if signs:
		for i in 3:
			box(Vector3(0,.23+.055*i,.424),Vector3(1.37,.032,.008),RED if i==2 else YELLOW)
	box(Vector3(0,.916,0),Vector3(1.62,.1,.94),WOOD)
	countertop(Vector3(0,.967,0),Vector2(1.62,.94))
	for x in [-.657,.657]:
		box(Vector3(x,.45,.443),Vector3(.04,.79,.03),METAL)
	for x in [-.69,.69]:
		for y in [.16,.785]:
			box(Vector3(x,y,.453),Vector3(.01,.014,.012),SHELF)


func counter():
	at(TILL,PI/2)
	shadow(parent,TILL,Vector2(2,5.8))
	box(Vector3(0,.47,0),Vector3(3.76,.94,.79),SHELF)
	box(Vector3(0,.5,.397),Vector3(3.7,.81,.035),INK)
	for j in 10:
		box(Vector3(0,.2+.072*j,.42),Vector3(3.68,.012,.012),SHELF)
	if signs:
		box(Vector3(0,.51,.46),Vector3(2.05,.60,.035),YELLOW)
		sign_text(Vector3(0,.619,.48),"CASH FOR",.23,INK,true)
		sign_text(Vector3(0,.38,.48),"YOUR GAMES",.215,INK,true)
		for x in [-1.447,1.447]:
			print_face(Vector3(x,.53,.436),Vector2(.706,.71),SURFACES,AD)
	box(Vector3(0,.97,0),Vector3(3.87,.075,1.03),WOOD)
	countertop(Vector3(0,1.009,0),Vector2(3.87,1.03))
	for x in [-1.45,.6]:
		shadow(parent,TILL+Vector3(0,1.011,x),Vector2(1,.86))
	box(Vector3(0,.91,0),Vector3(3.85,.04,1.0),RED)
	at(TILL,-PI/2)
	screen = preload("res://first_person/register.gd").new().build(self)
	badge = sign_text(Vector3(.54,1.069,.258),"OWNER",.021,WHITE)
	box(Vector3(-1.45,1.17,0),Vector3(.57,.32,.1),RED if signs else INK)
	at(TILL,PI/2)
	if signs:
		print_face(Vector3(1.45,1.17,.051),Vector2(.57,.32),SURFACES,AD)
	else:
		sign_text(Vector3(1.45,1.17,.051),"TRADE IN",.086,WHITE)
	at(TILL,-PI/2)
	sign_text(Vector3(-1.45,1.173,.055),"TRADE IN",.086,WHITE,true)


# A permanent souvenir on the counter, outside the scan and tray areas.
func trophy(cups: int):
	at(TILL+Vector3(0,1.01,1.09),PI/2)
	box(Vector3(0,.045,0),Vector3(.24,.09,.17),INK)
	box(Vector3(0,.045,.087),Vector3(.2,.057,.005),YELLOW)
	sign_text(Vector3(0,.045,.091),"GX  /  1 CUP" if cups==1 else "GX  /  %d CUPS"%cups,.028,INK)
	box(Vector3(0,.11,0),Vector3(.14,.04,.11),YELLOW)
	box(Vector3(0,.18,0),Vector3(.045,.12,.045),YELLOW)
	for n in 6:
		var w := .101+n*.021
		box(Vector3(0,.237+n*.025,0),Vector3(w,.026,w*.71),YELLOW)
	for side in [-1,1]:
		box(Vector3(.12*side,.341,0),Vector3(.087,.022,.024),YELLOW)
		box(Vector3(.151*side,.30,0),Vector3(.022,.091,.024),YELLOW)
		box(Vector3(.10*side,.26,0),Vector3(.105,.022,.024),YELLOW)


func kiosk(origin: Vector3):
	at(origin,-PI/2)
	shadow(parent,origin,Vector2(1.8,1.5))
	box(Vector3(0,.54,0),Vector3(.83,1.08,.62),BLUE)
	box(Vector3(0,.92,.23),Vector3(.88,.065,.68),INK)
	box(Vector3(0,1.41,0),Vector3(.92,.68,.6),INK)
	box(Vector3(0,1.42,.301),Vector3(.8,.56,.006),Color("101c29"))
	sign_text(Vector3(0,1.42,.305),"STANDBY",.052,METAL)
	box(Vector3(0,1.88,0),Vector3(.91,.235,.64),BLUE)
	sign_text(Vector3(0,1.88,.328),"GX   /   PLAY",.132,WHITE,true)
	for x in [-.412,.412]:
		box(Vector3(x,1.416,.307),Vector3(.008,.55,.01),METAL)
	for y in [.08,.79,1.739]:
		box(Vector3(0,y,.316),Vector3(.824,.026,.012),YELLOW)
	sign_text(Vector3(0,.48,.317),"GX",.26,WHITE,true)
	box(Vector3(0,.84,.554),Vector3(.86,.1,.027),BLUE)
	sign_text(Vector3(0,.84,.57),"PLAYER ONE" if origin == DEMO else "PLAYER TWO",.055,WHITE,true)
	for x in [-.315,.315]:
		for i in 6:
			box(Vector3(x,1.028+i*.011,.31),Vector3(.155,.005,.01),SHELF)


# Only stamp these meshes into the dynamic stock batch while both units
# are checked out to the booth. The wired pad belongs to this GX set.
func install_demo(game: Dictionary, origin: Vector3):
	at(origin,-PI/2)
	print_face(Vector3(0,1.42,.308),Vector2(.8,.56),COVERS,Rect2(.006,.06,.32,.329))
	box(Vector3(0,.999,.386),Vector3(.314,.087,.141),Color("33384a"))
	box(Vector3(.053,1.012,.458),Vector3(.133,.005,.002),INK)
	box(Vector3(-.121,1.012,.458),Vector3(.012,.008,.002),Color("63f79c"))
	sign_text(Vector3(-.07,1.012,.459),"GX",.026,WHITE,true)
	var copy := unit(game)
	parent.add_child(copy)
	copy.transform = local.translated_local(Vector3(.276,1.052,.393))
	# A wired pad with grips, a D-pad and four buttons.
	box(Vector3(0,1.045,.324),Vector3(.009,.011,.155),SHELF)
	box(Vector3(0,1.077,.437),Vector3(.232,.056,.106),TRIM)
	for side in [-1,1]:
		box(Vector3(.104*side,1.07,.483),Vector3(.054,.044,.103),TRIM,Basis(Vector3.UP,side*.22))
	box(Vector3(-.072,1.111,.436),Vector3(.055,.013,.018),INK)
	box(Vector3(-.072,1.111,.436),Vector3(.018,.013,.055),INK)
	for i in 4:
		var center = Vector3(.072,1.11,.436)+Vector3.RIGHT.rotated(Vector3.UP,PI*i/2)*.025
		box(center,Vector3(.017,.012,.017),[RED,TEAL,BLUE,YELLOW][i])
