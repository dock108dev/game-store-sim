extends "res://first_person/fixtures.gd"
## Formed sheet metal, acrylic, bent tube and edge lighting. Keep the geometry
## in the same local frame and material batches as the rest of each fixture.
const Parts = preload("res://first_person/shopper_part.gd")
const NAVY = Color("101d50")
const COBALT = Color("183dc5")
const TANGERINE = Color("ff721c")
const STEEL = Color("c7c7d4")
const FINISHES = {"cobalt":COBALT,"jade":Color("039460"),"plum":Color("8539c4"),"orange":TANGERINE}
var design := {}
var metal := Parts.new()
static var _alloy: StandardMaterial3D
static var _lit: StandardMaterial3D
static var _resin: StandardMaterial3D


func finish():
	if metal.vertices.size():
		if not _alloy:
			_alloy = StandardMaterial3D.new()
			_alloy.vertex_color_use_as_albedo = true
			_alloy.vertex_color_is_srgb = true
			_alloy.roughness = .31
			_alloy.metallic = .07
		metal.mount(parent,_alloy)
		metal = Parts.new()
	super.finish()


func batch(material: Material) -> SurfaceTool:
	if not batches.has(material):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(material)
		batches[material] = tool
	return batches[material]


func lit() -> SurfaceTool:
	if not _lit:
		_lit = StandardMaterial3D.new()
		_lit.vertex_color_use_as_albedo = true
		_lit.vertex_color_is_srgb = true
		_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return batch(_lit)


func resin() -> SurfaceTool:
	if not _resin:
		_resin = StandardMaterial3D.new()
		_resin.vertex_color_use_as_albedo = true
		_resin.vertex_color_is_srgb = true
		_resin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_resin.roughness = .2
		_resin.cull_mode = BaseMaterial3D.CULL_DISABLED
		_resin.albedo_color.a = .55
	return batch(_resin)


func tube(a: Vector3, b: Vector3, radius: float, color := STEEL):
	metal.line(color,local*a,local*b,radius)


func cap(p: Vector3, radii: Vector3, color: Color):
	metal.bead(color,local*p,radii,local.basis)


# Brushed corners on the till and on the mall frontage. The front and
# two rounded returns share highlights, giving even unlit chrome a grain.
func fascia(p: Vector3, width: float, height: float, bend: float, color: Color, tool: SurfaceTool = null):
	if not tool: tool = surface(null)
	var flat := width*.5-bend
	var up := Vector3.UP*height
	for side in [-1,1]:
		var center := p+Vector3(side*flat,0,-bend)
		for i in 12:
			var a := Vector3.BACK.rotated(Vector3.UP,side*PI*i/24.)*bend
			var b := Vector3.BACK.rotated(Vector3.UP,side*PI*(i+1)/24.)*bend
			var tint := color.lerp(WHITE,.29*pow(sin(PI*i/9.),6)).darkened(.24*pow(sin(PI*i/6.),2))
			face(tool,local*(center+(a+b)*.5),local.basis*((b-a)*side),up,tint)
	face(tool,local*p,local.basis.x*flat*2,up,color)


func decal(p: Vector3, product: String, size: Vector2):
	var panel := package_art(product)
	print_face(p,size,panel[0],panel[1])


func arrows(p: Vector3, size: float):
	var tool := lit()
	tool.set_color(TANGERINE)
	tool.set_normal(local.basis.z)
	tool.set_uv(Vector2.ZERO)
	for i in 2:
		for offset in [Vector3.UP*.5,Vector3.RIGHT*.62,Vector3.DOWN*.5]:
			tool.add_vertex(local*(p+(offset+Vector3.RIGHT*.55*i)*size))


func roller(p: Vector3):
	var center := p+Vector3.UP*.046
	tube(center-Vector3.RIGHT*.019,center+Vector3.RIGHT*.019,.045,INK)
	tube(center-Vector3.RIGHT*.022,center+Vector3.RIGHT*.022,.024)
	tube(center,center+Vector3.UP*.083,.014)
	box(center+Vector3.UP*.05,Vector3(.05,.017,.063),STEEL)


