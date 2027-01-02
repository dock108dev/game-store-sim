extends "res://first_person/fixtures.gd"
## Formed sheet metal, acrylic, bent tube and edge lighting. Keep the geometry
## in the same local frame and material batches as the rest of each fixture.
const Parts = preload("res://first_person/shopper_part.gd")
const NAVY = Color("101d50")
const COBALT = Color("183dc5")
const TANGERINE = Color("ff721c")
const STEEL = Color("c7c7d4")
const FINISHES = {"cobalt":COBALT,"jade":Color("03c275"),"plum":Color("8539c4"),"orange":TANGERINE}
var design := {}
var wordmarks := []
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
			var tint := color.lerp(WHITE,.29*pow(absf(sin(PI*i/9.)),6)).darkened(.24*pow(absf(sin(PI*i/6.)),2))
			face(tool,local*(center+(a+b)*.5),local.basis*((b-a)*side),up,tint)
	face(tool,local*p,local.basis.x*flat*2,up,color)


func decal(p: Vector3, product: String, size: Vector2):
	var panel := package_art(product)
	print_face(p,size,panel[0],panel[1])


func triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color):
	tool.set_normal(local.basis*((c-a).cross(b-a)).normalized())
	tool.set_color(tint)
	tool.set_uv(Vector2.ZERO)
	tool.add_vertex(local*a)
	tool.set_uv(Vector2.RIGHT)
	tool.add_vertex(local*b)
	tool.set_uv(Vector2.UP)
	tool.add_vertex(local*c)


# Sweep a smooth closed ring around the carry handle or illuminated badge.
func bezel(p: Vector3, width: float, height: float, thickness: float, col: Color):
	var start := metal.vertices.size()
	for i in 40:
		var t := TAU*i/40.
		var center := p+Vector3(width*cos(t),height*sin(t),0)
		var out := Vector3(height*cos(t),width*sin(t),0).normalized()
		for j in 8:
			var a := j*PI*.25
			var n := out*cos(a)+Vector3.BACK*sin(a)
			metal.vertices.append(local*(center+n*thickness))
			metal.normals.append(local.basis*n)
			metal.colors.append(col)
			var current := start+8*i
			var next := start+8*((i+1)%40)
			var k := (j+1)%8
			metal.indices.append_array([current+j,current+k,next+j,current+k,next+k,next+j])


func arrows(p: Vector3, size: float):
	for i in 2:
		var center := p+Vector3.RIGHT*.62*size*i
		triangle(lit(),center+Vector3.UP*.5*size,center+Vector3.RIGHT*.62*size,center+Vector3.DOWN*.5*size,TANGERINE)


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
			if molded:
				var rib := Vector3(-side*.01,0,.019)
				tube(previous+rib,current+rib,.0036,paint.lerp(WHITE,.72))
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
	if molded:
		millwork(.132,.719,.399,.07,.073,STEEL,true)
		millwork(.176,.719,.399,.02,.073,TANGERINE)
		for i in range(3):
			var x := (i-1)*.146
			face(resin(),local*Vector3(x,.406,.188),local.basis.x*.141,Vector3.UP*.451,col)
		for side in [-1,1]:
			tube(Vector3(.274*side,.166,.145),Vector3(.274*side,.688,.145),.019,col)
			tube(Vector3(.245*side,.166,.145),Vector3(.245*side,.688,.145),.004,STEEL)
	else:
		var center := Vector3(0,.407,-.071)
		arrows(center+Vector3.LEFT*.1,.179)
	box(Vector3(0,.791,.063),Vector3(.71,.053,.413),STEEL)
	fascia(Vector3(0,.715,.263),.729,.119,.068,col)
	for i in range(-16,17):
		face(surface(null),local*Vector3(i*.017,.712,.265),local.basis.x*.006,Vector3.UP*.045,INK)
	if molded:
		# Open carry handle, silver bezel and exposed screws.
		bezel(Vector3(0,1.456,.027),.245,.073,.034,STEEL)
		for side in [-1,1]:
			tube(Vector3(side*.231,1.455,.027),Vector3(side*.345,1.352,.027),.038)
			cap(Vector3(side*.302,1.392,.06),Vector3(.011,.011,.005),INK)
	else:
		box(Vector3(0,1.372,.027),Vector3(.714,.034,.041),STEEL)


