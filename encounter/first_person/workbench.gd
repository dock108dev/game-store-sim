extends RefCounted
## Views over the live Store. Even a price edit goes through Shop.act.
const Art = preload("res://first_person/fixtures.gd")
const PAPER = Color("fff2d3")
const PLASTIC = Color("223958")
const GRAPHITE = Color("101b31")


static func panel(h, rect: Rect2, paper := false):
	var box = h.card(h.overlay,12,PAPER if paper and not h.contrast else h.HAZE)
	h.set_place(box,rect.position.x,rect.position.y,rect.size.x,rect.size.y)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	h.scroll = scroll
	h.list = h.row(scroll,true,8)
	return h.list


static func pocket(h):
	var d = h.store.data
	var w = minf(396,h.size.x-20)
	var height = minf(476,h.size.y-24)
	var col = panel(h,Rect2(h.size.x-w-10,h.size.y-height-12,w,height))
	# Put the first useful action within one tap of the compact summary.
	if d.phase=="prep" and h.count_at("box"):
		h.button(col,"Unpack delivery","receive","",true)
	var header = h.row(col)
	h.text(header,"Day %d · %s" % [d.day,h.phase_name()],15,h.GOLD,true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.button(header,"Shop","back")
	h.note(col,d.settings.sign,h.WHITE,17)
	var stats = h.row(col)
	for stat in [["Till",d.cash],["Sales",d.revenue-d.service.refunds],["Gross",h.store.Finance.today_gross(d)]]:
		var card = h.row(stats,true,0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pair = h.row(card,true,1)
		h.text(pair,stat[0],13,h.SKY)
		h.note(pair,h.money(stat[1]),h.MINT,16)
	var days = (7-d.day%7)%7
	var due = "Rent paid" if d.rent and d.phase=="report" else h.money(h.store.rent_due(d))+" due "+("today" if days==0 else "in %d days"%days)
	h.note(col,"%s   /   Rep %d   /   %d in line"%[due,d.rep,d.queue.size()])
	h.note(col,"%d on display   •   %d in back   •   %d boxed"%[h.count_at("shelf"),h.count_at("backroom"),h.count_at("box")],h.WHITE)
	if d.carried:
		var unit = d.items[d.carried]
		if h.store.catalog[unit.product].type=="Game":
			h.button(col,"Inspect "+h.store.catalog[unit.product].name,"page","Case",true)
	elif d.queue and d.customers[d.queue.front()].settled:
		h.button(col,"Checkout  ·  "+d.customers[d.queue.front()].name,"table","",true)
	elif d.seller.get("status") in ["ready","counter","accepted"]:
		h.button(col,"Review "+d.seller.name+"’s trade","trade","",true)
	elif d.phase in ["report","bankrupt"]:
		h.button(col,"Review shift","page","Report",true)
	var request = h.store.request_name()
	if d.hold:
		h.note(col,"%s  •  Day %d pickup  /  %s"%[d.hold.name,d.hold.day,h.store.catalog[d.hold.product].name],h.GOLD)
	elif request and d.phase in ["prep","open"]:
		h.button(col,request+" wants a pickup","page","Requests",true)
	var second := ["Requests","Upgrades"] if d.hold else ["Weekly books","Upgrades"]
	for pair in [["Stock","Supplier"],second]:
		var actions = h.row(col)
		for target in pair:
			h.button(actions,target,"page",target).size_flags_horizontal = Control.SIZE_EXPAND_FILL


# Keep the live counter, customer and actual case above the payment panel.
# The temporary camera leaves the walking camera alone and dies with the panel.
static func conversation(h, trade: bool, corner: Vector2):
	# Frame the actual visitor in the space beside or above the offer.
	# The walking camera and its saved position stay untouched.
	var eye := Camera3D.new()
	eye.environment = h.get_viewport().get_camera_3d().environment
	eye.near = .04
	eye.far = 38
	eye.fov = 52 if h.side_panel() else 82
	eye.position = preload("res://first_person/interior.gd").TILL + Vector3(-1.13,1.59,1.42 if trade else 0.0)
	var half := tan(deg_to_rad(eye.fov)*.5)
	var yaw := atan(half*(h.size.x-corner.x)/h.size.y) if h.side_panel() else 0.0
	var pitch := .1 if h.side_panel() else .02+atan(half*(1.0-corner.y/h.size.y))
	eye.rotation = Vector3(-pitch,-PI/2-yaw,0)
	h.overlay.add_child(eye)
	eye.make_current()


static func counter_view(h):
	var eye := Camera3D.new()
	var current: Camera3D = h.get_viewport().get_camera_3d()
	eye.environment = current.environment
	eye.near = .04
	eye.far = 38
	eye.fov = 82
	eye.position = preload("res://first_person/interior.gd").TILL + Vector3(-1.32,1.59,0)
	eye.rotation = Vector3(deg_to_rad(-29),-PI/2,0)
	h.overlay.add_child(eye)
	eye.make_current()


static func register(h):
	counter_view(h)
	var d = h.store.data
	var w = minf(600,h.size.x-20)
	var start = floorf(h.size.y*.5)+h.fold_gap*.5+6
	var col = panel(h,Rect2((h.size.x-w)*.5,start,w,h.size.y-start-8),true)
	var ink = h.WHITE if h.contrast else GRAPHITE
	var header = h.row(col)
	h.text(header,"Replay Junction",17,ink,true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.button(header,"Floor","back")
	if not d.queue or not d.customers[d.queue[0]].settled:
		h.note(col,"No one in line.",ink)
		return
	var id = d.queue.front()
	var buyer = d.customers[id]
	var complete = buyer.scanned == buyer.basket.size()
	h.note(col,"%s · %d of %d scanned"%[buyer.name,buyer.scanned,buyer.basket.size()]+(" · %d waiting"%(d.queue.size()-1) if d.queue.size()>1 else ""),ink)
	for index in buyer.basket.size():
		var key = buyer.basket[index]
		var unit = d.items[key]
		var line = h.row(col)
		h.note(line,h.store.catalog[unit.product].name+(" · Scanned" if index<buyer.scanned else ""),ink)
		h.text(line,h.money(unit.price),16,ink,true)
		if unit.variant:
			var state := Art.binding(unit.variant,unit.condition)
			h.note(col,Art.jacket(unit.variant)+("  •  "+state if state else ""),ink,14)
	var keys = h.row(col)
	# Keep scan and payment at separate positions even for a one-item sale.
	var scanner = h.button(keys,"Scan","scan",id,not complete)
	scanner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scanner.disabled = complete
	var credit = h.store.credit_tender(buyer)
	if credit: h.note(col,h.money(credit)+" store credit applied",ink)
	var charge = h.button(keys,"Charge "+h.money(buyer.offer-credit),"sale",id,complete)
	charge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	charge.disabled = not complete
	h.button(col,"Talk to "+buyer.name,"page","Customer")
	var tender = h.row(col)
	for bill in [1,5,10,20]:
		h.button(tender,"+$%d"%bill,"bill",str(bill)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var calc = h.row(col)
	var change = h.cash_note - buyer.offer + credit
	h.note(calc,"Cash %s   /   %s %s"%[h.money(h.cash_note),"Change" if change>=0 else "Short",h.money(absi(change))],ink)
	h.button(calc,"Clear","bill","0")
	h.note(col,"Change only · Charge takes the exact total.",ink,13)


static func inspect(h):
	var d = h.store.data
	var unit = d.items[d.carried]
	var product = h.store.catalog[unit.product]
	var wide = h.size.x>=630
	var opened = (wide and not unit.variant if h.case_side=="" else h.case_side=="inside") and not unit.variant.get("seal",false)
	var gap = h.fold_gap
	var half = (h.size.x-gap)*.5
	var w = minf(420,half-24 if wide else h.size.x-20)
	var box = Rect2(half+gap+12 if wide else (h.size.x-w)*.5,h.size.y-207,w,195)
	if wide and unit.variant:
		box.position.y = 12
		box.size.y = h.size.y-24
	if not wide:
		if unit.variant:
			box.position.y = maxf(h.size.y*.5,h.size.y-348)
		box.position.y = maxf(112,box.position.y)
		box.size.y = h.size.y-box.position.y-8
	var col = panel(h,box)
	var header = h.row(col)
	h.note(header,product.name,h.WHITE,17)
	h.button(header,"Done","back")
	var manual = unit.variant.get("manual",unit.condition in ["new","good"])
	if unit.variant:
		h.note(col,h.store.Provenance.describe(unit.variant),h.GOLD)
	h.note(col,"%s · %s"%[product.platform,unit.condition.capitalize()]+("" if unit.variant else (" · Manual" if manual else " · No manual")),h.SKY)
	var price = h.row(col)
	h.button(price,"−","adjust","-1")
	var tag = h.text(price,h.money(unit.price),20,h.GOLD,true)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.button(price,"+","adjust","1")
	if unit.variant.get("seal"):
		h.note(price,"Sealed",h.SKY)
	else:
		h.button(price,"Cover" if opened else "Open","case_side","cover" if opened else "inside",true)
	h.note(col,"Cost %s    /    Guide %s"%[h.money(unit.cost),h.money(h.store.resale(unit.product,unit.condition))],h.MINT)
	h.note(col,h.store.Finance.inspect(unit,h.store.rent_due(d)),h.WHITE)
	var details = h.button(col,"What if I wait?","estimate")
	var estimate = h.note(col,h.store.Finance.choice(unit,h.store),h.SKY)
	estimate.hide()
	details.pressed.connect(func():
		estimate.visible = not estimate.visible
		details.text = "Hide estimate" if estimate.visible else "What if I wait?"
		if estimate.visible: h.scroll.ensure_control_visible.call_deferred(estimate))
	var art = Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.overlay.add_child(art)
	var side_by_side = wide and not unit.variant.is_empty()
	art.size = Vector2(half,h.size.y) if side_by_side else Vector2(h.size.x,box.position.y-8)
	var product_id = unit.product
	var wear = unit.condition
	var variant = unit.variant
	art.draw.connect(func(): draw_case(art,product_id,wear,opened,wide and not side_by_side,gap,manual,variant))


static func strip(canvas, frame: Rect2, caption: String, paper: Color, ink: Color):
	canvas.draw_rect(frame,paper)
	var size := int(frame.size.y*.7)
	var font := ThemeDB.fallback_font
	var baseline := (frame.size.y + font.get_ascent(size) - font.get_descent(size))*.5
	canvas.draw_string(font,frame.position+Vector2(0,baseline),caption,HORIZONTAL_ALIGNMENT_CENTER,frame.size.x,size,ink)


static func draw_case(canvas, product: String, wear: String, opened: bool, wide: bool, gap: float, manual = null, variant := {}):
	if variant.get("seal",false): opened = false
	var center = canvas.size*.5
	var seam = maxf(gap,10) if wide else 6.0
	var width = minf((canvas.size.x-seam-20)*.5 if opened or wide else canvas.size.x-44,canvas.size.y*.69)
	var page = Vector2(width,width*1.34)
	var cover = Rect2(center-page*.5,page)
	if wide or opened:
		cover.position.x = center.x-seam*.5-width
	var image = Art.sleeve(product)
	var region = Art.region(product)
	var source = Rect2(region.position*image.get_size(),region.size*image.get_size())
	canvas.draw_rect(cover.grow(5),PLASTIC)
	if not opened or (wear in ["good","new"] if manual == null else manual):
		var insert = cover.grow(-width*.08 if opened else 0.0)
		canvas.draw_rect(insert.grow(2),PAPER)
		canvas.draw_texture_rect_region(image,insert,source)
		if opened:
			var bar = Rect2(insert.position,Vector2(insert.size.x,width*.13))
			canvas.draw_rect(bar,GRAPHITE)
			canvas.draw_string(ThemeDB.fallback_font,bar.position+Vector2(0,width*.094),"PLAYER MANUAL",HORIZONTAL_ALIGNMENT_CENTER,bar.size.x,int(width*.068),PAPER)
	if variant:
		var state := Art.binding(variant,wear)
		if opened and not manual:
			strip(canvas,Rect2(cover.position+Vector2(0,width*.54), Vector2(width,width*.18)),
				"NO MANUAL" if variant.printing else "UNKNOWN",GRAPHITE,PAPER)
		if not opened:
			if variant.seal:
				canvas.draw_rect(Rect2(cover.position+Vector2(width*.95,0),Vector2(width*.02,page.y)),Color("ffffff90"))
				canvas.draw_rect(Rect2(cover.position+Vector2(0,width*.87),Vector2(width,width*.03)),PAPER)
			if wear == "worn":
				for i in 3:
					var pos = cover.position+Vector2(.04+i*.08,.75-i*.04)*width
					canvas.draw_line(pos,pos+Vector2(.24,-.19)*width,PAPER,width*.015,true)
			if state:
				strip(canvas,Rect2(cover.position+Vector2(width*.04,width*1.18),Vector2(width*.7,width*.116)),state,GRAPHITE,PAPER)
		var band = Vector2(width*.72,width*.12)
		strip(canvas,Rect2(cover.end-band if opened else cover.position+Vector2.ONE*width*.025,band),Art.jacket(variant),Art.jacket_ink(variant),GRAPHITE)
	if not opened: return
	var tray = Rect2(Vector2(center.x+seam*.5,cover.position.y),page)
	canvas.draw_rect(tray.grow(5),PLASTIC)
	var hub = tray.get_center()
	var platform = Art.products[product].platform
	if platform == "Zip":
		# The handheld takes a cartridge. Its label repeats the box illustration.
		var shell = Rect2(hub-Vector2(width*.32,width*.39),Vector2(width*.64,width*.78))
		canvas.draw_rect(shell.grow(4),GRAPHITE)
		canvas.draw_rect(shell,Color("3c6576"))
		canvas.draw_texture_rect_region(image,shell.grow(-width*.06),source)
		canvas.draw_string(ThemeDB.fallback_font,shell.end-Vector2(shell.size.x,-width*.13),Art.products[product].name,HORIZONTAL_ALIGNMENT_CENTER,shell.size.x,int(width*.077),PAPER)
		return
	var radius = width*.46
	canvas.draw_circle(hub,radius+3,GRAPHITE)
	canvas.draw_circle(hub,radius,Color("b8dfde"))
	# Iridescent edge around the printed face.
	for i in 12:
		canvas.draw_arc(hub,radius*.94,i*TAU/12,(i+1)*TAU/12,18,Color.from_hsv(i/12.0,.33,1),radius*.09,true)
	canvas.draw_circle(hub,radius*.88,Color("126568"))
	canvas.draw_arc(hub,radius*.77,.22,4.1,48,Color("ffd149"),radius*.025,true)
	canvas.draw_string(ThemeDB.fallback_font,hub+Vector2(-radius,-radius*.32),platform+"  •  "+Art.products[product].name,HORIZONTAL_ALIGNMENT_CENTER,2*radius,int(radius*.14),PAPER)
	if wear in ["fair","worn"]:
		for i in (6 if wear=="worn" else 2):
			canvas.draw_line(hub+Vector2(-.55+i*.14,.38)*radius,hub+Vector2(-.3+i*.14,.64)*radius,Color("d1ebea88"),1.5)
	canvas.draw_circle(hub,radius*.24,Color("92b9be"))
	canvas.draw_circle(hub,radius*.15,GRAPHITE)
	canvas.draw_circle(hub,radius*.09,PLASTIC)