func wire_cart(col: Color):
	for side in [-1,1]:
		var x: float = side*.352
		for end in [-.147,.245]:
			roller(Vector3(x,0,end))
		tube(Vector3(x,.133,-.147),Vector3(x,.133,.245),.017)
		tube(Vector3(x,.133,-.147),Vector3(x,1.43,-.056),.019)
		tube(Vector3(x,.133,.244),Vector3(x,.845,.255),.015)
		tube(Vector3(x,.135,.242),Vector3(x,.803,-.073),.006)
		for j in 6:
			var a := Vector3(.279*side,1.43,-.056)
			tube(a+Vector3(side*cos(j*PI/12),sin(j*PI/12),0)*.073,
				a+Vector3(side*cos((j+1)*PI/12),sin((j+1)*PI/12),0)*.073,.018)
		for j in 4:
			box(Vector3(x,.55+j*.119,-.086+j*.012),Vector3(.017,.034,.002),Color("925741"))
	tube(Vector3(-.279,1.503,-.056),Vector3(.279,1.503,-.056),.018)
	tube(Vector3(-.35,.133,-.147),Vector3(.35,.133,-.147),.015,col)
	for y in [.72,.20]:
		tube(Vector3(-.351,y,-.111),Vector3(.351,.92-y,-.111),.006)
	for row in 2:
		var y := 1.14-row*.303
		var z := .222+row*.071
		for x in [-.352,.352]:
			tube(Vector3(x,y,-.081),Vector3(x,y,z),.009)
			tube(Vector3(x,y,-.08),Vector3(x,y+.21,-.08),.009)
			tube(Vector3(x,y+.21,-.08),Vector3(x,y+.054,z),.007)
		for h in [.04,.2]:
			tube(Vector3(-.35,y+h,-.075),Vector3(.35,y+h,-.075),.006)
		for n in range(-8,9):
			var x := n*.041
			tube(Vector3(x,y+.19,-.074),Vector3(x,y,-.074),.003)
			tube(Vector3(x,y,-.074),Vector3(x,y,z),.003)
			tube(Vector3(x,y,z),Vector3(x,y+.05,z),.003)
		tube(Vector3(-.354,y+.05,z),Vector3(.354,y+.05,z),.005)
		tube(Vector3(-.354,y+.008,z),Vector3(.354,y+.008,z),.005)
		box(Vector3(0,y-.006,z),Vector3(.719,.041,.016),col)
	# Bound cardboard placard and sprung binder clips.
	local = local.translated_local(Vector3(0,1.485,-.024))
	local.basis *= Basis(Vector3.BACK,.051)
	box(Vector3.ZERO,Vector3(.373,.146,.004),TANGERINE)
	sign_text(Vector3.BACK*.004,"USED",.124,INK,true)
	for x in [-.135,.135]:
		box(Vector3(x,.06,0),Vector3(.045,.034,.018),INK)
		for side in [-1,1]:
			tube(Vector3(x+.009*side,.065,.007),Vector3(x+.013*side,.097,0),.002)
		tube(Vector3(x-.013,.097,0),Vector3(x+.013,.097,0),.002)


