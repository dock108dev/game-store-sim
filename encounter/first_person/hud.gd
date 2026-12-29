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
var alert_timer := 0.0


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = .8


static func money(value: int) -> String:
	return "$%d"%(value/100) if value%100==0 else "$%.2f"%(value*.01)


func style(bg: Color, radius := 12, border := Color.TRANSPARENT, inset := 0) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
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
	l.add_theme_font_size_override("font_size",pts)
	l.add_theme_color_override("font_color",tint)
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


func button(node: Node, value: String, cmd: String, arg := "", highlight := false) -> Button:
	var b = Button.new()
	b.text = value
	b.name = cmd + "_" + arg
	b.custom_minimum_size = Vector2(44,44)
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",15 if narrow else 16)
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
	b.pressed.connect(func(): action.emit(cmd,arg))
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
	text(day_text,"Day %d"%d.day,16,WHITE,true)
	text(day_text,phase,12,GOLD,true)
	var cash = row(card(top,7),true,1)
	text(cash,money(d.cash),18,MINT,true)
	text(cash,"Cash",12,WHITE)
	var level = row(card(top,7),true,5)
	text(level,"Rep  %d"%d.rep,14,WHITE,true)
	var meter = ProgressBar.new()
	meter.value = d.rep
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(59 if narrow else 97,7)
	meter.add_theme_stylebox_override("background",style(Color("435277"),4))
	meter.add_theme_stylebox_override("fill",style(GOLD,4))
	level.add_child(meter)
	var gap = Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_child(gap)
	if size.x>=710:
		button(top,"Stock","page","Stock")
		button(top,"Upgrades","page","Upgrades")
	button(top,"Desk ! " if no_save else "Desk","page","Desk",no_save)
	var contents = card(main,10)
	var col = row(contents,true,7)
	var w = minf(size.x-2*edge,402 if tight else 470)
	if travel:
		text(col,"Walking…",17,WHITE,true)
		primary = button(col,"Stop","stop")
	elif d.phase=="prep":
		prep(col)
	elif d.phase in ["open","closing"]:
		trading(col,scanning)
	else:
		primary = button(col,"View closing report","page","Report",true)
	var height = contents.get_combined_minimum_size().y
	set_place(contents,(size.x-w)*.5,size.y-height-edge,w,height)
	if touch:
		make_stick(edge,contents.position.y)
	elif not narrow and size.x>970:
		var hints = row(card(main,9),true,1)
		text(hints,"WASD  Walk     Drag  Look",13,WHITE,true)
		text(hints,"E  Interact     Esc  Desk",13,SKY)
		hints.get_parent().position = Vector2(edge,size.y-edge-58)
	if is_instance_valid(alert):
		alert.move_to_front()
	if page!="":
		show_page(page,true)


func count_at(location: String, product := "") -> int:
	return store.data.items.values().filter(func(i): return i.location==location and (product=="" or i.product==product)).size()


func prep(col: BoxContainer):
	var d = store.data
	var copies = count_at("box")
	var remaining = d.items.values().filter(func(i): return i.location=="backroom" and i.available_day<=d.day).size()
	var occupied = count_at("shelf")
	if d.carried!="":
		var item = d.items[d.carried]
		var info = store.catalog[item.product]
		var label = item.condition.capitalize()+"  ·  "+money(item.cost)+" cost"
		var title = row(col)
		text(title,info.name,16,WHITE,true).size_flags_horizontal = SIZE_EXPAND_FILL
		text(title,label,13,SKY)
		var price = row(col)
		button(price,"−","adjust","-1")
		var value = text(price,money(item.price),20,GOLD,true)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		button(price,"+","adjust","1")
		button(price,"Guide "+money(store.resale(item.product,item.condition)),"suggest")
		var place = row(col)
		button(place,"Put back","put")
		primary = button(place,"Place on shelf" if store.free_slot()>=0 else "Racks full","stock","",true)
		primary.disabled = store.free_slot()<0
		primary.size_flags_horizontal = SIZE_EXPAND_FILL
		return
	if copies:
		text(col,"Two starter packs" if d.day==1 and d.next_id==7 and copies==6 else "Delivery ready",19,WHITE,true)
		text(col,"%d copies  /  %d shoppers expected"%[copies,store.demand().size()],14,SKY)
		primary = button(col,"Unpack delivery","receive","",true)
		return
	var line = row(col)
	text(line,"Shelf  %d / %d"%[occupied,store.capacity()],16,WHITE,true).size_flags_horizontal = SIZE_EXPAND_FILL
	text(line,"%d in back  ·  %d shoppers"%[remaining,store.demand().size()],14,SKY)
	var actions = row(col)
	var ready = remaining>0 and store.free_slot()>=0
	var pick = button(actions,"Pick up case" if ready else "Stock","pick" if ready else "page","" if ready else "Stock",ready)
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	var opening = button(actions,"Open shop","open","",not ready)
	opening.size_flags_horizontal = SIZE_EXPAND_FILL
	primary = pick if ready else opening


