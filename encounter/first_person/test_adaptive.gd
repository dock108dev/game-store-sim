extends "res://first_person/test_shop.gd"
## The device lab and these checks share the same resize path.
const Lab = preload("res://scripts/simulate_display.gd")


func change(index: int, turn := false):
	var before = s.store.data.duplicate(true)
	Lab.configure(s,root,Lab.PRESETS[index],turn)
	await frames(5)
	check(s.store.data==before,"Switch keeps transaction "+str(index))
	check(s.looking.is_empty() and s.hud.stick==Vector2.ZERO,"Release input")
	check(s.hud.list.size.x<=s.hud.scroll.size.x,"Fit "+str(root.size))
	var rect = s.hud.scroll.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,s.hud.scroll.size)
	var cut = s.simulated_insets
	check(Rect2(Vector2.ZERO,root.size).grow_individual(-cut.x,-cut.y,-cut.z,-cut.w).grow(1).encloses(rect),"Respect safe area")


func check_scroll(return_preset: int):
	await change(5,true)
	s.hud.scroll.scroll_vertical = 20
	await frames()
	check(s.hud.scroll.scroll_vertical==20,"Scroll "+s.hud.page)
	await change(0,true)
	check(s.hud.scroll.scroll_vertical==20,"Keep scroll through two layout passes on "+s.hud.page)
	await change(return_preset)
	check(s.hud.scroll.scroll_vertical==0,"Clamp scroll when "+s.hud.page+" fits")


func restart():
	var path = s.save_path
	s.queue_free()
	await frames()
	s = Shop.instantiate()
	s.save_path = path
	root.add_child(s)
	await frames(5)


func run():
	Engine.time_scale = 2
	s = Shop.instantiate()
	s.save_path = "user://adaptive-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	Lab.configure(s,root,Lab.PRESETS[2])
	await frames(5)
	await click("page_Desk")
	await click("page_Pocket")
	check(button(s.hud,"receive_")!=null,"Compact delivery action")
	await view("pocket")
	await check_scroll(2)
	await click("receive_")
	await click("pick_")
	await click("page_Case")
	await click("adjust_-1")
	await view("cover")
	for index in Lab.PRESETS.size():
		await change(index)
		await change(index,true)
	await change(3)
	check(s.store.data.carried=="1" and s.store.data.items["1"].price==1900,"Held sticker through rotation")
	await view("inside")
	await click("adjust_1")
	await change(2)
	await click("back_")
	check(s.store.data.carried=="1" and s.store.data.items["1"].price==2000,"Same priced copy")
	await click("stock_")
	await click("open_")
	for i in 420:
		if s.store.data.queue and s.store.data.customers["day1-00"].settled: break
		await process_frame
	await click("table_")
	await change(4)
	await view("till")
	await check_scroll(4)
	await click("scan_day1-00")
	check(s.scan_ready() and s.store.data.cash==7500,"Unpaid Alex")
	var before = s.store.data.clock
	s.set_page_hidden(true)
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	s._process(12.0)
	s.act("sale","day1-00")
	check(s.paused and s.store.data.clock==before and s.store.data.cash==7500,"Hidden page blocks the clock and payment even on early focus")
	s.set_page_hidden(false)
	check(not s.paused and s.scan_ready(),"Visible page resumes the same unpaid scan")
	await frames(10)
	for preset in [0,2,3,4]:
		await change(preset)
		var camera = root.get_camera_3d()
		var point_on_till = camera.unproject_position(s.scan_case.get_child(-1).global_position)
		var seam = s.hud.get_global_transform_with_canvas()*Vector2(0,(s.hud.size.y-s.hud.fold_gap)*.5)
		check(point_on_till.y>0 and point_on_till.y<seam.y,"Scanned copy above split")
	await view("scanned")
	var charge = button(s.hud,"sale_day1-00")
	var point = charge.get_global_transform_with_canvas()*(charge.size/2)
	finger(4,point,true)
	await change(2)
	finger(4,point,false)
	# Walk-away payment must be cancelled even if the shop later resumes.
	s.shop.camera.position = s.shop.targets.box[0]
	s.act("sale","day1-00")
	check(s.pending==["sale","day1-00"],"Remote charge waits for the register")
	s._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	s._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not s.pending and s.shop.path.is_empty(),"Interruption cancels the pending charge")
	await frames(3)
	await restart()
	check(s.scan_ready() and s.store.data.cash==7500,"No charge on fold or resume")
	await click("table_")
	await change(4)
	await click("bill_20")
	check(s.hud.cash_note==2000 and s.store.data.cash==7500,"Calculator cannot take payment")
	await view("charge")
	await click("sale_day1-00")
	check(root.get_camera_3d()==s.shop.camera,"Restore walking camera after payment")
	s.act("sale","day1-00")
	await restart()
	check(s.store.data.cash==9500 and s.store.data.items.size()==5 and s.store.data.receipts.size()==1,"Once after restart")
	await click("page_Desk")
	await click("page_Pocket")
	await view("receipt")
	await change(6)
	s.hud.toast("Paid")
	await click("page_Stock")
	check(not is_instance_valid(s.hud.alert),"Previous confirmation clears on navigation")
	s.hud.toast("Check a copy",true)
	await frames()
	for preset in [6,2,9]:
		await change(preset)
		var alert = s.hud.alert.get_rect()
		check(Rect2(Vector2.ZERO,s.hud.size).encloses(alert),"Feedback fits the viewport")
		if preset!=2:
			check(not alert.intersects(s.hud.overlay.get_child(0).get_rect()),"Feedback avoids the stock panel")
	await view("feedback")
	print("ADAPTIVE ",checks," failures ",failures)
	quit(int(failures>0))