# The sold footprint, ticket channels and customer hand positions stay
# fixed across every shell, including the double-width console berths.
func cases(model: String, col: Color):
	if model=="wire":
		wire_cart(col)
		return
	var halo := model=="halo"
	var molded := model=="blueberry"
	var core := .58 if halo else .683
	box(Vector3(0,1.074,-.03),Vector3(core,.58,.103),INK)
	for i in 4:
		box(Vector3((i-1.5)*.17,1.084,.03),Vector3(.164,.555,.018),Color("384269"))
	for row in 2:
		var y := 1.14-row*.303
		var z := .222+row*.071
		box(Vector3(0,y,-.031+z*.5),Vector3(.706,.023,z+.062),Color("31395b"))
		box(Vector3(0,y-.005,z),Vector3(.717,.044,.016),STEEL)
		box(Vector3(0,y-.005,z+.009),Vector3(.672,.038,.002),INK)
		for i in 4:
			var x := (i-1.5)*.17
			box(Vector3(x,y+.013,z-.078),Vector3(.155,.004,.143),Color("131733"))
			box(Vector3(x,y+.023,z-.01),Vector3(.136,.024,.008),STEEL)
		for side in [-1,1]:
			cap(Vector3(.342*side,y,z+.01),Vector3(.006,.006,.003),INK)
		if halo:
			face(lit(),local*Vector3(0,y-.034,z+.008),local.basis.x*.72,Vector3.UP*.015,Color("6effff"))
	if halo:
		halo_tower(col)
		return
	var edge := .068 if molded else .013
	for side in [-1,1]:
		var x: float = .357*side
		for z in [-.135,.209]:
			cap(Vector3(x*.9,.046,z),Vector3(.062,.058,.066),TANGERINE if molded else INK)
		var previous := Vector3(x,.09,.262)
		var rear := Vector3(x,.09,-.181)
		for i in range(1,19):
			var t := float(i)/18.
			var y := .09+1.31*sin(t*PI*.5)
			var z := .239*cos(t*PI*.5)
			var current := Vector3(x,y,.024+z+edge*sin(t*PI))
			var back := Vector3(x,y,.024-z*.86)
			var span := (previous.z-rear.z+current.z-back.z)*.5
			var mid := (previous+rear+current+back)*.25
			var paint: Color = col.lerp(WHITE,.35*pow(t,4))
			face(resin() if molded else surface(null),local*mid,-local.basis.z*span*side,Vector3.UP*(y-previous.y+.0004),paint)
			tube(previous,current,.022,paint if molded else STEEL)
			tube(rear,back,.019,STEEL)
			previous = current
			rear = back
		tube(Vector3(x,.098,-.16),Vector3(x,.098,.261),.017)
		if molded:
			tube(Vector3(x,.12,-.102),Vector3(x,1.216,.002),.009,col)
			tube(Vector3(x,.12,.159),Vector3(x,1.188,.09),.009,col)
		else:
			face(surface(null),local*Vector3(.358*side,.59,.03),
				-local.basis.z*.44*side+Vector3.UP*.16*side,Vector3.UP*.07,TANGERINE)
	box(Vector3(0,.438,-.094),Vector3(.691,.656,.04),col.darkened(.35))
	box(Vector3(0,.791,.063),Vector3(.71,.053,.413),STEEL)
	fascia(Vector3(0,.715,.263),.729,.119,.068,col)
	for i in range(-16,17):
		face(surface(null),local*Vector3(i*.017,.712,.265),local.basis.x*.006,Vector3.UP*.045,INK)
	if molded:
		# Open carry handle, silver bezel and exposed screws.
		for i in 36:
			var a := TAU*i/36.
			var b := TAU*(i+1)/36.
			tube(Vector3(.245*cos(a),1.456+.073*sin(a),.027),
				Vector3(.245*cos(b),1.456+.073*sin(b),.027),.031)
		for side in [-1,1]:
			tube(Vector3(side*.231,1.455,.027),Vector3(side*.345,1.352,.027),.038)
			cap(Vector3(side*.302,1.392,.06),Vector3(.011,.011,.005),INK)
	else:
		box(Vector3(0,1.372,.027),Vector3(.714,.034,.041),STEEL)


func halo_tower(col: Color):
	box(Vector3(0,.385,-.018),Vector3(.537,.738,.221),STEEL)
	box(Vector3(0,.42,.099),Vector3(.408,.72,.02),col)
	for side in [-1,1]:
		var x: float = side*.348
		for i in 14:
			var t := i/14.
			var offset := .064*maxf(0.,sin(PI*t*1.39))
			var base := Vector3(x-side*offset,.055+t*1.54,.012)
			var tint := STEEL.darkened(.28*offset/.086)
			box(base,Vector3(.059,.111,.397),tint,Basis(Vector3.BACK,side*.16*cos(t*PI)))
			face(lit(),local*(base+Vector3.BACK*.199),local.basis.x*.011,Vector3.UP*.111,Color("89f5ff"))
		for gap in [0,.032]:
			face(lit(),local*Vector3((.12+gap)*side,.43,.111),local.basis.x*.008,Vector3.UP*.602,Color("87edff"))
	box(Vector3(0,.049,0),Vector3(.738,.093,.421),INK)
	box(Vector3(0,1.465,.015),Vector3(.669,.178,.167),STEEL)
	cap(Vector3(0,1.461,.106),Vector3(.226,.124,.038),col)
	sign_text(Vector3(0,1.461,.146),"RJ",.19,WHITE,true)
	for i in 40:
		var a := TAU*i/40.
		var b := TAU*(i+1)/40.
		tube(Vector3(.217*cos(a),1.461+.115*sin(a),.122),
			Vector3(.217*cos(b),1.461+.115*sin(b),.122),.006,WHITE)


