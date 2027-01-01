extends "res://first_person/retail.gd"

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
const SECOND_BOOTH = Vector3(4.04,0,-3.45)
static var flecks: ImageTexture
static var stipple: ImageTexture
var diffusers: SurfaceTool
var polish: ShaderMaterial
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


func build(upgrades: Array, layout := {}, wood := false, plaque := false, style := {}):
	design = style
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
	if not design.get("cutaway",false):
		mall("demo" in upgrades,back)
	else:
		sign = wordmarks[0]
		sign.set_meta("wordmarks",wordmarks)
	# The shell spans the whole room. Give distant fixtures their own
	# bounds so the camera can cull them when facing the race screens.
	finish()
	counter()
	receiving()
	finish()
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
		finish()
		kiosk(DEMO)
	if "booth" in upgrades:
		kiosk(SECOND_BOOTH)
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


func shell(back: float):
	at()
	box(Vector3(0,-.06,(FRONT+back)*.5),Vector3(9,.1,FRONT-back),TRIM)
	polish = ShaderMaterial.new()
	polish.shader = preload("res://first_person/vinyl.gdshader")
	polish.set_shader_parameter("tiles", SURFACES)
	polish.set_shader_parameter("glare", not OS.has_feature("mobile"))
	polish.set_shader_parameter("refinished", walnut)
	polish.set_shader_parameter("rear", back)
	# One small, repeatable texture per session. No sampling gameplay RNG.
	if not flecks:
		var noise := FastNoiseLite.new()
		noise.frequency = .7
		noise.fractal_octaves = 2
		var image := noise.get_image(256,256)
		image.generate_mipmaps()
		flecks = ImageTexture.create_from_image(image)
		# Reuse the same noise for the satin wall paint and ceiling fibre.
		# Lift the darkest flecks before mip generation to avoid sparkling.
		var grain: Image = image.duplicate()
		grain.clear_mipmaps()
		grain.resize(128,128)
		grain.convert(Image.FORMAT_RGBA8)
		var wash := Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
		wash.fill(Color(1,1,1,.82))
		grain.blend_rect(wash,Rect2i(0,0,128,128),Vector2i.ZERO)
		grain.generate_mipmaps()
		stipple = ImageTexture.create_from_image(grain)
	polish.set_shader_parameter("flecks", flecks)
	var vinyl := batch(polish)
	var tint := Color("d69d64") if walnut else Color("424555") if design.get("floor","blue")=="charcoal" else Color("304484")
	for x in [-3,0,3]:
		for z in [-5.7,-2.7,.3,3.3]:
			if z+1.5<=back: continue
			var depth := minf(3,z+1.5-back)
			face(vinyl,Vector3(x,0,z+1.5-depth*.5),Vector3(3,0,0),Vector3(0,0,-depth),tint,Rect2(.003,.003,.494,.494*depth/3))
	# All illuminated panels share one surface. Keep the grid and cross
	# members in the shaded batch so they still read during a race night.
	var fluorescent := StandardMaterial3D.new()
	fluorescent.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fluorescent.vertex_color_use_as_albedo = true
	diffusers = batch(fluorescent)
	if design.get("cutaway",false): return
	box(Vector3(0,3.55,0),Vector3(9.3,.12,14),Color("807a70"))
	for i in range(-4,5):
		for j in range(int(back)-1,5):
			var centre := Vector3(i,3.46,j+.5)
			# Half-width acoustic panels on the existing metre grid. The
			# ceiling gets warmer around the edge of each lit recess.
			var tint_shift := posmod(i*5+j,7)*.008
			var lit := i%3==0 and (j+1)%3==0
			var tile := Color("ffeaca") if lit else Color("e7e2d7")
			for side in [-1,1]:
				face(surface(stipple),centre+Vector3.RIGHT*.25*side,
					Vector3.RIGHT*.488,Vector3.BACK*.984,tile.darkened(tint_shift),Rect2(0,0,.5,1))
			if lit:
				box(centre + Vector3.DOWN*.014,Vector3(.976,.027,.695),Color("786f62"))
				box(centre + Vector3.DOWN*.029,Vector3(.937,.025,.637),TRIM)
				box(centre + Vector3.DOWN*.043,Vector3(.881,.004,.574),SHELF)
				for n in [-1,0,1]:
					face(diffusers,centre + Vector3(0,-.046,n*.182),Vector3.RIGHT*.856,
						Vector3.BACK*.159, Color("fffae6") if n else Color("e5f7ff"))
				for n in range(-3,4):
					face(surface(null),centre + Vector3(n*.108,-.048,0),
						Vector3.RIGHT*.007,Vector3.BACK*.53,METAL)
			elif abs(i)==2 and j==0:
				box(centre + Vector3.DOWN*.012,Vector3(.6,.027,.6),METAL)
				for n in range(-5,6):
					face(surface(null),centre+Vector3(0,-.027,n*.047),
						Vector3.RIGHT*.51,Vector3.BACK*.027,SHELF)
	if back < -4:
		# Original back wall opening framed by a curved illuminated bulkhead.
		at(Vector3(0,0,-3.521))
		fascia(Vector3(0,3.218,.237),8.977,.454,.394,COBALT)
		box(Vector3(0,3.209,-.003),Vector3(8.884,.424,.429),NAVY)
		fascia(Vector3(0,3.009,.244),8.98,.041,.395,STEEL)
		for lamp in range(-4,5):
			face(lit(),local*Vector3(lamp*.958,2.985,.041),local.basis.x*.117,local.basis.z*.12,Color("ffe3bb"))
		at()
	if remodeled:
		for x in [-4.1,4.1]:
			box(Vector3(x,.001,(back+FRONT)/2),Vector3(.06,.004,FRONT-back),TEAL)
			box(Vector3(x*.98,.001,(back+FRONT)/2),Vector3(.025,.004,FRONT-back),YELLOW)
			# A new illuminated pelmet runs along the fitted slatwall.
			var base := Vector3(x*1.056,3.29,(back+FRONT)*.5)
			box(base,Vector3(.34,.142,FRONT-back),INK)
			face(diffusers,base+Vector3.DOWN*.073,Vector3.RIGHT*.164,Vector3.BACK*(FRONT-back),Color("ffe4af"))


