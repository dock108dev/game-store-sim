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
static var flecks: ImageTexture
var posters: bool
var signs: bool
var remodeled: bool
var screen: Label3D
var register := preload("res://first_person/register.gd").new()
var sign: Label3D
var badge: Label3D


const Plan = preload("res://first_person/floor_plan.gd")
var plan := {}
var walnut := false


func build(upgrades: Array, layout := {}, wood := false, plaque := false):
	plan = layout
	walnut = wood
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
	mall("demo" in upgrades,back)
	counter()
	receiving()
	rack(0,"NEW ARRIVALS",RED)
	if "rack" in upgrades:
		rack(1,"USED GAMES",TEAL)
	if deep:
		rack(2,"BACK CATALOG",BLUE)
		rack(3,"STAFF PICKS",RED)
	if "hooks" in upgrades: rack(4,"ADD-ONS",TEAL)
	if "cabinet" in upgrades: rack(5,"CONSOLES",BLUE)
	if "bin" in upgrades: rack(6,"$12 OR LESS",RED)
	if plaque:
		at(Vector3(-2.1,2.08,back+.18))
		box(Vector3.ZERO,Vector3(1.48,.32,.05),WOOD)
		box(Vector3(0,0,.032),Vector3(1.38,.25,.024),YELLOW)
		sign_text(Vector3(0,0,.05),"100   •   MALL ALL-STAR",.091,INK,true)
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
const BAYS := Plan.BAYS
const BAY_SIZE := Vector3(.76,1.59,.52)
const RAIL := .081


static func rack_bounds(index: int) -> AABB:
	return Plan.body(index,{})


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


func batch(material: Material) -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	batches[material] = tool
	return tool


func shell(back: float):
	at()
	box(Vector3(0,-.06,0),Vector3(16,.1,24),TRIM)
	var polish := ShaderMaterial.new()
	polish.shader = preload("res://first_person/vinyl.gdshader")
	polish.set_shader_parameter("tiles", SURFACES)
	polish.set_shader_parameter("glare", not OS.has_feature("mobile"))
	polish.set_shader_parameter("refinished", remodeled)
	polish.set_shader_parameter("rear", back)
	# One small, repeatable texture per session. No sampling gameplay RNG.
	if not flecks:
		var noise := FastNoiseLite.new()
		noise.frequency = .7
		noise.fractal_octaves = 2
		var image := noise.get_image(256,256)
		image.generate_mipmaps()
		flecks = ImageTexture.create_from_image(image)
	polish.set_shader_parameter("flecks", flecks)
	var vinyl := batch(polish)
	var tint := Color("c79364") if walnut else Color("eee6df") if remodeled else Color("f7f7ff")
	for x in [-3,0,3]:
		for z in [-5.7,-2.7,.3,3.3]:
			face(vinyl,Vector3(x,0,z),Vector3(3,0,0),Vector3(0,0,-3),tint,Rect2(.003,.003,.494,.494))
	# All illuminated panels share one surface. Keep the grid and cross
	# members in the shaded batch so they still read during a LAN night.
	var fluorescent := StandardMaterial3D.new()
	fluorescent.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fluorescent.vertex_color_use_as_albedo = true
	var strips := batch(fluorescent)
	box(Vector3(0,3.55,0),Vector3(9.3,.12,14),Color("777985"))
	for i in range(-4,5):
		for j in range(int(back)-1,5):
			var centre := Vector3(i,3.46,j+.5)
			var tile := Color("d6d6d2").darkened(posmod(i*5+j,7)*.008)
			face(surface(null),centre,Vector3.RIGHT*.984,Vector3.BACK*.984,tile)
			if i%3==0 and (j+1)%3==0:
				box(centre + Vector3.DOWN*.022,Vector3(.91,.044,.6),SHELF)
				for n in [-1,0,1]:
					face(strips,centre + Vector3(0,-.046,n*.182),Vector3.RIGHT*.856,
						Vector3.BACK*.159, Color("fffae6") if n else Color("e5f7ff"))
				for n in range(-3,4):
					face(surface(null),centre + Vector3(n*.108,-.048,0),
						Vector3.RIGHT*.007,Vector3.BACK*.53,METAL)
			elif abs(i)==2 and j==0:
				box(centre + Vector3.DOWN*.012,Vector3(.6,.027,.6),METAL)
				for n in range(-5,6):
					face(surface(null),centre+Vector3(0,-.027,n*.047),
						Vector3.RIGHT*.51,Vector3.BACK*.027,SHELF)
	if remodeled:
		for x in [-4.1,4.1]:
			box(Vector3(x,.001,(back+FRONT)/2),Vector3(.06,.004,FRONT-back),TEAL)


