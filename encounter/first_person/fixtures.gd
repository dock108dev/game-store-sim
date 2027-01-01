extends RefCounted
## One surface per texture for static shop fittings, including the slatwall
## hardware and rows of stock. +Z is the local customer-facing side.
static var products := preload("res://first_person/catalog.gd").products()
# Artwork addresses belong to the physical print run, never to market order.
# Rows of four across each 4 × 3 master. The supplier, case, counter, windows
# and inspection view sample the exact same rectangle for a given product.
const SHEETS = [
	preload("res://first_person/boxes_gx.png"),
	preload("res://first_person/boxes_zip_arc.png"),
	preload("res://first_person/boxes_gear.png"),
	preload("res://first_person/boxes_counter.png"),
]
const PANELS = [
	"curb","tide","orbit","signal",
	"rally","fury","street","glass",
	"skate","bug","nova","reef",

	"kite","worm","pearl","camp",
	"turbo","comet","ring","grid",
	"pet","ash","lake","vector",

	"pad","card","av","power",
	"tap","stick","wheel","cloth",
	"case","stand","light","cells",

	"gx","arc","zip","wallet",
	"apad","acard","remote","aav",
	"guide","guide2","guide3","zine",
]
const ACCENTS = {"GX":Color("f79927"),"Arc":Color("5ef7ff"),"Zip":Color("c5fc3d")}
const SHELLS = {"GX":Color("36126a"),"Arc":Color("085674"),"Zip":Color("d13b1f")}
const TAGLINES = {
	"curb":"RUN THE CITY", "tide":"CHART A NEW SEA", "orbit":"INTO ORBIT",
	"fury":"FIGHT TO THE TOP", "gx":"ONE PAD + POWER + AV", "card":"8 MB MEMORY",
	"pad":"SPARE PAD", "signal":"LIGHT THE WAY", "rally":"BEAT THE CLOCK",
	"arc":"ONE PAD + POWER + AV", "zip":"AA PAIR INCLUDED", "acard":"4 MB MEMORY",
	"street":"OWN THE PITCH", "glass":"AWAKEN THE WINGS", "skate":"RIDE THE AIRWAVES",
	"bug":"LEAD THE PARADE", "nova":"DEFEND THE FLEET", "reef":"DIVE INTO DANGER",
	"kite":"SPECIAL DELIVERY", "worm":"ALL ABOARD", "pearl":"FIND THE TREASURE",
	"camp":"BENEATH THE STARS", "turbo":"FLY THE RINGS", "comet":"COOK IN ORBIT",
	"ring":"TAKE THE BELT", "grid":"POLE POSITION", "pet":"FETCH THE STARS",
	"ash":"FORGE A LEGEND", "lake":"RULE THE COURT", "vector":"NEXT STOP",
	"guide":"CHARTS AND SECRETS", "guide2":"THE LIGHTHOUSE FILES", "guide3":"UNDERWATER MAPS",
	"zine":"JANUARY 2003", "cloth":"CLOTH AND SPRAY", "wallet":"HOLDS 12 DISCS",
}
const COVERS = preload("res://first_person/covers.res")

const WALL = preload("res://first_person/mural.png")
const SURFACES = preload("res://first_person/surfaces.res")
const COUNTER = Rect2(.506,.006,.485,.483)
# Blank kraft paper from the carton. Leave a margin for filtering.
const KRAFT = Rect2(.054,.521,.13,.061)
const AD = Rect2(.507,.506,.487,.487)
const WHITE = Color("fff9e6")
const INK = Color("172134")
const YELLOW = Color("ffcc38")
const RED = Color("ee4625")
const METAL = Color("adb5be")
const FULL = Rect2(0, 0, 1, 1)
var parent: Node3D
var local := Transform3D.IDENTITY
var batches := {}
var bold := FontVariation.new()


func _init(node: Node3D):
	parent = node
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.8