var wordmarks := []


# The fascia, backing plate and rear wall share the actual owner name.
# Fit to measured glyphs so wide letters and long names stay on their board.
static func name_shop(board: Label3D, shop_name: String):
	var caption := shop_name.replace("\n"," ").replace("\r"," ").replace("\t"," ")
	for label in board.get_meta("wordmarks",[board]):
		var width: float = label.get_meta("span",6.)
		var font_height: float = label.get_meta("height",.48)
		var size: Vector2 = label.font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)
		label.pixel_size = minf(font_height/label.font_size,width/maxf(size.x,1.))
		label.text = caption


func wordmark(p: Vector3, height: float, width: float, color: Color) -> Label3D:
	var label := sign_text(p,"Replay Junction",height,color,true)
	label.set_meta("span",width)
	label.set_meta("height",height)
	label.double_sided = false
	wordmarks.append(label)
	return label


func orbits(p: Vector3, radius: float, tint: Color):
	var paper := surface(null)
	for i in 40:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/40.)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/40.)
		var offset := (a+b)*.5
		face(paper,local*(p+radius*offset),local.basis*(b-a)*radius*1.1,local.basis*(-offset)*.008,tint)


func window_promo(x: float, kind: String, premium: bool, luminous: bool):
	var warm := Color("ffdca6")
	var zip := kind=="zip"
	var hardware := "zip" if zip else "gx"
	var game := "kite" if zip else "tide"
	var second := "turbo" if zip else "orbit"
	var tint := Color("6fc42b") if zip else Color("7141a5")
	var base := Vector3(x,0,0)
	# Paper distributor cutouts have no unit, price sticker or focus target.
	for side in [-1,1]:
		var poster := base+Vector3(side*.664,1.682,.102)
		box(poster,Vector3(.881,1.221,.029),NAVY)
		decal(poster+Vector3.BACK*.016,game if side<0 else second,Vector2(.841,1.181))
		for dx in [-.355,.355]:
			tube(poster+Vector3(dx,.61,0),poster+Vector3(dx,1.026,0),.006)
	for side in [-1,1]:
		var post := base+Vector3(1.474*side,1.495,.431)
		box(post,Vector3(.056,2.34,.068),STEEL)
		box(post+Vector3(.005,0,.035),Vector3(.02,2.339,.003),WHITE)
	fascia(base+Vector3(0,.197,.593),3.04,.394,.293,STEEL)
	fascia(base+Vector3(0,.109,.598),3.04,.054,.293,INK)
	fascia(base+Vector3(0,.33,.598),3.04,.035,.293,TANGERINE)
	fascia(base+Vector3(0,2.56,.593),3.04,.224,.293,STEEL)
	for h in [.38,.98]:
		box(base+Vector3(0,h,.295),Vector3(2.82,.041,.513),COBALT if premium else INK)
		fascia(base+Vector3(0,h,.574),2.851,.017,.149,warm if luminous else STEEL,lit() if luminous else null)
	# Platforms face the concourse. The dominant system trades places when
	# the owner changes the window. GX games never accompany Zip hardware.
	for i in 3:
		var unit := base+Vector3((i-1)*.815,.673,.333)
		var cover_id := hardware if i!=1 else ("turbo" if zip else "fury")
		var size := Vector2(.406,.533) if i==1 else Vector2(.709,.502)
		box(unit,Vector3(size.x,size.y,.192),tint)
		decal(unit+Vector3.BACK*.097,cover_id,size)
	if zip:
		for i in 3:
			var shell: Color = [Color("cf59a3"),tint,Color("39b8e4")][i]
			var pos := base+Vector3(.66*(i-1),1.133,.344)
			box(pos,Vector3(.506,.216,.22),shell)
			cap(pos+Vector3.BACK*.085,Vector3(.279,.103,.066),shell)
			box(pos+Vector3.UP*.266,Vector3(.487,.36,.093),shell)
			box(pos+Vector3(0,.27,.05),Vector3(.391,.294,.018),INK)
			decal(pos+Vector3(0,.27,.06),game if i%2 else second,Vector2(.323,.235))
			for size in [Vector3(.09,.03,.016),Vector3(.03,.09,.016)]:
				box(pos+Vector3(-.155,0,.153),size,INK)
			for j in 2:
				cap(pos+Vector3(.12+.054*j,j*.036-.018,.139),Vector3.ONE*.023,INK)
	else:
		# A demo CRT, a boxed console and an enlarged pad blister.
		var tv := base+Vector3(0,1.357,.309)
		box(tv,Vector3(.787,.684,.344),STEEL)
		box(tv+Vector3(0,.043,.179),Vector3(.694,.529,.063),INK)
		decal(tv+Vector3(0,.043,.212),game,Vector2(.635,.478))
		for i in 6:
			box(tv+Vector3(-.074+.033*i,-.276,.177),Vector3(.021,.018,.024),INK)
		for side in [-1,1]:
			var pack := tv+Vector3(.855*side,-.027,.016)
			box(pack,Vector3(.667,.622,.25),tint)
			decal(pack+Vector3.BACK*.126,hardware if side==-1 else "pad",Vector2(.666,.62))
	if luminous:
		for j in [-1,0,1]:
			cap(base+Vector3(j*.828,2.45,.364),Vector3(.087,.041,.086),INK)
			face(lit(),local*(base+Vector3(j*.828,2.407,.364)),local.basis.x*.126,local.basis.z*.127,warm)
	face(resin(),local*(base+Vector3(0,1.424,.561)),local.basis.x*2.916,Vector3.UP*2.043,Color("c3d9fc",.22))