# Bake the cove shadow, corner darkening and falloff under each ceiling
# strip into the vertices. No wall lights, shadow maps or light probes.
func plaster(width: float, x: float):
	var tool := surface(stipple)
	var paint := Color("355aab") if design.get("walls")=="cobalt" else Color("fff0df") if remodeled else Color("fbe6c5")
	var half := width*.5
	var heights := [0.0,.16,.34,.85,1.08,1.98,2.62,3.18,3.5]
	var cove_light := [.48,.66,.86,.91,1.0,1.0,.96,.8,.56]
	var sections := ceili(width/.48)
	tool.set_normal(local.basis.z)
	for i in sections:
		for j in range(heights.size()-1):
			var tint := NAVY if j<3 and not remodeled else paint
			for corner in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.ONE,Vector2i.DOWN,Vector2i.ZERO]:
				var u: float = width*(i+corner.x)/sections
				var v: int = j+1-corner.y
				var pos := local * Vector3(x+u-half,heights[v],0)
				var along := pos.x if local.basis.z.z > .5 else pos.z+.5
				var pool := .86 + .14*cos(along*TAU/3)*smoothstep(.52,2.62,pos.y)
				var side := .7+.3*smoothstep(0,.87,minf(u,width-u))
				var light: float = pool * side * cove_light[v]
				tool.set_uv(Vector2(u*.72,pos.y*.72))
				tool.set_color(tint.darkened(1.0-light))
				tool.add_vertex(pos)


# The rear posters are taller than the side displays. Set the light
# rail above their frames, clear of the artwork and service door.
func stripe(width: float, x: float, valance: float):
	box(Vector3(x,2.73,.018),Vector3(width,.91,.035),INK)
	for h in [2.32,3.13]:
		box(Vector3(x,h,.04),Vector3(width,.053,.02),COBALT if remodeled else TANGERINE)
		box(Vector3(x,h-.055,.04),Vector3(width,.027,.02),YELLOW)
	box(Vector3(x,.13,.05),Vector3(width,.26,.1),INK)
	# The upgraded unit gets tongue-and-groove wall panels. A chamfer and
	# the dark return of each groove replace the old solid grey bars.
	var tool := surface(null)
	for i in 23:
		var pos := local*Vector3(x,.32+i*.085,.015)
		face(tool,pos,local.basis.x*width,Vector3.UP*.012,Color("5f6466"))
		face(tool,pos+Vector3.UP*.011+local.basis.z*.004,
			local.basis.x*width,Vector3.UP*.01+local.basis.z*.008,WHITE)
	for i in range(1,ceili(width/1.5)):
		var joint := x-width*.5+i*1.5
		box(Vector3(joint,1.26,.018),Vector3(.054,2.021,.036),METAL)
		face(tool,local*Vector3(joint,1.26,.037),local.basis.x*.019,Vector3.UP*2,INK)
	box(Vector3(x,.221,.062),Vector3(width,.044,.108),TEAL)
	box(Vector3(x,valance,.061),Vector3(width,.066,.122),INK)
	face(diffusers,local*Vector3(x,valance-.034,.09),local.basis.x*width,
		local.basis.z*.056,Color("ffe4af"))


func poster(x: float, product: String, y := 1.48, w := .9):
	box(Vector3(x,y,.07),Vector3(w+.056,w*1.5+.056,.05),INK)
	if remodeled:
		for side in [-1,1]:
			box(Vector3(x+side*(w*.5+.026),y,.081),Vector3(.042,w*1.5+.092,.054),METAL)
			box(Vector3(x+side*(w*.5+.026),y,.11),Vector3(.015,w*1.5+.086,.005),TRIM)
		box(Vector3(x,y+w*.75+.031,.1),Vector3(w+.115,.069,.167),INK)
		face(diffusers,local*Vector3(x,y+w*.75-.005,.142),
			local.basis.x*w,local.basis.z*.057,Color("fff1c1"))
	decal(Vector3(x,y,.097),product,Vector2(w,w*1.5))


# A vacated mall unit still has skirting, sockets and joints in the panels.
func bare_wall(width: float, x: float):
	box(Vector3(x,.075,.021),Vector3(width,.15,.042),Color("5d6063"))
	box(Vector3(x,.021,.032),Vector3(width,.04,.069),SHELF)
	box(Vector3(x,.152,.024),Vector3(width,.01,.049),METAL)
	box(Vector3(x,3.395,.017),Vector3(width,.06,.035),TRIM)
	# A jointed trolley rail sits below the display space and behind any
	# purchased poster. Keep all of the exposed wall panels replaceable.
	for rail in [[.8,.033,.017,SHELF],[.84,.066,.033,Color("c4baa0")],[.874,.013,.038,TRIM]]:
		box(Vector3(x,rail[0],rail[2]*.5),Vector3(width,rail[1],rail[2]),rail[3])
	# Replaceable laminate sheets with aluminium channels. The worktop
	# grain and brushed metal share the existing texture batches.
	for i in ceili(width/1.5):
		var length := minf(1.5,width-i*1.5)
		var joint := x-width*.5+i*1.5
		print_face(Vector3(joint+length*.5,.479,.004),Vector2(length-.015,.616),
			SURFACES,COUNTER,Color("314ccb") if i%2 else Color("344fbd"))
		if i==0: continue
		box(Vector3(joint,.84,.025),Vector3(.042,.078,.022),METAL)
		box(Vector3(joint,.48,.011),Vector3(.034,.625,.021),Color("415764"))
		print_face(Vector3(joint,.48,.023),Vector2(.026,.614),BAY_ART,Rect2(.05,.84,.9,.03))
		box(Vector3(joint,1.692,.012),Vector3(.038,1.634,.023),Color("b19a7d"))
		face(surface(null),local*Vector3(joint-.009,1.692,.026),
			local.basis.x*.016,Vector3.UP*1.63,Color("f8dfba"))
	lease_trim(width,x)
	for offset in [-.31,.31]:
		var outlet := Vector3(x+width*offset,.37,.01)
		box(outlet,Vector3(.09,.144,.01),Color("827f74"))
		box(outlet,Vector3(.082,.134,.019),WHITE)
		for y in [-.027,.027]:
			for dx in [-.011,.011]:
				box(outlet+Vector3(dx,y,.01),Vector3(.004,.013,.003),INK)