func at(pos := Vector3.ZERO, yaw := 0.0):
	local = Transform3D(Basis(Vector3.UP, yaw), pos)


# Fixture surfaces differ by vertex color and a fixed set of shop sheets.
# Keep transforms and geometry per copy for picking and handoffs, but let
# the renderer sort matching materials together across the whole shop.
static var _sheets := {}
static var _patches := {}


static func sheet(texture: Texture2D) -> StandardMaterial3D:
	if _sheets.has(texture):
		return _sheets[texture]
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = .89
	# Never keep a generated texture or viewport alive beyond its scene.
	if not texture or not texture.resource_path.is_empty():
		_sheets[texture] = mat
	return mat


func surface(texture) -> SurfaceTool:
	if not batches.has(texture):
		var tool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(sheet(texture))
		batches[texture] = tool
	return batches[texture]


func finish():
	var mesh = ArrayMesh.new()
	for batch in batches.values():
		batch.commit(mesh)
	var node = MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	batches.clear()


func face(t: SurfaceTool, pos: Vector3, x: Vector3, y: Vector3, col: Color, uv := FULL):
	t.set_normal(x.cross(y).normalized())
	t.set_color(col)
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ONE, Vector2.DOWN, Vector2.ZERO]:
		t.set_uv(uv.position + uv.size * corner)
		t.add_vertex(pos + x * (corner.x - .5) + y * (.5 - corner.y))


func box(p: Vector3, size: Vector3, col: Color, tilt := Basis.IDENTITY):
	var t = surface(null)
	var base = local.basis * tilt
	var x = base.x * size.x
	var y = base.y * size.y
	var z = base.z * size.z
	p = local * p
	face(t, p + z*.5, x, y, col)
	face(t, p - z*.5, -x, y, col)
	face(t, p + x*.5, -z, y, col)
	face(t, p - x*.5, z, y, col)
	face(t, p + y*.5, x, -z, col)
	face(t, p - y*.5, x, z, col.darkened(.22))


func countertop(p: Vector3, size: Vector2):
	face(surface(SURFACES),local*p,local.basis.x*size.x,-local.basis.z*size.y,Color.WHITE,COUNTER)
	for z in [-1,1]:
		box(p+Vector3(0,-.021,z*size.y*.5),Vector3(size.x,.033,.012),Color("de9756"))
		box(p+Vector3(0,-.046,z*size.y*.5),Vector3(size.x,.01,.012),Color("904831"))
		box(p+Vector3(0,-.004,z*size.y*.5),Vector3(size.x,.009,.012),Color("ffcf8a"))


func carton():
	var paper := surface(SURFACES)
	var ink := surface(null)
	var tape := Color("a36535")
	for side in [-1,1]:
		face(paper,local*Vector3(0,.157*side,0),local.basis.x*.408,-local.basis.z*.366*side,Color.WHITE,KRAFT)
		face(paper,local*Vector3(0,0,.183*side),local.basis.x*.408*side,local.basis.y*.314,Color.WHITE,KRAFT)
		face(paper,local*Vector3(.204*side,0,0),-local.basis.z*.366*side,local.basis.y*.314,Color.WHITE,KRAFT)
		box(Vector3(0,.105,.184*side),Vector3(.07,.105,.002),tape)
		# A pair of upright arrows printed on each short end.
		var across: Vector3 = -local.basis.z*side
		var up := local.basis.y
		var center := local*Vector3(.205*side,0,0)
		face(ink,center-up*.084,across*.185,up*.014,INK)
		for offset in [-.045,.045]:
			var base: Vector3 = center+across*offset
			face(ink,base,across*.019,up*.128,INK)
			for tip in [-1,1]:
				face(ink,base+across*tip*.017+up*.052,
					(across+up*tip)*.009,(up-across*tip)*.04,INK)
	box(Vector3(0,.158,0),Vector3(.07,.003,.366),tape)
	box(Vector3(0,.16,0),Vector3(.003,.001,.366),Color("75472e"))
	# A fictional store waybill and decorative bars with no tracking data.
	box(Vector3(-.103,0,.185),Vector3(.167,.183,.003),WHITE)
	box(Vector3(-.103,.079,.187),Vector3(.167,.025,.002),Color("057573"))
	sign_text(Vector3(-.103,.025,.189),"REPLAY\nJUNCTION",.026,INK,true)
	for i in 20:
		face(ink,local*Vector3(-.169+i*.007,-.05,.188),
			local.basis.x*(.005 if i%3 else .002),local.basis.y*.042,INK)
	box(Vector3(.119,-.055,.185),Vector3(.129,.056,.003),RED,Basis(Vector3.BACK,.17))


