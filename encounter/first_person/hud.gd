extends Control
## Screen-space controls only. All prices and availability come from Store.
signal action(name: String, arg: String)
const INK = Color("122039")
const HAZE = Color("112138ec")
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
var return_line := ""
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
var clipped_scroll := -1
var alert_timer := 0.0
var large := false
var contrast := false
var clock: Label
var preview_id := ""
var show_details := false


func _ink(tint: Color) -> Color:
	return WHITE if contrast and tint == SKY else tint


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = .55


static func money(value: int) -> String:
	return "$%d"%(value/100) if value%100==0 else "$%.2f"%(value*.01)


func style(bg: Color, radius := 12, border := Color.TRANSPARENT, inset := 0) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color.BLACK if contrast and bg in [HAZE,Color("203455"),Color("132039")] else bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1)
	s.border_color = border
	s.set_content_margin_all(inset)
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
	c.add_theme_stylebox_override("panel",style(bg,6,Color.TRANSPARENT,inset))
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
		if event.keycode == KEY_TAB and not event.echo and not get_viewport().gui_get_focus_owner():
			var scope = overlay if page else main
			if not is_instance_valid(scope): return
			for control in scope.find_children("*","Button",true,false):
				if control.is_visible_in_tree() and not control.disabled and control.focus_mode != FOCUS_NONE:
					control.grab_focus()
					get_viewport().set_input_as_handled()
					return


func activate(b: Button, cmd: String, arg: String):
	if page and (not is_instance_valid(overlay) or not overlay.is_ancestor_of(b)):
		return
	if not b.is_visible_in_tree() or b.disabled:
		return
	if cmd == "estimate": return
	if cmd == "inspect" and page=="Trade-in":
		show_details = not show_details
		show_page(page)
		return
	if cmd == "filter" and page == "Supplier":
		if supplier_filter != arg:
			supplier_filter = arg
			show_page(page)
		return
	var ordering := cmd in ["order","invest"]
	if ordering or cmd in ["sale", "purchase", "refuse", "credit", "refund", "exchange", "repair", "retest"]:
		if not valid_press:
			return
		# A deliberate scroll can bring the next title under the same thumb.
		var scrolled = ordering and page=="Supplier" and order_scroll >= 0 and abs(scroll.scroll_vertical-order_scroll) >= 28
		if not scrolled and pointer_origin.is_finite() and Time.get_ticks_msec() < repeat_until and pointer_origin.distance_to(previous_point) < 28:
			return
	if ordering or cmd in ["review_return", "scan", "offer", "review_delivery", "pin"]:
		order_scroll = scroll.scroll_vertical if ordering and page=="Supplier" else -1
		previous_point = pointer_origin
		repeat_until = Time.get_ticks_msec() + 400
	action.emit(cmd,arg)


func target_size() -> float:
	# Narrow viewports can shrink one canvas unit below one logical pixel.
	return maxf(44,ceilf(44/get_global_transform_with_canvas().get_scale().x))


func button(node: Node, value: String, cmd: String, arg := "", highlight := false) -> Button:
	var b = Button.new()
	b.text = value
	b.name = cmd + "_" + arg
	b.custom_minimum_size = Vector2.ONE*target_size()
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",(15 if narrow else 16) + (2 if large else 0))
	var base = GOLD if highlight else (Color("183249") if contrast or page=="Tabletop" else Color("28416260"))
	if page=="Desk" and cmd=="page" and not contrast: base = Color.TRANSPARENT
	for key in ["normal","hover","pressed","disabled","focus"]:
		var tint = base
		if key=="hover": tint = base.lightened(.10) if highlight else Color("325375")
		if key=="pressed": tint = base.darkened(.15) if highlight else Color("1c4165")
		if key=="disabled": tint = Color("23364d") if page=="Tabletop" else Color("14233b90")
		var box = style(tint,5,SKY if contrast else Color.TRANSPARENT,5)
		box.content_margin_left = 9
		box.content_margin_right = 9
		if key=="focus":
			box.draw_center = false
			box.border_color = WHITE
			box.set_border_width_all(2)
		b.add_theme_stylebox_override(key,box)
	for key in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(key,INK if highlight else Color("d2ecff"))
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
	var edge = 10 if narrow or tight else 14
	var top = row(main,false,6)
	set_place(top,edge,edge,size.x-2*edge,44)
	var strip = row(card(top,5),narrow,1 if narrow else 10)
	var day = row(strip,false,9)
	text(day,"Day %d"%d.day,15,WHITE,true)
	clock = text(day,phase_name(),15,SKY)
	text(day,money(d.cash),16,MINT,true)
	var due = (7-d.day%7)%7
	var rent = "Rent %s %s" % [money(store.rent_due(d)),"today" if due==0 else "in %d days"%due]
	if due == 1: rent = "Rent %s tomorrow"%money(store.rent_due(d))
	if d.phase=="report" and d.rent: rent = "Rent paid"
	text(strip,rent,14,GOLD if due<=1 else SKY)
	var gap = Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_child(gap)
	var nav = row(card(top,0),false,2)
	if not travel and not d.carried and d.phase=="prep" and size.x>=820:
		button(nav,"Supplier","page","Supplier")
		if d.day>1: button(nav,"Upgrades","page","Upgrades")
	button(nav,"Unsaved\nDesk" if no_save else "Desk","page","Desk",no_save)
	var contents = card(main,4)
	var col = row(contents,true,4)
	var w = minf(size.x-2*edge,372)
	if not d.carried and d.phase=="prep" and count_at("box") and not d.event and not d.hold:
		w = 226 if large else 200
	if travel:
		w = 150
		primary = button(col,"Stop walking","stop")
	elif d.phase=="prep" or d.carried:
		prep(col)
	elif d.phase in ["open","closing"]:
		trading(col,scanning)
	else:
		primary = button(col,"View closing report","page","Report",true)
	# A long title can wrap after the row has its actual width.
	contents.resized.connect(func():
		contents.position.y = size.y-contents.size.y-edge
		if touch and size.x<620 and is_instance_valid(pad):
			pad.position.y = contents.position.y-110)
	var height = contents.get_combined_minimum_size().y
	set_place(contents,(size.x-w)*.5,size.y-height-edge,w,height)
	contents.set_deferred("size",Vector2(w,0))
	if touch:
		make_stick(edge,contents.position.y)
	elif size.x>970 and d.settings.hints and d.day==1 and count_at("box"):
		var hints = row(card(main,8),true,1)
		text(hints,"WASD  Walk     Drag  Look",14,WHITE)
		text(hints,"E  Interact     Esc  Desk",14,SKY)
		hints.get_parent().position = Vector2(edge,size.y-edge-60)
	position_alert()
	if page!="":
		show_page(page,true)