# Bake the cove and corner shadows into the wall vertices. All walls,
# skirting and metalwork use the same draw call as the starter fixture.
func plaster(width: float, x: float):
	var tool := surface(null)
	var paint := Color("dadbd3") if remodeled else Color("cec9bb")
	var half := width*.5
	var seams := [-half,-half+.12,-half+.85,half-.85,half-.12,half]
	var heights := [0.0,.16,.34,1.08,2.62,3.18,3.5]
	var side_light := [.61,.79,1.0,1.0,.79,.61]
	var cove_light := [.58,.65,.85,1.0,.96,.82,.60]
	tool.set_normal(local.basis.z)
	for i in range(seams.size()-1):
		for j in range(heights.size()-1):
			for corner in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.ONE,Vector2i.DOWN,Vector2i.ZERO]:
				var u: int = i+corner.x
				var v: int = j+1-corner.y
				var light: float = side_light[u] * cove_light[v]
				tool.set_uv(Vector2(corner))
				tool.set_color(paint.darkened(1.0-light))
				tool.add_vertex(local * Vector3(x+seams[u],heights[v],0))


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
	box(Vector3(x,.021,.032),Vector3(width,.04,.069),SHELF)
	box(Vector3(x,.152,.024),Vector3(width,.01,.049),METAL)
	box(Vector3(x,3.395,.017),Vector3(width,.06,.035),TRIM)
	for i in range(1,ceili(width/1.5)):
		box(Vector3(x-width*.5+i*1.5,1.76,.002),Vector3(.006,3.21,.005),Color("96948a"))
	for offset in [-.31,.31]:
		var outlet := Vector3(x+width*offset,.37,.01)
		box(outlet,Vector3(.09,.144,.01),Color("827f74"))
		box(outlet,Vector3(.082,.134,.019),WHITE)
		for y in [-.027,.027]:
			for dx in [-.011,.011]:
				box(outlet+Vector3(dx,y,.01),Vector3(.004,.013,.003),INK)