func print_face(p: Vector3, size: Vector2, image: Texture2D, region := FULL, tint := Color.WHITE):
	face(surface(image), local * p, local.basis.x * size.x, local.basis.y * size.y, tint, region)


static func cover(index: int) -> Rect2:
	return Rect2((index % 3)/3.0 + .002, floorf(index/3.0)*.5 + .003, .329, .493)


func sign_text(p: Vector3, words: String, height: float, col := WHITE, italic := false) -> Label3D:
	var label = Label3D.new()
	label.font = bold
	label.font_size = 80
	label.pixel_size = height / 80.0
	label.outline_size = 0
	label.text = words
	label.modulate = col
	label.transform = local.translated_local(p)
	if italic:
		label.transform = label.transform * Transform3D(Basis(Vector3.RIGHT, Vector3(.19,1,0), Vector3.BACK), Vector3.ZERO)
	parent.add_child(label)
	return label


static func sleeve(product: String) -> Texture2D:
	return SHEETS[PANELS.find(product)/12]


static func region(product: String) -> Rect2:
	var index := PANELS.find(product)
	var cell := index%12
	var row := cell/4
	# The counter sheet has taller console boxes and shorter magazines.
	var cuts := [0,441,848,1254] if index>=36 else [0,418,836,1254]
	# Stay inside the keylines when the renderer filters adjacent pixels.
	return Rect2((cell%4)*.25, cuts[row]/1254.0, .25, (cuts[row+1]-cuts[row])/1254.0).grow(-.0016)


static func package_art(product: String) -> Array:
	return [sleeve(product),region(product)]


static func footprint(product: String) -> int:
	return products[product].width


static func unit(item: Dictionary, for_sale := true) -> Node3D:
	var price: int = item.get("price",0)
	var tag := "$%.2f"%(price*.01) if price and for_sale else ""
	return make_case(item.product,tag,item.get("kind","new")=="used",item.get("condition","good"),item.get("variant",{}))


# The same edition and condition marks are used on the rack, at inspection
# and at the till. Unknown tournament stock has no implied release or seal.
static func jacket(v: Dictionary) -> String:
	if v.inaugural: return "CUP 1/1"
	if v.serial: return "#%02d/%02d" % [v.serial,v.run]
	if v.edition in ["Promo","Demo"]: return v.edition.to_upper()
	if v.printing == 1: return "1ST PRINT"
	if v.printing == 2: return "REISSUE"
	return "PRINT %d"%v.printing if v.printing else "UNKNOWN"


static func binding(v: Dictionary, wear: String) -> String:
	if not v.printing: return ""
	if v.seal: return "SEALED"
	if wear in ["worn","fair"]: return "OPEN / "+wear.to_upper()
	return "OPEN" if v.manual else "NO MANUAL"


static func jacket_ink(v: Dictionary) -> Color:
	if v.serial or v.inaugural: return Color("f4b153")
	if v.printing == 2: return Color("99e1df")
	return WHITE


