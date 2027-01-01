extends RefCounted
## The draft belongs to the open catalog. Only the review's Pay button submits.
var lines := {}
var reviewing := false
var offset := 0
var preview := "hardware"
var paid := ""


func reset():
	lines.clear()
	reviewing = false
	offset = 0
	preview = "hardware"
	paid = ""


func show_catalog(h):
	reviewing = false
	h.show_page("Supplier")
	h.pending_scroll = offset
	h._queue_scroll.call_deferred(h.scroll.get_instance_id())


func edit(h, cmd: String, id: String):
	match cmd:
		"bundle":
			if id in h.store.CARTS:
				preview = id
				paid = ""
				h.show_page("Supplier")
		"order","invest","review":
			if cmd=="invest":
				lines = h.store.cart_lines(id)
			elif cmd=="order":
				if not h.store.catalog.has(id): return
				lines[id] = lines.get(id,0)+1
			if not lines: return
			offset = h.scroll.scroll_vertical
			reviewing = true
			h.show_page("Supplier")
		"more","less":
			if id not in lines: return
			lines[id] += 1 if cmd=="more" else -1
			if lines[id]==0: lines.erase(id)
			if lines: h.show_page("Supplier",true)
			else: show_catalog(h)
		"continue": show_catalog(h)
		"discard":
			h.repeat_until = 0
			lines.clear()
			show_catalog(h)


func confirmed(h):
	var receipt := []
	for id in lines:
		if id=="rack":
			receipt.append("Wire cart installed")
		else:
			var p = h.store.catalog[id]
			receipt.append("%d × %s %s"%[lines[id],p.name,"today" if p.release==h.store.data.day else "tomorrow"])
	paid = "Paid  •  "+", ".join(receipt)
	lines.clear()
	show_catalog(h)