func phase_name() -> String:
	if store.event_active(): return "Race night"
	return {"prep":"Prep","open":"Open","closing":"Closing","report":"Closed","bankrupt":"Closed"}[store.data.phase]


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
		note(col,"%s • %s %s for day %d"%[d.hold.name,cue,store.catalog[unit.product].name,d.hold.day],GOLD)
	if d.carried!="":
		var item = d.items[d.carried]
		var info = store.catalog[item.product]
		var guide = store.resale(item.product,item.condition)
		var split = guide!=item.price and (large or info.name.length()>15 or item.price>=10000)
		if split: note(col,info.name,WHITE,16)
		var price = row(col,false,5)
		# At guide price the whole left column is free. Stack cost or
		# tray count there so the controls clear the physical sticker.
		var compact = narrow and item.price==guide and size.y<720
		var caption = row(price,true,0) if compact else col
		if compact: caption.alignment = BoxContainer.ALIGNMENT_CENTER
		if not split: note(caption if compact else price,info.name,WHITE,16)
		if item.price != guide:
			var reset = button(price,("Guide\n" if narrow and not split else "Guide ")+money(guide),"suggest")
			if split: reset.size_flags_horizontal = SIZE_EXPAND_FILL
		button(price,"−","adjust","-1")
		text(price,money(item.price),18,GOLD,true).custom_minimum_size.x = 36
		button(price,"+","adjust","1")
		if d.hold.get("unit")==d.carried:
			note(caption,"For "+d.hold.name,GOLD)
		elif d.stack:
			note(caption,"Tray · %d left"%(d.stack.size()+1),SKY)
		elif d.day >= 29 and store.Market.featured(d)==item.product:
			note(caption,"Club pick · Cost "+money(item.cost),SKY)
		elif d.day > 1 or item.condition!="new":
			note(caption,item.condition.capitalize()+" · Cost "+money(item.cost),SKY)
		var place = row(col,false,4)
		button(place,"Return","put")
		button(place,"Flip","flip")
		if info.type=="Game":
			button(place,"Inspect","page","Case")
		var place_label = "To bay" if d.stack else "Place"
		primary = button(place,place_label if store.free_slot()>=0 else "Racks full","to_bay" if d.stack else "stock","",true)
		primary.disabled = store.free_slot()<0
		primary.size_flags_horizontal = SIZE_EXPAND_FILL
		return
	if copies:
		primary = button(col,"Unpack delivery · %d"%copies,"receive","",true)
		return
	var line = row(col)
	if d.day==1 and d.settings.hints and not occupied:
		note(line,"Curb Circuit 02 · Guide $20",WHITE)
	else:
		note(line,"%d on display · %d in back"%[occupied,remaining],SKY)
		if occupied>=store.capacity(): text(line,"Full",15,GOLD)
	var starter_set = count_at("shelf","curb")>0
	if d.day==2 and not occupied:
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
				status = buyer.name+" · "+store.catalog[buyer.product].name
				break
	if not first and trade:
		status = d.seller.name+" offers "+store.catalog[d.seller.product].name
	elif not first and not complete:
		for buyer in d.customers.values():
			if buyer.state=="leaving" and buyer.decision in ["unavailable","decline"]:
				status = buyer.name + " • " + store.miss_text(buyer)
				break
	if first:
		status = first.name+" · "+store.catalog[d.items[first.item].product].name
		if d.hold.get("unit") in first.basket:
			status = first.name+" • "+store.catalog[d.items[d.hold.unit].product].name+" pickup"
		if first.basket.size()==3: status += " ×2"
		if first.addon!="": status += " + "+store.catalog[first.addon].name
	# A missed sale can be both the current action and a temporary alert.
	# Keep the alert available if the next buyer replaces this status early.
	var repeated = is_instance_valid(alert) and not alert.is_queued_for_deletion() and alert.text==status
	if is_instance_valid(alert) and not alert.is_queued_for_deletion():
		alert.visible = not repeated
	note(title,status,RED if repeated else WHITE)
	if first and scanning:
		var credit = store.credit_tender(first)
		text(title,money(credit)+" credit" if credit else "Unpaid",14,GOLD,true)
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
	set_place(pad,size.x-96-edge if store.data.settings.left else edge,bottom-110 if size.x<620 else size.y-118,96,96)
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
	if page in ["Trade-in","Customer"]:
		return size.x>=730 or (size.x>=570 and size.y<540)
	return size.x>=930 and page in ["Supplier","Requests","Stock","Desk","Report","Shift details"]


func position_alert():
	if not is_instance_valid(alert) or alert.is_queued_for_deletion():
		return
	# Keep live confirmations clear of the order form, including after rotation.
	var space = maxf(180,size.x-DOCK_WIDTH-DOCK_MARGIN) if side_panel() else size.x
	var w = minf(space-22,alert.get_theme_font("font").get_string_size(alert.text,HORIZONTAL_ALIGNMENT_LEFT,-1,alert.get_theme_font_size("font_size")).x+28)
	var y = 76.0
	if page and not side_panel():
		# Keep errors above a conversation's fixed tender strip and short
		# order confirmations below the supplier tabs.
		y = 6 if size.y>=816 or page in ["Trade-in","Customer"] else size.y-54
	set_place(alert,(space-w)*.5,y,w,38)
	alert.move_to_front()


func _process(delta):
	if is_instance_valid(clock) and store and store.data.phase=="open" and not store.event_active():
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
	if which == "Trade-in" and page != which:
		show_details = false
	if which == "Supplier" and page != which:
		supplier_filter = "All"
	# A resize can rebuild twice before either panel has its scroll range.
	# Carry the original offset until the last panel has finished layout.
	if not keep or page != which or not is_instance_valid(scroll):
		pending_scroll = 0
	elif pending_scroll == 0 or (clipped_scroll >= 0 and scroll.scroll_vertical != clipped_scroll):
		pending_scroll = scroll.scroll_vertical
	clipped_scroll = -1
	_build_page(which,keep)
	if pending_scroll > 0 and is_instance_valid(scroll):
		_queue_scroll.call_deferred(scroll.get_instance_id())