func frontage(signed: bool, luminous: bool) -> Label3D:
	var light := Color("ffeccb")
	for side in [-1,1]:
		window_promo(side*2.84,"zip" if (side>0)==(design.get("window","gx")=="gx") else "gx",signed,luminous)
		for j in [1.246,4.389]:
			var post := Vector3(side*j,1.33,.289)
			box(post,Vector3(.138,2.66,.59),INK)
			tube(post+Vector3(0,-1.33,.31),post+Vector3(0,1.33,.31),.083)
			if luminous:
				face(lit(),local*(post+Vector3(0,0,.395)),local.basis.x*.019,Vector3.UP*2.66,light)
	fascia(Vector3(0,3.055,.68),8.91,.809,.466,COBALT if signed else NAVY)
	for y in [2.703,3.401]:
		fascia(Vector3(0,y,.697),8.926,.102,.466,STEEL)
		fascia(Vector3(0,y+.013,.7),8.935,.016,.466,WHITE)
	fascia(Vector3(0,2.769,.687),8.91,.036,.466,TANGERINE,lit() if luminous else null)
	box(Vector3(0,2.686,.303),Vector3(8.4,.069,.712),STEEL)
	var mark: Label3D
	if signed:
		var p := Vector3(-.161,3.065,.77)
		orbits(Vector3(-3.522,3.055,.685),.265,Color("6e87ee"))
		orbits(Vector3(-3.319,3.149,.685),.119,Color("6e87ee"))
		wordmark(p+Vector3(.027,-.019,-.067),.495,5.99,INK)
		mark = wordmark(p,.495,5.99,light)
		arrows(Vector3(2.144,3.08,.756),.409)
	else:
		box(Vector3(0,3.066,.707),Vector3(4.772,.492,.022),WHITE)
		mark = wordmark(Vector3(0,3.066,.723),.375,4.13,INK)
		for side in [-1,1]:
			for edge in [-1,1]:
				box(Vector3(2.314*side,3.064+.19*edge,.729),Vector3(.265,.068,.007),
					Color("d8b57c"),Basis(Vector3.BACK,side*edge*.61))
	if luminous:
		for i in range(-4,5):
			face(lit(),local*Vector3(i*.904,2.644,.444),local.basis.x*.141,local.basis.z*.127,light)
		fascia(Vector3(0,3.324,.686),8.91,.025,.466,Color("83bcff"),lit())
	mark.set_meta("wordmarks",wordmarks)
	name_shop(mark,"Replay Junction")
	return mark


