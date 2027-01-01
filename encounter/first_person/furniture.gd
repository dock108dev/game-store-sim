extends RefCounted
## Catalog and designer share the same store quotes, model and draft.
const Interior = preload("res://first_person/interior.gd")
const MODELS = ["wire","blueberry","halo"]
const GROUPS = {
	"Displays":["wire","blueberry","halo","hooks","cabinet","bin"],
	"Decor":["posters","plants","signs"],
	"Service":["mat","bench","printer","demo","booth"],
	"Expansion":["expand","remodel"]
}
const PLACE = {
	"rack":"Second rack · 76 × 52 cm · floor",
	"hooks":"Wall · accessories only",
	"cabinet":"Floor · consoles only",
	"bin":"Floor · games only",
	"posters":"Side walls · decoration",
	"plants":"Rear corners · decoration",
	"signs":"Shopfront · decoration",
	"mat":"Service counter · no slots",
	"bench":"Service desk · no slots",
	"printer":"Counter · standard racks",
	"demo":"Floor · GX + Curb required",
	"booth":"Floor · demo + next unit required",
	"expand":"Rear unit · second rack required",
	"remodel":"Walls, flooring & lighting"
}
const BLUE = Color("163ca5")
const NAVY = Color("07175b")
const INK = Color("09194b")
const ICE = Color("ddebff")
const FINISH = {"cobalt":"153ee5","jade":"007a51","plum":"822a9d","orange":"e85c06"}
var preview
var group = "Displays"
var selected = "wire"
var italic = FontVariation.new()


func _init():
	italic.base_font = ThemeDB.fallback_font
	italic.variation_embolden = .75
	italic.variation_transform = Transform2D(Vector2(1,.19),Vector2.DOWN,Vector2.ZERO)


func select(h, key):
	if GROUPS.has(key):
		group = key
		selected = GROUPS[key][0]
	elif key in GROUPS[group]:
		selected = key
	else: return
	h.show_page("Upgrades")


func title(h, node, value: String, pts: int, ink: Color) -> Label:
	var l = h.text(node,value.replace("▶▶","»"),pts,ink)
	l.add_theme_font_override("font",italic)
	return l


# The Web fallback font lacks a checkmark. Keep the selection visible
# without relying on a platform font or a change of color.
func checkmark(node: Control, tint: Color):
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(18,18)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mark.draw.connect(func():
		var points := PackedVector2Array([Vector2(2,9),Vector2(7,14),Vector2(16,4)])
		mark.draw_polyline(points,INK,5,true)
		mark.draw_polyline(points,tint,3,true)
	)


func skin(index: int, inset: int) -> StyleBoxTexture:
	var box = StyleBoxTexture.new()
	box.texture = preload("res://first_person/furniture.svg")
	box.region_rect = Rect2(index*160,128,160,120)
	for side in 4:
		box.set_texture_margin(side,15)
	box.set_content_margin_all(inset)
	return box


func chrome(h, node, text: String, cmd: String, arg := "", active := false) -> Button:
	var b = h.button(node,text.replace("▶▶","»").replace("◀","‹"),cmd,arg,active)
	b.add_theme_font_override("font",italic)
	b.add_theme_font_size_override("font_size",h.action_size() + (1 if h.size.x>920 else -1))
	for key in ["normal","hover","pressed"]:
		var box = skin(1 if active else 0,5)
		if key=="hover": box.modulate_color = Color(1.24,1.24,1.24)
		if key=="pressed": box.modulate_color = Color(.82,.82,.82)
		if h.contrast and not active: box.modulate_color = Color(.35,.35,.35)
		b.add_theme_stylebox_override(key,box)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func body(h, node, value: String, size_pt := 16, ink := INK):
	return h.note(node,value,ink,size_pt)


func sheet(h, node, inset := 9, bg := ICE):
	var panel = h.card(node)
	var surface = h.style(bg,13,Color.WHITE,inset)
	surface.set_border_width_all(2)
	surface.shadow_size = 3
	surface.shadow_color = Color("06176585")
	if bg==ICE: panel.add_theme_stylebox_override("panel",skin(2,inset))
	elif bg==Color("9dc2fa"): panel.add_theme_stylebox_override("panel",skin(3,inset))
	else: panel.add_theme_stylebox_override("panel",surface)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func scroll_column(h, parent):
	var area = ScrollContainer.new()
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.follow_focus = true
	parent.add_child(area)
	return h.row(area,true,6)