func _queue_scroll(target_id: int):
	# Connect only for this HUD's lifetime. A restart can replace the entire
	# shop between the deferred layout and the next frame.
	if is_inside_tree() and is_instance_valid(scroll) and scroll.get_instance_id()==target_id:
		get_tree().process_frame.connect(_restore_scroll.bind(target_id),CONNECT_ONE_SHOT)


func _restore_scroll(target_id: int):
	# A shorter list can temporarily clamp a portrait offset. Wait for the
	# actual wrapped row heights, then remember the request until a deliberate
	# scroll replaces it or the page changes.
	var panel := scroll
	if is_instance_valid(panel) and panel.get_instance_id()==target_id:
		panel.scroll_vertical = pending_scroll
		if panel.scroll_vertical < pending_scroll:
			clipped_scroll = panel.scroll_vertical
		else:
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
	overlay.color = Color("07173073")
	add_child(overlay)
	overlay.size = size
	main.hide()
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
	var person = which in ["Trade-in","Customer"]
	if person: overlay.color = Color("07173018")
	var panel = card(overlay,10,Color("132039"))
	var w = minf(size.x-20,DOCK_WIDTH)
	var h = minf(size.y-26,716 if narrow else 644)
	if which in ["Report","Recover","Load shop","Restart","Replay week","Refund","Exchange","Close","Open","Bundles"]:
		h = minf(h,504 if which=="Report" else 374)
	if person and side_panel():
		w = minf(426 if large else 398,size.x-DOCK_MARGIN-180)
	elif person and size.y>=540:
		# Keep the seller above the sheet even at large type. Scroll the terms.
		h = minf(h,size.y-168)
	if person and narrow:
		h = minf(h,624 if large or (which=="Trade-in" and store.data.seller.variant) else 532)
	var top = size.y-h-12 if person else (size.y-h)*.5
	set_place(panel,size.x-w-DOCK_MARGIN if side_panel() else (size.x-w)*.5,top,w,h)
	if person and (side_panel() or top>120):
		Workbench.conversation(self,which=="Trade-in",panel.position)
	var gap = 4 if person else 6
	var layout = row(panel,true,gap)
	var title = row(layout)
	var heading = {"Replay week":"Restart this week?","Report":"Closing time","Recover":"Restore a backup?"}.get(which,which)
	var quoting = which=="Trade-in" and not store.data.seller.unsafe
	if which=="Supplier": heading += " · "+money(store.data.cash)
	if which=="Trade-in": heading = store.data.seller.name
	if which=="Customer" and store.data.queue:
		heading = store.data.customers[store.data.queue.front()].name
	note(title,heading,GOLD,19)
	if quoting and simple_trade():
		button(title,"Less" if show_details else "Inspect","inspect")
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
	list = row(scroll,true,gap)
	pages(which)
	if quoting:
		var seller = store.data.seller
		# Keep every bid above the entire tender and refusal strip, even
		# while details expand, a quote shrinks or a long list scrolls.
		var tender = row(layout,false,4)
		tender.custom_minimum_size.y = 68 if seller.parts else target_size()
		if seller.status=="accepted":
			var cash = button(tender,"Pay "+money(seller.accepted+seller.parts),"purchase","",true)
			var cost = "\n+ "+money(seller.parts)+" cash" if seller.parts else ""
			var credit = button(tender,money(store.credit_bid())+" credit"+cost,"credit")
			for control in [cash,credit]:
				control.size_flags_horizontal = SIZE_EXPAND_FILL
			var full = store.data.items.size() >= store.MAX_COPIES
			credit.disabled = full or seller.parts > store.data.cash
			cash.disabled = full or seller.accepted+seller.parts > store.data.cash
			if full: note(list,"Storage full.",RED)
			elif credit.disabled: note(list,"Not enough cash for parts.",RED)
			elif cash.disabled: note(list,"Short "+money(seller.accepted+seller.parts-store.data.cash)+" in cash.",RED)
		else:
			note(tender,"Cash "+money(store.data.cash)+" · Ready tomorrow",SKY)
		button(tender,"Pass","refuse")
	# A preview can replace this panel before the deferred layout runs.
	# Resolve the target inside the callback, after Godot checks its arguments.
	var fit := _fit_page.bind(weakref(panel),w,h,person)
	list.minimum_size_changed.connect(fit)
	fit.call_deferred()
	position_alert()


func _fit_page(target: WeakRef, width: float, limit: float, person: bool):
	# Wrapped labels publish their final minimum only after receiving a
	# width. The outer minimum includes chrome but not the scroll content.
	var panel := target.get_ref() as PanelContainer
	if not panel or panel.is_queued_for_deletion() or panel.get_parent()!=overlay:
		return
	panel.size = Vector2(width,minf(limit,panel.get_combined_minimum_size().y+list.get_combined_minimum_size().y))
	panel.position.y = size.y-panel.size.y-12 if person else floorf((size.y-panel.size.y)*.5)


func simple_trade() -> bool:
	var seller = store.data.seller
	return not seller.variant and not seller.parts and not seller.unsafe and store.catalog[seller.product].type=="Game" and store.catalog[seller.product].platform!="Zip"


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


func cover(node: Control, product: String, width: int):
	var jacket = Art.package_art(product)
	var art = TextureRect.new()
	var tex = AtlasTexture.new()
	tex.atlas = jacket[0]
	var uv = jacket[1]
	tex.region = Rect2(uv.position*tex.atlas.get_size(),uv.size*tex.atlas.get_size())
	art.texture = tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.custom_minimum_size = Vector2(width,width*(1.35 if store.catalog[product].type=="Game" else 1.0))
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_vertical = SIZE_SHRINK_CENTER
	art.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_child(art)


func section() -> VBoxContainer:
	var divider = ColorRect.new()
	divider.color = Color("45607b")
	divider.custom_minimum_size.y = 1
	list.add_child(divider)
	return row(list,true,4)


func item_card(product: String, detail: String) -> VBoxContainer:
	var box = section()
	var desc = row(box)
	cover(desc,product,42)
	var info = row(desc,true,2)
	var model = store.catalog[product].model
	note(info,store.catalog[product].name+(" · "+model if model else ""),WHITE,16)
	if detail: note(info,detail)
	return box