# A stepped bulkhead wraps the corner of the original unit.
func lease_trim(width: float, x: float):
	box(Vector3(x,2.775,.046),Vector3(width,.51,.091),NAVY)
	box(Vector3(x,2.546,.09),Vector3(width,.092,.074),INK)
	box(Vector3(x,2.615,.097),Vector3(width,.044,.038),Color("ff9233"))
	box(Vector3(x,2.674,.092),Vector3(width,.026,.028),Color("ffe5a5"))
	box(Vector3(x,2.998,.104),Vector3(width,.068,.084),COBALT)
	box(Vector3(x,3.029,.143),Vector3(width,.012,.021),TRIM)
	for i in range(1,ceili(width/1.5)):
		var joint := x-width*.5+i*1.5
		face(surface(null),local*Vector3(joint,2.826,.094),
			local.basis.x*.013,Vector3.UP*.258,INK)


func rear_wall():
	# A midnight blue feature wall and printed logo are part of the lease.
	# The owner's name, clock and handwritten notes survive every renovation.
	box(Vector3(0,1.75,-.037),Vector3(9,3.5,.074),NAVY)
	box(Vector3(0,.077,.017),Vector3(9,.154,.034),INK)
	box(Vector3(0,.158,.02),Vector3(9,.022,.041),STEEL)
	for p in [Vector3(-2.95,2.55,.004),Vector3(2.42,2.81,.004),Vector3(.55,1.66,.004)]:
		orbits(p,.363,Color("596796"))
		orbits(p+Vector3(.33,.28,0),.19,Color("596796"))
	if signs:
		wordmark(Vector3(-.109,2.365,.011),.52,3.985,INK)
	wordmark(Vector3(-.135,2.393,.044),.52,3.985,WHITE)
	arrows(Vector3(1.946,2.399,.043),.321)
	for x in [-2.294,2.984]:
		var dot := Vector3(x,2.619,.014)
		box(dot,Vector3(.174,.053,.003),TANGERINE)
		box(dot,Vector3(.054,.174,.004),TANGERINE)
	if remodeled:
		box(Vector3(0,3.29,.139),Vector3(9,.235,.291),COBALT)
		face(lit(),local*Vector3(0,3.17,.197),local.basis.x*8.92,local.basis.z*.086,Color("ffe5c9"))
	# Fire-rated service door, outside the poster and fixture footprints.
	var door := Vector3(3.80,1.112,.04)
	box(door,Vector3(1.12,2.224,.076),INK)
	box(door+Vector3.BACK*.048,Vector3(1.03,2.17,.038),Color("496075"))
	box(door+Vector3(0,-.899,.071),Vector3(.972,.319,.01),METAL)
	for side in [-1,1]:
		box(door+Vector3(.536*side,0,.04),Vector3(.036,2.22,.022),Color("8c8e93"))
		for edge in [-1,1]:
			box(door+Vector3(.45*side,-.899+.125*edge,.078),Vector3(.015,.015,.003),SHELF)
	box(door+Vector3(-.268,.97,.102),Vector3(.34,.087,.082),METAL)
	box(door+Vector3(-.162,1.04,.145),Vector3(.31,.022,.028),INK,Basis(Vector3.UP,.2))
	box(door+Vector3(-.017,1.072,.094),Vector3(.038,.051,.084),SHELF)
	box(door+Vector3(0,.497,.071),Vector3(.594,.18,.012),INK)
	sign_text(door+Vector3(0,.497,.079),"STAFF ONLY",.082,WHITE)
	box(door+Vector3(.408,-.076,.076),Vector3(.087,.278,.033),METAL)
	box(door+Vector3(.343,-.053,.128),Vector3(.165,.033,.067),TRIM)
	for y in [.27,1.13,1.97]:
		box(Vector3(3.278,y,.102),Vector3(.034,.138,.042),METAL)
	if not remodeled:
		# The return grille sits above the top of a purchased poster.
		var grille := Vector3(-1.78,2.998,.115)
		box(grille,Vector3(.91,.254,.038),TRIM)
		box(grille+Vector3.BACK*.023,Vector3(.84,.206,.009),SHELF)
		for n in range(-4,5):
			face(surface(null),local*(grille+Vector3(0,n*.022,.031)),
				local.basis.x*.84,Vector3.UP*.012,METAL)
	if not posters:
		# Square quartz clock and cork bulletin board in the starter lease.
		var clock := Vector3(-2.56,1.905,.049)
		box(clock,Vector3(.48,.48,.092),INK)
		box(clock+Vector3.BACK*.046,Vector3(.424,.424,.011),WHITE)
		for i in 12:
			var turn := Basis(Vector3.BACK,i*PI/6)
			box(clock+turn*Vector3(0,.173,.055),Vector3(.015,.051,.005),INK,turn)
		box(clock+Vector3(-.042,.039,.066),Vector3(.022,.145,.009),INK,Basis(Vector3.BACK,.84))
		box(clock+Vector3(.077,.033,.077),Vector3(.014,.181,.008),RED,Basis(Vector3.BACK,-1.17))
		box(clock+Vector3.BACK*.084,Vector3(.028,.028,.018),INK)
		var notice := Vector3(2.178,1.47,.046)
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
		var calendar := Vector3(-3.225,1.859,.035)
		box(calendar,Vector3(.542,.722,.022),WHITE)
		box(calendar+Vector3.UP*.286,Vector3(.542,.151,.029),TANGERINE)
		sign_text(calendar+Vector3(0,.284,.017),"JAN 2003",.089,INK,true)
		for i in 31:
			box(calendar+Vector3((i+3)%7*.071-.21,.136-.098*floorf((i+3)/7.),.014),Vector3(.037,.04,.002),INK)
	else:
		poster(-2.733,"orbit",1.358,.965)
		poster(2.558,"tide",1.358,.965)