func rear_wall():
	plaster(9,0)
	if remodeled:
		stripe(9,0)
	else:
		bare_wall(9,0)
	# Permanent fittings of the rented unit. Purchased decor stays optional.
	if not signs:
		box(Vector3(0,2.594,.028),Vector3(9,.133,.055),Color("23566b"))
		box(Vector3(0,2.50,.026),Vector3(9,.022,.05),Color("d88030"))
		box(Vector3(0,2.67,.034),Vector3(9,.016,.061),METAL)
	# Fire-rated service door, outside the poster and fixture footprints.
	var door := Vector3(3.80,1.112,.04)
	box(door,Vector3(1.12,2.224,.076),INK)
	box(door+Vector3.BACK*.048,Vector3(1.03,2.17,.038),Color("496075"))
	box(door+Vector3(0,-.899,.071),Vector3(.972,.319,.01),METAL)
	box(door+Vector3(0,.497,.071),Vector3(.594,.18,.012),INK)
	sign_text(door+Vector3(0,.497,.079),"STAFF ONLY",.082,WHITE)
	box(door+Vector3(.408,-.076,.076),Vector3(.087,.278,.033),METAL)
	box(door+Vector3(.343,-.053,.128),Vector3(.165,.033,.067),TRIM)
	for y in [.27,1.13,1.97]:
		box(Vector3(3.278,y,.102),Vector3(.034,.138,.042),METAL)
	if not signs and not remodeled:
		# The return grille sits above the top of a purchased poster.
		var grille := Vector3(-2.24,2.96,.03)
		box(grille,Vector3(.91,.32,.038),TRIM)
		box(grille+Vector3.BACK*.023,Vector3(.84,.26,.009),SHELF)
		for n in range(-4,5):
			face(surface(null),local*(grille+Vector3(0,n*.028,.031)),
				local.basis.x*.84,Vector3.UP*.018,METAL)
	if not posters:
		# Square quartz clock and cork bulletin board in the starter lease.
		var clock := Vector3(-1.62,1.984,.049)
		box(clock,Vector3(.48,.48,.092),INK)
		box(clock+Vector3.BACK*.046,Vector3(.424,.424,.011),WHITE)
		for i in 12:
			var turn := Basis(Vector3.BACK,i*PI/6)
			box(clock+turn*Vector3(0,.173,.055),Vector3(.015,.051,.005),INK,turn)
		box(clock+Vector3(-.042,.039,.066),Vector3(.022,.145,.009),INK,Basis(Vector3.BACK,.84))
		box(clock+Vector3(.077,.033,.077),Vector3(.014,.181,.008),RED,Basis(Vector3.BACK,-1.17))
		box(clock+Vector3.BACK*.084,Vector3(.028,.028,.018),INK)
		var notice := Vector3(1.852,1.441,.046)
		box(notice,Vector3(1.38,.945,.083),Color("654932"))
		box(notice+Vector3.BACK*.039,Vector3(1.293,.854,.018),Color("bb8049"))
		for i in 5:
			var pin := notice+Vector3(-.428+(i%3)*.417,.181-floorf(i/3.0)*.392,.056)
			var skew := Basis(Vector3.BACK,.12*sin(i*2.02))
			box(pin,Vector3(.285,.333,.004),[WHITE,YELLOW,TRIM,Color("79c5da"),WHITE][i],skew)
			box(pin+skew*Vector3(0,.139,.008),Vector3(.019,.019,.015),RED)
			for j in 5:
				box(pin+skew*Vector3(0,.077-j*.033,.003),Vector3(.195,.015 if j==0 else .005,.002),SHELF,skew)
		sign_text(notice+Vector3(.412,-.112,.06),"JAN",.083,WHITE,true)
		sign_text(notice+Vector3(.412,-.238,.06),"2003",.088,WHITE)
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
	plaster(FRONT-back,middle)
	if remodeled:
		stripe(FRONT-back,middle)
	else:
		bare_wall(FRONT-back,middle)
	if not signs:
		box(Vector3(middle,2.594,.028),Vector3(FRONT-back,.133,.055),Color("23566b"))
		box(Vector3(middle,2.50,.026),Vector3(FRONT-back,.022,.05),Color("d88030"))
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