func halo_tower(col: Color):
	box(Vector3(0,.385,-.018),Vector3(.537,.738,.221),STEEL)
	box(Vector3(0,.42,.099),Vector3(.408,.72,.02),col)
	for side in [-1,1]:
		# A tapered fin, curved in two axes, clears the outermost game.
		var last := Vector3(side*.351,.018,.271)
		for i in range(1,25):
			var t := float(i)/24.
			var inset := .074*sin(t*PI/.54) if t<.54 else 0.
			var bow := .096*sin(t*PI)
			var point := Vector3((.351-inset)*side,.018+t*1.561,.271-bow)
			var center := (point+last)*.5
			var across := local.basis.x
			var delta := local.basis*(point-last)
			var tint := STEEL.darkened(.24*sin(PI*t))
			for edge in [-1,1]:
				var sidewall := center+Vector3(.023*edge,0,-(center.z+.176)*.5)
				face(surface(null),local*sidewall,-local.basis.z*edge*(center.z+.176),delta,tint)
				face(surface(null),local*(center+Vector3(.015*edge,0,0)),across*.019,delta,STEEL if edge==1 else WHITE)
			face(lit(),local*center,across*.013,delta,Color("79ffff"))
			tube(last+Vector3(.013*side,0,0),point+Vector3(.013*side,0,0),.007,col)
			last = point
		for gap in [0,.032]:
			face(lit(),local*Vector3((.12+gap)*side,.43,.111),local.basis.x*.008,Vector3.UP*.602,Color("87edff"))
	millwork(.049,.738,.421,.093,.038,INK,true)
	box(Vector3(0,1.465,.015),Vector3(.669,.178,.167),STEEL)
	cap(Vector3(0,1.461,.106),Vector3(.226,.124,.038),col)
	sign_text(Vector3(0,1.461,.146),"RJ",.19,WHITE,true)
	bezel(Vector3(0,1.461,.122),.217,.115,.008,WHITE)


# The fascia, backing plate and rear wall share the actual owner name.
# Fit to measured glyphs so wide letters and long names stay on their board.
static func name_shop(board: Label3D, shop_name: String):
	var caption := shop_name.replace("\n"," ").replace("\r"," ").replace("\t"," ")
	for label in board.get_meta("wordmarks",[board]):
		var width: float = label.get_meta("span",6.)
		var font_height: float = label.get_meta("height",.48)
		var display := caption
		if caption.length()>30:
			var middle := caption.length()/2
			# Keep ordinary words together where possible. Very long unbroken
			# names still fit on two centered lines.
			var split := middle
			for j in range(1+middle/3):
				if caption[middle-j]==" ":
					split = middle-j
					break
				if caption[middle+j]==" ":
					split = middle+j
					break
			display = caption.left(split).strip_edges()+"\n"+caption.substr(split).strip_edges()
			font_height *= .42
		var size: Vector2 = label.font.get_multiline_string_size(display,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)
		label.pixel_size = minf(font_height/label.font_size,width/maxf(size.x,1.))
		label.text = display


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


# Bake the specular streaks into the polished sign and the kick plates.
# This costs one strip of vertices, independent of the WebGL light limit.
func lacquer(p: Vector3, width: float, height: float, paint: Color, gloss: float):
	var tool := lit()
	tool.set_normal(local.basis.z)
	var strips := ceili(width*12)
	for i in strips:
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
			var u: float = (i+uv.x)/strips
			var x := (u-.5)*width
			var sheen := pow(absf(sin(x*3.31)),12)+.52*pow(absf(cos(x*4.62)),18)
			var tint := paint.darkened(.26*uv.y+.19*pow(sin(x*5.1),2))
			tool.set_color(tint.lerp(WHITE,gloss*sheen))
			tool.set_uv(uv)
			tool.add_vertex(local*(p+Vector3(x,(.5-uv.y)*height,0)))