func side_wall(back: float, left: bool, booth := false):
	var middle := (FRONT+back)*(-.5 if left else .5)
	plaster(FRONT-back,middle)
	if remodeled:
		stripe(FRONT-back,middle,2.235)
	else:
		bare_wall(FRONT-back,middle)
	if posters:
		poster(-2.21,"fury" if left else "reef",1.41,1.04)
		poster(2.21,"kite" if left else "pet",1.41,1.04)
		if back < -4:
			poster(5 if left else -5,"kite" if left else "street",1.41,1.04)
	if signs:
		box(Vector3(middle,2.776,.128),Vector3(FRONT-back,.394,.026),NAVY)
		sign_text(Vector3(middle,2.786,.149),"BUY   •   SELL   •   TRADE" if left else "YOUR  LOCAL  GAME  STORE",.242,WHITE,true)
	if remodeled and not booth:
		# Framed distributor proofs on the slatwall, separate from stock.
		for i in 3:
			for j in 2:
				var product: String = (["pad","card","tap","gx","stick","av"] if left else ["pet","orbit","tide","kite","nova","fury"])[i+3*j]
				var pos := Vector3((i-1)*.513,1.156+j*.663,.118)
				box(pos,Vector3(.457,.627,.036),INK)
				decal(pos+Vector3.BACK*.019,product,Vector2(.419,.586))


func mall(booth: bool, back: float):
	at(Vector3(0,0,FRONT),PI)
	# An inset transom runs into the side bulkheads. Leave the economy
	# version visible behind the taped sign until the owner buys signage.
	box(Vector3(0,3.08,0),Vector3(9,.82,.14),NAVY)
	box(Vector3(0,3.389,.109),Vector3(9,.085,.112),METAL)
	box(Vector3(0,3.335,.118),Vector3(9,.019,.069),TRIM)
	box(Vector3(0,2.712,.1),Vector3(9,.078,.091),INK)
	for side in [-1,1]:
		var fascia := Vector3(3.12*side,3,.083)
		for n in 3:
			box(fascia+Vector3.UP*(n-.5)*.064,Vector3(2.74,.039,.021),
				[TEAL,Color("ed8b35"),Color("ffce76")][n])
		box(fascia+Vector3(0,-.283,.011),Vector3(2.72,.093,.189),SHELF)
		face(diffusers,local*(fascia+Vector3(0,-.332,.064)),local.basis.x*2.57,
			local.basis.z*.072,Color("fff2ce"))
	box(Vector3(0,3.063,.101),Vector3(4.685,.458,.044),NAVY)
	wordmark(Vector3(0,3.063,.13),.321,4.191,WHITE)
	# Rolled security grille over the opening, guides on both jambs.
	box(Vector3(0,2.692,.015),Vector3(2.52,.19,.289),SHELF)
	for i in 4:
		box(Vector3(0,2.624+i*.041,.161),Vector3(2.445,.033,.015),METAL)
	for side in [-1,1]:
		box(Vector3(1.187*side,1.317,0),Vector3(.035,2.63,.152),INK)
		box(Vector3(1.174*side,1.317,.062),Vector3(.038,2.63,.036),METAL)
		box(Vector3(1.21*side,.179,.014),Vector3(.153,.358,.176),SHELF)
		box(Vector3(1.21*side,.36,.016),Vector3(.157,.014,.179),TRIM)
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
		# Anodised lower panels and a timber rail below the glass.
		print_face(Vector3(x,.174,.071),Vector2(3.071,.228),BAY_ART,
			Rect2(.002,.803,.996,.193),Color("9196a9"))
		box(Vector3(x,.321,.095),Vector3(3.19,.047,.127),WOOD)
		box(Vector3(x,.294,.136),Vector3(3.19,.014,.038),Color("7c492e"))
		box(Vector3(x,.071,.073),Vector3(3.19,.048,.034),SHELF)
	box(Vector3(0,.001,.46),Vector3(2.1,.006,.92),INK)
	for i in range(1,21):
		face(surface(null),local*Vector3(0,.005,i*.043),local.basis.x*2.03,-local.basis.z*.031,SHELF)
	box(Vector3(0,.003,0),Vector3(2.44,.012,.065),METAL)
	concourse()
	at(Vector3(0,0,FRONT))
	sign = frontage(signs,remodeled)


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
				tile = Color("ba7871") if n%2 else Color("854053")
			face(surface(null),local*Vector3((n+.5)*.72,-.003,(-j-.5)*.72),
					-local.basis.x*.712,local.basis.z*.712,tile.darkened(.28 if j==8 else .12 if j==7 else 0.))
	# Recessed arcade lights and directional board hang above sight lines.
	box(Vector3(0,3.32,-2.1),Vector3(35,.29,1.36),Color("a17a60"))
	box(Vector3(0,3.338,-1.394),Vector3(35,.198,.067),Color("418785"))
	face(diffusers,local*Vector3(0,3.216,-1.369),local.basis.x*35,Vector3.UP*.032,Color("ffde9a"))
	directory(Vector3(-5.66,0,-3.9))
	bench(Vector3(5.66,0,-3.9))
	cinema_poster(Vector3(7.35,1.846,-4.328))
	# Both wings are visible from the concourse. Return the neighboring
	# storefronts and close the distant ends of the arcade.
	for side in [-1,1]:
		at(Vector3(0,0,FRONT),PI)
		box(Vector3(side*16.73,1.8,-3.15),Vector3(.22,3.6,6.4),Color("9e745c"))
		box(Vector3(side*10.516,1.8,.145),Vector3(12.1,3.6,.27),INK)
		at(Vector3(side*10.516,0,FRONT))
		for j in [-1,0,1]:
			print_face(Vector3(j*4,1.615,.028),Vector2(3.965,3.233),fronts,Rect2(.002 if side<0 else .502,.002 if j==0 else .502,.495,.494))
		box(Vector3(-side*5.86,1.76,.186),Vector3(.329,3.55,.397),Color("e5b076"))
	at(Vector3(0,0,FRONT),PI)
	for i in range(-3,4):
		var x = i*4.9
		var cell = [1,2,0,3][posmod(i,4)]
		# A projecting fascia and a recessed storefront for each shop.
		var u = (cell%2)*.5+.002
		var v = floorf(cell/2.0)*.5+.003
		print_face(Vector3(x,1.23,-6.28),Vector2(4.65,2.46),fronts,Rect2(u,v+.13,.496,.364))
		box(Vector3(x,2.91,-6.13),Vector3(4.68,.9,.36),INK)
		print_face(Vector3(x,2.91,-5.94),Vector2(4.66,.88),fronts,Rect2(u,v,.496,.13))
		# Recessed glass, polished framing and light spilling from soffits.
		for side in [-1,1]:
			box(Vector3(x+side*2.33,1.245,-6.21),Vector3(.105,2.49,.28),SHELF)
			box(Vector3(x+side*2.325,1.245,-6.06),Vector3(.055,2.49,.022),METAL)
			box(Vector3(x+side*1.89,2.39,-6.097),Vector3(.8,.095,.292),INK)
		box(Vector3(x,.018,-6.209),Vector3(4.65,.039,.226),SHELF)
		box(Vector3(x,2.47,-5.97),Vector3(4.73,.105,.312),SHELF)
		face(diffusers,local*Vector3(x,2.409,-5.98),local.basis.x*4.59,local.basis.z*.148,Color("ffedc3"))
		box(Vector3(x,3.338,-2.17),Vector3(3.49,.342,.58),INK)
		face(diffusers,local*Vector3(x,3.161,-2.17),local.basis.x*3.42,local.basis.z*.485,Color("ffebbe"))
		if absf(x+2.45)<4.5: continue
		var pillar = Vector3(x+2.45,0,-4.58)
		box(pillar+Vector3.UP*1.73,Vector3(.4,3.46,.4),Color("ffefd6"))
		for h in [.15,3.31]:
			box(pillar+Vector3.UP*h,Vector3(.56,.3,.56),TEAL)
			box(pillar+Vector3.UP*(.32 if h<1 else 3.14),Vector3(.55,.04,.55),Color("f0ba56"))
		for side in [-1,1]:
			box(pillar+Vector3(.188*side,1.74,.201),Vector3(.048,2.81,.054),Color("caa979"))
			face(surface(null),local*(pillar+Vector3(.147*side,1.74,.204)),
				local.basis.x*.018,Vector3.UP*2.8,Color("95867c"))
		for y in [.39,1.116,2.942,3.083]:
			box(pillar+Vector3.UP*y,Vector3(.49,.053,.49),Color("caa979"))