func mall(booth: bool, back: float):
	at(Vector3(0,0,FRONT),PI)
	box(Vector3(0,3.08,0),Vector3(9,.82,.14),INK if signs else SHELF)
	if signs:
		sign = sign_text(Vector3(0,3.06,.08),"REPLAY JUNCTION",.32,YELLOW,true)
	else:
		# Keep the owner's name visible on a temporary taped banner.
		box(Vector3(0,3.06,.078),Vector3(3.3,.39,.01),WHITE)
		sign = sign_text(Vector3(0,3.06,.086),"REPLAY JUNCTION",.176,INK,true)
		for side in [-1,1]:
			for edge in [-1,1]:
				box(Vector3(1.58*side,3.06+.16*edge,.085),Vector3(.24,.06,.007),
					Color("c6ad7a"),Basis(Vector3.BACK,side*edge*.61))
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://first_person/glazing.gdshader")
	glass.set_shader_parameter("rear", back)
	var panes := batch(glass)
	for x in [-3.625,-2.045,2.045,3.625]:
		face(panes,local*Vector3(x,1.5,0),local.basis.x*1.56,Vector3.UP*2.34,Color.WHITE)
	for x in [-4.4,-2.85,-1.24,1.24,2.85,4.4]:
		box(Vector3(x,1.32,0),Vector3(.078,2.7,.12),SHELF)
		box(Vector3(x,1.32,.061),Vector3(.063,2.7,.015),METAL)
		box(Vector3(x-.016,1.32,.07),Vector3(.003,2.7,.003),WHITE)
	for x in [-2.85,2.85]:
		box(Vector3(x,.17,0),Vector3(3.19,.34,.12),INK)
		box(Vector3(x,1.08,0),Vector3(3.19,.055,.12),SHELF)
		box(Vector3(x,1.103,.062),Vector3(3.19,.009,.006),METAL)
		box(Vector3(x,.334,.064),Vector3(3.19,.034,.018),METAL)
		if signs:
			box(Vector3(x,1.79,0),Vector3(1.13,.75,.146),RED)
			sign_text(Vector3(x,1.9,.08),"TRADE",.235,WHITE,true)
			sign_text(Vector3(x,1.63,.08),"YOUR GAMES",.134,YELLOW)
	box(Vector3(0,.001,.46),Vector3(2.1,.006,.92),INK)
	for i in range(1,21):
		face(surface(null),local*Vector3(0,.005,i*.043),local.basis.x*2.03,-local.basis.z*.031,SHELF)
	box(Vector3(0,.003,0),Vector3(2.44,.012,.065),METAL)
	concourse()
	if signs:
		hanging(-2.54,2.49,"TRADE IN",YELLOW)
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
	var frame := Plan.transform(index,plan)
	at(frame*origin, frame.basis.get_euler().y)
	if walnut: col = Color("984836")
	var width := BAY_SIZE.x
	shadow(parent,frame*origin,Vector2(2.08,1.46),.57)
	shadow(parent,frame*origin,Vector2(1.34,1.03),.93)
	if index == 4:
		for row in 2:
			for col_index in 3:
				var peg := slot_position(32+row*4+col_index)-origin
				box(peg+Vector3(0,.095,-.032),Vector3(.012,.012,peg.z+.056),METAL)
				box(peg+Vector3(0,.104,.041),Vector3(.014,.03,.014),YELLOW)
	if index == 5:
		for side in [-1,1]:
			box(Vector3(side*.37,1.06,.24),Vector3(.018,.65,.15),METAL)
		box(Vector3(0,1.052,.279),Vector3(.014,.63,.014),METAL)
	if index == 6:
		for height in [.9,1.2]:
			box(Vector3(0,height,.274),Vector3(.74,.032,.019),RED)
	# Adjustable levelling feet under a recessed, scuffed steel kick plate.
	for side in [-1,1]:
		for end in [-1,1]:
			var foot := Vector3(.303*side,.012,.014+.178*end)
			box(foot,Vector3(.074,.024,.074),INK)
			box(foot+Vector3.UP*.027,Vector3(.037,.033,.037),METAL)
	box(Vector3(0,.075,.014),Vector3(width-.054,.06,.44),INK)
	box(Vector3(0,.411,.015),Vector3(width,.652,.456),SHELF)
	box(Vector3(0,.167,.247),Vector3(width-.004,.146,.012),METAL)
	print_face(Vector3(0,.167,.254),Vector2(.753,.144),BAY_ART,Rect2(.002,.803,.996,.193))
	if signs:
		box(Vector3(0,.492,.25),Vector3(.748,.484,.024),INK)
		print_face(Vector3(0,.492,.263),Vector2(.732,.47),BAY_ART,Rect2(.002,.002,.996,.64))
		# Repeat the racing stripe, not the wall logo, across the kick panels.
		for dx in [-.064,0,.064]:
			box(Vector3(dx,.464,.265),Vector3(.043,.089,.002),YELLOW if dx>0 else RED,Basis(Vector3.BACK,-.69))
	else:
		# Faded powder coating and a flush service door under the bottom shelf.
		box(Vector3(0,.49,.245),Vector3(.71,.44,.008),INK)
		box(Vector3(0,.49,.251),Vector3(.699,.429,.008),Color("465670"))
		box(Vector3(0,.639,.256),Vector3(.139,.038,.005),INK)
		box(Vector3(0,.656,.26),Vector3(.145,.009,.01),METAL)
		for dx in [-.328,.328]:
			for y in [.297,.68]:
				box(Vector3(dx,y,.257),Vector3(.011,.011,.005),METAL)
		for n in 5:
			box(Vector3(-.23,.343+n*.016,.257),Vector3(.135,.006,.004),INK)
	for y in [.243,.735]:
		box(Vector3(0,y,.249),Vector3(width,.012,.042),METAL)
		box(Vector3(0,y+.005,.272),Vector3(width,.002,.005),WHITE)
	# Rear access panel and rolled edges are visible from the back aisle.
	box(Vector3(0,1.082,-.184),Vector3(.743,.699,.018),SHELF)
	for y in [.79,1.326]:
		box(Vector3(0,y,-.198),Vector3(.72,.026,.011),METAL)
		for x in [-.33,.33]:
			box(Vector3(x,y,-.206),Vector3(.012,.012,.006),INK)
	# Slotted steel upright and dark slatboard behind the actual inventory.
	box(Vector3(0,1.083,-.08),Vector3(.74,.74,.192),INK)
	for i in 15:
		var y := .753+i*.044
		var shade := .33 if i in [7,8,14] else .15 if i in [6,13] else .0
		box(Vector3(0,y,.018),Vector3(.713,.039,.016),Color("57677c").darkened(shade))
		box(Vector3(0,y+.017,.027),Vector3(.71,.003,.005),Color("7994a6").darkened(shade))
	for side in [-1,1]:
		var x: float = side*.36
		box(Vector3(x,1.059,-.042),Vector3(.034,.64,.286),METAL)
		box(Vector3(x,1.059,.082),Vector3(.036,.64,.041),SHELF)
		box(Vector3(x+side*.018,1.06,-.083),Vector3(.003,.607,.129),SHELF)
		for n in 18:
			face(surface(null),local*Vector3(x,.754+n*.035,.104),local.basis.x*.012,Vector3.UP*.017,INK)
	# A laminated promo strip under a white fluorescent diffuser.
	box(Vector3(0,1.397,.014),Vector3(width-.002,.036,.354),SHELF)
	box(Vector3(0,1.38,.135),Vector3(.68,.01,.064),WHITE)
	box(Vector3(0,1.502,0),Vector3(width,.176,.344),INK)
	box(Vector3(0,1.501,.17),Vector3(width-.016,.105,.029),col)
	print_face(Vector3(0,1.501,.186),Vector2(.74,.104),BAY_ART,Rect2(.002,.646,.996,.15),col)
	sign_text(Vector3(0,1.501,.188),title,.062,WHITE,true)
	for y in [1.414,1.585]:
		box(Vector3(0,y,.171),Vector3(width,.01,.035),METAL)
	# Snap-in plastic end caps hold the two edges of the printed insert.
	for side in [-1,1]:
		box(Vector3(.352*side,1.502,.186),Vector3(.041,.148,.012),SHELF)
		box(Vector3(.333*side,1.502,.19),Vector3(.005,.141,.008),METAL)
		for dy in [-.05,.05]:
			box(Vector3(.352*side,1.502+dy,.194),Vector3(.012,.012,.004),METAL)
		box(Vector3(.245*side,1.388,.194),Vector3(.148,.009,.008),WHITE)
	for row in 2:
		var first := index*8+row*4
		var pos := slot_position(first)-origin
		var y := pos.y-.108
		var z := pos.z+RAIL
		box(Vector3(0,y,z*.5),Vector3(width-.013,.018,z),SHELF)
		box(Vector3(0,y+.011,z*.5),Vector3(.675,.004,z-.022),Color("435267"))
		# Flanged brackets stay outside the 680 mm usable width.
		for side in [-1,1]:
			var x: float = .354*side
			var length := z-.08
			box(Vector3(x,y-.017,z-length*.5),Vector3(.018,.018,length),METAL)
			box(Vector3(x,y-.049,z-length*.5-.008),Vector3(.011,.012,length),
				SHELF,Basis(Vector3.RIGHT,-atan(.06/length)))
			box(Vector3(x,y-.05,.102),Vector3(.028,.088,.022),METAL)
			box(Vector3(x,y+.004,z-.063),Vector3(.026,.037,.136),SHELF)
			box(Vector3(x,y+.026,z-.063),Vector3(.026,.007,.136),METAL)
			box(Vector3(x,y-.003,z+.008),Vector3(.039,.055,.02),SHELF)
			box(Vector3(x,y-.003,z+.02),Vector3(.015,.015,.007),METAL)
		# Continuous shelf, no centre dividers to intersect a double-width box.
		for n in 4:
			if index == 4 and n==3: continue
			var x := (slot_position(first+n)-origin).x
			# Flush felt pads also support consoles spanning a pair of pockets.
			face(surface(null),local*Vector3(x,y+.014,z-.084),
				local.basis.x*.156,-local.basis.z*.136,INK)
			for dx in [-.056,.056]:
				box(Vector3(x+dx,y+.013,z-.083),Vector3(.006,.005,.143),METAL)
				box(Vector3(x+dx,y+.022,z-.012),Vector3(.006,.02,.006),METAL)
			box(Vector3(x,y+.032,z-.012),Vector3(.116,.005,.006),METAL)
		# Empty clips stay bare. Floor.sync inserts one ticket per stocked item.
		box(Vector3(0,y-.006,z+.007),Vector3(width-.005,.042,.012),INK)
		for dy in [-.029,.018]:
			box(Vector3(0,y+dy,z+.006),Vector3(width,.006,.02),METAL)
		box(Vector3(0,y-.038,z+.003),Vector3(width,.01,.008),col)