func build(h):
	var catalog = h.page=="Upgrades"
	var d = h.store.data
	var compact = h.size.x<700
	var frame = h.card(h.overlay,0,NAVY)
	frame.add_theme_stylebox_override("panel",h.style(NAVY if catalog else Color.TRANSPARENT,0,Color.TRANSPARENT,6))
	frame.size = h.size
	var layout = h.row(frame,true,7)
	var header = h.row(h.card(layout,5,NAVY))
	if h.size.x>860:
		title(h,header,"  Replay Junction  »   /",20,Color("ffbb61"))
	var headline = "Furniture Catalog" if catalog else "Store Designer"
	var label = title(h,header,headline,17 if compact else (23 if h.tight else 30),h.WHITE)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title(h,header,"%s  •  Rep %d "%[h.money(d.cash),d.rep],14 if compact else 19,ICE)
	if catalog:
		catalog_page(h,layout)
	else:
		designer(h,layout)


func catalog_page(h, layout):
	var d = h.store.data
	var narrow = h.size.x < 590
	var tabs = h.row(layout,false,4)
	for key in GROUPS:
		chrome(h,tabs,key,"furniture",key,key==group)
	var id = "rack" if selected in MODELS else selected
	var u = h.store.upgrades[id]
	var q = h.store.rack_quote(selected) if id=="rack" else {}
	var cost = q.cost if q else u.cost
	var owned = id in d.upgrades and (not q or d.design.model==selected)
	var replaced = q and "rack" in d.upgrades and q.total<h.store.rack_quote(d.design.model).total
	var blocker = q.blocker if q else ("Installed" if owned else h.store.upgrade_blocker(id))
	var split = h.row(layout,narrow,9)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cards = scroll_column(h,split)
	var rows = 3 if h.size.x>1070 else 2
	var grid = GridContainer.new()
	grid.columns = rows
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	cards.add_child(grid)
	var area = maxf(112,(h.size.y-228)/ceilf(float(GROUPS[group].size())/rows))
	var shots = {}
	for option in GROUPS[group]:
		var rack = option in MODELS
		var model = h.store.rack_quote(option) if rack else h.store.upgrades[option]
		var price = h.money(model.total if rack else model.cost)
		if (rack and "rack" in d.upgrades and d.design.model==option) or option in d.upgrades:
			price = "Owned"
		elif model.get("rep",h.store.upgrades.rack.rep)>d.rep:
			price += " · Rep %d"%model.get("rep",h.store.upgrades.rack.rep)
		var active = option==selected
		var b = h.button(grid,"","furniture",option)
		b.accessibility_name = model.name+"  "+price+(" · selected" if active else "")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = clampf((h.size.y-196)*.53/ceilf(float(GROUPS[group].size())/rows),115,250) if narrow else minf(255,area)
		for key in ["normal","hover","pressed"]:
			var frame = skin(4 if active else 2,0)
			if key=="hover": frame.modulate_color = Color(1.1,1.1,1.1)
			if key=="pressed": frame.modulate_color = Color(.86,.86,.86)
			b.add_theme_stylebox_override(key,frame)
		var tile = h.row(b,true,1)
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,7)
		shots[option] = picture(tile,option)
		var line = title(h,tile,model.name,14 if narrow or h.tight else 16,INK)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title(h,tile,price,14,BLUE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right = sheet(h,split,12)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = .78
	var col = h.row(right,true,5)
	if not narrow and h.size.x>730 and h.size.y>510:
		var stage = sheet(h,col,4,Color("9dc2fa"))
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.size_flags_stretch_ratio = 1.1
		picture(stage,selected,shots[selected])
	var info = scroll_column(h,col)
	h.list = info
	h.scroll = info.get_parent()
	var line = h.row(info)
	var product = title(h,line,q.name if q else u.name,18 if h.size.x<870 else 22,INK)
	product.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	product.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount = title(h,line,h.money(q.total if replaced else cost) if not owned else "Owned",18,BLUE)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body(h,info,PLACE[id]+"  •  Rep %d"%u.rep,15,BLUE)
	if q and q.total>cost and not owned and not replaced:
		body(h,info,"%s less %s trade credit · keeps all 8 slots"%[h.money(q.total),h.money(q.total-cost)])
	body(h,info,u.description if not q or "rack" not in d.upgrades else "Used games stay available. The model changes the look only.",15)
	if blocker: body(h,info,blocker,15,Color("97280d") if not owned else BLUE)
	if not owned and not replaced and not h.tight:
		var budget = h.store.budget(cost)
		var caption = "Shortfall" if budget.shortfall else "Cash after purchase"
		var value = budget.shortfall if budget.shortfall else budget.left
		var band = h.row(h.card(info,7,NAVY))
		title(h,band,caption,16,h.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title(h,band,h.money(value),19,h.GOLD if budget.shortfall else h.WHITE)
	if group=="Service":
		if d.phase=="prep" and "printer" in d.upgrades:
			chrome(h,info,"Label new shelf games at guide","labels")
		if d.clerk:
			body(h,info,"Clerk hired · %d restocked"%d.restocked)
		elif d.phase=="prep":
			body(h,info,"Restock for one shift • 30 rep\n"+h.store.budget_text(h.store.WAGE))
			chrome(h,info,"Hire clerk · "+h.money(h.store.WAGE),"hire").disabled = d.rep<30 or d.cash<h.store.WAGE
		chrome(h,info,"Race nights","page","Race nights")
		if "demo" in d.upgrades:
			h.list = h.row(h.card(info,7,NAVY),true)
			h.demo_buttons()
			h.list = info
	if group=="Decor" and "remodel" in d.upgrades and d.phase=="prep":
		chrome(h,info,"Switch to "+("tile" if d.walnut else "walnut"),"finish")
		chrome(h,info,"Sign · "+d.settings.sign,"setting","sign")
	body(h,layout,h.store.budget_text(0 if owned else cost),16,h.WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var actions = h.row(layout,false,5)
	chrome(h,actions,"Back","back")
	chrome(h,actions,"Designer" if narrow else "Store Designer","page","Floor plan").disabled = d.phase!="prep"
	var review = id in ["mat","bench","printer"]
	var caption = "Review" if review else ("Preview" if narrow else "Preview in shop   ▶▶")
	chrome(h,actions,caption,"preview",id,true).disabled = owned or replaced or d.phase!="prep"


# Render each visible display once. The large view shares its tile texture.
func picture(parent, option: String, shared = null, finish := "cobalt"):
	var image = TextureRect.new()
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	if shared:
		image.texture = shared
		return shared
	if option not in MODELS and option!="standard" and option not in Interior.Plan.EXTRAS:
		var icons = ["posters","plants","signs","mat","bench","printer","demo","booth","expand","remodel"]
		var texture = AtlasTexture.new()
		texture.atlas = preload("res://first_person/furniture.svg")
		texture.region = Rect2(icons.find(option)*160,0,160,120)
		image.texture = texture
		return texture
	var shot = SubViewport.new()
	shot.size = Vector2i(360,360)
	shot.transparent_bg = true
	shot.own_world_3d = true
	shot.render_target_update_mode = SubViewport.UPDATE_ONCE
	shot.msaa_3d = Viewport.MSAA_2X
	image.add_child(shot)
	var model = Node3D.new()
	shot.add_child(model)
	var art = Interior.new(model)
	var index = 0 if option=="standard" else Interior.Plan.EXTRAS.get(option,1)
	art.design = {"model":option if index==1 else "wire","finishes":{str(index):finish}}
	art.rack(index,{"hooks":"ADD-ONS","cabinet":"CONSOLES","bin":"$12 OR LESS"}.get(option,"USED GAMES"),Interior.BLUE)
	if art.batches: art.finish()
	var camera = Camera3D.new()
	var env = Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e1e7ff")
	env.ambient_light_energy = .74
	camera.environment = env
	shot.add_child(camera)
	var center = Interior.Plan.BAYS[index]+Vector3.UP*.79
	camera.position = center + Interior.Plan.transform(index,{}).basis * Vector3(1.4,1.1,3.6)
	camera.fov = 27
	camera.look_at(center)
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-34,-38,0)
	light.light_energy = 1.4
	shot.add_child(light)
	image.texture = shot.get_texture()
	return image.texture


func designer(h, layout):
	var edit = preview.id=="layout"
	var rack = preview.id=="rack"
	var id = "" if edit else preview.id
	var narrow = h.size.aspect()<.92
	var d = h.store.data
	var quote = h.store.rack_quote(preview.design.model) if rack else {}
	var cost = 0 if edit else (quote.cost if rack else h.store.upgrades[id].cost)
	var reason = h.store.design_blocker(id,preview.plan,preview.design)
	var blocked = h.store.Plan.problem(preview.plan,preview.owned)
	var name = ["New arrivals","Second rack","Back catalog","Staff picks"][preview.bay] if edit else (quote.name if rack else h.store.upgrades[id].name)
	var split = h.row(layout,narrow)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var space = Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(space)
	var panel = sheet(h,split,7)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = .9 if narrow else .47
	panel.custom_minimum_size.x = 0 if narrow else 300
	var col = scroll_column(h,panel)
	h.list = col
	h.scroll = col.get_parent()
	title(h,col,name,18 if narrow or h.tight else 22,INK)
	if edit or rack:
		var finish = preview.design.finishes.get(str(preview.bay),"cobalt")
		if not narrow and h.size.y>660:
			var tile = sheet(h,col,3,Color("aecafa"))
			tile.custom_minimum_size.y = 114
			picture(tile,preview.design.model if preview.bay==1 else "standard",null,finish)
		var arrows = h.row(col,false,4)
		for action in ["left","up","down","right"]:
			chrome(h,arrows,action.capitalize(),"plan",action)
		var tools = h.row(col,false,4)
		chrome(h,tools,"Rotate","plan","rotate")
		chrome(h,tools,"Reset","plan","reset")
		if edit and "rack" in preview.owned: chrome(h,tools,"Next rack","plan","next")
		body(h,col,"Finish · "+finish.capitalize()+"     /     40 cm per step",14,BLUE)
		var colors = h.row(col)
		for key in FINISH:
			var chip = chrome(h,colors,"","plan",key)
			if key==finish: checkmark(chip,Color.WHITE)
			chip.accessibility_name = key.capitalize()+" finish"+(" selected" if key==finish else "")
			chip.tooltip_text = chip.accessibility_name
			var color = Color(FINISH[key])
			chip.add_theme_stylebox_override("normal",h.style(color,22,Color.WHITE,6))
	if edit or id=="remodel":
		if "remodel" in preview.owned:
			for key in ["walls","floor","lights"]:
				chrome(h,col,key.capitalize()+"  ·  "+preview.design[key].capitalize(),"plan",key)
		else:
			body(h,col,"Walls, floor & lights · Remodel "+h.money(h.store.upgrades.remodel.cost)+" · Rep %d"%h.store.upgrades.remodel.rep,14)
	if edit or id=="signs":
		chrome(h,col,"Window · "+("GX" if preview.design.window=="gx" else "Zip Pocket"),"plan","window")
		body(h,col,"Free promo · no stock used",14)
	if edit:
		for key in ["signs","expand"]:
			var u = h.store.upgrades[key]
			var status = "Installed" if key in d.upgrades else "%s · Rep %d"%[h.money(u.cost),u.rep]
			body(h,col,u.name+" · "+status,14)
	chrome(h,col,"Floor view" if preview.close else "Eye level","plan","view")
	if id:
		if rack and "rack" in d.upgrades:
			body(h,col,"Replaces the installed model. Keeps the same eight spaces and all stock.")
		else:
			body(h,col,h.store.upgrades[id].description,15)
		body(h,col,"Install today · "+h.money(cost),15,BLUE)
	var footer = h.row(h.card(layout,5,NAVY),true,3)
	var status = blocked if blocked else reason
	if status:
		body(h,footer,"×  "+status,15,h.RED)
	else:
		var feedback = h.row(footer,false,6)
		checkmark(feedback,h.MINT)
		body(h,feedback,"Ready to place" if edit or rack else "Ready to install",15,h.MINT)
	body(h,footer,h.store.budget_text(cost),15,h.WHITE)
	var actions = h.row(footer,false,5)
	chrome(h,actions,"Cancel","back")
	chrome(h,actions,"Undo","plan","undo").disabled = not preview.previous
	var caption = "Apply" if edit else ("Buy & place " if rack and h.size.x>480 else "Buy ")+h.money(cost)
	var buy = chrome(h,actions,caption,"arrange" if edit else "upgrade",id,true)
	buy.disabled = reason!="" or blocked!=""