func cinema_poster(base: Vector3):
	# A filmstrip with a shooting star, printed on the cinema-side pier.
	box(base,Vector3(.481,1.096,.068),Color("bc9657"))
	box(base+Vector3.BACK*.033,Vector3(.445,1.052,.01),Color("662246"))
	var paper := surface(null)
	for side in [-1,1]:
		for n in range(-7,8):
			face(paper,local*(base+Vector3(.198*side,n*.066,.04)),
				local.basis.x*.022,Vector3.UP*.032,Color("f6cb8a"))
	var star := base+Vector3(.036,.244,.044)
	for i in 3:
		var slope := local.basis * Basis(Vector3.BACK,-.33)
		face(paper,local*(star+Vector3(-.068+.043*i,-.178,.0)),
			slope.x*.034,slope.y*.329,[RED,WOOD,YELLOW][i])
	for i in 5:
		var ray := local.basis * Basis(Vector3.BACK,i*PI/5)
		face(paper,local*(star+Vector3.BACK*.003),ray.x*.047,ray.y*.242,WHITE)
	sign_text(base+Vector3(0,-.277,.043),"NOW\nPLAYING",.075,YELLOW,true)


# A lightbox outside the coffee shop. Coloured shop footprints and
# the red pin read as a directory without a second set of tiny labels.
func directory(base: Vector3):
	face(surface(null),local*(base-Vector3.UP*.001),-local.basis.x*1.38,
		local.basis.z*.51,Color("958375"))
	box(base+Vector3.UP*.126,Vector3(1.144,.249,.38),INK)
	box(base+Vector3.UP*.415,Vector3(.863,.307,.213),TEAL)
	box(base+Vector3.UP*.257,Vector3(1.078,.042,.342),Color("dfa757"))
	box(base+Vector3.UP*1.213,Vector3(1.111,1.314,.196),Color("243953"))
	box(base+Vector3.UP*1.178,Vector3(1.154,1.254,.132),Color("dfa757"))
	var board := base+Vector3(0,1.139,.103)
	face(diffusers,local*board,local.basis.x*1.007,Vector3.UP*1.025,Color("e9dfc2"))
	for i in 3:
		for j in 4:
			var shop := board+Vector3(-.335+.334*i,-.342+.228*j,.004)
			var col: Color = [TEAL,BLUE,Color("fea444")][(i+j)%3]
			face(surface(null),local*shop,local.basis.x*(.176 if i==1 else .258),
				Vector3.UP*(.102 if j==2 else .173),col)
	var pin := board+Vector3(.195,.057,.009)
	var mark := local.basis*Basis(Vector3.BACK,PI/4)
	face(surface(null),local*pin,mark.x*.144,mark.y*.144,RED)
	face(surface(null),local*(pin+Vector3.BACK*.003),mark.x*.044,mark.y*.044,WHITE)
	face(diffusers,local*(board+Vector3.UP*.615),local.basis.x*.053,Vector3.UP*.079,WHITE)
	face(diffusers,local*(board+Vector3.UP*.692),local.basis.x*.053,Vector3.UP*.042,WHITE)


