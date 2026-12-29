extends "res://first_person/fixtures.gd"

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
var remodeled: bool
var screen: Label3D


func build(upgrades: Array):
	remodeled = "remodel" in upgrades
	var deep = "expand" in upgrades
	var back = -6.8 if deep else -3.6
	shell(back)
	at(Vector3(0,0,back))
	brand_wall()
	at(Vector3(-4.5,0,0),PI/2)
	side_wall(back,true)
	at(Vector3(4.5,0,0),-PI/2)
	side_wall(back,false,"demo" in upgrades)
	mall()
	counter()
	receiving()
	rack(RACK,"NEW ARRIVALS",RED)
	if "rack" in upgrades:
		rack(Vector3(2.7,0,-1.65),"MORE GAMES",TEAL)
	if deep:
		rack(Vector3(-1.55,0,-4.9),"BACK CATALOG",BLUE)
		rack(Vector3(1.55,0,-4.9),"STAFF PICKS",RED)
	if "demo" in upgrades:
		kiosk()
	finish()


static func slot_position(slot: int) -> Vector3:
	var origin = [RACK,Vector3(2.7,0,-1.65),Vector3(-1.55,0,-4.9),Vector3(1.55,0,-4.9)][slot/8]
	return origin+Vector3((slot%4-1.5)*.387,1.21 if slot%8<4 else .86,.254)


func shell(back: float):
	at()
	box(Vector3(0,-.06,0),Vector3(16,.1,24),TRIM)
	for x in [-3,0,3]:
		for z in [-5.7,-2.7,.3,3.3]:
			face(surface(SURFACES),Vector3(x,0,z),Vector3(3,0,0),Vector3(0,0,-3),Color("ffedd4"),Rect2(.003,.003,.494,.494))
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
	for x in [-4.1,4.1]:
		box(Vector3(x,.001,(back+FRONT)/2),Vector3(.06,.004,FRONT-back),TEAL if remodeled else RED)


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


func brand_wall():
	print_face(Vector3(0,1.74,.02),Vector2(9,3.48),WALL)
	for i in [-1,0,1]:
		var center = Vector3(2.65*i,1.386,.054)
		box(center,Vector3(2.188,2.28,.085),INK)
		print_face(center+Vector3(0,0,.044),Vector2(2.18,2.277),WALL,Rect2(.38+i*.295,.277,.241,.65))
	box(Vector3(0,3.035,.084),Vector3(9,.884,.152),INK)
	print_face(Vector3(0,3.035,.163),Vector2(9,.886),WALL,Rect2(0,0,1,.254))
	for y in [2.56,3.471]:
		box(Vector3(0,y,.133),Vector3(9,.024,.128),METAL)


func side_wall(back: float, left: bool, booth := false):
	stripe(4.8-back,(4.8+back)*(-.5 if left else .5))
	for i in [-1,1]:
		poster(i*2.21,(4 if i==1 else 3) if left else (5 if i==1 else 0),1.32,1.16)
	if not booth:
		print_face(Vector3(0,1.36,.06),Vector2(1.36,1.36),SURFACES,AD)
	sign_text(Vector3(-1.0 if left else 0,2.73,.055),"BUY   •   SELL   •   TRADE" if left else "YOUR  LOCAL  GAME  STORE",.34,WHITE,true)
	if back < -4:
		poster(5 if left else -5,3 if left else 4,1.31,1.15)


func mall():
	at(Vector3(0,0,FRONT),PI)
	box(Vector3(0,3.08,0),Vector3(9,.82,.14),INK)
	sign_text(Vector3(0,3.06,.08),"THANKS FOR PLAYING!",.32,YELLOW,true)
	for x in [-4.4,-2.85,-1.24,1.24,2.85,4.4]:
		box(Vector3(x,1.32,0),Vector3(.078,2.7,.12),SHELF)
	for x in [-2.85,2.85]:
		box(Vector3(x,.17,0),Vector3(3.19,.34,.12),INK)
		box(Vector3(x,1.08,0),Vector3(3.19,.055,.12),SHELF)
		box(Vector3(x,1.79,0),Vector3(1.13,.75,.146),RED)
		sign_text(Vector3(x,1.9,.08),"TRADE",.235,WHITE,true)
		sign_text(Vector3(x,1.63,.08),"YOUR GAMES",.134,YELLOW)
	box(Vector3(0,.001,.46),Vector3(2.1,.006,.92),INK)
	concourse()
	for i in 2:
		hanging(-2.98 if i==0 else 2.98,-.49,"TRADE IN" if i==0 else "GX / 128",YELLOW if i==0 else BLUE)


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


