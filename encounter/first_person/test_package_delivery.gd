extends "res://first_person/test_week_input.gd"
## Day 2 synthetic $127 shop. From the supplier onward use ordinary buttons
## and rebuild the whole shop from its own checkpoint at payment boundaries.
const TITLE = {"7":"Fury Strike","8":"GX Console","9":"GX Twin Pad"}


func identifiable(model: Node3D, id: String) -> bool:
	return model != null and model.get_children().any(
		func(n): return n is Label3D and n.text==TITLE[id])


func stock_copy(id: String):
	await tap("page_Desk")
	await tap("page_Stock")
	await tap("pick_"+id)
	await need(s.store.data.carried==id and identifiable(s.shop.held,id),"Hold "+TITLE[id])
	await frames(8)
	await shot("front-"+id)
	await tap("flip_")
	await frames(8)
	await need(s.shop.held.basis.z.z<0,"Turn the package over")
	await shot("back-"+id)
	await tap("stock_")
	await need(identifiable(s.shop.display_models.get(id),id),"Shelf "+TITLE[id])
	await shot("shelf-"+id)


func checkout(who: String, ids: Array, amount: int):
	await tap("open_")
	var d = s.store.data
	for tick in 600:
		if d.queue and d.customers[d.queue.front()].settled: break
		await process_frame
	await need(not d.queue.is_empty(),"Shopper reaches till")
	var key: String = d.queue.front()
	await need(d.customers[key].name==who and d.customers[key].basket==ids,"Exact basket for "+who)
	var before: int = d.cash
	for id in ids:
		await need(identifiable(s.crowd.presented(key,id),id),"Buyer presents "+TITLE[id])
		await tap("scan_"+key)
		await need(d.cash==before and d.receipts.is_empty(),"Unpaid "+id)
	await need(s.scan_ready(),"Complete basket")
	await restart()
	d = s.store.data
	await need(d.cash==before and s.scan_ready() and d.receipts.is_empty(),"Reopen unpaid")
	for i in ids.size():
		var model = s.scan_case.get_child(i)
		await need(model.get_meta("unit_id")==ids[i] and identifiable(model,ids[i]),"Restored package")
	await tap("table_")
	await shot("till-"+who)
	await tap("sale_"+key)
	await restart()
	d = s.store.data
	await need(d.cash==before+amount and d.receipts.size()==1 and d.receipts[0].total==amount,"Pay once")
	await need(d.receipts[0].lines.map(func(line): return line.id)==ids and
		ids.all(func(id): return not d.items.has(id)) and not s.store.sale(key),"No duplicate sale")
	print("PAID ",who," ",JSON.stringify(d.receipts[0]))


func run():
	if captures: RenderingServer.render_loop_enabled = false
	Engine.time_scale = 4
	out = ProjectSettings.globalize_path("user://goods-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	s = Shop.instantiate()
	await need(DirAccess.make_dir_absolute(out)==OK,"Disposable shop")
	print("OUTPUT ",out)
	root.size = Vector2i(390,844)
	s.save_path = out.path_join("goods.json")
	root.add_child(s)
	await frames(5)
	var d = s.store.data
	d.day = 2
	d.seed = 7
	d.cash = 12700
	d.opening_cash = d.cash
	d.settings.mute = true
	await need(s.store.receive(),"Starting cases stay in back")
	s.refresh()
	await pin("Casey")
	await order(["hardware"])
	await restart()
	d = s.store.data
	await need(d.cash==3700 and d.spent==9000 and d.items.size()==9 and d.hold.unit=="8","Debit and pickup")
	await need(d.items["7"].product=="fury" and d.items["9"].product=="pad" and
		d.items["7"].location=="box" and d.items["9"].location=="box","Two deliveries today")
	await need(d.items["8"].product=="gx" and d.items["8"].location=="transit" and
		d.items["8"].available_day==3 and not s.store.pick("8"),"Reserved console not here yet")
	await tap("receive_")
	await stock_copy("7")
	await stock_copy("9")
	await checkout("Jo",["7"],2900)
	d = s.store.data
	await need(d.hold.unit=="8" and d.items["9"].slot==1,"GX and spare pad remain")
	for tick in 600:
		if button(s.hud,"close_"): break
		if button(s.hud,"trade_"): await trade()
		await process_frame
	await tap("close_")
	await tap("finalize_")
	await tap("advance_")
	await restart()
	d = s.store.data
	await need(d.day==3 and d.items["8"].location=="box" and d.hold.unit=="8" and d.items.size()==8,
		"One held console arrives next morning")
	root.size = Vector2i(1024,700)
	await tap("receive_")
	await stock_copy("8")
	await need(d.items["8"].slot==2 and s.store.occupied_spaces()==3 and
		s.shop.stock.get_node("Pickup").text=="For Casey","Two adjacent spaces and pickup ticket")
	await checkout("Casey",["8","9"],12800)
	d = s.store.data
	await need(d.cash==19400 and d.items.size()==6 and d.next_id==10 and not d.hold,"Paid through Friday")
	print("Split package delivery ",checks," checks, ",pressed," clicks, failures ",failures)
	quit(int(failures>0))


func shot(label: String):
	if captures:
		RenderingServer.render_loop_enabled = true
		await super.shot(label)
		RenderingServer.render_loop_enabled = false