func bench(base: Vector3):
	# Oak bench on two cast legs, clear of the centre aisle.
	face(surface(null),local*(base-Vector3.UP*.001),-local.basis.x*1.39,
		local.basis.z*.48,Color("958375"))
	for x in [-.571,.571]:
		box(base+Vector3(x,.192,0),Vector3(.089,.382,.387),SHELF)
		box(base+Vector3(x,.033,0),Vector3(.14,.066,.464),INK)
		box(base+Vector3(x,.58,-.188),Vector3(.073,.49,.056),SHELF)
		for j in [1,3]:
			face(surface(null),local*(base+Vector3(x,.456+j*.112,-.121)),
				local.basis.x*.019,Vector3.UP*.019,INK)
	for i in 4:
		var oak := Color("cb7941").darkened(.045*i)
		box(base+Vector3(0,.413,i*.112-.149),Vector3(1.457,.069,.1),oak)
		if i:
			box(base+Vector3(0,.456+i*.112,-.147),Vector3(1.457,.098,.048),oak)


func rack(index: int, title: String, col: Color):
	var origin: Vector3 = BAYS[index]
	var frame := Plan.transform(index,plan)
	at(frame*origin, frame.basis.get_euler().y)
	if walnut: col = Color("984836")
	var width := BAY_SIZE.x
	shadow(parent,frame*origin,Vector2(2.08,1.46),.57)
	shadow(parent,frame*origin,Vector2(1.34,1.03),.93)
	if index < 4:
		var color: Color = FINISHES[design.get("finishes",{}).get(str(index),"cobalt")]
		cases(design.get("model","wire") if index==1 else "standard",color)
		return
	if index == 4:
		# Wall cleats bridge the gap from the slatwall to the six hook grid.
		for y in [.812,1.388]:
			box(Vector3(-.085,y,-.317),Vector3(.536,.05,.51),STEEL)
		box(Vector3(-.085,1.086,-.04),Vector3(.602,.706,.05),INK)
		box(Vector3(-.085,1.086,-.014),Vector3(.579,.68,.018),STEEL)
		for x in range(-6,7):
			for y in 15:
				face(surface(null),local*Vector3(x*.043-.085,.77+y*.044,-.004),local.basis.x*.011,Vector3.UP*.014,INK)
		for row in 2:
			var pos := slot_position(32+row*4)-origin
			for col_index in 3:
				var peg := slot_position(32+row*4+col_index)-origin
				var tip := peg+Vector3(0,.096,.05)
				tube(Vector3(peg.x,tip.y,0),tip,.009)
				tube(tip,tip+Vector3.UP*.022,.009,TANGERINE)
				tube(Vector3(peg.x,pos.y-.114,0),Vector3(peg.x,pos.y-.114,pos.z+RAIL),.006)
			box(Vector3(-.085,pos.y-.114,pos.z+RAIL),Vector3(.56,.043,.015),COBALT)
		return
	if index == 6:
		# Two stepped perforated bins. Keep the sticker channels and ledges
		# at the established heights for all eight game pockets.
		for x in [-.306,.306]:
			for z in [-.151,.21]:
				roller(Vector3(x,0,z))
				tube(Vector3(x,.117,z),Vector3(x,.711,z),.017)
			tube(Vector3(x,.144,-.151),Vector3(x,.144,.21),.018)
		millwork(.607,.747,.441,.34,.059,STEEL,true)
		millwork(.491,.756,.448,.037,.059,TANGERINE)
		for i in range(-10,11):
			for j in 5:
				face(surface(null),local*Vector3(i*.029,.544+j*.043,.222),local.basis.x*.014,Vector3.UP*.014,INK)
		for row in 2:
			var pos := slot_position(48+row*4)-origin
			box(Vector3(0,pos.y-.111,pos.z-.043),Vector3(.739,.03,.228),STEEL)
			box(Vector3(0,pos.y-.037,pos.z-.114),Vector3(.739,.211,.017),INK)
			for i in range(-2,3):
				box(Vector3(i*PITCH,pos.y-.036,pos.z-.027),Vector3(.008,.139,.191),METAL)
			box(Vector3(0,pos.y-.114,pos.z+RAIL),Vector3(.742,.048,.018),TANGERINE)
			tube(Vector3(-.366,pos.y-.081,pos.z+RAIL),Vector3(.366,pos.y-.081,pos.z+RAIL),.009)
		tube(Vector3(.219,.772,-.154),Vector3(.219,1.457,-.154),.018)
		box(Vector3(.156,1.462,-.141),Vector3(.405,.126,.019),TANGERINE)
		sign_text(Vector3(.156,1.462,-.129),title,.055,INK,true)
		return
	for side in [-1,1]:
		box(Vector3(side*.37,1.06,.24),Vector3(.018,.65,.15),METAL)
		for y in [.821,1.342]:
			face(lit(),local*Vector3(.157*side,y,.105),local.basis.x*.215,Vector3.UP*.012,Color("ffdfa0"))
		face(resin(),local*Vector3(.179*side,1.075,.29),local.basis.x*.337,Vector3.UP*.612,Color("76cef9",.18))
	box(Vector3(0,1.052,.279),Vector3(.014,.63,.014),METAL)
	# Adjustable levelling feet under a recessed, scuffed steel kick plate.
	for side in [-1,1]:
		for end in [-1,1]:
			var foot := Vector3(.303*side,.012,.014+.178*end)
			box(foot,Vector3(.074,.024,.074),INK)
			box(foot+Vector3.UP*.027,Vector3(.037,.033,.037),METAL)
	box(Vector3(0,.075,.014),Vector3(width-.054,.06,.44),INK)
	box(Vector3(0,.411,.015),Vector3(width,.652,.456),SHELF)
	box(Vector3(0,.167,.247),Vector3(width-.004,.146,.012),METAL)
	print_face(Vector3(0,.167,.254),Vector2(.753,.144),BAY_ART,Rect2(.002,.803,.996,.193),Color("c1c4cb"))
	for side in [-1,1]:
		box(Vector3(.348*side,.167,.258),Vector3(.057,.145,.026),SHELF)
		face(surface(null),local*Vector3(.348*side,.167,.272),
			local.basis.x*.046,Vector3.UP*.128,INK)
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
		print_face(Vector3(0,.49,.2555),Vector2(.696,.422),BAY_ART,
			Rect2(.047,.212,.893,.312),Color("ffefd6"))
		for side in [-1,1]:
			print_face(Vector3(.331*side,.49,.256),Vector2(.017,.329),BAY_ART,Rect2(.075,.858,.82,.075))
		# Recessed cam lock with a separate key slot and an inventory decal.
		box(Vector3(.101,.637,.261),Vector3(.033,.033,.007),INK,Basis(Vector3.BACK,PI/4))
		box(Vector3(.101,.637,.265),Vector3(.026,.026,.005),METAL)
		box(Vector3(.101,.637,.268),Vector3(.004,.015,.002),INK)
		box(Vector3(.224,.346,.258),Vector3(.122,.051,.004),TRIM)
		for n in 10:
			face(surface(null),local*Vector3(.178+n*.01,.346,.261),
				local.basis.x*(.003 if n%3 else .007),Vector3.UP*.031,INK)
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
		box(Vector3(0,y,.018),Vector3(.713,.037,.016),Color("344355").darkened(shade))
		face(surface(null),local*Vector3(0,y+.017,.03),local.basis.x*.71,
			Vector3(0,.007,0)-local.basis.z*.009,Color("7994a6").darkened(shade))
	for side in [-1,1]:
		var x: float = side*.36
		box(Vector3(x,1.059,-.042),Vector3(.034,.64,.286),METAL)
		box(Vector3(x,1.059,.082),Vector3(.036,.64,.041),SHELF)
		box(Vector3(x+side*.018,1.06,-.083),Vector3(.003,.607,.129),SHELF)
		face(surface(BAY_ART),local*Vector3(x+side*.02,1.06,-.083),
			-local.basis.z*.106*side,Vector3.UP*.591,TRIM,Rect2(.034,.818,.912,.127))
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
		face(surface(BAY_ART),local*Vector3(.381*side,1.502,0),
			-local.basis.z*.314*side,Vector3.UP*.097,col,Rect2(.002,.646,.996,.15))
	for row in 2:
		var first := index*8+row*4
		var pos := slot_position(first)-origin
		var y := pos.y-.108
		var z := pos.z+RAIL
		box(Vector3(0,y,z*.5),Vector3(width-.013,.018,z),SHELF)
		box(Vector3(0,y+.011,z*.5),Vector3(.675,.004,z-.022),Color("2c374b"))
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
			var x := (slot_position(first+n)-origin).x
			# Flush felt pads also support consoles spanning a pair of pockets.
			face(surface(stipple),local*Vector3(x,y+.014,z-.084),
				local.basis.x*.156,-local.basis.z*.136,Color("111523"))
			# Dark recess under the case and a rolled front lip, flush with
			# the felt so a console still spans two adjacent pockets.
			face(surface(null),local*Vector3(x,y+.015,pos.z),
				local.basis.x*.148,-local.basis.z*.032,Color("05091a"))
			for dx in [-.056,.056]:
				box(Vector3(x+dx,y+.013,z-.083),Vector3(.006,.005,.143),METAL)
				box(Vector3(x+dx,y+.022,z-.012),Vector3(.006,.02,.006),METAL)
			box(Vector3(x,y+.032,z-.012),Vector3(.116,.005,.006),METAL)
		# Empty clips stay bare. Floor.sync inserts one ticket per stocked item.
		box(Vector3(0,y-.006,z+.007),Vector3(width-.005,.042,.012),INK)
		for edge in [-1,1]:
			# Fold the metal around the channel without entering the ticket.
			var lip := Vector3(0,y-.006+.024*edge,z+.008)
			box(lip,Vector3(width,.006,.018),METAL)
			face(surface(null),local*(lip+Vector3.BACK*.009),local.basis.x*width,
				Vector3.UP*.006-local.basis.z*.005*edge,TRIM if edge>0 else SHELF)
		print_face(Vector3(0,y-.038,z+.008),Vector2(width,.01),BAY_ART,
			Rect2(.002,.646,.996,.15),col)