# The paper jacket sits inside a moulded rim. Chamfers catch light as
# the copy turns, without a transparent second shell or another draw.
func clamshell(shell: Color, half: float, depth: float):
	var h := .099
	var lip := .0018
	var ink := surface(null)
	box(Vector3.ZERO,Vector3(half*2,h*2,depth*2-lip*2),shell)
	for side in [-1,1]:
		var z: float = (depth-lip*.5)*side
		var top := Vector3.RIGHT*(half*2-lip)
		var edge := Vector3.UP*(h*2-lip)
		var dz: Vector3 = Vector3.BACK*lip*side
		for end in [-1,1]:
			face(ink,Vector3(0,end*(h-lip*.5),z),top*side,
				(Vector3.UP-dz*end/lip)*lip,shell.lightened(.19))
			face(ink,Vector3(end*(half-lip*.5),0,z),
				(Vector3.RIGHT*lip-dz*end)*side,edge,shell.lightened(.1))
		face(ink,Vector3(0,0,depth*side),Vector3.RIGHT*(half-lip)*2*side,
			Vector3.UP*(h-lip)*2,shell)
	# Exposed page split on the opening side, two catches and hinge knuckles.
	face(ink,Vector3(half+.0001,0,0),Vector3.FORWARD*.002,Vector3.UP*.195,Color("090b15"))
	for side in [-1,1]:
		box(Vector3(half,.068*side,0),Vector3(.001,.017,.005),shell.lightened(.17))
		box(Vector3(-half,.083*side,0),Vector3(.001,.022,.015),shell.lightened(.14))
		face(ink,Vector3(side*(half-.002),0,depth+.0003),
			Vector3.RIGHT*.001,Vector3.UP*.187,Color("8592a2"))
	for i in 3:
		face(ink,Vector3(-half-.0002,.065-i*.004,0),Vector3.BACK*.013,Vector3.UP*.002,
			[RED,YELLOW,WHITE][i])


func jacket_back(product: String):
	# Two cropped details from this title's own print sheet.
	var uv := region(product)
	var stock := sleeve(product)
	for i in 2:
		var pos := Vector3(-.032+i*.064,-.028,.001)
		box(pos,Vector3(.061,.036,.0006),WHITE)
		var inset := Rect2(uv.position+uv.size*Vector2(.08+i*.43,.48+i*.16),uv.size*Vector2(.39,.18))
		print_face(pos+Vector3.BACK*.0005,Vector2(.058,.033),stock,inset)
	face(surface(null),local*Vector3(0,-.05,.001),local.basis.x*.125,local.basis.y*.002,YELLOW)


# Identical shelf lettering can share the original shaped glyph mesh.
# All sign_text labels use the same typeface, weight and font size.
class ShelfPrint extends MultiMeshInstance3D:
	var labels: Array

	func setup(copies: Array):
		labels = copies
		cast_shadow = labels[0].cast_shadow
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.instance_count = labels.size()
		for label in labels:
			label.hide()
			var item = label.get_parent()
			if item is ShelfCase and self not in item.print_runs:
				item.print_runs.append(self)
		refresh()

	func refresh():
		# The first label owns this RID. Rebind before that copy leaves.
		var mesh: RID = RID() if labels.is_empty() else labels[0].get_base()
		RenderingServer.multimesh_set_mesh(multimesh.get_rid(),mesh)
		multimesh.visible_instance_count = labels.size()
		for i in labels.size():
			var label: Label3D = labels[i]
			var item := label.get_parent()
			var pose := label.transform
			if item is ShelfCase: pose = item.transform*pose
			multimesh.set_instance_transform(i,pose)

	func release(item):
		for label in labels.duplicate():
			if label.get_parent()==item:
				label.show()
				labels.erase(label)
		refresh()


static func print_labels(stock: Node3D, labels: Array):
	var groups := {}
	for label in labels:
		var key := [label.text,label.pixel_size,label.modulate]
		if not groups.has(key): groups[key]=[]
		groups[key].append(label)
	for copies in groups.values():
		if copies.size()<2: continue
		var run := ShelfPrint.new()
		stock.add_child(run)
		run.setup(copies)


