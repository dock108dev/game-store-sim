extends "res://first_person/test_shop.gd"
## Day 23, preparing for Toast Patrol. Exercise the HUD and real supplier.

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
	check(button(hud,"order_toast").disabled,"No early launch orders")
	for id in ["zip","link"]:
		var action = button(hud,"order_"+id)
		var remaining = action.get_global_rect().end.y-hud.scroll.get_global_rect().end.y
		print("Supplier ",id," pixels below fold ",remaining)
		check(remaining<=0,"Find "+id+" without scrolling")
	hud.scroll.scroll_vertical = 240
	await rotate("Supplier","zip")
	check(not button(hud,"order_gx"),"Keep Zip after resize")
	hud.scroll.scroll_vertical = 0
	await frames()
	await click("order_zip")
	check(d.cash == 15700 and d.items["7"].product == "zip","First Zip paid")
	check(hud.repeat_until > 0, "Arm the order guard")
	# Keep the immediate repeat deterministic even under slow software rendering.
	hud.repeat_until = Time.get_ticks_msec() + 400
	await click("order_zip")
	check(d.cash == 15700 and d.items.size() == 7,"Prevent follow-through")
	hud.repeat_until = 0
	await click("order_zip")
	await click("order_link")
	check(d.cash == 11100 and d.items["8"].product == "zip" and d.items["9"].product == "link","Second Zip and lead")
	await click("filter_All")
	check(button(hud,"order_gx") and button(hud,"order_toast"),"Return to full catalog")
	var cold = s.Store.new()
	check(cold.load_from(s.save_path) and cold.data == d,"One payment per intended order on reopen")
	check(cold.receive() and cold.open() and cold.close() and cold.finalize() and cold.advance(),"Finish day 23")
	check(cold.order("toast",2) and cold.receive() and cold.reserve_toast(),"Use the paid equipment tomorrow")
	print("Supplier ",checks," failures ",failures)
	quit(int(failures>0))