# Bent laminate millwork on a rounded rectangular footprint. The face strips
# are independent of the flat top so the glass showcase stays open inside.
func millwork(y: float, width: float, depth: float, height: float, radius: float, color: Color, top := false):
	var tool := surface(null)
	var across := width*.5-radius
	var length := depth*.5-radius
	var center := Vector3.UP*y
	var rise := Vector3.UP*height
	for side in [-1,1]:
		face(tool,local*(center+Vector3.BACK*depth*.5*side),local.basis.x*across*2*side,rise,color)
		face(tool,local*(center+Vector3.RIGHT*width*.5*side),-local.basis.z*length*2*side,rise,color)
		if top:
			face(tool,local*Vector3(0,y+height*.5,side*(length+radius*.5)),local.basis.x*across*2,-local.basis.z*radius,color)
		for end in [-1,1]:
			var corner := center+Vector3(side*across,0,end*length)
			for i in 8:
				var a  : Vector3 = Vector3.BACK.rotated(Vector3.UP,side*end*PI*i/16.)*radius*end
				var b  : Vector3 = Vector3.BACK.rotated(Vector3.UP,side*end*PI*(i+1)/16.)*radius*end
				var shine := color.lerp(WHITE,.38*pow(sin(i*PI/6.),6))
				face(tool,local*(corner+(a+b)*.5),local.basis*(b-a)*side*end,rise,shine)
				if top:
					tool.set_color(color)
					tool.set_normal(Vector3.UP)
					for vertex in [Vector3.ZERO,a,b] if side*end>0 else [Vector3.ZERO,b,a]:
						tool.add_vertex(local*(corner+rise*.5+vertex))
	if top:
		face(tool,local*(center+rise*.5),local.basis.x*width,-local.basis.z*length*2,color)


func counter_millwork(fitted: bool, wood: bool):
	var body := Color("b2b8cd") if fitted else Color("727c99")
	var top := Color("bc805d") if wood else Color("606ba2")
	millwork(.081,3.69,.824,.162,.228,INK)
	millwork(.144,3.741,.873,.041,.236,STEEL)
	millwork(.314,3.775,.896,.32,.241,body)
	millwork(.461,3.815,.916,.062,.261,TANGERINE,true)
	millwork(.505,3.815,.916,.034,.261,STEEL,true)
	for side in [-1,1]:
		for i in 6:
			for j in 55:
				face(surface(null),local*Vector3((j-27)*.056,.199+.039*i,side*.449),local.basis.x*side*.023,Vector3.UP*.016,NAVY)
	millwork(.714,3.539,.649,.413,.161,NAVY)
	for i in range(-4,5):
		var x := .346*i
		if fitted:
			var product: String = ["zip","pad","card","orbit","pet","apad","turbo","tide","fury"][i+4]
			box(Vector3(x,.699,.375),Vector3(.228,.315,.076),COBALT)
			decal(Vector3(x,.699,.414),product,Vector2(.217,.301))
		else:
			box(Vector3(x,.705,.339),Vector3(.239,.359,.091),COBALT)
			face(surface(null),local*Vector3(x,.707,.386),local.basis.x*.212,Vector3.UP*.354,Color("314cb5"))
		box(Vector3(x+.163,.705,.415),Vector3(.024,.38,.074),STEEL)
	var glass := resin()
	face(glass,local*Vector3(0,.707,.455),local.basis.x*3.266,Vector3.UP*.369,Color("92befa",.36 if fitted else .68))
	for side in [-1,1]:
		face(surface(null),local*Vector3(0,.713,side*.446),local.basis.x*(-side)*3.247,Vector3.UP*.389,NAVY)
		tube(Vector3(side*1.741,.52,.306),Vector3(side*1.741,.911,.306),.056)
		face(glass,local*Vector3(side*1.879,.711,0),-local.basis.z*.482*side,Vector3.UP*.393,Color("6374df",.65))
		# Rolled silver uprights at either end of the glass.
		for i in 6:
			var corner := Vector3(1.624*side,.708,.197)
			var a := Vector3.BACK.rotated(Vector3.UP,side*PI*i/12.)*.258
			var b := Vector3.BACK.rotated(Vector3.UP,side*PI*(i+1)/12.)*.258
			face(glass,local*(corner+(a+b)*.5),local.basis*(b-a)*side,Vector3.UP*.389,Color("617cfc",.74))
	millwork(.905,3.818,.927,.026,.264,COBALT)
	millwork(.927,3.846,.94,.018,.272,TANGERINE)
	millwork(.961,3.87,1.029,.058,.284,STEEL)
	millwork(.994,3.871,1.03,.029,.285,top,true)
	if fitted:
		face(lit(),local*Vector3(0,.896,.456),local.basis.x*3.24,Vector3.UP*.012,Color("92deff"))
