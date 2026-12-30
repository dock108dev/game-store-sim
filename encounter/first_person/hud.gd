extends Control
## Screen-space controls only. All prices and availability come from Store.
signal action(name: String, arg: String)
const INK = Color("122039")
const HAZE = Color("14233bf5")
const SKY = Color("aaccdf")
const WHITE = Color("fff9ed")
const GOLD = Color("ffd149")
const MINT = Color("72f4ba")
const RED = Color("ff9569")
const ICON = preload("res://first_person/shop_icon.svg")
const Art = preload("res://first_person/fixtures.gd")
const Workbench = preload("res://first_person/workbench.gd")
var case_side := ""
var allocation := ""
var research_id := ""
var supplier_filter := "All"
var cash_note := 0
var fold_gap := 14.0
const DOCK_WIDTH = 534
const DOCK_MARGIN = 16
var store
var bold = FontVariation.new()
var primary: Button
var main: Control
var alert: Label
var overlay: Control
var pad: Panel
var knob: Panel
var no_checkpoint = false
var stick := Vector2.ZERO
var finger := -1
var narrow: bool
var tight: bool
var page = ""
var list: VBoxContainer
var scroll: ScrollContainer
var pending_scroll := 0
var alert_timer := 0.0
var large := false
var contrast := false
var clock: Label
var preview_id := ""


func _ink(tint: Color) -> Color:
	return WHITE if contrast and tint == SKY else tint


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = .8


static func money(value: int) -> String:
	return "$%d"%(value/100) if value%100==0 else "$%.2f"%(value*.01)


func style(bg: Color, radius := 12, border := Color.TRANSPARENT, inset := 0) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color.BLACK if contrast and bg in [HAZE,Color("203455"),Color("132039")] else bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1)
	s.border_color = border
	s.set_content_margin_all(inset)
	if radius < 30:
		s.shadow_size = 4
		s.shadow_offset = Vector2(0,2)
		s.shadow_color = Color("040f2240")
	return s


func text(node: Node, value: String, pts := 16, tint := WHITE, strong := false) -> Label:
	var l = Label.new()
	l.text = value
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",pts + (2 if large else 0))
	l.add_theme_color_override("font_color",_ink(tint))
	if strong:
		l.add_theme_font_override("font",bold)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_child(l)
	return l


