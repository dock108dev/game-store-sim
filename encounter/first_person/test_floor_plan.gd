extends "res://first_person/test_adaptive.gd"
## Keep actual stock through layout preview, a cold reload and the next shopper.

func run():
	await frames(8)
	root.size = Vector2i(390,844)
	s = Shop.instantiate()
	s.save_path = "user://plan-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	await frames()
	var st = s.store
	var d = st.data
	d.seed = 7
	d.settings.mute = true
	check(st.receive() and st.pick("1") and st.price(1900) and st.stock(2),"Sticker before move")
	check(st.pick("2") and st.price(2400),"Held while rearranging")
	s.refresh()
	var original = d.duplicate(true)
	check(not st.arrange({"0":[0,15,1]}) and d==original,"Blocked exit denied")
	s.act("page","Upgrades")
	await frames()
	await click("page_Floor plan")
	await click("plan_right")
	await click("plan_rotate")
	await click("plan_undo")
	check(s.preview.plan["0"]==[1,0,0],"Undo quarter turn")
	await click("back_")
	check(d==original,"Cancel preserves exact business")
	await click("page_Floor plan")
	await click("plan_right")
	await click("plan_rotate")
	await view("fixture-preview")
	await click("arrange_")
	check(d.plan=={"0":[1,0,1]} and d.items==original.items and d.carried=="2","Loaded move keeps stock")
	await restart()
	st = s.store
	d = st.data
	check(d.plan=={"0":[1,0,1]} and d.items==original.items and d.carried=="2","Read same plan and held case")
	s.act("put","")
	for size in [Vector2i(390,844),Vector2i(1024,700)]:
		root.size = size
		await frames()
		for key in ["register","box","rack0"]:
			s.act("visit",key)
			for i in 150:
				if not s.pending: break
				await process_frame
			check(s.shop.camera.position.distance_to(s.shop.targets[key][0])<.01,"Walk to "+key)
		await frames()
		var point = s.shop.camera.unproject_position(s.shop.slots["1"])
		check(s.target_slot(point)==2,"Pick ray follows turn")
		await view("fixture-turned-"+str(size.x))
	check(st.open() and not st.arrange({}),"Lock layout after opening")
	for i in 400:
		if d.queue and d.customers[d.queue.front()].settled: break
		await process_frame
	await click("scan_day1-00")
	await click("sale_day1-00")
	check(d.cash==9400 and d.receipts[0].lines[0].id=="1","Alex pays original sticker")
	var ex = s.Store.new()
	ex.data.rep = 95
	ex.data.cash = 180000
	ex.data.opening_cash = ex.data.cash
	ex.data.day = 5
	for id in ["rack","expand","hooks","cabinet","printer","bin","remodel","demo","booth"]:
		check(ex.upgrade(id),"Buy "+id+" "+ex.error)
	check(ex.capacity()==54 and ex.data.plaque,"54 case widths and plaque")
	check(ex.order("gx",1) and ex.order("pad",1) and ex.receive(),"Two orders")
	check(ex.open() and ex.close() and ex.finalize() and ex.advance() and ex.receive(),"Receive hardware")
	check(ex.pick("7") and ex.price(11000) and not ex.stock(32) and ex.stock(40),"Console berth")
	check(ex.pick("8") and ex.price(1800) and not ex.stock(35) and ex.stock(32),"First of six hooks")
	check(ex.pick("1") and ex.price(1300) and not ex.stock(48) and ex.price(1200) and ex.stock(48),"Bargain ceiling")
	check(ex.pick("2") and ex.price(1800) and ex.stock(9) and ex.print_labels() and ex.data.items["2"].price==2600 and ex.data.items["1"].price==1200,"Print labels without repricing bin")
	check(ex._valid(ex.data),"Expanded ledger")
	s.store = ex
	s.rebuild_floor()
	s.shop.sync(ex.data)
	for key in s.shop.targets:
		s.shop.travel(key)
		check(not s.shop.path.is_empty(),"Route "+key)
	await designer_purchase()
	print("FLOOR PLAN ",checks," failures ",failures)
	quit(int(failures>0))


func designer_purchase():
	s.queue_free()
	await frames()
	root.size = Vector2i(1024,700)
	s = Shop.instantiate()
	s.save_path = "user://designer-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	await frames()
	var d = s.store.data
	d.settings.mute = true
	d.rep = 40
	d.cash = 42000
	d.opening_cash = d.cash
	check(s.store.upgrade("rack") and s.store.receive() and s.store.pick("2") and s.store.price(2200) and s.store.stock(9),"Set up occupied wire cart")
	s.rebuild_floor()
	s.refresh()
	var before = d.duplicate(true)
	s.act("page","Upgrades")
	await frames()
	await click("furniture_blueberry")
	await click("preview_rack")
	await click("plan_right")
	await click("plan_right")
	check(button(s.hud,"upgrade_rack").disabled,"Wall blocks purchase")
	await click("back_")
	s.act("upgrade","rack")
	check(d==before,"Cancel paid replacement and ignore stale confirmation")
	await click("preview_rack")
	await click("plan_left")
	await click("plan_plum")
	await view("blueberry-placement")
	await click("upgrade_rack")
	s.act("upgrade","rack")
	check(d.cash==before.cash-4000 and s.store.capacity()==16 and d.items==before.items,"Credit wire once, preserve displayed copy")
	check(d.plan["1"]==[-1,0,0] and d.design.finishes["1"]=="plum" and d.design.model=="blueberry","Finish, transform and model commit together")
	s.act("page","Upgrades")
	await frames()
	await click("page_Floor plan")
	await click("plan_window")
	await click("arrange_")
	check(d.design.window=="zip" and d.items==before.items and d.cash==before.cash-4000,"Promotion independent of inventory")
	s.act("page","Upgrades")
	await frames()
	await click("furniture_Expansion")
	await click("preview_expand")
	await click("upgrade_expand")
	var expanded = d.duplicate(true)
	await restart()
	check(s.store.data==expanded and s.store.capacity()==32 and expanded.items==before.items,"Reopen expanded shop with occupied bay and window")