func settings_page():
	var options = {
		"badge":"Badge", "sign":"Shop sign", "sleeve":"Sleeve", "hints":"First-sale hints",
		"left":"Left-handed controls", "assist":"Aim assist", "slow":"Slow camera & reduce motion",
		"large":"Large text", "contrast":"High contrast", "mute":"Mute", "haptic":"Haptics"
	}
	for key in options:
		var choice = store.data.settings[key]
		var title = str(choice)
		if choice is bool:
			title = "On" if choice else "Off"
		var line = row(list)
		note(line,options[key],WHITE,16)
		var change = button(line,title,"setting",key)
		change.accessibility_name = options[key]+" "+title
		change.custom_minimum_size.x = 92
	button(list,"Privacy & licenses","page","Privacy & licenses")


# Repeat the public request on the held copy. A visit's spending limit stays private.
func pickup_terms(who: String) -> String:
	var title = store.catalog[store.PICKUPS[who]]
	return {
		"Ellis":"“I’m looking for %s with the booklet. The guide says %s.”"%[title.name,money(title.reference)],
		"Rae":"“I want %s for my niece. I saw %s in the guide.”"%[title.name,money(title.reference)],
		"Blair":"“Tested Curb, $16 max. No manual needed.”",
		"Casey":"“The kids own Orbit. I’ve got $130 for a GX and a spare pad.”",
		"Sid":"“That lap was wild! I’ve got $20 for Curb. I’ll try to make it after work.”",
		"Dee":"“Save me Signal Harbor for Saturday. No spoilers! I have $32.”",
		"Dale":"“We’ve set aside $115 for an Arc and a spare Arc Pad.”",
		"Kit":"“I’ve saved $65 for two Wormhole cartridges and a link lead.”",
		"Rory":"“I’ll pay %s for the disc we raced on.”"%money(store.Collection.OFFER)
	}.get(who,"“I saw %s for %s in the guide. I’ll take one.”"%[title.name,money(title.reference)])


func requests_page():
	var d = store.data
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
			note(list,"Reserved · "+status)
		else:
			note(list,"Find a match before opening on pickup day.",RED)
	if d.hold.get("name") in ["Casey","Dale","Kit"]:
		note(list,"Only one item reserved. Save the rest too.",GOLD)
	var who = store.request_name()
	if who and who != d.hold.get("name") and d.phase in ["prep","open"]:
		note(list,"%s wants a pickup tomorrow"%who,WHITE,17)
		note(list,pickup_terms(who))
		note(list,"One hold. Miss it and lose 2 rep, even at early close.")
		button(list,"Promise pickup to "+who,"pin",who,true).disabled = not d.hold.is_empty()
	elif not d.hold:
		note(list,"No pickup requests yet.")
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
	var profile = store.Regulars.conversation(store,c)
	if d.items[c.item].product != c.product:
		note(list,"Taking "+store.catalog[d.items[c.item].product].name+" instead of "+store.catalog[c.product].name,GOLD)
	if c.asked:
		note(list,"“%s”"%profile.reply,WHITE,17)
	else:
		button(list,profile.ask,"ask",id,true)
	if c.name=="Jo" and not c.scanned:
		if count_at("shelf","pad") + int(c.addon == "pad") == 1:
			note(list,"Last pad · $18 now or Casey’s possible $128 set Friday.",GOLD)
		if c.addon:
			button(list,"Just Fury • return the spare pad","drop_extra",id)
		else:
			button(list,"Offer a GX pad from the shelf","offer_extra",id)
	elif c.name=="Casey" and c.addon:
		note(list,"One pad in the box, one for player two.")
	for unit in c.basket:
		var item = d.items[unit]
		note(list,"%s · %s · %s"%[store.catalog[item.product].name,item.condition.capitalize(),money(item.price)])
	var credit = store.credit_tender(c)
	if credit: note(list,money(credit)+" store credit applied")
	note(list,"%d scanned · %s due"%[c.scanned,money(c.offer-credit)],MINT)
	button(list,"Decline and return stock","cancel_sale",id)


func cart_preview(route: String, caption: String):
	var cost = store.cart_cost(route)
	var left = store.data.cash - cost
	var line = row(list)
	var blocker = store.upgrade_blocker("rack") if route=="used" else ""
	var buy = button(line,caption+" · "+money(cost),"invest",route)
	buy.size_flags_horizontal = SIZE_EXPAND_FILL
	buy.disabled = left<0 or blocker!=""
	if blocker and left>=0:
		note(line,blocker,GOLD)
	else:
		note(line,money(left)+" left" if left>=0 else "Short "+money(-left), MINT if left>=0 else RED)


func supplier_news():
	var d = store.data
	var news = row(list)
	note(news,store.forecast(),WHITE)
	button(news,"Calendar","page","Calendar")
	if d.day == store.catalog.turbo.release - 1:
		note(list,"Finch tomorrow • Order a Zip (%s) today. Save %s for the cartridge."%[money(store.catalog.zip.cost),money(store.catalog.turbo.cost)],GOLD)
	if d.day == store.catalog.toast.release - 1 and not OS.has_feature("web"):
		note(list,"Toast tomorrow • Two Zips and a lead (%s). Save %s for two cartridges."%[money(store.catalog.zip.cost*2+store.catalog.link.cost),money(store.catalog.toast.cost*2)],GOLD)
	if d.reorder and d.phase=="prep":
		var missing = store.catalog[d.reorder]
		note(list,"Missed yesterday • "+missing.name,GOLD)
		var shortage = store.supply_status(d.reorder)
		if shortage:
			note(list,shortage,GOLD)
		elif (d.reorder!="gx" or d.day>=4) and store.wholesale(d.reorder):
			button(list,"Reorder for tomorrow  •  "+money(store.wholesale(d.reorder)),"order",d.reorder).disabled = d.cash<store.wholesale(d.reorder)
		else:
			note(list,"GX orders reopen Saturday." if d.reorder == "gx" else "Out of print. Watch the trade counter.")
	if d.hold:
		note(list,"Pickup day %d  •  %s needs %s"%[d.hold.day,d.hold.name,store.catalog[d.hold.product].name],GOLD)
	if d.day==2 and d.phase=="prep":
		note(list,"Pay now · Fury and pad today, GX tomorrow",GOLD)
		cart_preview("hardware","GX + pad + Fury")
		cart_preview("used","Used rack + Fury")
		button(list,"Compare bundles","page","Bundles")


