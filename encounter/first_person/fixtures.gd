extends RefCounted
## One surface per texture for static shop fittings, including the slatwall
## hardware and rows of stock. +Z is the local customer-facing side.
const LATER = preload("res://first_person/store.gd").LATER_RELEASES
const RELEASES = preload("res://first_person/releases.png")
const COVERS = preload("res://first_person/covers.png")

const WALL = preload("res://first_person/mural.png")
const SURFACES = preload("res://first_person/surfaces.png")
const COUNTER = Rect2(.506,.006,.485,.483)
const CARTON = Rect2(.004,.505,.49,.49)
const AD = Rect2(.507,.506,.487,.487)
const Week = preload("res://week_content.gd")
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


func surface(texture) -> SurfaceTool:
	if not batches.has(texture):
		var tool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.albedo_texture = texture
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = .89
		tool.set_material(mat)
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
	box(Vector3.ZERO,Vector3(.408,.314,.366),Color("ae7946"))
	print_face(Vector3(0,0,.184),Vector2(.409,.315),SURFACES,CARTON)
	face(surface(SURFACES),local*Vector3(0,.158,0),local.basis.x*.406,-local.basis.z*.365,Color.WHITE,Rect2(.016,.557,.11,.085))
	box(Vector3(0,.16,0),Vector3(.07,.003,.365),Color("a36535"))
	box(Vector3(0,.162,0),Vector3(.003,.001,.365),Color("75472e"))
	for x in [-1,1]:
		face(surface(SURFACES),local*Vector3(.205*x,0,0),-local.basis.z*x*.365,local.basis.y*.315,Color.WHITE,Rect2(.318,.508,.17,.25))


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
	return RELEASES if LATER.has(product) else COVERS


static func region(product: String) -> Rect2:
	if LATER.has(product):
		return cover(LATER.keys().find(product))
	return cover(5 if product=="fury" else Week.PRODUCTS.find(product))


static func make_case(product: String, tag := "", used := false) -> Node3D:
	var node = Node3D.new()
	var art = new(node)
	if product == "gx":
		node.set_meta("console",true)
		art.box(Vector3.ZERO,Vector3(.29,.198,.12),Color("171932"))
		art.sign_text(Vector3(-.057,.03,.061),"GX",.08,WHITE,true)
		art.sign_text(Vector3(0,-.067,.061),"GAME SYSTEM   /   128 BIT",.015)
		art.print_face(Vector3(.084,.01,.061),Vector2(.09,.12),COVERS,cover(0))
		if tag != "":
			art.box(Vector3(.083,-.067,.062),Vector3(.102,.038,.003),YELLOW)
			art.sign_text(Vector3(.083,-.067,.065),tag,.02,INK)
		art.finish()
		return node
	var idx = 5 if product == "fury" else Week.PRODUCTS.find(product)
	art.box(Vector3.ZERO,Vector3(.145,.198,.019),Color("151b2d"))
	art.print_face(Vector3(0,-.006,.0097),Vector2(.139,.179),sleeve(product),region(product))
	art.sign_text(Vector3(0,.09,.01),"GX    /    GAME SYSTEM",.009)
	art.at(Vector3.ZERO, PI)
	art.print_face(Vector3(0,.031,.0097),Vector2(.135,.10),sleeve(product),region(product))
	for i in 6:
		art.box(Vector3(-.01,-.032-i*.006,.01),Vector3(.108,.002,.001),METAL)
	art.box(Vector3(.042,-.08,.01),Vector3(.044,.018,.001),WHITE)
	for i in 12:
		art.box(Vector3(.024+i*.003,-.08,.011),Vector3(.001 if i%3 else .002,.015,.001),INK)
	if tag != "":
		art.at()
		art.box(Vector3(.041,-.069,.0102),Vector3(.053,.027,.001),YELLOW)
		art.sign_text(Vector3(.041,-.069,.011),tag,.012,INK)
		if used:
			art.box(Vector3(-.045,.074,.0102),Vector3(.042,.016,.001),RED)
			art.sign_text(Vector3(-.045,.074,.011),"USED",.011)
	art.finish()
	return node


static func shadow(node: Node3D, pos: Vector3, size: Vector2, opacity := .55):
	var gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color(.03,.015,.06,opacity),Color(.03,.015,.06,0)])
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var tex = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(.5,.5)
	tex.fill_to = Vector2(.5,1)
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	var patch = MeshInstance3D.new()
	patch.mesh = PlaneMesh.new()
	patch.mesh.size = size
	patch.material_override = mat
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.position = pos + Vector3.UP*.004
	node.add_child(patch)