# Cull only printing fully occluded by the opaque case itself. Restoring
# visibility on reparent keeps all five labels available during handoffs.
class ShelfCase extends Node3D:
	var rack := Transform3D.IDENTITY
	var print_runs := []
	var back: Array[Label3D] = []
	var checked := false
	var hidden := false
	var last_eye := Vector3.INF

	func _exit_tree():
		restore_print()

	func restore_print():
		if print_runs:
			for run in print_runs:
				if is_instance_valid(run): run.release(self)
			print_runs.clear()
		last_eye = Vector3.INF
		_hide_back(false)

	func _hide_back(value: bool):
		if hidden == value: return
		hidden = value
		for label in back: label.visible = not value

	func update_print(eye: Vector3):
		if transform != rack:
			restore_print()
			return
		# A temporary camera can see the back but the case has not moved.
		if eye == Vector3.INF:
			last_eye = Vector3.INF
			_hide_back(false)
			return
		if eye == last_eye: return
		if not checked:
			# Check shaped glyph bounds once. Leave any overflow visible.
			var depth: float = get_meta("half_depth")
			var safe := AABB(Vector3(-.061,-.088,-depth-.0025),Vector3(.122,.176,.0025))
			back.clear()
			for child in get_children():
				if child is Label3D and child.basis.z.z < -.99:
					var bounds: AABB = child.transform*child.get_aabb()
					if bounds.size.x <= 0 or bounds.size.y <= 0: return
					if safe.encloses(bounds): back.append(child)
			checked = true
		last_eye = eye
		# The narrowest flat back face extends to ±70.7 and ±97.2 mm.
		# At most 2.5 mm to that face times a ray slope of 3 + 88/250
		# shifts a glyph <8.4 mm, inside the 9.2 mm minimum margin.
		var p := to_local(eye)
		_hide_back(p.z > .25 and 3*p.z > maxf(absf(p.x),absf(p.y)))


# A card with a punched hanger and a bevelled vacuum-formed blister. Keep
# the clear rim in the opaque batch so full shelves never need alpha sorting.
func blister(panel: Array, depth: float, shell: Color):
	box(Vector3(0,0,-depth+.0015),Vector3(.145,.198,.003),shell)
	box(Vector3(0,.092,-depth+.003),Vector3(.044,.007,.001),INK)
	box(Vector3(0,.096,-depth+.003),Vector3(.016,.004,.001),INK)
	for side in [-1,1]:
		box(Vector3(side*.049,.092,-depth+.003),Vector3(.034,.002,.001),METAL)
	var ink := surface(null)
	for edge in 4:
		var wide := edge%2==0
		var frame := Basis(Vector3.BACK,edge*PI/2)
		var half := .067 if wide else .086
		var height := .086 if wide else .067
		var start := Vector3(0,-.006,depth) + frame.y*height
		var delta := frame.y*.004 - Vector3.BACK*(depth*2-.003)
		face(ink,start+delta*.5,frame.x*(half*2+.004),delta,shell.lightened(.45))
		face(ink,start,frame.x*(half*2+.003),frame.y*.003,METAL)
		face(ink,start+frame.y*.0006+Vector3.BACK*.0001,frame.x*(half*2),frame.y*.0008,WHITE)
	print_face(Vector3(0,-.006,depth),Vector2(.132,.170),panel[0],panel[1])
	for side in [-1,1]:
		face(ink,Vector3(.064*side,.016,depth+.0002),Vector3.RIGHT*.001,Vector3.UP*.105,WHITE)
		face(ink,Vector3(.062*side,.043,depth+.0002),Vector3.RIGHT*.001,Vector3.UP*.03,METAL)