func receiving():
	at(TABLE)
	shadow(parent,TABLE,Vector2(3.6,2.48),.82)
	# Steel bench with inset rubber feet, a low shelf and file drawers.
	for side in [-1,1]:
		var x: float = .69*side
		for end in [-1,1]:
			var post := Vector3(x,.45,.37*end)
			box(post,Vector3(.083,.85,.081),SHELF)
			box(post+Vector3(x*.052,0,0),Vector3(.016,.84,.074),METAL)
			box(post-Vector3.UP*.429,Vector3(.102,.044,.101),INK)
			for y in [-.21,.341]:
				box(post+Vector3(0,y,.044*end),Vector3(.024,.024,.009),METAL)
		box(Vector3(x,.228,0),Vector3(.072,.089,.696),SHELF)
		box(Vector3(.32*side,.372,.372),Vector3(.615,.244,.043),SHELF)
		box(Vector3(.32*side,.392,.398),Vector3(.211,.054,.013),INK)
		box(Vector3(.32*side,.41,.409),Vector3(.218,.019,.019),METAL)
	box(Vector3(0,.235,0),Vector3(1.32,.072,.801),INK)
	box(Vector3(0,.236,.404),Vector3(1.32,.025,.011),METAL)
	box(Vector3(0,.541,0),Vector3(1.315,.631,.744),INK)
	box(Vector3(0,.68,.38),Vector3(1.292,.32,.026),Color("334557"))
	box(Vector3(0,.68,.396),Vector3(1.076,.249,.01),TRIM)
	box(Vector3(0,.68,.402),Vector3(1.05,.222,.007),TEAL)
	sign_text(Vector3(0,.68,.409),"DELIVERIES",.132,WHITE,true)
	if signs:
		for i in 3:
			box(Vector3(0,.267+.014*i,.399),Vector3(1.25,.01,.008),RED if i==2 else YELLOW)
	box(Vector3(0,.916,0),Vector3(1.62,.1,.94),WOOD)
	countertop(Vector3(0,.967,0),Vector2(1.62,.94))
	# A carbon-copy receiving book clear of both cartons and the largest box.
	at(TABLE+Vector3(.46,.968,.28),-.15)
	box(Vector3(0,.007,0),Vector3(.252,.014,.295),INK)
	box(Vector3(0,.016,0),Vector3(.234,.008,.285),Color("80bdcd"))
	box(Vector3(0,.021,0),Vector3(.224,.002,.282),WHITE)
	box(Vector3(0,.023,-.096),Vector3(.191,.002,.033),TEAL)
	for i in 6:
		face(surface(null),local*Vector3(0,.024,-.043+i*.026),
			local.basis.x*.191,-local.basis.z*.003,Color("7a93a9"))
	box(Vector3(-.139,.006,0),Vector3(.013,.012,.157),BLUE,Basis(Vector3.UP,.09))
	box(Vector3(-.144,.007,-.057),Vector3(.016,.014,.05),INK,Basis(Vector3.UP,.09))