func build(h):
	var s = h.store
	var d = s.data
	var ui = h.furniture
	var wide = h.size.x>=780
	var frame = h.card(h.overlay,9,ui.NAVY)
	frame.size = h.size
	var layout = h.row(frame,true,7)
	var header = h.row(layout)
	if wide: ui.title(h,header,"  Replay Junction  »   /",20,Color("ffbb61"))
	var title = "Review order" if reviewing else "Supplier Catalog"
	ui.title(h,header,title,27 if wide else 17,h.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.title(h,header,"%s  •  Day %d"%[h.money(d.cash),d.day],18 if wide else 14,ui.ICE)
	if not reviewing:
		var tabs = h.row(layout,false,4)
		for group in ["All","GX","Zip","Arc","Gear"]:
			ui.chrome(h,tabs,group,"filter",group,group==h.supplier_filter)
		if wide: ui.chrome(h,tabs,"Calendar","page","Calendar")
	var content = h.row(layout)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.list = ui.scroll_column(h,content)
	h.scroll = h.list.get_parent()
	if reviewing:
		for id in lines:
			if id=="rack":
				h.note(h.list,"Wire cart × 1   •   %s\nInstalled today on the second pad. Eight spaces, 4 rep required."%h.money(s.upgrades.rack.cost),h.WHITE)
			else:
				product(h,id,wide)
		h.note(h.list,"Pay once for all deliveries. Today’s stock goes to receiving. Tomorrow’s stock is prepaid.",h.SKY)
	else:
		if h.supplier_filter=="All" and d.day==2:
			if paid:
				h.note(h.list,paid,h.MINT,18)
				ui.chrome(h,h.list,"Compare another bundle","bundle","small")
			else: bundles(h,wide)
		if h.supplier_filter=="All": h.supplier_news()
		h.supplier_page()
	var comparing = not lines and not paid and h.supplier_filter=="All" and d.day==2
	var shown = s.cart_lines(preview) if comparing else lines
	var quote = s.invoice(shown)
	var actions = layout
	if wide:
		var side = ui.sheet(h,content,12,Color("152b78"))
		side.size_flags_horizontal = Control.SIZE_FILL
		side.custom_minimum_size.x = minf(340,h.size.x*.35)
		actions = ui.scroll_column(h,side)
		ui.title(h,actions,"Order confirmed" if paid and not shown else "Order preview",23,h.WHITE)
		if shown: ui.title(h,actions,"Pay now   "+h.money(quote.cost),21,h.GOLD)
		elif paid: h.note(actions,paid,h.MINT,18)
		var today = 0
		var tomorrow = 0
		for id in shown:
			if id=="rack" or s.catalog[id].release==d.day: today += shown[id]
			else: tomorrow += shown[id]
			var name = s.upgrades.rack.name if id=="rack" else s.catalog[id].name
			h.note(actions,"%d × %s"%[shown[id],name],h.WHITE)
		if shown:
			h.note(actions,"%d today   •   %d tomorrow"%[today,tomorrow],h.MINT)
		else:
			h.note(actions,"Add a product to compare cost and delivery before paying.",h.WHITE)
		var transit = h.count_at("transit")
		if transit: h.note(actions,"%d prepaid in transit"%transit,h.SKY)
		if d.hold: h.note(actions,"Pickup day %d • %s needs %s"%[d.hold.day,d.hold.name,s.catalog[d.hold.product].name],h.GOLD)
	if not wide and reviewing and d.hold: h.note(h.list,"Pickup day %d • %s needs %s"%[d.hold.day,d.hold.name,s.catalog[d.hold.product].name],h.GOLD)
	if lines and quote.blocker: h.note(actions,quote.blocker,h.RED)
	var details = s.budget_text(quote.cost)
	if wide: details = details.replace("  •  ","\n")
	h.note(actions,details,h.GOLD if s.budget(quote.cost).gap else h.MINT,19 if wide else 14)
	var footer = h.row(layout)
	if reviewing:
		ui.chrome(h,footer,"Cancel","discard")
		ui.chrome(h,footer,"Add items","continue")
		ui.chrome(h,footer,"Pay "+h.money(quote.cost),"pay_order","",true).disabled = quote.blocker!=""
	else:
		ui.chrome(h,footer,"‹  Back","back")
		if lines: ui.chrome(h,footer,"Review  "+h.money(quote.cost),"review","",true)
		else: ui.chrome(h,footer,"Furniture","page","Upgrades")


func bundles(h, wide: bool):
	var ui = h.furniture
	var s = h.store
	var panel = h.row(ui.sheet(h,h.list),true,7)
	var caption = {"hardware":"GX launch bundle","small":"One new release","used":"Used games starter"}
	ui.title(h,panel,caption[preview],24 if wide else 18,ui.INK)
	var row = h.row(panel)
	for id in ["fury","pad","gx"]:
		if id not in s.CARTS[preview]: continue
		var cell = h.row(row,true,1)
		var art = h.row(cell)
		art.alignment = BoxContainer.ALIGNMENT_CENTER
		h.cover(art,id,114 if wide and h.size.y>530 else 58)
		var name = s.catalog[id].name
		var eta = "Tomorrow" if id=="gx" else "Today"
		ui.body(h,cell,"%s\n%s • %s"%[name,h.money(s.wholesale(id)),eta],14).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if preview=="used": ui.body(h,row,"Wire cart • $55\n8 spaces today\n4 rep required",16)
	var picks = h.row(panel,false,4)
	for key in ["small","used","hardware"]:
		var label = {"small":"Fury","used":"Wire + Fury","hardware":"GX set"}[key]
		ui.chrome(h,picks,label+"\n"+h.money(s.cart_cost(key)),"bundle",key,key==preview)
	var q = s.invoice(s.cart_lines(preview))
	ui.body(h,panel,s.budget_text(q.cost),16)
	if q.blocker: ui.body(h,panel,q.blocker,15,Color("882000"))
	ui.chrome(h,panel,("Replace cart" if lines else "Review order")+"   "+h.money(q.cost)+"  »","invest",preview,true).disabled = q.blocker!=""



func product(h, id: String, wide: bool):
	var s = h.store
	var d = s.data
	var p = s.catalog[id]
	var ui = h.furniture
	var container = h.row(ui.sheet(h,h.list,7),true,3)
	var line = h.row(container,false,6)
	h.cover(line,id,96 if reviewing and wide else (64 if wide else 40))
	var info = h.row(line,true,1)
	var qty = lines[id] if reviewing else 1
	var cost = s.wholesale(id)
	var eta = "Today" if p.release==d.day else "Tomorrow"
	var blocker = s.order_blocker(id,qty)
	var available = h.count_at("backroom",id)+h.count_at("shelf",id)
	var boxed = h.count_at("box",id)
	var transit = h.count_at("transit",id)
	var detail = "%s %s  •  Guide %s"%[p.platform,p.type,h.money(p.reference)]
	if not blocker: detail += "  •  "+eta
	ui.body(h,info,p.name,17,ui.INK).add_theme_font_override("font",h.bold)
	ui.body(h,info,detail,14)
	var extra = "Launch day %d"%p.release
	if available: extra += "  •  %d stocked"%available
	if boxed or transit: extra += "  •  Prepaid %d here, %d due tomorrow"%[boxed,transit]
	if p.type=="Console" and d.day<=p.release: extra += "  •  Limit 1 at launch"
	if p.width==2: extra += "  •  Two adjacent spaces"
	if id=="tap" and d.day>=336: extra += "  •  Last orders day 365"
	ui.body(h,info,extra,13)
	if blocker: ui.body(h,container,blocker,14,Color("892700"))
	if reviewing:
		if p.contents:
			ui.body(h,container,"Includes "+", ".join(p.contents.map(func(k): return s.catalog[k].name if k in s.catalog else k)),14)
		var controls = h.row(container)
		ui.chrome(h,controls,"−","less",id).accessibility_name = "Remove one "+p.name
		ui.title(h,controls,"%d × %s = %s"%[qty,h.money(cost),h.money(cost*qty)],16,ui.INK)
		var more = ui.chrome(h,controls,"+","more",id)
		more.accessibility_name = "Add one "+p.name
		more.disabled = s.order_blocker(id,qty+1)!=""
	else:
		var action = ui.chrome(h,line,("Cost" if blocker else "Add 1")+"\n"+h.money(cost),"order",id)
		action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		action.disabled = blocker!=""
		action.accessibility_name = "%s • %s • wholesale %s • %s"%[p.name,detail,h.money(cost),blocker]
		if not blocker and wide:
			var with_item = lines.duplicate()
			with_item[id] = with_item.get(id,0)+1
			ui.body(h,container,s.budget_text(s.invoice(with_item).cost),14,ui.BLUE)
