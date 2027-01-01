extends "res://first_person/test_shop.gd"
## Day 23, preparing for Comet Kitchen. Exercise the HUD and real supplier.

func run():
	if captures: RenderingServer.render_loop_enabled = false
	root.size = Vector2i(390,844)
	s = Shop.instantiate()
	s.save_path = "user://supplier-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	await frames(6)
	var d = s.store.data
	d.day = 23
	d.cash = 20000
	d.opening_cash = d.cash
	d.settings.large = true
	d.settings.mute = true
	s.refresh_hud()
	var original = d.duplicate(true)
	await click("page_Desk")
	await click("page_Supplier")
	var hud = s.hud
	for command in ["visit","order","preview","upgrade","book","pick"]:
		s.act(command,"unknown")
		check(d == original and not s.pending and hud.page == "Supplier" and not s.preview.id,
			"Reject stale " + command + " while keeping the current page")
	await frames()
	await view("supplier-all")
	for group in ["GX","Arc","Gear","Zip"]:
		var tab = button(hud,"filter_"+group)
		check(tab.size.y >= 44 and hud.get_global_rect().encloses(tab.get_global_rect()),"Reachable "+group)
		await click("filter_"+group)
		check(hud.scroll.scroll_vertical == 0 and d == original,"Changing category is free")
		check((button(hud,"order_zip") != null) == (group in ["Zip","Gear"]),"Find handheld")
		check((button(hud,"order_cloth") != null) == (group in ["GX","Arc"]),"Shared disc care")
		if group == "Gear":
			check(button(hud,"order_pad") and not button(hud,"order_fury"),"Just hardware")
	await view("supplier-zip")
	check(button(hud,"order_comet").disabled,"No early launch orders")
	for id in ["zip","stand"]:
		var action = button(hud,"order_"+id)
		var remaining = action.get_global_rect().end.y-hud.scroll.get_global_rect().end.y
		print("Supplier ",id," pixels below fold ",remaining)
		check(remaining<=0,"Find "+id+" without scrolling")
	hud.scroll.scroll_vertical = 240
	var camera = s.shop.camera.transform
	for dim in [Vector2i(1024,700),Vector2i(390,844)]:
		root.size = dim
		await frames(5)
		var overflow = int(hud.list.size.y - hud.scroll.size.y)
		check(hud.page=="Supplier" and hud.supplier_filter=="Zip" and d==original,"Category and order unchanged")
		check(hud.list.size.x<=hud.scroll.size.x,"Supplier fits "+str(dim))
		check(s.shop.camera.transform==camera,"Preserve shop view during order")
		check(hud.scroll.scroll_vertical==clampi(240,0,maxi(overflow,0)),"Clamp only for real overflow")
	check(hud.scroll.scroll_vertical==240,"Exact accessory offset returns on rotation")
	s._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	s._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(5)
	check(hud.scroll.scroll_vertical==240 and hud.supplier_filter=="Zip","Resume category and offset")
	check(not button(hud,"order_gx"),"Keep Zip after resize")
	hud.scroll.scroll_vertical = 0
	await frames()
	await click("order_zip")
	check(d==original and hud.supplier.reviewing,"Review before paying")
	await click("discard_")
	check(d==original,"Cancel without paying")
	await click("order_zip")
	await click("pay_order_")
	check(d.cash == 15700 and d.items["7"].product == "zip","First Zip paid")
	check(hud.repeat_until > 0, "Arm the order guard")
	# Keep the immediate repeat deterministic even under slow software rendering.
	hud.repeat_until = Time.get_ticks_msec() + 400
	s.act("pay_order","")
	check(d.cash == 15700 and d.items.size() == 7,"Prevent follow-through")
	hud.repeat_until = 0
	await click("order_zip")
	await click("continue_")
	await click("order_stand")
	await click("pay_order_")
	check(d.cash == 11100 and d.items["8"].product == "zip" and d.items["9"].product == "stand","Second Zip and stand")
	await click("filter_Gear")
	var pad = button(hud,"order_pad")
	hud.scroll.ensure_control_visible(pad)
	await frames(4)
	var offset = hud.scroll.scroll_vertical
	check(offset>0,"Find a scrolled accessory")
	await click("order_pad")
	await click("pay_order_")
	check(d.cash==10300 and d.items["10"].product=="pad","Scrolled order paid once")
	check(hud.supplier_filter=="Gear" and hud.scroll.scroll_vertical==offset,"Keep the ordering context")
	await click("filter_All")
	check(button(hud,"order_gx") and button(hud,"order_comet"),"Return to full catalog")
	var cold = s.Store.new()
	check(cold.load_from(s.save_path) and cold.data == d,"One payment per intended order on reopen")
	check(cold.receive() and cold.open() and cold.close() and cold.finalize() and cold.advance(),"Finish day 23")
	check(cold.order("comet",2) and cold.receive() and cold.pick("11") and cold.data.items["11"].product=="comet","Pick up the paid launch copy tomorrow")
	print("Supplier ",checks," failures ",failures)
	quit(int(failures>0))