func counter():
	at(TILL,PI/2)
	shadow(parent,TILL,Vector2(2.64,7.5),.79)
	box(Vector3(0,.47,0),Vector3(3.76,.94,.79),SHELF)
	box(Vector3(0,.5,.397),Vector3(3.7,.81,.035),INK)
	for j in 10:
		box(Vector3(0,.2+.072*j,.42),Vector3(3.68,.012,.012),SHELF)
	for side in [-1,1]:
		box(Vector3(side*1.84,.495,.419),Vector3(.047,.809,.024),METAL)
	box(Vector3(0,.118,.421),Vector3(3.68,.055,.023),SHELF)
	box(Vector3(0,.15,.43),Vector3(3.69,.006,.009),METAL)
	if signs:
		box(Vector3(0,.51,.46),Vector3(2.05,.60,.035),YELLOW)
		sign_text(Vector3(0,.619,.48),"CASH FOR",.23,INK,true)
		sign_text(Vector3(0,.38,.48),"YOUR GAMES",.215,INK,true)
	else:
		# Mark the seller's end, leaving the actual handover clear.
		box(Vector3(-.9,.69,.46),Vector3(.84,.25,.035),TEAL)
		sign_text(Vector3(-.9,.69,.48),"TRADE IN",.115,WHITE,true)
	box(Vector3(0,.97,0),Vector3(3.87,.075,1.03),WOOD)
	countertop(Vector3(0,1.009,0),Vector2(3.87,1.03))
	for x in [-1.45,.6]:
		shadow(parent,TILL+Vector3(0,1.011,x),Vector2(1,.86))
	box(Vector3(0,.91,0),Vector3(3.85,.04,1.0),RED)
	# Lane pole with a two-sided screen-printed checkout marker.
	box(Vector3(-.465,1.503,.33),Vector3(.034,.99,.034),METAL)
	box(Vector3(-.465,1.926,.33),Vector3(.061,.254,.569),INK)
	for side in [-1,1]:
		at(TILL+Vector3(.33,1.926,.465),0 if side == 1 else PI)
		box(Vector3(0,0,.033),Vector3(.54,.217,.009),TEAL)
		sign_text(Vector3(0,.001,.04),"CHECKOUT",.084,WHITE,true)
	at(TILL,-PI/2)
	screen = register.build(self)
	# Anti-static inspection mat with moulded parts wells and a wrist rest.
	box(Vector3(1.42,1.014,.034),Vector3(.792,.008,.75),INK)
	box(Vector3(1.42,1.018,.034),Vector3(.77,.007,.73),Color("27656a"))
	for side in [-1,1]:
		var x: float = 1.42+.322*side
		for i in 3:
			var well := Vector3(x,1.022,-.18+i*.173)
			box(well,Vector3(.085,.004,.15),Color("6ea4a0"))
			box(well+Vector3.UP*.002,Vector3(.075,.004,.14),Color("184449"))
	box(Vector3(1.42,1.026,.322),Vector3(.74,.021,.081),INK)
	for i in 4:
		box(Vector3(1.42,1.037,.294+i*.017),Vector3(.692,.002,.006),SHELF)
	for side in [-1,1]:
		box(Vector3(1.42+.129*side,1.022,-.025),Vector3(.007,.002,.325),Color("9fbfba"))
		box(Vector3(1.42,1.022,-.025+.162*side),Vector3(.267,.002,.007),Color("9fbfba"))
	# Keep the launch card beside the printer, outside the seller's sightline.
	box(Vector3(-1.06,1.022,-.27),Vector3(.32,.026,.16),INK)
	box(Vector3(-1.06,1.113,-.27),Vector3(.045,.17,.022),METAL)
	box(Vector3(-1.06,1.32,-.27),Vector3(.45,.26,.035),INK)
	box(Vector3(-1.06,1.32,-.25),Vector3(.42,.23,.009),YELLOW)
	var date_card = sign_text(Vector3(-1.06,1.32,-.241),"",.047,INK)
	date_card.name = "Calendar"
	date_card.transform = screen.transform.affine_inverse() * date_card.transform
	date_card.reparent(screen, false)
	badge = sign_text(Vector3(.54,1.069,.258),"OWNER",.021,WHITE)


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