func trading(col: BoxContainer, scanning: bool):
	var d = store.data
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
	text(title,status,15,WHITE,true).size_flags_horizontal = SIZE_EXPAND_FILL
	text(title,"%d sold"%d.sold,14,MINT,true)
	var actions = row(col)
	if first and first.settled:
		primary = button(actions,("Charge " if scanning else "Scan ")+money(first.offer),"sale" if scanning else "scan",d.queue.front(),true)
	elif store.can_finalize():
		primary = button(actions,"Count the till","finalize","",true)
	elif d.phase=="open" and complete and not trade:
		primary = button(actions,"Close shop","close","",true)
	else:
		primary = button(actions,"Register","visit","register")
	primary.size_flags_horizontal = SIZE_EXPAND_FILL
	if trade:
		button(actions,"Trade-in","trade","",not first)
	elif d.phase=="open" and not complete:
		button(actions,"Close early","page","Close")


func make_stick(edge, bottom):
	pad = Panel.new()
	pad.add_theme_stylebox_override("panel",style(Color("111d3870"),60,Color("ffffffac")))
	pad.mouse_filter = MOUSE_FILTER_STOP
	main.add_child(pad)
	set_place(pad,edge,bottom-110 if narrow or size.x<735 else size.y-118,96,96)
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
	var w = minf(size.x-22,406)
	set_place(alert,(size.x-w)*.5,83,w,38)
	alert_timer = 3.0


func _process(delta):
	if alert_timer > 0:
		alert_timer -= delta
		if alert_timer<=0:
			cleanup(alert)


func hide_page():
	page = ""
	cleanup(overlay)


func show_page(which: String, keep := false):
	var prior = scroll.scroll_vertical if keep and is_instance_valid(scroll) else 0
	cleanup(overlay)
	reset_stick()
	page = which
	overlay = ColorRect.new()
	overlay.color = Color("08122fab")
	add_child(overlay)
	overlay.size = size
	var panel = card(overlay,16,Color("132039"))
	var w = minf(size.x-20,534)
	var h = minf(size.y-26,644)
	set_place(panel,(size.x-w)*.5,(size.y-h)*.5,w,h)
	var layout = row(panel,true,10)
	var title = row(layout)
	text(title,which,21,GOLD,true).size_flags_horizontal = SIZE_EXPAND_FILL
	button(title,"Back","back")
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	layout.add_child(scroll)
	list = row(scroll,true,10)
	pages(which)
	scroll.set_deferred("scroll_vertical",prior)
	if is_instance_valid(alert):
		alert.move_to_front()


func item_card(product: String, detail: String) -> VBoxContainer:
	var box = row(card(list,10,Color("203455")),true,7)
	var desc = row(box)
	if product!="gx":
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
	text(info,store.catalog[product].name,16,WHITE,true)
	note(info,detail)
	return box