func rack(origin: Vector3, title: String, col: Color):
	at(origin)
	shadow(parent,origin,Vector2(3.25,1.44))
	box(Vector3(0,.1,0),Vector3(1.66,.19,.61),INK)
	box(Vector3(0,.357,0),Vector3(1.7,.405,.66),SHELF)
	box(Vector3(0,.36,.336),Vector3(1.66,.32,.025),INK)
	sign_text(Vector3(0,.365,.356),"REPLAY  /  JUNCTION",.119,YELLOW,true)
	box(Vector3(0,1,-.01),Vector3(1.64,1.01,.21),INK)
	for i in 20:
		box(Vector3(0,.61+i*.043,.10),Vector3(1.61,.032,.02),SHELF)
	for x in [-.814,.814]:
		box(Vector3(x,1.024,0),Vector3(.049,.99,.28),METAL)
	for y in [.75,1.10]:
		box(Vector3(0,y,.207),Vector3(1.68,.034,.37),SHELF)
		box(Vector3(0,y,.398),Vector3(1.685,.05,.03),METAL)
		for i in 4:
			var x = (i-1.5)*.387
			box(Vector3(x,y+.02,.18),Vector3(.31,.018,.19),INK)
			box(Vector3(x,y+.022,.315),Vector3(.176,.024,.012),TRIM)
			box(Vector3(x,y,.414),Vector3(.116,.034,.005),WHITE)
	for x in [-.846,.846]:
		box(Vector3(x,.86,.165),Vector3(.035,1.08,.398),INK)
		box(Vector3(x,.86,.367),Vector3(.035,1.08,.02),METAL)
		for n in 21:
			box(Vector3(x,.435+n*.044,.379),Vector3(.014,.021,.006),SHELF)
	box(Vector3(0,1.37,.215),Vector3(1.68,.012,.315),YELLOW)
	box(Vector3(0,1.488,.03),Vector3(1.752,.22,.27),col)
	sign_text(Vector3(0,1.487,.17),title,.142,WHITE,true)


func receiving():
	at(TABLE)
	shadow(parent,TABLE,Vector2(2.9,1.87))
	box(Vector3(0,.44,0),Vector3(1.46,.88,.79),SHELF)
	box(Vector3(0,.45,.4),Vector3(1.36,.75,.028),INK)
	sign_text(Vector3(0,.57,.42),"DELIVERIES",.163,WHITE,true)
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
	box(Vector3(-1.45,1.17,0),Vector3(.57,.32,.1),RED)
	at(TILL,PI/2)
	print_face(Vector3(1.45,1.17,.051),Vector2(.57,.32),SURFACES,AD)
	at(TILL,-PI/2)
	sign_text(Vector3(-1.45,1.173,.055),"TRADE IN",.086,WHITE,true)


func kiosk():
	at(DEMO,-PI/2)
	shadow(parent,DEMO,Vector2(1.8,1.5))
	box(Vector3(0,.54,0),Vector3(.83,1.08,.62),BLUE)
	box(Vector3(0,.92,.23),Vector3(.88,.065,.68),INK)
	box(Vector3(0,1.41,0),Vector3(.92,.68,.6),INK)
	print_face(Vector3(0,1.42,.305),Vector2(.8,.56),COVERS,Rect2(.006,.06,.32,.329))
	box(Vector3(0,1.88,0),Vector3(.91,.235,.64),BLUE)
	sign_text(Vector3(0,1.88,.328),"GX   /   PLAY",.132,WHITE,true)
	for x in [-.412,.412]:
		box(Vector3(x,1.416,.307),Vector3(.008,.55,.01),METAL)
	for y in [.08,.79,1.739]:
		box(Vector3(0,y,.316),Vector3(.824,.026,.012),YELLOW)
	sign_text(Vector3(0,.48,.317),"GX",.26,WHITE,true)
	box(Vector3(0,.84,.554),Vector3(.86,.1,.027),BLUE)
	sign_text(Vector3(0,.84,.57),"TRY   /   CURB CIRCUIT 02",.055,WHITE,true)
	for x in [-.315,.315]:
		for i in 6:
			box(Vector3(x,1.028+i*.011,.31),Vector3(.155,.005,.01),SHELF)
	# A wired pad with grips, a D-pad and four buttons.
	box(Vector3(0,.959,.324),Vector3(.009,.011,.155),SHELF)
	box(Vector3(0,.986,.437),Vector3(.232,.056,.106),TRIM)
	for side in [-1,1]:
		box(Vector3(.104*side,.979,.483),Vector3(.054,.044,.103),TRIM,Basis(Vector3.UP,side*.22))
	box(Vector3(-.072,1.02,.436),Vector3(.055,.013,.018),INK)
	box(Vector3(-.072,1.02,.436),Vector3(.018,.013,.055),INK)
	for i in 4:
		var center = Vector3(.072,1.019,.436)+Vector3.RIGHT.rotated(Vector3.UP,PI*i/2)*.025
		box(center,Vector3(.017,.012,.017),[RED,TEAL,BLUE,YELLOW][i])