func supplier_page():
	var d = store.data
	if d.phase!="prep": note(list,"Order before opening.",GOLD)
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
		var boxed = count_at("box",id)
		var arriving = boxed+count_at("transit",id)
		var box = row(list,true,2)
		var line = row(box,false,6)
		cover(line,id,34)
		var info = row(line,true,1)
		note(info,title.name+(" · "+title.model if title.model else ""),WHITE,16)
		var count = [title.platform,"Guide "+money(title.reference)]
		if available: count.append("%d in stock"%available)
		if boxed: count.append("%d boxed"%boxed)
		if arriving>boxed: count.append("%d due tomorrow"%(arriving-boxed))
		var unlock = (2 if d.day<=2 else 4) if id=="gx" else title.release - int(id in ["zip","arc"])
		var eta = "Today" if title.release==d.day else "Tomorrow"
		var cost = store.wholesale(id)
		var shortage = store.supply_status(id)
		var advance = title.type=="Console" and d.day==title.release-1
		var caption = ("Review " if advance else "Buy 1 · ")+money(cost)
		if not cost: caption = "Out of print"
		if shortage: caption = "Unavailable"
		if d.day<unlock: caption = "Day %d"%unlock
		elif d.phase!="prep" and cost and not shortage: caption = money(cost)
		var open_order = d.phase=="prep" and d.day>=unlock and cost and not shortage
		if open_order and arriving==boxed: count.insert(1,eta)
		note(info," · ".join(count),SKY,14)
		if id=="tap" and d.day>=336: note(box,"Last Four Tap orders on day 365",GOLD)
		if shortage: note(box,shortage,GOLD)
		var buy = button(line,caption,"review_delivery" if advance else "order",id)
		buy.custom_minimum_size.x = 104
		buy.accessibility_name = title.name+" · "+caption+" · "+", ".join(count)
		buy.size_flags_vertical = SIZE_SHRINK_CENTER
		buy.disabled = not open_order or cost>d.cash or (title.type=="Console" and d.day<=title.release and available+arriving>0)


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
		note(list,"Beat Kit for a rematch and a possible sale.")
	if store.can_fly():
		button(list,"Fly Turbo Finch","handheld","finch",true)
	else:
		note(list,"Before opening, unpack a spare Zip Pocket and Turbo Finch.")
	note(list,"Toast Patrol    /    Jan 24",GOLD,18)
	if h.round:
		note(list,"Served %d/6  •  Earned %s. Gear returned to stock."%[h.round-1,money(store.toast_income(d))],MINT)
	elif h.gear:
		note(list,"Ready · Two charged Zips, two cartridges and a link lead",MINT)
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
		note(list,"Trusted Wi-Fi only. Play is unencrypted. Guests keep their cash and stock.")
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
				note(list,"Six gates on trusted Wi-Fi. Play is unencrypted. Exit to resume offline.")
				button(list,"Host Jo’s GX rally","handheld","rally",true)
			note(list,"Race a lap or finish to collect entry fees.")
		else:
			note(list,"Tonight · Close and serve the queue to start. Count the till to recover gear.")
		return
	var invitation = store.Campaign.invitation(d.day)
	if invitation:
		note(list,"Jo · “The club’s asking for %s. Want to host?”"%store.EVENTS[invitation].name,WHITE,16)
	elif d.cups:
		note(list,"Jo · “Everyone’s asking when they can defend the cup. Want me to bring the bracket?”",WHITE,16)
	elif d.events_hosted:
		note(list,"Jo · “Word got around at school. Can we run two machines side by side?”",WHITE,16)
	else:
		note(list,"Jo · “My friends keep comparing lap times. Can we settle it here after closing?”",WHITE,16)
	note(list,"Book before opening. Linked races tie up two GX sets and two Curb discs until you count the till.")
	if "demo" not in d.upgrades:
		button(list,"Find a demo booth","page","Upgrades")
	elif not d.demo and d.phase=="prep":
		button(list,"Set up racing demo","setup_demo","",true)
	for meet in store.event_options():
		var box = section()
		text(box,meet.name,17,WHITE,true)
		if meet.id == invitation: note(box,"Club pick • optional",MINT)
		note(box,"%d of %d racers • %d days without sales"%[meet.attendance,store.EVENTS[meet.id].attendance,d.empty_days])
		note(box,"Sales rebuild turnout. Booking locks attendance.")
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
			note(list,"Reloading discards unsaved changes.")
			button(list,"Try again","reload","",true)
			if store.has_backup:
				note(list,store.backup_summary,MINT)
				button(list,"Restore a backup…","page","Recover")
		"Desk":
			var date = Time.get_date_dict_from_unix_time(1041379200+86400*(d.day-1))
			note(list,"%s · %d/%d/%d"%[d.settings.sign,date.month,date.day,date.year],WHITE,17)
			note(list,"%s cash · %d sold · Reputation %d"%[money(d.cash),d.total_sold,d.rep],MINT)
			if no_checkpoint:
				note(list,"Changes aren’t saved. Keep the game open.",RED)
				button(list,"Retry save","save","",true)
			if store.can_invite():
				button(list,"Trade counter · Kit’s racer","invite")
			var links = ["Stock","Supplier","Upgrades","Calendar"]
			if d.hold or store.request_name(): links.append("Requests")
			if d.day>=2: links.append("Market notes")
			links.append_array(["Weekly books","Service desk","Handhelds","Race nights"])
			if d.day>=2: links.append("Personal collection")
			links.append_array(["Pocket","Settings","How to play"])
			var line
			for index in links.size():
				if index%2==0: line = row(section() if index in [4,10] else list,false,6)
				var target = links[index]
				var link = button(line,target,"page",target)
				link.size_flags_horizontal = SIZE_EXPAND_FILL
				link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				link.alignment = HORIZONTAL_ALIGNMENT_LEFT
			demo_buttons()
			var places = row(section())
			for target in ["home","box","register"]:
				button(places,{"home":"Floor","box":"Delivery","register":"Till"}[target],"visit",target).size_flags_horizontal = SIZE_EXPAND_FILL
			var files = row(list)
			if not no_checkpoint: button(files,"Save shop","save").size_flags_horizontal = SIZE_EXPAND_FILL
			button(files,"Start over…","page","Restart").size_flags_horizontal = SIZE_EXPAND_FILL
		"Handhelds": handhelds()
		"Race nights": race_nights()
		"Settings": settings_page()
		"Customer": customer_page()
		"Requests": requests_page()
		"Supplier": supplier_page()
		"Bundles":
			note(list,"GX · Two adjacent spaces. Pad, power and AV included. Casey needs a spare pad.",WHITE)
			note(list,"GX + spare at guide · $128 sale − $76 cost = $52 possible gross profit.",MINT)
			note(list,"Used rack · 4 rep. Draws buyers and sellers. Fury also sold separately.")
			button(list,"Back to Supplier","page","Supplier")
		"Review delivery":
			var title = store.catalog[allocation]
			note(list,"One "+title.name+"  /  Day %d"%title.release,GOLD,18)
			note(list,"Batteries included" if allocation=="zip" else "One pad, power and AV included")
			note(list,"Pay now. The order is final and arrives tomorrow.")
			note(list,"Till after order   "+money(d.cash-title.cost),MINT)
			button(list,"Prepay "+money(title.cost),"order",allocation,true).disabled = d.cash<title.cost
			button(list,"Cancel • no charge","page","Calendar")
		"Walk":
			note(list,"Walk here? Move to stop.",WHITE,17)
			button(list,"Walk over","walk","",true)
		"Recover":
			note(list,store.backup_summary,MINT)
			note(list,"Restore this save? Unsaved actions will be lost.",WHITE,17)
			button(list,"Recover save","recover")
		"Replay week":
			note(list,store.replay_summary,MINT)
			note(list,"Restart here? All later changes will be lost.",WHITE,17)
			button(list,"Restart from this week","retry_week","confirm")
		"How to play":
			note(list,"Unpack the cartons. Pick up Curb, set a $20 sticker and tap a free spot on the rack.",WHITE)
			note(list,"Open up. Scan each item, check the total, then charge. Test trades before you buy. They go on sale tomorrow.")
			note(list,"Order before opening. Use Stock to change stickers. Check Requests for promises.")
			note(list,"Drag to look. Walk with the stick, WASD or arrows. Moving stops a guided walk. E uses the main action. Esc opens the Desk and pauses play.")
			button(list,"Hide hints" if d.settings.hints else "Show hints","setting","hints")
		"Restart":
			note(list,"Start fresh? This replaces your shop and its save.",WHITE,18)
			button(list,"Replace my shop","reset")

		"Stock":
			note(list,store.forecast(),GOLD)
			if d.phase=="prep" and count_at("box") and not d.carried:
				button(list,"Unpack delivery","receive","",true)
			elif d.phase == "prep" and count_at("shelf"):
				note(list,"Tap a shelf copy to change its sticker.")
			else:
				note(list,"Fetch stock before closing. Trades are ready tomorrow.")
			if d.phase=="prep" and d.carried=="" and not count_at("box"):
				button(list,"Order from supplier","page","Supplier")
			for product in store.catalog:
				var items = d.items.keys().filter(func(id): return d.items[id].product==product)
				if items.is_empty():
					continue
				var box = item_card(product,"%d on display"%count_at("shelf",product) if count_at("shelf",product) else "")
				var boxed = items.filter(func(key): return d.items[key].location=="box" and not d.items[key].variant and d.hold.get("unit")!=key)
				if boxed: note(box,"%d boxed"%boxed.size())
				for id in items:
					if id in boxed: continue
					var i = d.items[id]
					var location = "In hand" if d.carried==id else ("Day %d"%i.available_day if i.available_day>d.day else i.location.capitalize())
					if id in d.stack: location = "In tray"
					if d.hold.get("unit","")==id: location = "For "+d.hold.name
					if i.variant:
						note(box,store.Provenance.describe(i.variant),GOLD)
					if i.location == "shelf" and i.acquired > 0 and d.day - i.acquired >= 7:
						note(box,"Bought %d days ago  •  %s cost"%[d.day - i.acquired,money(i.cost)],GOLD)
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
				note(list,"30 rep · Restock at sticker or guide. Holds stay yours.")
				button(list,"Hire clerk today • $12","hire").disabled = d.rep < 30 or d.cash < store.WAGE
			button(list,"Race nights with Jo","page","Race nights")
			for id in store.upgrades:
				var u = store.upgrades[id]
				var box = section()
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
			note(list,"7-day returns · Refund original cash and credit. Test repairs before resale.")
			if d.phase != "prep":
				note(list,"Returns and repairs before opening.",GOLD)
				return
			for id in d.items:
				var item = d.items[id]
				if item.location != "quarantine": continue
				note(list,store.catalog[item.product].name+" · Awaiting service",RED)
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
				note(list,"Day %d · %s · %s"%[line.day,line.buyer,store.catalog[line.product].name])
				var substitute = store.Service.replacement(d,id)
				if substitute:
					button(list,"Review exchange…","review_return",id+"|"+line.receipt+"|"+substitute)
				button(list,"Review refund · "+money(line.price),"review_return",id+"|"+line.receipt)
		"Refund","Exchange":
			var fields = return_line.split("|")
			var line = d.service.sales.get(fields[0])
			if fields.size()<2 or not line or line.receipt!=fields[1]:
				note(list,"Check the original receipt again.",RED)
				return
			note(list,"%s · %s · Day %d"%[line.buyer,store.catalog[line.product].name,line.day],WHITE,17)
			if line.variant: note(list,store.Provenance.describe(line.variant))
			if which=="Refund":
				note(list,"Pay back "+money(line.cash_paid)+" cash",GOLD,17)
				if line.credit: note(list,"Restore "+money(line.credit)+" store credit",GOLD,17)
				note(list,"Final refund. Returned item goes off sale.")
				button(list,"Confirm refund","refund",return_line,true)
			elif fields.size()==3 and d.items.has(fields[2]):
				var copy = d.items[fields[2]]
				note(list,"Replacement · "+copy.condition.capitalize()+" · No payment",GOLD)
				if copy.variant: note(list,store.Provenance.describe(copy.variant))
				note(list,"Return goes off sale. Replacement keeps the original deadline.")
				button(list,"Confirm exchange","exchange",return_line,true)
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
				button(list,"Back to the case","page","Case")
				if not current: current = d.items[d.carried].product
			if pick:
				note(list,"Club pick through day %d  •  %s"%[store.Campaign.number(d.day)*7,store.catalog[pick].name],MINT,17)
				note(list,"More people are talking about it. Visits aren’t guaranteed.")
				if not current: current = pick
				if current != pick:
					button(list,"Check the club pick","research",pick)
			market_notes(current if current else "curb")
			note(list,"Check another game",GOLD)
			for id in store.catalog:
				var title = store.catalog[id]
				if title.type == "Game" and title.release <= d.day and id != pick:
					button(list,title.name,"research",id)
		"Break the seal?":
			note(list,"Morgan • Go ahead and test it. I’ll ask %s once the wrap comes off."%money(store.OPEN_ASK),WHITE)
			note(list,"Opening is permanent. A sealed-only buyer will pass. You can still decline the trade.",GOLD)
			button(list,"Keep the wrap intact","page","Trade-in")
			button(list,"Open and boot test","open_wrap")
		"Trade-in":
			var seller = d.seller
			var item = store.catalog[seller.product]
			if seller.status=="counter":
				note(list,"“Could you do %s?”"%money(store.bid_choices().front()),WHITE,19)
			var detail = "%s · %s"%[item.platform,seller.condition.capitalize()]
			if seller.variant:
				detail = "First print" if seller.variant.printing==1 else "Reissue"
				if seller.variant.confidence=="Unverified": detail = "Unverified printing"
				if seller.variant.seal: detail += " · Sealed"
			var pricing = "Ask "+money(seller.asking)+" · Guide "+money(seller.resale)
			if simple_trade():
				note(list,item.name+" · Used · Tested · "+seller.condition.capitalize(),SKY)
				if seller.status=="ready" or show_details: note(list,pricing)
			else:
				item_card(seller.product,detail+"\n"+pricing)
			if seller.variant:
				if d.day == 2 and seller.status == "ready":
					var early = seller.variant.printing == 1
					button(list,"Inspect the reissue" if early else "Inspect the first printing","compare","later" if early else "first")
					note(list,"Sam · Pick one. The old booklet has the shortcuts.")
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
			if seller.variant.get("seal"):
				note(list,"Morgan · Saved my launch copy for you.",MINT)
				note(list,"Seams intact · Untested. Contents unverified.",GOLD)
				if seller.status == "ready":
					button(list,"Ask to open and test…","page","Break the seal?")
			elif item.type != "Game":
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
			elif not simple_trade() or show_details:
				note(list,"Boot passed. "+condition.get(seller.condition,"Check contents."),WHITE)
			if d.day > 28 and seller.name == "Morgan":
				if d.history.get(store.MORGAN_TRADE) == "lost":
					note(list,"After that low bid I sold my sealed copy to Second Spin. This one’s still for sale.",GOLD)
				elif not d.history.has(store.MORGAN_TRADE):
					note(list,"Second Spin made me an offer. Treat me right and I’ll bring my sealed first run next time.",GOLD)
				else:
					note(list,"I’ve got a cash offer from Second Spin. What would you pay?",GOLD)
			elif d.day > 28 and seller.name == "Pat":
				note(list,"I saw one listed for twice this. My cousin says it’s original.",GOLD)
			elif d.day > 28 and seller.name == "Sam":
				note(list,"The last bus is due. Cash now beats waiting for a better deal.",MINT)
			if seller.status=="ready" and seller.name!="Sam":
				note(list,"A low offer could end the deal.",GOLD)
			if d.day == 1 and seller.product == "curb":
				if d.hold.get("name")=="Blair":
					note(list,"Promised · Blair tomorrow, $16 max",MINT)
				elif not d.hold:
					note(list,"Blair · Tested Curb tomorrow, $16 max. Miss it and lose 2 rep.",GOLD)
					button(list,"Promise Blair","pin","Blair")
			match seller.status:
				"ready":
					var bids = store.bid_choices()
					bids.sort()
					var line
					for i in bids.size():
						if i%2==0: line = row(list)
						button(line,"Offer "+money(bids[i]),"offer",str(bids[i])).size_flags_horizontal = SIZE_EXPAND_FILL
				"counter":
					var counter = store.bid_choices().front()
					button(list,"Accept "+money(counter),"offer",str(counter),true)
				"accepted":
					note(list,"Agreed "+money(seller.accepted)+" · Ready tomorrow",MINT,17)
					note(list,"Cash "+money(d.cash))
					if seller.parts: note(list,"Both choices include "+money(seller.parts)+" in cash for parts.",GOLD)
			if seller.variant:
				note(section(),store.Provenance.describe(seller.variant))
				var tray = Control.new()
				tray.custom_minimum_size.y = 154
				tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
				list.add_child(tray)
				tray.draw.connect(func(): Workbench.draw_case(tray,seller.product,seller.condition,true,false,0,seller.variant.manual,seller.variant))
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
					var variant = line.get("variant",{})
					var serial = " · #%02d/%d"%[variant.serial,variant.run] if variant.get("serial",0) else ""
					note(list,store.catalog[line.product].name+serial,MINT)
					note(list,store.Finance.inspect(line,store.rent_due(d)),WHITE)
					var right = d.service.sales.get(line.id,{})
					if right:
						note(list,"Till +%s  •  Credit %s"%[money(line.price-right.credit),money(right.credit)])
			button(list,"Back to report","page","Report")
		"Shift details": shift_details()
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
	note(list,"Today’s printed ads  /  "+q.cause,GOLD)
	note(list,"Joystick Monthly • Local interest looks "+q.signal+".",MINT)
	note(list,"Big Box  •  "+(money(q.mainstream) if q.mainstream else "Out of stock")+"     Second Spin  •  "+(money(q.specialist) if q.specialist else "Out of stock"),WHITE)
	var shortage = store.supply_status(product)
	var supply = money(q.wholesale)+" to replace standard stock" if q.wholesale else "No new stock"
	note(list,"Distributor  •  "+(shortage if shortage else supply))
	for id in d.service.sales:
		var line = d.service.sales[id]
		if line.product == product:
			note(list,"Our till · Day %d · Sold for %s"%[line.day,money(line.price)],MINT)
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
	if d.hold or store.request_name():
		note(list,"Unpaid pickup · Miss it and lose 2 rep.")
	note(list,"Prepay before opening. Orders are final.")
	var links = row(list)
	for target in ["Supplier","Weekly books"]:
		button(links,target,"page",target).size_flags_horizontal = SIZE_EXPAND_FILL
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
					button(box,"Review tomorrow · "+money(store.wholesale(id)),"review_delivery",id).disabled = store.wholesale(id)>d.cash
				elif date==day and (id=="gx" or d.items.values().any(func(i): return i.product == id) or d.phase!="prep"):
					var sold = d.receipts.any(func(r): return r.lines.any(func(line): return line.product==id))
					note(box,("Sold out" if sold else "Allocation closed")+" • reorder day %d"%(date+1),GOLD)
				else:
					note(box,"One box · Prepay day %d"%[date-1] if day<date else "Launch stock available before opening")