func console_box(panel: Array, info: Dictionary, shell: Color, accent: Color):
	box(Vector3.ZERO,Vector3(.29,.198,.12),shell)
	print_face(Vector3(.071,0,.0602),Vector2(.142,.193),panel[0],panel[1])
	for y in [-.076,.076]:
		box(Vector3(-.072,y,.0602),Vector3(.142,.004,.0003),accent)
	box(Vector3(0,.0996,0),Vector3(.074,.001,.016),INK)
	for x in [-.106,.106]:
		box(Vector3(x,.0996,0),Vector3(.016,.001,.047),METAL)
	sign_text(Vector3(-.074,.036,.061),info.platform,.052,WHITE,true)
	sign_text(Vector3(-.074,-.004,.061),info.model,.018,accent)
	sign_text(Vector3(-.074,-.062,.061),"PAD  /  POWER  /  AV",.011)
	for i in 3:
		box(Vector3(-.074,-.028-i*.003,.0602),Vector3(.126,.001,.0003),accent)


static func make_case(product: String, tag := "", used := false, condition := "good", variant := {}) -> Node3D:
	var node = ShelfCase.new()
	var art = new(node)
	var info: Dictionary = products[product]
	var wide := footprint(product)==2
	var half := .145 if wide else .0725
	var platform: String = info.platform
	var shell: Color = SHELLS.get(platform,Color("36126a"))
	var accent: Color = ACCENTS.get(platform,YELLOW)
	var title: String = info.name
	var panel := package_art(product)
	var depth := .0095
	var card: bool = info.type in ["Accessory","Care"]
	if wide:
		depth = .06
		node.set_meta("console",true)
		art.console_box(panel,info,shell,accent)
	elif card:
		depth = .03 if product in ["pad","apad","wheel","stick","wallet","case","power"] else .016
		art.blister(panel,depth,shell)
	elif info.type=="Print":
		depth = .003 if product=="zine" else .006
		art.box(Vector3.ZERO,Vector3(.145,.198,depth*2),WHITE)
		for side in [-1,1]:
			art.box(Vector3(0,0,depth*side),Vector3(.146,.199,.0003),shell)
		art.print_face(Vector3(0,0,depth+.0003),Vector2(.143,.197),panel[0],panel[1])
		art.box(Vector3(-.072,0,0),Vector3(.002,.198,depth*2),shell)
	elif product=="zip":
		depth = .035
		art.box(Vector3.ZERO,Vector3(.145,.198,depth*2),shell)
		art.print_face(Vector3(0,0,depth+.0002),Vector2(.141,.193),panel[0],panel[1])
	else:
		art.clamshell(shell.darkened(.25),half,depth)
		art.print_face(Vector3(0,-.009,depth+.0002),Vector2(.139,.172),panel[0],panel[1])
		if not variant:
			for side in [-1,1]:
				art.face(art.surface(null),Vector3(.046*side,.087,depth+.0004),Vector3.RIGHT*.043,
					Vector3.UP*.002,accent)
				for i in 3:
					art.face(art.surface(null),Vector3((.019+i*.003)*side,.087,depth+.0004),
						Vector3.RIGHT*.0016,Vector3(.003,.007,0),accent)
			art.sign_text(Vector3(0,.087,depth+.0005),platform,.015,WHITE,true)
	node.set_meta("half_depth",depth)
	# Spine type reads top to bottom. The reverse includes a manufacturer's label,
	# product-specific feature line, compatibility strip and scannable side.
	if info.type=="Console":
		# A sealed hardware box has folded ends and printed side panels.
		art.box(Vector3(0,.099,0),Vector3(half*2,.001,.002),INK)
		for side in [-1,1]:
			art.box(Vector3(side*(half-.009),.099,0),Vector3(.001,.001,depth*2),METAL)
			art.box(Vector3(side*(half-.004),.0,depth+.0004),Vector3(.001,.195,.0006),METAL)
		for side in [-1,1]:
			art.at(Vector3(side*half,0,0),side*PI/2)
			art.box(Vector3(0,.073,0),Vector3(depth*2,.034,.001),shell.lightened(.16))
			art.sign_text(Vector3(0,.073,.001),platform,.019,WHITE,true)
	art.at(Vector3(-half-.0007,0,0),-PI/2)
	# Printed sleeves wrap the spine, with the name on a dark binding.
	# The narrow backing edge of a hanging card has no print.
	if not card:
		var hardware: bool = info.type=="Console"
		var size := minf(.015 if hardware else minf(.011,depth*1.6), .22/title.length())
		var spine = art.sign_text(Vector3(0,-.016,0) if hardware else Vector3.ZERO,title,size,WHITE)
		spine.rotate_object_local(Vector3.BACK,-PI/2)
		for y in [-.089,.089]:
			art.face(art.surface(null),art.local*Vector3(0,y,0),art.local.basis.x*depth*1.85,
				art.local.basis.y*.005,accent)
	art.at(Vector3(0,0,-depth-.0004),PI)
	art.box(Vector3.ZERO,Vector3(2*half-.005,.19,.0005),shell.darkened(.55))
	art.sign_text(Vector3(0,.075,.001),title,.013 if title.length()<15 else .009,WHITE,true)
	var feature: String = TAGLINES.get(product, info.type.to_upper())
	art.box(Vector3(0,.046,.001),Vector3(2*half-.005,.028,.001),shell.darkened(.18))
	art.sign_text(Vector3(0,.046,.002),feature,.009)
	for i in 2:
		var bar := Vector3((i-.5)*.064,.006,.001)
		art.box(bar,Vector3(.058,.029,.001),INK)
		var mark: String = info.model if info.model else ("NTSC" if info.type=="Game" else "2003")
		art.sign_text(bar+Vector3(0,0,.001),platform if not i else mark,.013,YELLOW)
	if info.type=="Game":
		art.jacket_back(product)
	else:
		var panel_uv: Rect2 = panel[1]
		var detail := Rect2(panel_uv.position+panel_uv.size*Vector2(0,.34),panel_uv.size*Vector2(1,.64))
		art.print_face(Vector3(.032,-.03,.001),Vector2(.05,.042),panel[0],detail)
		for i in 4:
			art.face(art.surface(null),art.local*Vector3(-.031,-.02-i*.006,.001),
				art.local.basis.x*(.036 if i==3 else .061),art.local.basis.y*.002,METAL)
	art.sign_text(Vector3(-.038,-.071,.001),"© 2003",.008)
	var label_x := .094 if wide else .028
	art.box(Vector3(label_x,-.071,.001),Vector3(.064,.036,.001),WHITE)
	# A product-specific printed pattern, independent of the edition number.
	var code := product.hash()
	for i in 22:
		var stripe := .001 if (code >> i)&1 else .0019
		var bar: Vector3 = art.local*Vector3(label_x-.02625+i*.0025,-.071,.002)
		art.face(art.surface(null),bar,art.local.basis.x*stripe,art.local.basis.y*(.03 if i in [0,2,19,21] else .025),INK)
	art.at(Vector3(0,0,depth+.001))
	if variant:
		# Foil tab on the upper edge, above the printed title.
		var numbered: bool = variant.serial > 0 or variant.inaugural > 0
		var band := Vector3(-.022,.087,.002)
		art.box(band,Vector3(.091,.019,.001),jacket_ink(variant))
		art.box(band+Vector3(-.042,0,.0007),Vector3(.004,.019,.0003),Color("b86728") if numbered else RED)
		art.sign_text(band+Vector3(.003,0,.001),jacket(variant),.018 if numbered else .015,INK).name = "Jacket"
		art.sign_text(Vector3(.046,.087,.002),platform,.014,WHITE,true)
		if variant.manual:
			art.box(Vector3(-half+.003,0,0),Vector3(.004,.13,.003),WHITE)
		var state := binding(variant,condition)
		if state:
			var long_mark := state.length()>8
			var width := .093 if long_mark else .064
			var tape := Vector3(-.069+width*.5,-.054,.002)
			art.box(tape,Vector3(width,.018,.001),Color("056662") if variant.seal else INK)
			art.sign_text(tape+Vector3.BACK*.001,state,.012 if long_mark else .014,WHITE).name = "Binding"
		if variant.seal:
			# Unbroken tear strip and folded plastic on the opening edge.
			art.box(Vector3(0,-.042,.002),Vector3(.142,.0015,.001),WHITE)
			art.box(Vector3(.068,.014,.002),Vector3(.002,.158,.001),METAL)
			art.box(Vector3(.061,.084,.002),Vector3(.023,.002,.001),WHITE,Basis(Vector3.BACK,.85))
		elif condition == "worn":
			# A split corner and scuffs on the clear plastic above the insert.
			for i in 3:
				art.box(Vector3(-.05+i*.012,-.009+i*.007,.001),Vector3(.038,.0015,.001),WHITE,Basis(Vector3.BACK,.68))
	if tag:
		# Keep the sticker inboard of the shopper's fingers, clear of
		# the accessory title above it and the wear along the left edge.
		var pos := Vector3(-.075,-.031,.002) if wide else Vector3(.021,-.078,0)
		if product=="zine": pos.y = -.042
		var sticker := Basis(Vector3.BACK,.085)
		art.box(pos-Vector3.BACK*.0005,Vector3(.081,.031,.0004),INK,sticker)
		art.box(pos,Vector3(.079,.029,.001),Color("ffdf78"),sticker)
		# Perforated paper edge from the shop's price gun.
		for row in [-1,1]:
			for mark in 5:
				art.face(art.surface(null),art.local*(pos+sticker*Vector3((mark-2)*.012,row*.013,.0007)),
					sticker.x*.004,sticker.y*.0007,Color("b07d32"))
		for side in [-1,1]:
			art.box(pos+sticker*Vector3(.036*side,0,.0006),Vector3(.002,.029,.0002),RED,sticker)
		var amount := art.sign_text(pos+Vector3.BACK*.001,tag,.016 if tag.length()>6 else .019,INK)
		amount.name = "Price"
		amount.basis *= sticker
	if used and variant:
		art.box(Vector3(-.045,-.074,.002),Vector3(.042,.017,.001),RED)
		art.sign_text(Vector3(-.045,-.074,.003),"USED",.011,WHITE)
	elif used:
		var mark := Vector3(-.072,.084,.001) if wide else Vector3(-.034,-.042,.001)
		art.box(mark,Vector3(.089,.018,.001) if wide else Vector3(.052,.028,.001),RED)
		art.sign_text(mark+Vector3.BACK*.001,("USED / " if wide else "USED\n")+condition.to_upper(),.011 if wide else .009)
	if used:
		for i in {"good":2,"fair":4,"worn":8}.get(condition,2):
			var scuff := Vector3(-half+.013+(i%2)*.005,-.086+i*.005,0)
			art.box(scuff,Vector3(.018,.001,.001),METAL,Basis(Vector3.BACK,.45))
	art.finish()
	return node


# Share a single falloff texture across every contact patch.
static var falloff: GradientTexture2D


static func shadow_texture() -> GradientTexture2D:
	if falloff: return falloff
	var gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color(.03,.015,.06,1),Color(.03,.015,.06,0)])
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var tex = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(.5,.5)
	tex.fill_to = Vector2(.5,1)
	falloff = tex
	return tex


static func shadow(node: Node3D, pos: Vector3, size: Vector2, opacity := .55):
	if not _patches.has(opacity):
		var mat := StandardMaterial3D.new()
		mat.albedo_color.a = opacity
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = shadow_texture()
		_patches[opacity] = mat
	var patch = MeshInstance3D.new()
	patch.mesh = PlaneMesh.new()
	patch.mesh.size = size
	patch.material_override = _patches[opacity]
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.position = pos + Vector3.UP*.004
	node.add_child(patch)