func pages(which: String):
	var d = store.data
	match which:
		"Desk":
			var date = Time.get_date_dict_from_unix_time(1041379200+86400*(d.day-1))
			note(list,"%d/%d/%d    /    Day %d    /    %d lifetime sales"%[date.month,date.day,date.year,d.day,d.total_sold],WHITE)
			note(list,"$150 rent due at close on day %d. Build your reputation to 100 by serving shoppers."%(d.day+(7-d.day%7)%7))
			if no_checkpoint: note(list,"Save failed. This session is in memory only.",RED)
			for target in ["Stock","Supplier","Upgrades","How to play"]:
				button(list,target,"page",target)
			if "demo" in d.upgrades:
				button(list,"Play Curb Circuit 02","demo","",true)
			var places = row(list)
			for target in ["home","box","register"]:
				button(places,{"home":"Floor","box":"Delivery","register":"Till"}[target],"visit",target).size_flags_horizontal = SIZE_EXPAND_FILL
			button(list,"Retry save" if no_checkpoint else "Save shop","save","",true)
			button(list,"Start over…","page","Restart")
		"How to play":
			note(list,"Run a used game shop in 2003",GOLD,18)
			note(list,"Drag to look. Walk with the thumbstick, WASD or arrow keys. Tap a station to walk there or use the yellow action. E follows the next step. Esc opens the desk. Movement cancels automatic walking.")
			note(list,"Receive your packs. Pick a copy, set its label with + or − and put it on the rack. Stock shows what people want. Price above the guide and a buyer might walk away.")
			note(list,"Open when ready. Scan each case at the register, then charge the buyer. At trade-in, make an offer and confirm payment. A used game can go out tomorrow.")
			note(list,"Serve everyone for a bonus. Buy new releases from Supplier, improve your shop and play the racing demo once you own a booth. Keep cash for rent.")
			note(list,"The shop pauses while the desk is open. Progress saves locally after transactions and when the app pauses.")
		"Restart":
			note(list,"Replace this shop and its saved progress with a new shop?",WHITE,18)
			button(list,"Replace my shop","reset")
		"Supplier":
			note(list,"One copy per order. Deliveries arrive immediately. Unpack before opening.")
			for id in store.catalog:
				var title = store.catalog[id]
				var box = item_card(id,"Guide %s  ·  %d wanted today\n%d on hand  /  %d incoming"%[money(title.reference),store.demand().count(id),count_at("backroom",id)+count_at("shelf",id),count_at("box",id)])
				var unlocked = d.day>=title.release
				var buy = button(box,("Launch day  ·  " if title.release==d.day and d.day>1 else "")+"Buy for "+money(title.cost) if unlocked else "Releases day %d"%title.release,"order",id)
				buy.disabled = not unlocked or d.phase!="prep" or d.cash<title.cost
		"Stock":
			note(list,"Tap a copy to pick it up before opening. Trade-ins need one night of testing.")
			if d.phase=="prep" and d.carried=="":
				button(list,"Order from supplier","page","Supplier",true)
			for product in store.catalog:
				var wanted = store.demand().count(product)
				var items = d.items.keys().filter(func(id): return d.items[id].product==product)
				if wanted==0 and items.is_empty():
					continue
				var box = item_card(product,"%d wanted   /   %d on shelf"%[wanted,count_at("shelf",product)])
				for id in items:
					var i = d.items[id]
					var location = "In hand" if d.carried==id else ("Day %d"%i.available_day if i.available_day>d.day else i.location.capitalize())
					var tag = money(i.price) if i.price else "Unpriced"
					var b = button(box,"%s  ·  %s  ·  %s"%[location,i.condition.capitalize(),tag],"pick",id)
					b.disabled = d.phase!="prep" or i.location not in ["shelf","backroom"] or d.carried!="" or i.available_day>d.day
		"Upgrades":
			note(list,"Reputation %d / 100    ·    %s cash"%[d.rep,money(d.cash)],MINT)
			for id in store.upgrades:
				var u = store.upgrades[id]
				var box = row(card(list,11,Color("203455")),true)
				text(box,u.name,17,WHITE,true)
				note(box,u.description)
				var b = button(box,"Installed" if id in d.upgrades else "Buy %s  ·  Rep %d"%[money(u.cost),u.rep],"upgrade",id)
				b.disabled = d.phase!="prep" or id in d.upgrades or u.cost>d.cash or u.rep>d.rep or (id=="expand" and "rack" not in d.upgrades)
			if "demo" in d.upgrades:
				button(list,"Play demo","demo")
		"Close","Open":
			if which=="Close":
				note(list,"Stop admitting shoppers? This cancels unfinished trade-ins. Serve any shoppers already inside before counting the till.",WHITE)
				button(list,"Close admission","close")
			else:
				note(list,"No copies on display. Shoppers can only buy from the rack. Open anyway?",WHITE)
				button(list,"Open empty shop","open","empty")
		"Trade-in":
			var seller = d.seller
			item_card(seller.product,"%s condition  ·  resale guide %s\nAsking %s"%[seller.condition.capitalize(),money(seller.resale),money(seller.asking)])
			note(list,"Available for resale tomorrow. Cash on hand "+money(d.cash)+".")
			match seller.status:
				"ready":
					for offer in [int(seller.asking*.6),int(seller.asking*.8),seller.asking]:
						button(list,"Offer "+money(offer),"offer",str(offer))
				"counter":
					note(list,"“Could you do %s?”"%money(seller.floor),GOLD,18)
					button(list,"Accept "+money(seller.floor),"offer",str(seller.floor),true)
				"accepted":
					button(list,"Pay "+money(seller.accepted),"purchase","",true)
			button(list,"Pass on trade","refuse")
		"Report":
			text(list,"Day %d  /  %d sold  ·  %d missed"%[d.day,d.sold,d.missed],18,WHITE,true)
			var failed = d.phase=="bankrupt"
			note(list,"Rent unpaid. You needed %s more."%money(d.rent-d.cash) if failed else "Reputation %d / 100"%d.rep,RED if failed else MINT,17)
			for pair in [["Opening cash",d.opening_cash],["Sales",d.revenue],["Purchases and upgrades",d.spent],["Rent due",d.rent],["Closing cash",d.cash],["Sales margin",d.margin]]:
				var line = row(list)
				text(line,pair[0],15,SKY).size_flags_horizontal = SIZE_EXPAND_FILL
				text(line,money(pair[1]),16,WHITE,true)
			for buyer in d.customers.values():
				if buyer.decision in ["decline","unavailable"]:
					note(list,store.catalog[buyer.product].name+("  /  Price too high" if buyer.decision=="decline" else "  /  Out of stock"),RED)
			if d.rep==100: note(list,"Local legend! Your shop hit 100 reputation.",GOLD)
			for title in store.catalog.values():
				if title.release==d.day+1 and not failed:
					note(list,"Launch tomorrow  /  "+title.name,GOLD)
			button(list,"Start over" if failed else "Start day %d"%(d.day+1),"page" if failed else "advance","Restart" if failed else "",true)