func receiving():
	at(TABLE)
	shadow(parent,TABLE,Vector2(3.6,2.48),.82)
	# Delivery trolley. The platform stays flush with the carton anchors.
	for side in [-1,1]:
		var x: float = .695*side
		for end in [-.368,.368]:
			roller(Vector3(x,0,end))
			tube(Vector3(x,.116,end),Vector3(x,.916,end),.028)
			cap(Vector3(x,.858,end),Vector3(.037,.049,.037),NAVY)
		tube(Vector3(x,.146,-.368),Vector3(x,.146,.368),.026)
	for y in [.183,.928]:
		millwork(y,1.591,.921,.078,.086,STEEL,true)
		millwork(y+.014,1.605,.932,.031,.089,NAVY if not remodeled else COBALT)
		millwork(y+.039,1.513,.844,.002,.069,Color("273678"),true)
	for end in [-.33,.33]:
		tube(Vector3(.687,.939,end),Vector3(.811,1.244,end),.025)
		cap(Vector3(.811,1.244,end),Vector3.ONE*.028,STEEL)
	tube(Vector3(.811,1.244,-.33),Vector3(.811,1.244,.33),.025)
	tube(Vector3(.811,1.244,-.235),Vector3(.811,1.244,.235),.031,NAVY)
	# Packing tape, gun and spare roll.
	box(Vector3(-.566,.996,.327),Vector3(.213,.059,.061),TANGERINE,Basis(Vector3.UP,-.202))
	box(Vector3(-.486,1.047,.339),Vector3(.045,.129,.077),STEEL)
	tube(Vector3(-.457,1.039,.302),Vector3(-.457,1.039,.376),.069,Color("d3a26d"))
	tube(Vector3(-.457,1.039,.298),Vector3(-.457,1.039,.38),.039,WHITE)
	tube(Vector3(-.457,1.039,.293),Vector3(-.457,1.039,.385),.028,NAVY)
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
	counter_millwork(remodeled,walnut)
	for x in [-1.45,.6]:
		shadow(parent,TILL+Vector3(0,1.011,x),Vector2(1,.86))
	# A printed queue marker stays below the monitor sight line.
	box(Vector3(-.958,.322,.458),Vector3(.642,.119,.019),NAVY)
	sign_text(Vector3(-.958,.322,.471),"TRADE IN",.084,WHITE,true)
	if signs:
		box(Vector3(.96,.322,.458),Vector3(.648,.119,.019),NAVY)
		sign_text(Vector3(.96,.322,.471),"CHECKOUT",.084,WHITE,true)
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
	badge = sign_text(Vector3(.54,1.069,.258),"OWNER",.021,WHITE)
	# A low, tilted calendar stand leaves a clear view of the top shelf
	# from the register and of the seller from the inspection mat.
	at(TILL+Vector3(.247,1.016,-1.202),-PI/2+.51)
	box(Vector3.ZERO,Vector3(.289,.014,.129),INK)
	local = local.translated_local(Vector3(0,.088,0))
	local.basis *= Basis(Vector3.RIGHT,-.205)
	box(Vector3.ZERO,Vector3(.342,.167,.018),INK)
	box(Vector3.BACK*.009,Vector3(.328,.148,.005),YELLOW)
	var date_card = sign_text(Vector3(-.039,0,.013),"",.029,INK)
	date_card.name = "Calendar"
	date_card.transform = screen.transform.affine_inverse() * date_card.transform
	date_card.reparent(screen, false)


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
	millwork(.53,.861,.679,1.059,.156,STEEL)
	millwork(.109,.881,.702,.135,.161,NAVY)
	fascia(Vector3(0,.568,.351),.83,.581,.146,COBALT)
	box(Vector3(0,.92,.23),Vector3(.88,.065,.68),INK)
	box(Vector3(0,1.41,0),Vector3(.92,.68,.6),INK)
	box(Vector3(0,1.42,.301),Vector3(.8,.56,.006),Color("101c29"))
	sign_text(Vector3(0,1.42,.305),"STANDBY",.052,METAL)
	millwork(1.873,.933,.645,.244,.121,COBALT,true)
	millwork(1.988,.932,.641,.025,.12,STEEL)
	for side in [-1,1]:
		tube(Vector3(.449*side,.068,.289),Vector3(.449*side,1.818,.29),.033)
		cap(Vector3(.449*side,1.826,.29),Vector3(.036,.056,.034),STEEL)
	sign_text(Vector3(0,1.88,.328),"GX   /   PLAY",.132,WHITE,true)
	for x in [-.412,.412]:
		box(Vector3(x,1.416,.307),Vector3(.008,.55,.01),METAL)
	for y in [.08,.79,1.739]:
		box(Vector3(0,y,.316),Vector3(.824,.026,.012),YELLOW)
	sign_text(Vector3(0,.48,.356),"GX",.26,WHITE,true)
	box(Vector3(0,.84,.554),Vector3(.86,.1,.027),BLUE)
	sign_text(Vector3(0,.84,.57),"BOOTH A" if origin == DEMO else "BOOTH B",.055,WHITE,true)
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
	# The pad plugs into port one on this console. The lead loops behind
	# the upper shell and the strain relief sits proud of the front panel.
	for i in 10:
		box(Vector3(-.134+i*.009,1.036,.458),Vector3(.005,.005,.002),INK)
	box(Vector3(.0,.997,.457),Vector3(.311,.003,.002),METAL)
	for x in [-.11,-.06]:
		box(Vector3(x,.977,.458),Vector3(.039,.019,.004),INK)
		box(Vector3(x,.977,.46),Vector3(.028,.007,.002),METAL)
	box(Vector3(-.11,.977,.471),Vector3(.032,.017,.034),SHELF)
	var pad := preload("res://first_person/shopper.gd").Part.new()
	var cord := [Vector3(-.11,.977,.485),Vector3(-.145,.976,.5),Vector3(-.182,.98,.488),
		Vector3(-.195,1.01,.442),Vector3(-.181,1.044,.372),Vector3(-.132,1.05,.341),
		Vector3(-.026,1.051,.342),Vector3(0,1.07,.358),Vector3(0,1.08,.4)]
	for i in range(1,cord.size()):
		pad.line(INK,cord[i-1],cord[i],.005)
		pad.bead(INK,cord[i],Vector3.ONE*.005)
	var center := Vector3(0,1.075,.443)
	pad.bead(TRIM,center,Vector3(.114,.025,.047))
	for side in [-1,1]:
		var lobe := center+Vector3(side*.069,0,0)
		pad.bead(TRIM,lobe,Vector3(.053,.032,.052))
		pad.bead(TRIM,lobe+Vector3(.018*side,-.004,.045),Vector3(.034,.029,.06),Basis(Vector3.UP,.38*side))
		pad.bead(SHELF,lobe+Vector3(0,0,-.044),Vector3(.031,.017,.014))
		var stick := center+Vector3(side*.035,.018,.031)
		pad.bead(SHELF,stick,Vector3(.022,.013,.022))
		pad.line(INK,stick,stick+Vector3.UP*.019,.009)
		pad.bead(INK,stick+Vector3.UP*.019,Vector3(.016,.007,.016))
		pad.bead(TRIM.darkened(.5),center+Vector3(.011*side,.025,0),Vector3(.007,.003,.004))
	box(Vector3(-.072,1.108,.436),Vector3(.05,.012,.016),INK)
	box(Vector3(-.072,1.108,.436),Vector3(.016,.012,.05),INK)
	for i in 4:
		var button := Vector3(.072,1.105,.436)+Vector3.RIGHT.rotated(Vector3.UP,PI*i/2)*.021
		pad.bead(INK,button,Vector3(.011,.005,.011))
		pad.bead([RED,TEAL,BLUE,YELLOW][i],button+Vector3.UP*.004,Vector3(.008,.006,.008))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .53
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.transform = local
	pad.mount(holder,material)