func week_books():
	var d = store.data
	note(list,"Week %d   /   through last paid close"%store.Campaign.number(d.day),GOLD,17)
	note(list,store.Campaign.goal(d),WHITE)
	if not d.books:
		note(list,"Count the till for your first entry.")
		return
	button(list,"Turnover, aging & commitments","page","Stock & cash")
	var weeks = d.books.duplicate()
	weeks.reverse()
	for w in weeks:
		var box = section()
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
	note(list,"Day %d · %d sold · %d missed"%[d.day,d.sold,d.missed],WHITE,17)
	for pair in [["Net sales",d.revenue-d.service.refunds],["Gross profit",store.Finance.today_gross(d)],["Closing cash",d.cash]]:
		var line = row(list)
		text(line,pair[0],15,SKY).size_flags_horizontal = SIZE_EXPAND_FILL
		text(line,money(pair[1]),17,MINT if pair[1]>=0 else RED,true)
	var balance = store.Service.outstanding(d.service)
	if balance: note(list,"Store credit outstanding · "+money(balance),GOLD)
	if failed:
		note(list,"%s rent unpaid · %s short"%[money(d.rent),money(d.rent-d.cash)],RED,17)
	else:
		if d.rent: note(list,"Rent paid · "+money(d.rent),MINT)
		else: note(list,"Rent %s due day %d"%[money(store.rent_due(d)),d.day+7-d.day%7])
		for buyer in d.customers.values():
			if buyer.decision in ["decline","unavailable"]:
				note(list,buyer.name+" · "+store.miss_text(buyer),RED)
				break
	if d.handheld.rematch and d.handheld.best > d.handheld.rival:
		note(list,"Kit’s coming for a rematch. Put out Turbo Finch for $25 tomorrow.",GOLD)
	if d.handheld.round:
		note(list,"Toast Patrol  •  %d/6  •  Tickets %s"%[d.handheld.round-1,money(store.toast_income(d))],MINT)
	var fee = 0
	if d.event_done:
		if d.events_hosted == 1:
			note(list,"Jo marked the Curb disc we raced on. Check Personal collection tomorrow. Rory leaves after day %d."%store.Collection.offer_deadline(d.day),GOLD)
		var meet = store.EVENTS[d.event]
		fee = meet.cost
		note(list,"%s  •  %d racers"%[meet.name,d.attendance],GOLD,17)
		note(list,"Tickets %s  −  hosting %s  =  %s net"%[money(d.event_income),money(fee),money(d.event_income-fee)],MINT)
		if d.event=="cup":
			note(list,"Jo · “We used to meet in my basement. Now the whole mall shows up.”" if d.cups==1 else "Community cups hosted  •  %d"%d.cups,WHITE)

	if failed:
		if store.replay_summary:
			button(list,"Restart the week…","page","Replay week",true)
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
		if d.hold:
			var reminder = "Set aside %s for %s by day %d."%[store.catalog[d.hold.product].name,d.hold.name,d.hold.day]
			if d.hold.name=="Blair" and d.hold.unit: reminder = "Before opening · Display Blair’s tested Curb, $16 max."
			note(list,reminder,GOLD)
		elif d.reorder:
			note(list,"Check Supplier for "+store.catalog[d.reorder].name+" tomorrow.",GOLD)
		elif d.day==1 and d.cash>=store.catalog.fury.cost:
			note(list,"Order Fury for "+money(store.catalog.fury.cost)+" before opening tomorrow.",GOLD)
		elif d.day==2:
			note(list,"Casey · GX and spare pad. Keep two adjacent spaces free.",GOLD)
		elif d.day==3:
			note(list,"Dee’s looking for Signal Harbor on Saturday.",GOLD)
		elif store.request_name():
			note(list,"Check Requests before your next order.",GOLD)
		elif d.day>28:
			note(list,"Compare tomorrow’s ads with your slow sellers.",GOLD)
		button(list,"Start day %d"%(d.day+1),"advance","",true)
	if not failed and d.books and d.day % 7 == 0:
		var net = store.Campaign.profit(d.books.back())
		note(list,"Week %d profit after bills • %s"%[store.Campaign.number(d.day),money(net)],GOLD,17)
	var reports = row(list)
	button(reports,"Details & receipts","page","Shift details").size_flags_horizontal = SIZE_EXPAND_FILL
	if not failed:
		button(reports,"Weekly books","page","Weekly books").size_flags_horizontal = SIZE_EXPAND_FILL