func note(node: Node, value: String, tint := SKY, pts := 15) -> Label:
	var l = text(node,value,pts,tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


func row(node: Node, vertical := false, gap := 8) -> BoxContainer:
	var h = VBoxContainer.new() if vertical else HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	h.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_child(h)
	return h


func card(node: Node, inset := 12, bg := HAZE) -> PanelContainer:
	var c = PanelContainer.new()
	c.add_theme_stylebox_override("panel",style(bg,14,Color("8096b966"),inset))
	node.add_child(c)
	return c


# A reflow can replace Scan or Accept under a second tap. Keep the
# original pointer coordinate across rebuilds and reject follow-through.
var pointer_origin := Vector2.INF
var previous_point := Vector2.INF
var repeat_until := 0
var order_scroll := -1
var valid_press := false


func cancel_press():
	pointer_origin = Vector2.INF
	valid_press = false


func _input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pointer_origin = event.position
			valid_press = true
		elif event.canceled or pointer_origin.distance_to(event.position) > 10:
			valid_press = false
	elif event is InputEventMouseMotion and pointer_origin.distance_to(event.position) > 10:
		valid_press = false
	elif event is InputEventKey and event.pressed:
		pointer_origin = Vector2.INF
		valid_press = not event.echo


func activate(b: Button, cmd: String, arg: String):
	if not b.is_visible_in_tree() or b.disabled:
		return
	if cmd == "filter" and page == "Supplier":
		if supplier_filter != arg:
			supplier_filter = arg
			show_page(page)
		return
	var ordering := cmd in ["order","rush","invest","cover"]
	if ordering or cmd in ["sale", "purchase", "refuse", "credit", "refund", "exchange", "repair", "retest"]:
		if not valid_press:
			return
		# A deliberate scroll can bring the next title under the same thumb.
		var scrolled = ordering and page=="Supplier" and order_scroll >= 0 and abs(scroll.scroll_vertical-order_scroll) >= 28
		if not scrolled and pointer_origin.is_finite() and Time.get_ticks_msec() < repeat_until and pointer_origin.distance_to(previous_point) < 28:
			return
	if ordering or cmd in ["scan", "offer", "review_delivery", "pin"]:
		order_scroll = scroll.scroll_vertical if ordering and page=="Supplier" else -1
		previous_point = pointer_origin
		repeat_until = Time.get_ticks_msec() + 400
	action.emit(cmd,arg)


func button(node: Node, value: String, cmd: String, arg := "", highlight := false) -> Button:
	var b = Button.new()
	b.text = value
	b.name = cmd + "_" + arg
	b.custom_minimum_size = Vector2(44,44)
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",(15 if narrow else 16) + (2 if large else 0))
	var base = GOLD if highlight else Color("284162")
	for key in ["normal","hover","pressed","disabled","focus"]:
		var tint = base
		if key=="hover": tint = base.lightened(.13)
		if key=="pressed": tint = base.darkened(.15)
		if key=="disabled": tint = Color("26344b")
		var box = style(tint,10,Color("ffffff31"),7)
		box.content_margin_left = 11
		box.content_margin_right = 11
		if key=="focus":
			box.draw_center = false
			box.border_color = WHITE
			box.set_border_width_all(2)
		b.add_theme_stylebox_override(key,box)
	for key in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(key,INK if highlight else WHITE)
	b.add_theme_color_override("font_disabled_color",Color("b2c0d3"))
	b.pressed.connect(activate.bind(b,cmd,arg))
	node.add_child(b)
	return b


func set_place(c: Control, x: float, y: float, w: float, h: float):
	c.position = Vector2(x,y)
	c.size = Vector2(w,h)


func cleanup(c):
	if is_instance_valid(c):
		c.hide()
		c.queue_free()


func rebuild(s, travel: bool, scanning: bool, touch: bool, no_save: bool):
	store = s
	large = s.data.settings.large
	contrast = s.data.settings.contrast
	no_checkpoint = no_save
	narrow = size.x < 630
	tight = size.y < 540
	var d = s.data
	primary = null
	cleanup(main)
	main = Control.new()
	main.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(main)
	main.size = size
	var edge = 10 if narrow or tight else 20
	var top = row(main,false,4 if narrow else 8)
	set_place(top,edge,edge,size.x-2*edge,48)
	var day = row(card(top,6),false,7)
	var icon = TextureRect.new()
	icon.texture = ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(38,38)
	if not narrow:
		day.add_child(icon)
	else:
		icon.free()
	var day_text = row(day,true,0)
	var phase = {"prep":"Setting up","open":"Open","closing":"Closing","report":"Closed","bankrupt":"Closed"}[d.phase]
	if store.event_active(): phase = "Race night"
	text(day_text,"Day %d"%d.day,16,WHITE,true)
	clock = text(day_text,phase,12,GOLD,true)
	var cash = row(card(top,7),true,1)
	text(cash,money(d.cash),18,MINT,true)
	text(cash,money(store.rent_due(d)) + (" rent" if narrow else " weekly rent"),12,WHITE)
	var level = row(card(top,7),true,2)
	text(level,"Rep  %d"%d.rep,14,WHITE,true)
	var rent = (7-d.day%7)%7
	text(level,"Rent today" if rent==0 else "Rent in %dd"%rent,12,SKY)
	var gap = Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_child(gap)
	if size.x>=940:
		button(top,"Requests","page","Requests")
		button(top,"Supplier","page","Supplier")
	if size.x>=710:
		button(top,"Stock","page","Stock")
		button(top,"Upgrades","page","Upgrades")
	button(top,"Desk ! " if no_save else "Desk","page","Desk",no_save)
	var contents = card(main,10)
	var col = row(contents,true,7)
	var w = minf(size.x-2*edge,430 if tight else 470)
	if travel:
		text(col,"Walking…",17,WHITE,true)
		primary = button(col,"Stop","stop")
	elif d.phase=="prep" or d.carried:
		prep(col)
	elif d.phase in ["open","closing"]:
		trading(col,scanning)
	else:
		primary = button(col,"View closing report","page","Report",true)
	var height = contents.get_combined_minimum_size().y
	set_place(contents,(size.x-w)*.5,size.y-height-edge,w,height)
	if touch:
		make_stick(edge,contents.position.y)
	elif not narrow and size.x>970 and d.settings.hints:
		var hints = row(card(main,9),true,1)
		text(hints,"WASD  Walk     Drag  Look",13,WHITE,true)
		text(hints,"E  Interact     Esc  Desk",13,SKY)
		hints.get_parent().position = Vector2(edge,size.y-edge-58)
	position_alert()
	if page!="":
		show_page(page,true)


func count_at(location: String, product := "") -> int:
	return store.data.items.values().filter(func(i): return i.location==location and (product=="" or i.product==product)).size()


func prep(col: BoxContainer):
	var d = store.data
	var copies = count_at("box")
	if d.event:
		note(col,"Tonight  •  "+store.EVENTS[d.event].name,GOLD)
	var remaining = d.items.values().filter(func(i): return i.location=="backroom" and i.available_day<=d.day).size()
	var occupied = store.occupied_spaces()
	if d.hold and d.hold.unit and d.carried!=d.hold.unit:
		var unit = d.items[d.hold.unit]
		var cue = "Ready" if unit.location=="shelf" else "Unpack" if unit.location=="box" else "Due day %d"%unit.available_day if unit.available_day>d.day else "Display"
		note(col,"%s • %s #%s for day %d"%[d.hold.name,cue,d.hold.unit,d.hold.day],GOLD)
	if d.carried!="":
		var item = d.items[d.carried]
		var info = store.catalog[item.product]
		var label = item.condition.capitalize()+"  ·  "+money(item.cost)+" cost"
		if d.settings.hints and d.total_sold==0:
			label = "Tap a free slot"
		if d.day >= 29 and store.Market.featured(d) == item.product:
			label = "Club pick · "+money(item.cost)+" cost"
		if d.stack:
			label = "Tray · %d left"%(d.stack.size()+1)
		if d.hold.get("unit")==d.carried:
			label = "%s #%s"%[d.hold.name,d.carried]
		var title = row(col)
		note(title,info.name,WHITE,16)
		text(title,label,13,SKY)
		var price = row(col)
		button(price,"−","adjust","-1")
		var value = text(price,money(item.price),20,GOLD,true)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		button(price,"+","adjust","1")
		button(price,"Guide "+money(store.resale(item.product,item.condition)),"suggest")
		var place = row(col)
		button(place,"Return","put")
		button(place,"Flip","flip")
		if info.type=="Game":
			button(place,"Case","page","Case")
		var place_label = "To bay" if d.stack else "Place"
		primary = button(place,place_label if store.free_slot()>=0 else "Racks full","to_bay" if d.stack else "stock","",true)
		primary.disabled = store.free_slot()<0
		primary.size_flags_horizontal = SIZE_EXPAND_FILL
		return
	# Keep the usual stock/open action primary. A pickup never blocks opening.
	if size.x < 940:
		var plan = store.pickup_plan()
		if plan:
			var cue := "%s • Pickup tomorrow"
			if plan.express:
				cue = "Display for %s today" if plan.unit else "No copy for %s today"
			button(col,cue % plan.name,"page","Requests",plan.express)
	if copies:
		text(col,"Two starter packs" if d.day==1 and d.next_id==7 and copies==6 else "Delivery ready",19,WHITE,true)
		text(col,("%d copy"%copies if copies==1 else "%d copies"%copies) + ("  •  Walk to delivery" if d.settings.hints else ""),14,SKY)
		primary = button(col,"Unpack delivery","receive","",true)
		if d.day==1 and d.settings.hints:
			button(col,"Preview $8 posters  ·  Desk / Upgrades","preview","posters")
		return
	var line = row(col)
	text(line,"Shelf  %d / %d"%[occupied,store.capacity()],16,WHITE,true).size_flags_horizontal = SIZE_EXPAND_FILL
	text(line,"%d in back"%remaining,14,SKY)
	var starter_set = count_at("shelf","curb") and count_at("shelf","tide") and count_at("shelf","orbit")
	if d.settings.hints and d.day==1 and not starter_set:
		text(col,"Label Curb at $20" if not occupied else "Display Curb, Tidebound and Orbit",14,GOLD)
	elif d.day==2 and not occupied:
		button(col,"Choose Friday stock","page","Supplier")
	var actions = row(col)
	var ready = remaining>0 and store.free_slot()>=0
	var recommend = ready and not (d.day==1 and starter_set)
	var pick = button(actions,"Pick up case" if ready else "Stock","pick" if ready else "page","" if ready else "Stock",recommend)
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	if ready and remaining > 1:
		button(actions,"Tray","stack")
	var opening = button(actions,"Open shop","open","",not recommend)
	opening.size_flags_horizontal = SIZE_EXPAND_FILL
	primary = pick if recommend else opening


func trading(col: BoxContainer, scanning: bool):
	var d = store.data
	if store.event_active():
		var meet = store.EVENTS[d.event]
		note(col,"%s  •  %d racers"%[meet.name,d.booked],GOLD,17)
		if d.event=="lan" and not OS.has_feature("web"):
			button(col,"Link a second player","page","Race nights")
		var race = row(col)
		primary = button(race,"Race a lap","demo","",true)
		primary.size_flags_horizontal = SIZE_EXPAND_FILL
		button(race,"Finish  +"+money(store.event_price(d.event,d.booked)),"finish_event")
		return
	var first = d.customers[d.queue.front()] if d.queue else {}
	var trade = d.seller.status in ["ready","counter","accepted"]
	var title = row(col)
	var status = "Waiting for shoppers"
	var complete = d.customers.values().all(func(c): return c.state in ["gone","cancelled"])
	if complete:
		status = "Last shopper out"
	else:
		for buyer in d.customers.values():
			if buyer.state in ["arriving","browsing","queued"]:
				status = buyer.name+"  /  "+store.catalog[buyer.product].name
				break
	if not first and trade:
		status = d.seller.name+" offers "+store.catalog[d.seller.product].name
	elif not first and not complete:
		for buyer in d.customers.values():
			if buyer.state=="leaving" and buyer.decision in ["unavailable","decline"]:
				status = buyer.name + " • " + store.miss_text(buyer)
				break
	if first:
		status = first.name+"  /  "+store.catalog[d.items[first.item].product].name
		if d.hold.get("unit") in first.basket:
			status = "%s • Pickup #%s"%[first.name,d.hold.unit]
		if first.basket.size()==3: status += " ×2"
		if first.addon!="": status += " + "+store.catalog[first.addon].name
	note(title,status,WHITE)
	text(title,"%d sold"%d.sold,14,MINT,true)
	var actions = row(col)
	if first and first.settled:
		var scan = "Scan " + money(first.offer)
		if first.basket.size()>1:
			scan = "Scan %d / %d"%[first.scanned+1,first.basket.size()]
		if not scanning:
			primary = button(actions,scan,"scan",d.queue.front(),true)
		if not narrow or (not large and first.offer<10000):
			button(actions,"Till","table")
		button(actions,"Talk","page","Customer")
		if scanning:
			primary = button(actions,"Charge "+money(first.offer-store.credit_tender(first)),"sale",d.queue.front(),true)
	elif store.can_finalize():
		primary = button(actions,"Count the till","finalize","",true)
	elif d.phase=="open" and complete and not trade:
		primary = button(actions,"Close shop","close","",true)
	else:
		primary = button(actions,"Register","visit","register")
	primary.size_flags_horizontal = SIZE_EXPAND_FILL
	if trade:
		var appraisal = button(actions,"Trade-in","trade","",not first)
		if not first: primary = appraisal
	elif d.phase=="open" and not complete:
		button(actions,"Close","page","Close")
	elif complete and d.phase=="open" and store.request_name() and not d.hold:
		button(actions,"Requests","page","Requests")


func make_stick(edge, bottom):
	pad = Panel.new()
	pad.add_theme_stylebox_override("panel",style(Color("111d3870"),60,Color("ffffffac")))
	pad.mouse_filter = MOUSE_FILTER_STOP
	main.add_child(pad)
	set_place(pad,size.x-96-edge if store.data.settings.left else edge,bottom-110 if narrow or size.x<700 else size.y-118,96,96)
	knob = Panel.new()
	knob.add_theme_stylebox_override("panel",style(Color("fbf6dfd1"),30,Color.WHITE))
	knob.mouse_filter = MOUSE_FILTER_IGNORE
	pad.add_child(knob)
	set_place(knob,26,26,44,44)
	pad.gui_input.connect(func(e):
		if e is InputEventScreenTouch and e.pressed and finger<0:
			finger = e.index
			set_stick(e.position)
		if e is InputEventMouseButton and e.pressed and finger<0:
			finger = -2
			set_stick(e.position))


func set_stick(p: Vector2):
	stick = ((p-Vector2(48,48))/32).limit_length()
	if is_instance_valid(knob):
		knob.position = Vector2(26,26) + stick*28


func reset_stick():
	finger = -1
	set_stick(Vector2(48,48))


func toast(value: String, bad := false):
	cleanup(alert)
	alert = text(self,value,15,INK,true)
	alert.add_theme_stylebox_override("normal",style(RED if bad else MINT,9,Color.WHITE,8))
	alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alert_timer = 3.0
	position_alert()


func side_panel() -> bool:
	return size.x>=930 and page in ["Supplier","Requests","Stock"]


func position_alert():
	if not is_instance_valid(alert) or alert.is_queued_for_deletion():
		return
	# Keep live confirmations clear of the order form, including after rotation.
	var space = size.x-DOCK_WIDTH-DOCK_MARGIN if side_panel() else size.x
	var w = minf(space-22,406)
	set_place(alert,(space-w)*.5,83,w,38)
	alert.move_to_front()


func _process(delta):
	if is_instance_valid(clock) and store and store.data.phase=="open":
		var seconds = int(store.data.clock)
		clock.text = "Open %d:%02d"%[seconds/60,seconds%60]
	if alert_timer > 0:
		alert_timer -= delta
		if alert_timer<=0:
			cleanup(alert)


func hide_page():
	page = ""
	position_alert()
	main.show()
	cleanup(overlay)


func show_page(which: String, keep := false):
	if which == "Supplier" and page != which:
		supplier_filter = "All"
	# A resize can rebuild twice before either panel has its scroll range.
	# Carry the original offset until the last panel has finished layout.
	if not keep or page != which or not is_instance_valid(scroll):
		pending_scroll = 0
	elif pending_scroll == 0:
		pending_scroll = scroll.scroll_vertical
	_build_page(which,keep)
	if pending_scroll > 0:
		_restore_scroll.call_deferred(scroll)


func _restore_scroll(panel: ScrollContainer):
	if is_instance_valid(panel) and panel == scroll:
		panel.scroll_vertical = pending_scroll
		pending_scroll = 0


func _build_page(which: String, keep: bool):
	if not keep and page!=which:
		# A message from the previous view must not obscure the next action.
		cleanup(alert)
		alert = null
		alert_timer = 0.0
	cleanup(overlay)
	reset_stick()
	page = which
	if which=="Preview":
		scroll = null
		show_preview()
		return
	overlay = ColorRect.new()
	overlay.color = Color("08122fab")
	add_child(overlay)
	overlay.size = size
	main.visible = which not in ["Pocket","Case","Tabletop","Load shop","Recover"]
	if which=="Case" and store.data.carried:
		if not keep: case_side = ""
		overlay.color = Color("08122fee")
		Workbench.inspect(self)
		var d = store.data
		var item = d.items[d.carried]
		if d.hold.get("unit") == d.carried:
			note(list,d.hold.name+"  •  "+pickup_terms(d.hold.name),GOLD)
		if d.day >= 29 and store.catalog[item.product].type == "Game":
			var quote = store.Market.public_quote(d,item.product)
			if quote.featured:
				note(list,"Club pick through day %d. A sale is still uncertain."%(store.Campaign.number(d.day)*7),MINT)
			button(list,"Check ads & sales","research",item.product)
		return
	if which=="Tabletop":
		if not keep: cash_note = 0
		overlay.color = Color.TRANSPARENT
		Workbench.register(self)
		return
	if which=="Pocket":
		overlay.color = Color("08122f44")
		Workbench.pocket(self)
		return
	var panel = card(overlay,16,Color("132039"))
	var w = minf(size.x-20,DOCK_WIDTH)
	var h = minf(size.y-26,644)
	set_place(panel,size.x-w-DOCK_MARGIN if side_panel() else (size.x-w)*.5,(size.y-h)*.5,w,h)
	var layout = row(panel,true,10)
	var title = row(layout)
	note(title,which,GOLD,20)
	# Keep irreversible trade controls outside the scrolling offer area.
	# The same positions are reserved before and after any counteroffer.
	var quoting = which=="Trade-in" and not store.data.seller.unsafe
	if quoting: button(title,"Pass","refuse")
	if which != "Load shop": button(title,"Back","back")
	if which == "Supplier":
		var tabs = row(layout,false,4)
		for group in ["All","GX","Zip","Arc","Gear"]:
			var tab = button(tabs,group,"filter",group,group==supplier_filter)
			tab.size_flags_horizontal = SIZE_EXPAND_FILL
			if group == supplier_filter:
				tab.text = "• " + group
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	layout.add_child(scroll)
	list = row(scroll,true,10)
	pages(which)
	if quoting:
		var seller = store.data.seller
		var agreed = seller.status=="accepted"
		var tender = row(layout)
		var cash = button(tender,"Pay "+money(seller.accepted+seller.parts) if agreed else "Cash","purchase","",agreed)
		var credit = button(tender,money(store.credit_bid())+" credit" if agreed else "Credit","credit")
		for control in [cash,credit]:
			control.size_flags_horizontal = SIZE_EXPAND_FILL
			control.disabled = not agreed
	position_alert()


func show_preview():
	main.hide()
	overlay = Control.new()
	add_child(overlay)
	overlay.size = size
	var u = store.upgrades[preview_id]
	var panel = card(overlay,10)
	var col = row(panel,true)
	var title = "Preview  /  "+u.name
	if preview_id in ["expand","link"]: title += " + prerequisites"
	note(col,title,GOLD)
	var actions = row(col)
	button(actions,"Back","back")
	var buy = button(actions,"Buy "+money(u.cost)+"  ·  Rep %d"%u.rep,"upgrade",preview_id,true)
	buy.size_flags_horizontal = SIZE_EXPAND_FILL
	buy.disabled = not store.can_upgrade(preview_id)
	var w = minf(size.x-20,490)
	set_place(panel,(size.x-w)*.5,size.y-126,w,114)


func item_card(product: String, detail: String) -> VBoxContainer:
	var box = row(card(list,10,Color("203455")),true,7)
	var desc = row(box)
	if store.catalog[product].type=="Game":
		var art = TextureRect.new()
		var tex = AtlasTexture.new()
		tex.atlas = Art.sleeve(product)
		var uv = Art.region(product)
		tex.region = Rect2(uv.position*tex.atlas.get_size(),uv.size*tex.atlas.get_size())
		art.texture = tex
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.custom_minimum_size = Vector2(52,78)
		desc.add_child(art)
	var info = row(desc,true,2)
	var model = store.catalog[product].model
	note(info,store.catalog[product].name+("  •  "+model if model else ""),WHITE,16)
	note(info,detail)
	return box


func settings_page():
	var options = {
		"badge":"Badge", "sign":"Shop sign", "sleeve":"Sleeve", "hints":"First-sale hints",
		"left":"Left-handed controls", "assist":"Aim assist", "slow":"Slow camera",
		"large":"Large text", "contrast":"High contrast", "mute":"Mute", "haptic":"Haptics"
	}
	for key in options:
		var choice = store.data.settings[key]
		var title = str(choice)
		if choice is bool:
			title = "On" if choice else "Off"
		button(list,options[key]+"  ·  "+title,"setting",key)
	button(list,"Privacy & licenses","page","Privacy & licenses")


# Repeat the public request on the held copy. A visit's spending limit stays private.
func pickup_terms(who: String) -> String:
	var title = store.catalog[store.PICKUPS[who]]
	return {
		"Ellis":"“Save me %s with the booklet. The guide says %s.”"%[title.name,money(title.reference)],
		"Rae":"“Can you hold %s for my niece? I saw %s in the guide.”"%[title.name,money(title.reference)],
		"Blair":"“I can spend $16 for a tested Curb. I don't need the manual.”",
		"Casey":"“The kids own Orbit. Can $130 cover a GX and a spare pad?”",
		"Sid":"“That lap was wild! Hold a Curb for me at $20. I’ll try to make it after work.”",
		"Dee":"“Save me Signal Harbor for Saturday. No spoilers! I have $32.”",
		"Dale":"“Hold an Arc. We’ll also need a spare Arc Pad. $115 for both.”",
		"Kit":"“Can you save two Wormhole cartridges and a link lead for $65?”",
		"Rory":"“I’ll pay %s for the disc we raced on.”"%money(store.Collection.OFFER)
	}.get(who,"“Can you hold %s for %s?”"%[title.name,money(title.reference)])


func pickup_choices(plan: Dictionary):
	var d = store.data
	if not d.hold:
		if plan.unit:
			if plan.on_hand == 1 and plan.ready == 1:
				note(list,"Last copy. Hold #%s now and other shoppers can’t buy it today."%plan.unit,GOLD)
			elif d.items[plan.unit].location == "transit":
				note(list,"Copy #%s is already on the truck for tomorrow."%plan.unit)
				if plan.on_hand:
					note(list,"Your stock here stays available for sale.")
			else:
				note(list,"%d copies can fill this request."%plan.ready)
			button(list,"Hold #%s  •  Free"%plan.unit,"pin",plan.name,true)
			if plan.ready > 1 or not plan.on_hand:
				return
		else:
			note(list,"No copy yet. Promising without stock risks a missed pickup.",GOLD)
			button(list,"Promise without stock","pin",plan.name)
	if not plan.cost:
		note(list,plan.reason,MINT if plan.unit and d.hold else RED)
		return
	if plan.express:
		note(list,"Standard orders arrive tomorrow. Rush includes a %s fee, once a day."%money(store.EXPRESS_FEE))
	elif plan.unit:
		note(list,"Or leave #%s for sale and reserve tomorrow’s delivery."%plan.unit)
	else:
		note(list,"Order before opening for delivery tomorrow.")
	var left: int = d.cash - plan.cost
	var gross: int = plan.price - plan.cost
	var result := "gross profit" if gross >= 0 else "gross loss"
	note(list,"%s total cost  •  %s %s if sold at %s."%[money(plan.cost),money(absi(gross)),result,money(plan.price)],WHITE)
	if plan.available:
		note(list,"%s cash now  •  %s after order"%[money(d.cash),money(left)])
		var due: int = d.day + (7 - d.day % 7) % 7
		if left < plan.rent:
			note(list,"Then %s short of %s rent due day %d."%[money(plan.rent-left),money(plan.rent),due],GOLD)
	else:
		note(list,"%s cash now  •  %s"%[money(d.cash),plan.reason],RED)
	var action := "Rush today" if plan.express else "Order & hold"
	button(list,action+"  •  "+money(plan.cost),"cover",plan.name).disabled = not plan.available


func requests_page():
	var d = store.data
	var plan = store.pickup_plan()
	if d.hold:
		var h = d.hold
		var product = store.catalog[h.product].name
		note(list,"%s • %s • Due day %d"%[h.name,product,h.day],GOLD,17)
		note(list,pickup_terms(h.name),WHITE)
		if h.unit:
			var item = d.items[h.unit]
			var status := "Label and display before pickup."
			if item.location == "shelf": status = "On display."
			elif item.location == "customer": status = "At checkout."
			elif item.location == "transit": status = "Arrives day %d. Unpack before opening."%item.available_day
			elif item.location == "box": status = "At receiving. Unpack, label and display."
			note(list,"Copy #%s reserved. %s"%[h.unit,status])
		elif plan:
			pickup_choices(plan)
		else:
			note(list,"No matching copy yet. Find one before opening on pickup day.",RED)
	if d.hold.get("name") in ["Casey","Dale","Kit"]:
		note(list,"A hold protects one item. Set aside the rest of the order too.",GOLD)
	var who = store.request_name()
	if who and who != d.hold.get("name") and d.phase in ["prep","open"]:
		note(list,"%s wants a pickup tomorrow"%who,WHITE,17)
		note(list,pickup_terms(who))
		note(list,"One free hold. A missed promise costs 2 reputation, even if you close early.")
		if plan and not d.hold:
			pickup_choices(plan)
		else:
			button(list,"Promise pickup to "+who,"pin",who,true).disabled = not d.hold.is_empty()
	elif not d.hold:
		note(list,"No pending pickups. Check back as regulars stop by.")
	button(list,"Check stock","page","Stock")
	note(list,"%d kept  •  %d broken  •  %d repeat visits"%[d.kept,d.broken,d.regulars],MINT)
	note(list,"%d no-shows  •  %d fair declines"%[d.no_shows,d.fair_declines])


func customer_page():
	var d = store.data
	if not d.queue:
		note(list,"Wait for the next shopper.")
		return
	var id = d.queue.front()
	var c = d.customers[id]
	note(list,c.name+"  •  "+store.catalog[c.product].name,GOLD,18)
	var profile = store.Regulars.conversation(store,c)
	if d.items[c.item].product != c.product:
		note(list,"Taking "+store.catalog[d.items[c.item].product].name+" instead of "+store.catalog[c.product].name,GOLD)
	if c.asked:
		note(list,"“%s”"%profile.reply,WHITE,17)
	else:
		button(list,profile.ask,"ask",id,true)
	if c.name=="Jo" and not c.scanned:
		if count_at("shelf","pad") + int(c.addon == "pad") == 1:
			note(list,"Last spare pad • $18 now, or keep it for Casey’s possible $128 set on Friday.",GOLD)
		if c.addon:
			button(list,"Just Fury • return the spare pad","drop_extra",id)
		else:
			button(list,"Offer a GX pad from the shelf","offer_extra",id)
	elif c.name=="Casey" and c.addon:
		note(list,"Orbit at home. One pad in the GX box and one for the second player.")
	for unit in c.basket:
		var item = d.items[unit]
		note(list,"#%s  •  %s  •  %s  •  %s"%[unit,store.catalog[item.product].name,item.condition.capitalize(),money(item.price)])
	note(list,"%d scanned  •  %s due"%[c.scanned,money(c.offer)],MINT)
	button(list,"Decline and return stock","cancel_sale",id)


func cart_preview(route: String, caption: String):
	var cost = store.cart_cost(route)
	var left = store.data.cash - cost
	button(list,caption + "  •  " + money(cost),"invest",route,route=="hardware")
	note(list,money(left)+" left" if left>=0 else "Short by "+money(-left), MINT if left>=0 else RED)


func supplier_news():
	var d = store.data
	note(list,store.forecast(),WHITE)
	button(list,"Release calendar","page","Calendar")
	if d.day == store.catalog.turbo.release - 1:
		note(list,"Finch tomorrow • Order a Zip (%s) today. Save %s for the cartridge."%[money(store.catalog.zip.cost),money(store.catalog.turbo.cost)],GOLD)
	if d.day == store.catalog.toast.release - 1 and not OS.has_feature("web"):
		note(list,"Toast tomorrow • Two Zips and a lead (%s). Save %s for two cartridges."%[money(store.catalog.zip.cost*2+store.catalog.link.cost),money(store.catalog.toast.cost*2)],GOLD)
	if d.reorder and d.phase=="prep":
		var missing = store.catalog[d.reorder]
		note(list,"Missed yesterday • "+missing.name,GOLD)
		if (d.reorder!="gx" or d.day>=4) and store.wholesale(d.reorder):
			button(list,"Reorder for tomorrow  •  "+money(store.wholesale(d.reorder)),"order",d.reorder).disabled = d.cash<store.wholesale(d.reorder)
		else:
			note(list,"GX orders reopen Saturday." if d.reorder == "gx" else "Out of print. Watch the trade counter.")
	if d.hold:
		note(list,"Pickup day %d  •  %s needs %s"%[d.hold.day,d.hold.name,store.catalog[d.hold.product].name],GOLD)
	if d.day==2 and d.phase=="prep":
		note(list,"Thursday • Two ways to grow",GOLD,18)
		note(list,"Prepay Friday’s GX today. It includes one pad, power and AV. Add a Twin Pad for Casey’s second player.")
		cart_preview("hardware","GX + pad + Fury")
		note(list,"GX needs two adjacent spaces. Set + spare at guide • $128 sale on $76 cost, $52 possible gross profit.")
		note(list,"At 4 rep, stock the second rack with used games to attract more buyers and sellers.")
		cart_preview("used","Used rack + Fury")
		note(list,"GX + rack + Fury costs $137 before a second pad. You can also stay small and buy just Fury below.")
	note(list,"Launch stock arrives today. Refills arrive tomorrow. Rush one older game each day for %s extra."%money(store.EXPRESS_FEE))


func supplier_page():
	var d = store.data
	note(list,"%s  •  Order before opening"%money(d.cash),MINT,16)
	if supplier_filter == "All":
		supplier_news()
	var products = store.catalog.keys().filter(func(id):
		var p = store.catalog[id]
		if not p.active: return false
		if supplier_filter == "Gear": return p.type in ["Console","Accessory"]
		return supplier_filter == "All" or supplier_filter in p.platform.split(" + "))

	var priority = ["Console","Accessory","Game","Print","Care"]
	products.sort_custom(func(a,b):
		var date_a = store.catalog[a].release
		var date_b = store.catalog[b].release
		if date_a != date_b and (date_a == d.day or date_b == d.day): return date_a == d.day
		if supplier_filter != "All":
			# Keep launch titles first, then group the matching kit together.
			var a_rank = priority.find(store.catalog[a].type)
			var b_rank = priority.find(store.catalog[b].type)
			if a_rank != b_rank: return a_rank < b_rank
			if date_a != date_b and date_a < d.day and date_b < d.day: return date_a > date_b
		if date_a==date_b: return store.catalog[a].name < store.catalog[b].name
		return date_a < date_b)
	for id in products:
		var title = store.catalog[id]
		var available = count_at("backroom",id)+count_at("shelf",id)
		var arriving = count_at("box",id)+count_at("transit",id)
		var box = item_card(id,"%s • %s • Guide %s\n%d on hand  /  %d inbound"%[title.platform,title.type,money(title.reference),available,arriving])
		var unlock = (2 if d.day<=2 else 4) if id=="gx" else title.release - int(id in ["zip","arc"])
		var eta = "Today" if title.release==d.day else "Tomorrow"
		if title.type=="Console" and d.day==title.release-1: eta = "Due tomorrow"
		if id == "tap" and d.day >= 336: note(box,"Final GX Four Tap orders • day 365",GOLD)
		var cost = store.wholesale(id)
		var caption = eta+"  •  "+money(cost) if cost else "Discontinued"
		if d.day<unlock: caption = "Orders day %d"%unlock
		var advance = title.type=="Console" and d.day==title.release-1
		var buy = button(box,caption,"review_delivery" if advance else "order",id)
		buy.disabled = d.phase!="prep" or d.day<unlock or not cost or cost>d.cash or (title.type=="Console" and d.day<=title.release and available+arriving>0)
		if cost and title.type=="Game" and title.release<d.day and d.rush_day!=d.day:
			var total = cost + store.EXPRESS_FEE
			button(box,"Rush today  •  "+money(total),"rush",id).disabled = d.phase!="prep" or d.cash<total


func handhelds():
	var d = store.data
	var h = d.handheld
	note(list,"Turbo Finch    /    Jan 20",GOLD,18)
	note(list,"You   %d/12       Kit   %d/12"%[h.best,h.rival],MINT,18)
	if h.rival == 12 and not h.rematch:
		note(list,"Kit flew a perfect twelve! Can you match it?" if h.best < 12 else "Tied for a perfect flight!",GOLD)
	elif h.rematch:
		note(list,"Kit’s back! Put out Turbo Finch for up to $25." if h.rematch == d.day else "Kit wants a rematch tomorrow. Save a Turbo Finch for the shelf.",GOLD)
	else:
		note(list,"Beat Kit’s score to earn a return visit and a chance to sell a cartridge.")
	if store.can_fly():
		button(list,"Fly Turbo Finch","handheld","finch",true)
	else:
		note(list,"Before opening, unpack a spare Zip Pocket and Turbo Finch.")
	note(list,"Toast Patrol    /    Jan 24",GOLD,18)
	if h.round:
		note(list,"Served %d/6  •  Earned %s. Gear returned to stock."%[h.round-1,money(store.toast_income(d))],MINT)
	elif h.gear:
		note(list,"Charged Zips #%s and #%s  •  Toast #%s and #%s  •  Lead #%s"%[h.gear[0],h.gear[2],h.gear[1],h.gear[3],h.gear[4]],MINT)
		if not OS.has_feature("web"):
			button(list,"Host Toast Patrol","handheld","toast",true).disabled = no_checkpoint
		button(list,"Release gear without playing","release_toast")
	else:
		note(list,"Two Zip Pockets with included batteries, two cartridges and a Zip Link Lead. Host before opening for $1 plus $1 per perfect pair.")
		if d.day >= store.catalog.toast.release and d.phase == "prep" and not OS.has_feature("web"):
			button(list,"Fit batteries & reserve all five","reserve_toast").disabled = no_checkpoint
	if OS.has_feature("web"):
		note(list,"Linked games require the native app on both devices.")
	else:
		note(list,"Guest on the same trusted Wi-Fi? Your own stock and cash stay untouched.")
		button(list,"Join Toast Patrol","handheld","guest")
		button(list,"Join Jo’s GX rally","handheld","copilot")
	if d.phase == "prep":
		button(list,"Supplier","page","Supplier")


func demo_buttons():
	var d = store.data
	if "demo" not in d.upgrades:
		return
	if d.demo:
		note(list,("Two GX sets and two Curb discs reserved." if d.demo.size()==4 else "GX and Curb reserved until close.") + (" Best %.2f s."%(d.best*.001) if d.best else ""))
		button(list,"Play Curb Circuit 02","demo","",true)
	elif d.phase=="prep":
		note(list,"Use a spare GX and Curb until close. Keep another Curb on sale for racers.")
		button(list,"Set up racing demo","setup_demo")


func race_nights():
	var d = store.data
	note(list,"%d nights hosted   •   %d cups   •   %s cash"%[d.events_hosted,d.cups,money(d.cash)],MINT)
	if d.event:
		var booked = store.EVENTS[d.event]
		note(list,booked.name+" • %d racers"%d.booked,GOLD,19)
		if d.event_done:
			note(list,"Jo collected %s from %d racers. See you next week!"%[money(d.event_income),d.attendance])
		elif store.event_active():
			if d.event=="lan" and not OS.has_feature("web"):
				note(list,"Play six gates with a friend on local Wi-Fi to finish the league and collect tickets. Exit to resume offline.")
				button(list,"Host Jo’s GX rally","handheld","rally",true)
			note(list,"The crowd is here. Race a lap or finish the night to collect entry fees.")
		else:
			note(list,"Booked for tonight. Close admission and serve the last shopper to start. Gear returns after counting the till.")
		return
	var invitation = store.Campaign.invitation(d.day)
	if invitation:
		note(list,"Jo  /  “The club’s asking for %s. Want to host?”"%store.EVENTS[invitation].name,WHITE,16)
	elif d.cups:
		note(list,"Jo  /  “Everyone’s asking when they can defend the cup. Want me to bring the bracket?”",WHITE,16)
	elif d.events_hosted:
		note(list,"Jo  /  “Word got around at school. Can we run two machines side by side?”",WHITE,16)
	else:
		note(list,"Jo  /  “My friends keep comparing lap times. Can we settle it here after closing?”",WHITE,16)
	note(list,"Book before opening. A linked race uses two GX sets, each with its own Curb disc. Gear stays off sale until you count the till.")
	if "demo" not in d.upgrades:
		button(list,"Find a demo booth","page","Upgrades")
	elif not d.demo and d.phase=="prep":
		button(list,"Set up racing demo","setup_demo","",true)
	for meet in store.event_options():
		var box = row(card(list,11,Color("203455")),true)
		text(box,meet.name,17,WHITE,true)
		if meet.id == invitation: note(box,"Club pick • optional",MINT)
		note(box,"%d of %d racers • %d days without sales"%[meet.attendance,store.EVENTS[meet.id].attendance,d.empty_days])
		note(box,"Serve shoppers to rebuild turnout. Booking confirms tonight’s field.")
		note(box,"Entry fees %s   •   Net %s"%[money(meet.income),money(meet.income-meet.cost)],MINT)
		if meet.reason: note(box,meet.reason,GOLD)
		button(box,"Book for "+money(meet.cost),"book",meet.id).disabled = meet.reason!=""


func pages(which: String):
	if which in ["Privacy & licenses","Components","Godot license"] or which.begins_with("License · "):
		preload("res://first_person/notices.gd").show(self,which)
		return
	var d = store.data
	match which:
		"Load shop":
			note(list,store.error,RED,17)
			note(list,"Saving is paused. Reloading discards unsaved actions in this window.")
			button(list,"Retry load","reload","",true)
			if store.has_backup:
				note(list,store.backup_summary,MINT)
				button(list,"Recover previous save…","page","Recover")
		"Desk":
			var date = Time.get_date_dict_from_unix_time(1041379200+86400*(d.day-1))
			note(list,"%s  •  %d/%d/%d  •  %d sold"%[d.settings.sign,date.month,date.day,date.year,d.total_sold],WHITE)
			note(list,"Rent %s due day %d. Order before opening."%[money(store.rent_due(d)),d.day+(7-d.day%7)%7])
			var featured = d.handheld.gear or d.day in [19,20,23,24] or d.handheld.rematch
			if featured:
				button(list,"Handhelds  •  Zip Pocket","page","Handhelds",true)
			button(list,"Pocket summary","page","Pocket")
			if no_checkpoint:
				note(list,"Save failed. Progress is only in memory.",RED)
				button(list,"Retry save","save","",true)
			if d.day >= 2:
				button(list,"Market notes","page","Market notes")
			if store.can_invite():
				button(list,"Call Kit about a used racer","invite")
			for target in ["Requests","Stock","Supplier","Upgrades","Settings","Calendar","Weekly books","How to play"]:
				button(list,target,"page",target)
			if not featured:
				button(list,"Handhelds & linked play","page","Handhelds")
			if d.day >= 2:
				button(list,"Personal collection","page","Personal collection")
			button(list,"Service desk","page","Service desk")
			button(list,"Race nights","page","Race nights")
			demo_buttons()
			var places = row(list)
			for target in ["home","box","register"]:
				button(places,{"home":"Floor","box":"Delivery","register":"Till"}[target],"visit",target).size_flags_horizontal = SIZE_EXPAND_FILL
			if not no_checkpoint: button(list,"Save shop","save")
			button(list,"Start over…","page","Restart")
		"Handhelds": handhelds()
		"Race nights": race_nights()
		"Settings": settings_page()
		"Customer": customer_page()
		"Requests": requests_page()
		"Supplier": supplier_page()
		"Review delivery":
			var title = store.catalog[allocation]
			note(list,"One "+title.name+"  /  Day %d"%title.release,GOLD,18)
			note(list,"Batteries included" if allocation=="zip" else "One pad, power and AV included")
			note(list,"Pay now. The order is final and arrives tomorrow. A pickup earns money only when you charge the buyer.")
			note(list,"Till after order   "+money(d.cash-title.cost),MINT)
			button(list,"Prepay "+money(title.cost),"order",allocation,true).disabled = d.cash<title.cost
			button(list,"Cancel • no charge","page","Calendar")
		"Walk":
			note(list,"Walk to this fixture? Move manually to stop at any time.",WHITE,17)
			button(list,"Walk over","walk","",true)
		"Recover":
			note(list,store.backup_summary,MINT)
			note(list,"Load the previous valid save? Unsaved actions will be lost.",WHITE,17)
			button(list,"Recover save","recover")
		"Replay week":
			note(list,store.replay_summary,MINT)
			note(list,"Replace this run with the earlier shop shown above? All changes since then will be lost.",WHITE,17)
			button(list,"Replay from week start","retry_week","confirm")
		"How to play":
			note(list,"Your first shift",GOLD,18)
			note(list,"Drag to look. Walk with the stick, WASD or arrows. E uses the yellow action. Esc opens the desk. Move manually to cancel a walk.")
			note(list,"Receive both packs, pick Curb and label it $20. Walk to a rack and tap a free slot. Put out Tidebound and Orbit, then open up.")
			note(list,"Scan every item at the register. Charge only when the total is right. At trade-in, check the disc, offer half the resale guide and confirm payment. Used games go on sale tomorrow.")
			note(list,"Check Requests before closing. Promised pickups need stock on display. After closing, read the report and order before opening tomorrow. The desk pauses the shop.")
			button(list,"Hide hints" if d.settings.hints else "Show hints","setting","hints")
		"Restart":
			note(list,"Replace this shop and its saved progress with a new shop?",WHITE,18)
			button(list,"Replace my shop","reset")

		"Stock":
			note(list,store.forecast(),GOLD)
			note(list,"Fetch backroom stock any time before closing. Trades need one night of testing.")
			if d.phase=="prep" and d.carried=="":
				button(list,"Order from supplier","page","Supplier",true)
			for product in store.catalog:
				var items = d.items.keys().filter(func(id): return d.items[id].product==product)
				if items.is_empty():
					continue
				var box = item_card(product,"%d %s  /  %d on shelf"%[items.size(),"copy" if items.size()==1 else "copies",count_at("shelf",product)])
				for id in items:
					var i = d.items[id]
					var location = "In hand" if d.carried==id else ("Day %d"%i.available_day if i.available_day>d.day else i.location.capitalize())
					if id in d.stack: location = "In tray"
					if d.hold.get("unit","")==id: location = "%s #%s"%[d.hold.name,id]
					if i.variant:
						note(box,"#"+id+"  "+store.Provenance.describe(i.variant),GOLD)
					var tag = money(i.price) if i.price else "Unpriced"
					var b = button(box,"%s  ·  %s  ·  %s"%[location,i.condition.capitalize(),tag],"pick",id)
					b.disabled = d.phase not in ["prep","open"] or (d.phase=="open" and i.location!="backroom") or i.location not in ["shelf","backroom"] or d.carried!="" or i.available_day>d.day
		"Floor plan":
			floor_plan()
		"Upgrades":
			if d.phase=="prep":
				button(list,"Move a bay","page","Floor plan")
				if "printer" in d.upgrades:
					button(list,"Label new shelf games at guide","labels")
				if "remodel" in d.upgrades:
					button(list,"Switch to "+("cool tile" if d.walnut else "warm walnut"),"finish")
					button(list,"Change sign • "+d.settings.sign,"setting","sign")
			note(list,"Reputation %d / 100    ·    %s cash"%[d.rep,money(d.cash)],MINT)
			note(list,"%d display slots  •  %s"%[store.capacity(),"Expanded shop" if "expand" in d.upgrades else "Starter unit"])
			if d.clerk:
				note(list,"Restock shift paid • %d stocked"%d.restocked,MINT)
			elif d.phase=="prep":
				note(list,"30 rep • Restock shift. Keep your stickers, use guide prices on unmarked stock. Holds stay yours.")
				button(list,"Hire clerk today • $12","hire").disabled = d.rep < 30 or d.cash < store.WAGE
			button(list,"Race nights with Jo","page","Race nights")
			for id in store.upgrades:
				var u = store.upgrades[id]
				var box = row(card(list,11,Color("203455")),true)
				text(box,u.name,17,WHITE,true)
				note(box,u.description)
				var b = button(box,"Installed" if id in d.upgrades else "Buy %s  ·  Rep %d"%[money(u.cost),u.rep],"upgrade",id)
				b.disabled = not store.can_upgrade(id)
				if b.disabled and store.upgrade_blocker(id).begins_with("Move"):
					note(box,store.upgrade_blocker(id),GOLD)
				if id not in d.upgrades and d.phase=="prep" and not store.Service.TOOLS.has(id) and id!="printer":
					button(box,"Preview in shop","preview",id)
			demo_buttons()
		"Close","Open":
			if which=="Close":
				note(list,"Stop admitting shoppers? This cancels unfinished trade-ins. Serve any shoppers already inside before counting the till.",WHITE)
				button(list,"Close admission","close")
			else:
				note(list,"No copies on display. Shoppers can only buy from the rack. Open anyway?",WHITE)
				button(list,"Open empty shop","open","empty")
		"Service desk":
			note(list,"Trade credit • "+money(store.Service.outstanding(d.service)),GOLD,17)
			if d.service.discarded:
				note(list,"Opened returns discarded • %d" % d.service.discarded)
			for who in d.service.balances:
				note(list,who+" • "+money(d.service.balances[who]))
			note(list,"Refund the original tender within seven days. Returned stock stays off sale until repaired and tested.")
			if d.phase != "prep":
				note(list,"Come back before opening for returns and repairs.",GOLD)
				return
			for id in d.items:
				var item = d.items[id]
				if item.location != "quarantine": continue
				note(list,"#"+id+"  "+store.catalog[item.product].name+" • Quarantined",RED)
				if id in d.service.jobs:
					var job = d.service.jobs[id]
					button(list,"Test and wipe • day %d"%job.ready,"retest",id).disabled = job.ready>d.day or "mat" not in d.upgrades
				elif store.catalog[item.product].trade:
					var part = store.Service.part_for(item.product)
					button(list,"Repair tonight • "+money(store.catalog[part].cost),"repair",id).disabled = "bench" not in d.upgrades
				else:
					note(list,"Opened • no resale value. Discard on day %d." % (item.available_day + store.Service.RETENTION_DAYS))
			for id in d.service.sales:
				var line = d.service.sales[id]
				note(list,"Day %d • %s • #%s %s"%[line.day,line.buyer,id,store.catalog[line.product].name])
				var substitute = store.Service.replacement(d,id)
				if substitute:
					button(list,"Exchange for #"+substitute,"exchange",id+"|"+line.receipt+"|"+substitute)
				button(list,"Refund %s + %s credit"%[money(line.price-line.credit),money(line.credit)],"refund",id+"|"+line.receipt)
		"Personal collection":
			store.Collection.page(self)
		"Market notes":
			var quote = d.seller
			var current := research_id
			var pick: String = store.Market.featured(d) if d.day >= 29 else ""
			if quote.get("inspected") and quote.status in ["ready","accepted","counter"]:
				button(list,"Back to "+quote.name+"’s quote","page","Trade-in",true)
				if not current: current = quote.product
			elif d.carried and store.catalog[d.items[d.carried].product].type == "Game":
				button(list,"Back to copy #"+d.carried,"page","Case")
				if not current: current = d.items[d.carried].product
			if pick:
				note(list,"Club pick through day %d  •  %s"%[store.Campaign.number(d.day)*7,store.catalog[pick].name],MINT,17)
				note(list,"More people are talking about it. Visits aren’t guaranteed.")
				if not current: current = pick
				if current != pick:
					button(list,"Check the club pick","research",pick)
			market_notes(current if current else "curb")
			note(list,"Distributor index  /  Check another game",GOLD)
			for id in store.catalog:
				var title = store.catalog[id]
				if title.type == "Game" and title.release <= d.day and id != pick:
					button(list,title.name,"research",id)
		"Trade-in":
			var seller = d.seller
			var item = store.catalog[seller.product]
			item_card(seller.product,"%s  •  %s  •  %s\nAsking %s  /  List %s"%[seller.name,item.platform,seller.condition.capitalize(),money(seller.asking),money(seller.resale)])
			if seller.variant:
				note(list,"Scroll for research & offers ↓",MINT)
				var tray := Control.new()
				tray.custom_minimum_size.y = 154
				tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
				list.add_child(tray)
				tray.draw.connect(func(): Workbench.draw_case(tray,seller.product,seller.condition,true,false,0,seller.variant.manual))
				note(list,store.Provenance.describe(seller.variant),GOLD)
				if d.day == 2 and seller.status == "ready":
					var early = seller.variant.printing == 1
					button(list,"Inspect the reissue" if early else "Inspect the first printing","compare","later" if early else "first")
					note(list,"Sam • One today. The booklet has the original shortcuts. I’ll take the other one home.")
					if early:
						note(list,"My sister drew that track map. Would you keep this one? June collects them too.")
						button(list,"Suggest keeping it • pass on both","advise_sam")
			if d.day >= 2:
				button(list,"Check ads & sales","page","Market notes")
			var condition = {
				"good":"Clean disc, intact case and booklet.",
				"fair":"Light scratches, case scuffed, no booklet.",
				"worn":"Visible wear, cracked case, no booklet."
			}
			if seller.unsafe:
				note(list,"Stick drift and failed buttons. Return the pad." if item.type=="Accessory" else "Deep ring scratch. Boot failed twice. Pass on this disc.",RED,17)
				button(list,"Return faulty pad" if item.type=="Accessory" else "Return unreadable copy","refuse","",true)
				return
			if item.type != "Game":
				note(list,item.platform+" test mat • Both sticks centered. Buttons respond.",MINT)
				if item.type == "Console":
					note(list,"Model matches box. Power, disc and video pass. Settings and saves wiped.",WHITE)
					if seller.parts:
						note(list,"Missing Arc AV lead. Bench lead tested. Replacement "+money(seller.parts)+" charged once at purchase.",GOLD)
					else:
						note(list,"Power and AV leads included. Manual present.",MINT)
			elif item.platform=="Zip":
				var shell = {"good":"Clean contacts. Manual present.", "fair":"Scuffed shell. No manual.", "worn":"Worn label. No manual."}
				note(list,"Cartridge boots. Saves wiped. "+shell[seller.condition],WHITE)
			elif seller.parts:
				note(list,"Boot passed. "+condition[seller.condition]+" Replacement case costs "+money(seller.parts)+".",WHITE)
				if seller.asking + seller.parts > seller.resale:
					note(list,"At asking price you lose "+money(seller.asking + seller.parts - seller.resale)+" even at guide.",RED)
			else:
				note(list,"Boot passed. "+condition.get(seller.condition,"Check contents."),WHITE)
			if d.day > 28 and seller.name == "Morgan":
				note(list,"Second Spin made me a cash offer. I know what this printing sells for.",GOLD)
			elif d.day > 28 and seller.name == "Pat":
				note(list,"I saw one listed for twice this. My cousin says it’s original.",GOLD)
			elif d.day > 28 and seller.name == "Sam":
				note(list,"The last bus is due. Cash now beats waiting for a better deal.",MINT)
			note(list,"Sam can counter once." if seller.name=="Sam" else "In a hurry. A low offer may end the deal.",GOLD)
			note(list,"On hand %s  •  Resell tomorrow. Back parks this quote."%money(d.cash))
			if d.day == 1 and seller.product == "curb":
				if d.hold.get("name")=="Blair":
					note(list,"Promised to Blair • Buy a working Curb, then display it tomorrow for $16 or less.",MINT)
				elif not d.hold:
					note(list,"Blair • Tomorrow I can pay $16 for a tested Curb. Can you save me this one?",GOLD)
					button(list,"Promise Blair a copy","pin","Blair")
			match seller.status:
				"ready":
					for offer in store.bid_choices():
						button(list,"Offer "+money(offer),"offer",str(offer))
				"counter":
					var counter = store.bid_choices().front()
					note(list,"“Could you do %s?”"%money(counter),GOLD,18)
					button(list,"Accept "+money(counter),"offer",str(counter),true)
				"accepted":
					note(list,"Agreed with %s • %s. Choose cash or credit below."%[seller.name,money(seller.accepted)],MINT,17)
		"Calendar": calendar_page()
		"Weekly books": week_books()
		"Stock & cash":
			for w in d.books:
				note(list,"Days %d–%d"%[w.first,w.last],GOLD,18)
				note(list,store.Finance.summary(store,w),WHITE)
			button(list,"Back to weekly books","page","Weekly books")
		"Receipt math":
			for receipt in d.receipts:
				note(list,receipt.name+"  •  "+money(receipt.total),GOLD)
				for line in receipt.lines:
					note(list,"#"+line.id+"  •  "+store.catalog[line.product].name,MINT)
					note(list,store.Finance.inspect(line,store.rent_due(d)),WHITE)
					var right = d.service.sales.get(line.id,{})
					if right:
						note(list,"Till +%s  •  Credit %s"%[money(line.price-right.credit),money(right.credit)])
			button(list,"Back to report","page","Report")
		"Report":
			report()


func market_notes(product: String):
	var d = store.data
	var q = store.Market.public_quote(d,product)
	note(list,store.catalog[product].name+"  /  Day "+str(d.day),GOLD,19)
	if d.day >= 29 and q.bulletin:
		note(list,q.bulletin,WHITE)
	if product == "curb":
		note(list,"Jan 1, 2003  •  Club bulletin  /  SOLD",MINT)
		note(list,"$23  •  First printing, clean with track booklet. One sale, across town.",WHITE)
		note(list,"Dec 12, 2002  •  Dial-up classifieds  /  ASK",GOLD)
		note(list,"$59  •  Sealed launch copy. Still unsold on Jan 1, 2003.")
	else:
		note(list,"Club bulletin • No verified sale for this edition.")
	if product == "curb" and d.history.get("Sam referral") == "June" and d.day <= 3:
		note(list,"Sam • Thanks for saving the map. June’s looking for another first print on Friday.",MINT)
	note(list,"Today’s mall circular  /  "+q.cause,GOLD)
	note(list,"Joystick Monthly • Local interest looks "+q.signal+".",MINT)
	note(list,"Big Box  •  "+(money(q.mainstream) if q.mainstream else "Out of stock")+"     Second Spin phone desk  •  "+(money(q.specialist) if q.specialist else "Out of stock"),WHITE)
	note(list,"Distributor  •  "+(money(q.wholesale)+" to replace standard stock" if q.wholesale else "No new stock"))
	for id in d.service.sales:
		var line = d.service.sales[id]
		if line.product == product:
			note(list,"Our till  •  Day %d  /  #%s sold for %s"%[line.day,id,money(line.price)],MINT)
			note(list,store.Provenance.describe(line.variant))


func calendar_page():
	var d = store.data
	var cal = store.Campaign
	var day = d.day
	var name_day = cal.DATES[day-1] if day <= cal.DATES.size() else "Regulars’ club"
	note(list,"Day %d  /  %s"%[day,name_day],GOLD,18)
	note(list,cal.goal(d))
	if day in [19,20,23,24] or d.handheld.rematch:
		button(list,"Handhelds","page","Handhelds")
	if d.hold:
		note(list,"%s • Day %d • %s"%[d.hold.name,d.hold.day,store.catalog[d.hold.product].name],MINT)
	elif store.request_name() and d.phase in ["prep","open"]:
		var who = store.request_name()
		note(list,"%s asked about %s for tomorrow."%[who,store.catalog[store.PICKUPS[who]].name],GOLD)
		button(list,"Review request","page","Requests")
	note(list,"Pickups are unpaid. A missed promise costs 2 rep. Supplier prepayments are final. Confirm before opening or skip.")
	button(list,"Supplier","page","Supplier")
	button(list,"Weekly books","page","Weekly books")
	for date in range(day,mini(28,day+6)+1):
		var ids = store.catalog.keys().filter(func(id): return store.catalog[id].active and store.catalog[id].release == date)
		if ids.is_empty(): continue
		note(list,"JAN %02d   /   %s"%[date,cal.DATES[date-1]],GOLD,17)
		for id in ids:
			var p = store.catalog[id]
			var cost = money(p.cost)+" launch cost" if date > day else money(store.wholesale(id))+" cost"
			var box = item_card(id,"%s  /  %s guide • %d space%s"%[cost,money(p.reference),p.width,"s" if p.width>1 else ""])
			if p.type=="Console":
				note(box,"Batteries included" if id=="zip" else "Includes 1 pad, power and AV")
				var space = store.display_slots().any(func(i): return store.fits(i,p.width,id,p.reference))
				note(box,"Space available" if space else "Make room before stocking",MINT if space else GOLD)
				if count_at("transit",id):
					note(box,"Prepaid • arrives day %d"%date,MINT)
				elif day==date-1 and d.phase=="prep":
					button(box,"Review tomorrow’s order • "+money(store.wholesale(id)),"review_delivery",id).disabled = store.wholesale(id)>d.cash
				elif date==day and (id=="gx" or d.items.values().any(func(i): return i.product == id) or d.phase!="prep"):
					var sold = d.receipts.any(func(r): return r.lines.any(func(line): return line.product==id))
					note(box,("Sold out" if sold else "Allocation closed")+" • reorder day %d"%(date+1),GOLD)
				else:
					note(box,"One box • prepay day %d for launch"%[date-1] if day<date else "Launch stock available before opening")


func week_books():
	var d = store.data
	note(list,"Week %d   /   through last paid close"%store.Campaign.number(d.day),GOLD,17)
	note(list,store.Campaign.goal(d),WHITE)
	if not d.books:
		note(list,"Count the till to start a ledger. Earlier builds did not keep daily figures.")
		return
	button(list,"Turnover, aging & commitments","page","Stock & cash")
	var weeks = d.books.duplicate()
	weeks.reverse()
	for w in weeks:
		var box = row(card(list,11,Color("203455")),true)
		note(box,"Days %d–%d   /   %d sold • %d missed"%[w.first,w.last,w.served,w.missed],GOLD,17)
		var net = store.Campaign.profit(w)
		note(box,"Operating profit "+money(net),MINT if net >= 0 else RED,18)
		note(box,"Sales %s • cost %s\nTickets %s • fees %s\nWages %s • rent %s"%[
			money(w.sales),money(w.cost),money(w.tickets),money(w.fees),money(w.wages),money(w.rent)])
		if w.refunds or w.outstanding or w.issued or w.redeemed:
			note(box,"Refunds %s • returned cost %s\nCredit issued %s • used %s • restored %s\nOutstanding %s"%[
				money(w.refunds),money(w.returned_cost),money(w.issued),money(w.redeemed),money(w.restored),money(w.outstanding)])
		note(box,"Stock & parts %s • investments %s\nCash %s → %s"%[
			money(w.purchases),money(w.investment),money(w.opening),money(w.closing)],WHITE)
		note(box,"Used at profit %d • bundles %d\n%d pickups • %d events • %d sales from %d trials"%[
			w.used,w.bundles,w.promises,w.events,w.conversions,w.trials])
		if w.returning:
			note(box,"Back again • "+", ".join(w.returning),MINT)


func report():
	var d = store.data
	var failed = d.phase=="bankrupt"
	note(list,"Day %d  /  %d sold  •  %d missed"%[d.day,d.sold,d.missed],WHITE,18)
	if failed:
		note(list,"Rent unpaid. You needed %s more."%money(d.rent-d.cash),RED,17)
	else:
		note(list,"Rep %d  •  %d earned  •  %d repeat visits"%[d.rep,d.rep_gain,d.regulars],MINT,16)
	if d.handheld.rematch and d.handheld.best > d.handheld.rival:
		note(list,"Kit’s coming for a rematch. Put out Turbo Finch for $25 tomorrow.",GOLD)
	if d.handheld.round:
		note(list,"Toast Patrol  •  %d/6  •  Tickets %s"%[d.handheld.round-1,money(store.toast_income(d))],MINT)
	var fee = 0
	if d.event_done:
		if d.events_hosted == 1:
			note(list,"Jo marked the Curb disc we raced on. Check Personal collection tomorrow.",GOLD)
		var meet = store.EVENTS[d.event]
		fee = meet.cost
		note(list,"%s  •  %d racers"%[meet.name,d.attendance],GOLD,17)
		note(list,"Tickets %s  −  hosting %s  =  %s net"%[money(d.event_income),money(fee),money(d.event_income-fee)],MINT)
		if d.event=="cup":
			note(list,"Jo  /  “We used to meet in my basement. Now the whole mall shows up.”" if d.cups==1 else "Community cups hosted  •  %d"%d.cups,WHITE)
	for pair in [["Opening cash",d.opening_cash],["Net sales",d.revenue-d.service.refunds],["Cost of sales",store.Finance.today_cost(d)],
			["Gross profit",store.Finance.today_gross(d)],["Stock & upgrades",d.spent-fee-int(d.clerk)*store.WAGE],["Clerk wages",int(d.clerk)*store.WAGE],["Rent due" if failed else "Rent paid",d.rent],["Closing cash",d.cash]]:
		var line = row(list)
		text(line,pair[0],15,SKY).size_flags_horizontal = SIZE_EXPAND_FILL
		text(line,money(pair[1]),16,WHITE,true)
	if failed:
		if store.replay_summary:
			button(list,"Replay from checkpoint…","page","Replay week",true)
		else:
			note(list,"No viable week saved. Start over to open with six games and $75.",GOLD)
		button(list,"Start over…","page","Restart")
	else:
		if d.rent and not store.can_earn(d):
			note(list,"There’s no clear way to restock. You can keep playing or return to an earlier week.",GOLD)
			if store.replay_summary:
				button(list,"Review earlier shop…","page","Replay week")
			else:
				button(list,"Start over…","page","Restart")
		if d.day==1:
			if d.hold.get("name") == "Blair" and d.hold.unit:
				note(list,"Blair • Label copy #%s at $16 or less and display it before opening."%d.hold.unit,GOLD)
			elif d.items.values().any(func(i): return i.kind == "used" and i.product == "curb"):
				note(list,"Blair is looking for a tested racer tomorrow. Her limit is $16.",GOLD)
			if d.cash >= store.catalog.fury.cost:
				note(list,"Order Fury for $14 before opening. Compare the used rack and Friday’s GX in Supplier.",GOLD)
		elif d.day==2:
			note(list,"Friday • Casey needs GX and a second pad. A GX box needs two adjacent spaces.",GOLD)
		elif d.day==3:
			note(list,"Saturday • Order Signal Harbor for Dee before opening.",GOLD)
		elif d.hold:
			note(list,"Save %s for %s."%[store.catalog[d.hold.product].name,d.hold.name],GOLD)
		else:
			note(list,"Check Requests before your next order.",GOLD)
		button(list,"Start day %d"%(d.day+1),"advance","",true)
	if not failed:
		note(list,store.Campaign.goal(d),MINT)
		if d.books and d.day % 7 == 0:
			var net = store.Campaign.profit(d.books.back())
			note(list,"Week %d profit after bills • %s"%[store.Campaign.number(d.day),money(net)],GOLD,17)
		button(list,"Weekly books","page","Weekly books")
	if d.reorder and not failed:
		note(list,"Check tomorrow’s supplier for "+store.catalog[d.reorder].name+".",GOLD)
	if d.service.exchanges:
		note(list,"%d exchanges • Replacement cost %s, recovered %s"%[d.service.exchanges,money(d.service.exchange_basis),money(d.service.replaced_basis)])
	if d.service.refunds or d.service.credit_used or d.service.credit_issued:
		note(list,"Returns %s • Cost recovered %s"%[money(d.service.refunds),money(d.service.returned_cost)])
		note(list,"Credit issued %s • Used %s • Restored %s"%[money(d.service.credit_issued),money(d.service.credit_used),money(d.service.credit_restored)])
	note(list,"Credit outstanding • "+money(store.Service.outstanding(d.service)))
	if d.clerk:
		note(list,"Clerk restocked %d %s."%[d.restocked,"copy" if d.restocked==1 else "copies"])
	if d.event_done:
		note(list,"Jo • Keep serving the regulars. We lose two racers per idle day after one slow shift.")
	note(list,"Promises  •  %d kept  /  %d broken"%[d.kept,d.broken])
	if d.empty_days>2:
		note(list,"No sales for %d days. Reputation drops daily after two idle days, down to zero."%d.empty_days,RED)
	if d.trials:
		note(list,"Trial shoppers spent %.1f s en route to the till and waiting."%d.demo_wait)
		note(list,"Demo  •  %d tries  /  %d sales  /  %d stockouts  /  %s profit"%[d.trials,d.conversions,d.stockouts,money(d.demo_margin)])
	if d.receipts:
		button(list,"Check margin & markup","page","Receipt math")
	for buyer in d.customers.values():
		var cause = ""
		if buyer.decision in ["decline","unavailable"]:
			cause = store.miss_text(buyer)
		elif buyer.decision == "declined":
			cause = "You declined"
		elif buyer.state == "cancelled":
			cause = "Closed before arrival"
		if cause:
			note(list,"%s • %s"%[buyer.name,cause],RED)
			if buyer.reason == "absent":
				var estimate = store.catalog[buyer.product].reference
				if buyer.addon: estimate += store.catalog[buyer.addon].reference
				if store.shopping_list(buyer).size()==3: estimate += store.catalog[buyer.product].reference
				note(list,"Guide total • "+money(estimate)+" (no offer)")
	for receipt in d.receipts:
		note(list,"%s  •  Paid %s  /  Cost %s"%[receipt.name,money(receipt.total),money(receipt.cost)],MINT)
		for unit in receipt.lines:
			var source = " from "+unit.seller if unit.seller else ""
			note(list,"#%s  •  %s  •  %s%s  •  %s"%[unit.id,store.catalog[unit.product].name,unit.condition.capitalize(),source,money(unit.price)])
	if d.rep==100: note(list,"Local legend! Your shop hit 100 reputation.",GOLD)
	for title in store.catalog.values():
		if title.active and title.release==d.day+1 and not failed:
			note(list,"Launch tomorrow  /  "+title.name,GOLD)


var arrangement := {}
var previous := []
var rack_id := 0


func edit_plan(cmd: String):
	if cmd=="next":
		rack_id = (rack_id+1)%(store._capacity(store.data.upgrades)/8)
	elif cmd=="undo":
		if previous: arrangement = previous.pop_back()
	else:
		var p = arrangement.get(str(rack_id),[0,0,0]).duplicate()
		match cmd:
			"left": p[0] -= 1
			"right": p[0] += 1
			"up": p[1] -= 1
			"down": p[1] += 1
			"rotate": p[2] = (p[2]+1)%4
			"reset": p = [0,0,0]
			_: return
		if absi(p[0])>5 or absi(p[1])>5: return
		previous.append(arrangement.duplicate(true))
		arrangement[str(rack_id)] = p
	show_page("Floor plan",true)


func floor_plan():
	var ok = store.Plan.valid(arrangement,store.data.upgrades)
	var map := Control.new()
	map.custom_minimum_size = Vector2(300,250)
	map.draw.connect(draw_plan.bind(map,ok))
	list.add_child(map)
	var names = ["New arrivals","Used games","Back catalog","Staff picks"]
	note(list,names[rack_id]+"  ·  40 cm per step",GOLD)
	var move = row(list)
	for action_id in ["left","up","down","right"]:
		button(move,action_id.capitalize(),"plan",action_id).size_flags_horizontal = SIZE_EXPAND_FILL
	var tools = row(list)
	button(tools,"Turn","plan","rotate")
	button(tools,"Undo","plan","undo").disabled = previous.is_empty()
	button(tools,"Reset","plan","reset")
	if "rack" in store.data.upgrades:
		button(tools,"Next","plan","next")
	note(list,"Back cancels. Stickers and holds stay on each bay." if ok else "Blocked. Keep the bay on its marked pad with space to browse.",SKY if ok else RED)
	button(list,"Apply floor plan","arrange","",true).disabled = not ok


func draw_plan(map: Control, ok: bool):
	var owned = store.data.upgrades
	var origin = Vector2(map.size.x/2,144)
	var back = -6.8 if "expand" in owned else -3.6
	var room = Rect2(origin+Vector2(-4.5,back)*21,Vector2(9,4.8-back)*21)
	map.draw_rect(room,Color("263c58"))
	map.draw_rect(room,SKY,false,2)
	for zone in [Rect2(-3.29,-1.06,1.54,4.31),Rect2(.51,.46,2.04,1.4)]:
		map.draw_rect(Rect2(origin+zone.position*21,zone.size*21),INK)
	for z in range(-2,10):
		map.draw_circle(origin+Vector2(0,z*9),1,Color("63768d"))
	map.draw_line(origin+Vector2(-19,100),origin+Vector2(19,100),MINT,3)
	var home: Vector3 = store.Plan.BAYS[rack_id]
	for dx in range(-2,3):
		for dz in range(-1,2):
			var dot = origin+Vector2(home.x+dx*.4,home.z+dz*.4)*21
			map.draw_circle(dot,2,SKY)
	for id in store.Plan.fixtures(owned):
		var body: AABB = store.Plan.body(id,arrangement)
		var face: Vector3 = store.Plan.transform(id,arrangement).basis.z
		var center = origin+Vector2(body.get_center().x,body.get_center().z)*21
		var edge = Vector2(body.size.x,body.size.z)*21
		var tint = (GOLD if ok else RED) if id==rack_id else MINT
		map.draw_rect(Rect2(center-edge/2,edge),tint)
		map.draw_line(center,center+Vector2(face.x,face.z)*18,WHITE,2)
	for pair in [["Till",Vector2(-3.25,1.3)],["Delivery",Vector2(.5,1.35)],["Exit",Vector2(-.55,4.5)]]:
		map.draw_string(bold,origin+pair[1]*21,pair[0],HORIZONTAL_ALIGNMENT_LEFT,-1,12,WHITE)