func window_promo(x: float, kind: String, premium: bool, luminous: bool):
	var warm := Color("ffdeb3")
	var zip := kind=="zip"
	var hardware := "zip" if zip else "gx"
	var game := "kite" if zip else "tide"
	var second := "turbo" if zip else "orbit"
	var tint := Color("6fc42b") if zip else Color("7141a5")
	var base := Vector3(x,0,0)
	# Paper distributor cutouts have no unit, price sticker or focus target.
	for side in [-1,1]:
		if not (premium or luminous) and side!=signf(x): continue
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
	if premium or luminous:
		lacquer(base+Vector3(0,.224,.596),2.454,.173,STEEL,.26)
		lacquer(base+Vector3(0,2.56,.596),2.454,.224,STEEL,.27)
		for i in range(-27,28):
			for j in [-1,0,1]:
				face(surface(null),local*(base+Vector3(i*.043,2.56+.036*j,.601)),local.basis.x*.016,Vector3.UP*.014,INK)
	if luminous:
		for y in [.362,2.451]:
			fascia(base+Vector3(0,y,.617),3.04,.023,.293,warm,lit())
	for h in [.38,.98]:
		box(base+Vector3(0,h,.295),Vector3(2.82,.041,.513),COBALT if premium else INK)
		fascia(base+Vector3(0,h,.574),2.851,.017,.149,warm if luminous else STEEL,lit() if luminous else null)
	# Platforms face the concourse. The dominant system trades places when
	# the owner changes the window. GX games never accompany Zip hardware.
	for i in 3:
		if not (premium or luminous) and i==2: continue
		var unit := base+Vector3((i-1)*.815,.673,.333)
		var cover_id := hardware if i!=1 else ("turbo" if zip else "fury")
		var size := Vector2(.406,.533) if i==1 else Vector2(.709,.502)
		box(unit,Vector3(size.x,size.y,.192),tint)
		decal(unit+Vector3.BACK*.097,cover_id,size)
	if not (premium or luminous):
		# Distributor flats on the original shelf. No demo gear until
		# the player invests in window fittings.
		var placard := base+Vector3(-signf(x)*.58,1.358,.31)
		box(placard,Vector3(1.067,.749,.037),WHITE)
		decal(placard+Vector3.BACK*.021,hardware,Vector2(1.018,.701))
	elif zip:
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
	for streak in [-.925,.827]:
		for shift in [.0,.137]:
			face(resin(),local*(base+Vector3(streak+shift,1.424,.565)),local.basis.x*(.11 if shift==0 else .034),
				Vector3.UP*2.036+local.basis.x*.583,Color("fff9f2",.32))
	if luminous:
		for dx in [-1.34,1.34]:
			face(lit(),local*(base+Vector3(dx,1.424,.562)),local.basis.x*.016,Vector3.UP*2.044,warm)


func frontage(signed: bool, luminous: bool, expanded: bool) -> Label3D:
	var light := Color("ffeccb")
	for side in [-1,1]:
		window_promo(side*2.84,"zip" if (side>0)==(design.get("window","gx")=="gx") else "gx",signed,luminous)
		if expanded:
			# The lease includes new overhead window rails. Keep the
			# lettering on the outside of the lintel, clear of the doorway.
			var zip: bool = (side>0)==(design.get("window","gx")=="gx")
			var rail := Vector3(side*2.84,2.54,.631)
			var paint := Color("2c803f") if zip else Color("472482")
			lacquer(rail,2.57,.31,paint,.21 if luminous else .055)
			sign_text(rail+Vector3.BACK*.009,"Zip Pocket" if zip else "GX Console",.214,light,true).double_sided = false
			for end in [-1,1]:
				box(rail+Vector3(1.24*end,0,.008),Vector3(.031,.307,.01),TANGERINE)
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
		lacquer(Vector3(0,3.054,.682),7.967,.574,Color("192fba") if luminous else Color("132780"),.13 if luminous else .055)
		orbits(Vector3(-3.522,3.055,.685),.265,Color("6e87ee"))
		orbits(Vector3(-3.319,3.149,.685),.119,Color("6e87ee"))
		wordmark(p+Vector3(.023,-.018,-.043),.495,4.35,INK)
		wordmark(p+Vector3(.011,-.009,-.017),.495,4.35,Color("fe9536") if luminous else Color("706687"))
		mark = wordmark(p,.495,4.35,light if luminous else WHITE)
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
			cap(Vector3(i*.896,2.658,.548),Vector3(.083,.062,.089),light)
			face(lit(),local*Vector3(i*.896,2.626,.615),local.basis.x*.087,Vector3.UP*.047,light)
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
				var a: Vector3 = Vector3.BACK.rotated(Vector3.UP,side*end*PI*i/16.)*radius*end
				var b: Vector3 = Vector3.BACK.rotated(Vector3.UP,side*end*PI*(i+1)/16.)*radius*end
				var shine := color.lerp(WHITE,.38*pow(absf(sin(i*PI/6.)),6))
				face(tool,local*(corner+(a+b)*.5),local.basis*(b-a)*side*end,rise,shine)
				if top:
					var point := corner+rise*.5
					if side*end>0:
						triangle(tool,point,point+b,point+a,color)
					else:
						triangle(tool,point,point+a,point+b,color)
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