func shift_details():
	var fee = store.EVENTS[store.data.event].cost if store.data.event_done else 0
	var d = store.data
	var failed = d.phase=="bankrupt"
	note(list,"Reputation %d · %d earned · %d repeat visits"%[d.rep,d.rep_gain,d.regulars],MINT)
	for pair in [["Opening cash",d.opening_cash],["Net sales",d.revenue-d.service.refunds],["Cost of sales",store.Finance.today_cost(d)],
			["Gross profit",store.Finance.today_gross(d)],["Stock & upgrades",d.spent-fee-int(d.clerk)*store.WAGE],["Clerk wages",int(d.clerk)*store.WAGE],["Rent due" if failed else "Rent paid",d.rent],["Closing cash",d.cash]]:
		var line = row(list)
		text(line,pair[0],15,SKY).size_flags_horizontal = SIZE_EXPAND_FILL
		text(line,money(pair[1]),16,WHITE,true)
	if d.service.exchanges:
		note(list,"%d exchanges • Replacement cost %s, recovered %s"%[d.service.exchanges,money(d.service.exchange_basis),money(d.service.replaced_basis)])
	if d.service.refunds or d.service.credit_used or d.service.credit_issued:
		note(list,"Returns %s • Cost recovered %s"%[money(d.service.refunds),money(d.service.returned_cost)])
		note(list,"Credit issued %s • Used %s • Restored %s"%[money(d.service.credit_issued),money(d.service.credit_used),money(d.service.credit_restored)])
	note(list,"Credit outstanding • "+money(store.Service.outstanding(d.service)))
	if d.clerk:
		note(list,"Clerk restocked %d %s."%[d.restocked,"copy" if d.restocked==1 else "copies"])
	if d.event_done:
		note(list,"Jo · After one quiet day, we lose two racers per idle day.")
	note(list,"Promises  •  %d kept  /  %d broken"%[d.kept,d.broken])
	if d.empty_days>2:
		note(list,"No sales for %d days. Reputation drops daily after two idle days, down to zero."%d.empty_days,RED)
	if d.trials:
		note(list,"Demo players spent %.1f seconds getting to the till and waiting."%d.demo_wait)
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
			note(list,"%s · %s%s · %s"%[store.catalog[unit.product].name,unit.condition.capitalize(),source,money(unit.price)])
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
