extends SceneTree
## Exercise the actual scene and button callbacks with a disposable shop.
const Shop = preload("res://first_person/shop.tscn")
var s
var checks := 0
var failures := 0
var captures := false


func _initialize():
	captures = DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	call_deferred("run")


func check(ok: bool, reason: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func frames(n := 3):
	for i in n:
		await process_frame


func view(label: String):
	if captures:
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://"+label+".png")
		RenderingServer.render_loop_enabled = false


func button(node, cmd: String):
	for child in node.get_children():
		if child is Button and child.name==cmd and child.is_visible_in_tree():
			return child
		var result = button(child,cmd)
		if result: return result
	return null


func input_ready(cmd: String) -> bool:
	# The OS can deliver focus after the first few rendered frames. The
	# shop correctly ignores clicks while paused. Never repeat a sent tap.
	if DisplayServer.get_name() != "headless":
		var deadline := Time.get_ticks_msec() + 5000
		while s.paused or not root.has_focus():
			if Time.get_ticks_msec() >= deadline:
				check(false,"Window unavailable before " + cmd)
				quit(1)
				return false
			await process_frame
			if not s.paused and root.has_focus():
				await frames(3)
	return true


func click(cmd: String):
	if not await input_ready(cmd): return
	var b = button(s.hud,cmd)
	check(b!=null and not b.disabled,"Button available: "+cmd)
	if not b: return
	var center = b.get_global_transform_with_canvas()* (b.size/2)
	check(root.get_visible_rect().has_point(center),"Button on screen: "+cmd)
	press_button(center)
	await frames()
	for i in 120:
		if s.pending.is_empty(): break
		await process_frame
	await frames(2)


func press_button(center: Vector2):
	for down in [true,false]:
		var mouse = InputEventMouseButton.new()
		mouse.position = center
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse,true)


func finger(index: int, point: Vector2, down: bool, canceled := false):
	var event = InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	event.canceled = canceled
	root.push_input(event,true)


func drag(index: int, point: Vector2, motion: Vector2):
	var event = InputEventScreenDrag.new()
	event.index = index
	event.position = point + motion
	event.relative = motion
	root.push_input(event,true)


func test_aisle():
	s.touch = true
	root.size = Vector2i(390,844)
	await frames(5)
	var camera = s.shop.camera
	var old = camera.transform
	var pad = s.hud.pad.get_global_transform_with_canvas() * Vector2(48,48)
	var look = Vector2(150,250)
	finger(0,pad,true)
	finger(1,look,true)
	drag(0,pad,Vector2(0,-28))
	drag(1,look,Vector2(56,-10))
	await frames()
	check(s.hud.stick.length()>.5 and camera.position!=old.origin,"First thumb moves")
	check(camera.basis!=old.basis,"Independent second thumb turns")
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	finger(0,pad,false)
	finger(1,look,false)
	await frames()
	check(s.hud.stick==Vector2.ZERO and not s.looking and not s.pending,"Focus reset releases both touches")

	await click("pick_")
	await click("adjust_-1")
	var d = s.store.data
	var id = d.carried
	check(id!="" and d.items[id].price==1900,"Second-rack label")
	s.act("visit","rack1")
	for i in 210:
		if not s.pending: break
		await process_frame
	await frames(4)
	check(not s.pending,"Walk to the second rack")
	await rotate("","aisle")
	var before = camera.transform
	# Third space of the upper row on the second rack. Keep rack one empty.
	var point = camera.unproject_position(s.Interior.slot_position(10))
	finger(2,point,true)
	finger(2,point,false,true)
	await frames()
	check(d.carried==id,"Canceled tap keeps case")
	finger(2,point,true)
	finger(2,point,false)
	await frames()
	check(d.items[id].slot==10 and d.items[id].price==1900 and not d.carried,"Tap exact slot after fold")
	check(camera.transform==before and not s.pending and s.store.free_slot()==0,"No forced walk or earlier fill")
	await view("second-rack")
	finger(3,point,true)
	finger(3,point,false)
	await frames()
	check(d.carried==id,"Retrieve the same upper-row case")
	point = camera.unproject_position(s.Interior.slot_position(14))
	finger(4,point,true)
	finger(4,point,false)
	await frames()
	check(d.items[id].slot==14 and d.items[id].price==1900,"Place on lower row")
	await click("pick_")
	var held_id = d.carried
	check(held_id!="" and held_id!=id and not s.store.stock(14) and d.carried==held_id
		and d.items[id].slot==14 and s.shop.stock.get_node("Ticket"+id).text=="$19",
		"An occupied slot leaves the next copy in hand and the original ticket intact")


func rotate(page, label):
	var d = s.store.data
	var state = d.duplicate(true)
	var view_position = s.shop.camera.transform
	var y = s.hud.scroll.scroll_vertical if page else 0
	for target in [Vector2i(390,844),Vector2i(1024,700),Vector2i(390,844)]:
		root.size = target
		await frames(5)
		check(page==s.hud.page,"Remain on page "+label)
		if page:
			check(y==s.hud.scroll.scroll_vertical,"Preserve scroll "+label)
			check(s.hud.list.size.x<=s.hud.scroll.size.x,"Page width "+label)
			check(d==state,"Pause while reading "+label)
			check(view_position==s.shop.camera.transform,"Keep view "+label)
		check(d.cash==state.cash and d.sold==state.sold and d.items==state.items,"Preserve stock and money "+label)
		await view("hudcheck-"+label+str(target.x))


func compact_delivery():
	# A second morning has both the physical tag and a cost caption.
	root.size = Vector2i(382,644)
	s = Shop.instantiate()
	s.save_path = "user://compact-%d.json"%Time.get_ticks_usec()
	s.touch = true
	root.add_child(s)
	await frames(5)
	var st = s.store
	check(st.receive() and st.open() and st.close() and st.finalize() and st.advance(),"Next delivery morning")
	check(st.pick("2") and st.price(2600),"Tidebound at guide")
	s.refresh()
	await frames(6)
	var adjust = button(s.hud,"adjust_1")
	var card = adjust.get_parent().get_parent().get_parent()
	check(card.position.y > s.hud.size.y*.80,"Price controls clear the lower edge of the physical tag")
	check(s.hud.get_global_rect().encloses(card.get_global_rect()),"All price actions visible")
	await view("compact-price")
	s.queue_free()
	await frames()


func run():
	Engine.time_scale = 2
	await compact_delivery()
	root.size = Vector2i(1280,720)
	s = Shop.instantiate()
	s.save_path = "user://test-shop-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	await frames(5)
	await view("floor")
	await click("page_Desk")
	await click("page_Settings")
	for key in ["large","mute","contrast","left","slow"]:
		await click("setting_"+key)
		check(s.store.data.settings[key],"Setting "+key)
	await click("back_")
	await click("back_")
	s.touch=true
	root.size=Vector2i(390,844)
	await frames(5)
	check(s.hud.pad.position.x>200,"Left handed mirrored joystick")
	await click("receive_")
	check(s.hud.count_at("backroom")==6,"Receive six starter copies")
	await click("pick_")
	check(s.store.data.carried=="1","Pick first case")
	await click("adjust_-1")
	check(s.store.data.items["1"].price==1900,"Lower the label price")
	s.touch = true
	root.size = Vector2i(390,844)
	await frames(5)
	await view("phone")
	await rotate("","hold")
	await click("page_Desk")
	await click("page_Supplier")
	s.hud.scroll.scroll_vertical=510
	await frames(3)
	await rotate("Supplier","supplier")
	await click("back_")
	await click("back_")
	check(s.store.data.carried=="1" and s.store.data.items["1"].price==1900,"Keep case on fold")
	await click("adjust_1")
	root.size = Vector2i(850,760)
	await frames(5)
	await view("wide")
	check(s.store.data.items["1"].price==2000,"Change label on phone")
	await click("stock_")
	check(s.shop.slots.size()==1,"Stock first case")
	for i in 2:
		await click("pick_")
		await click("stock_")
	check(s.shop.slots.size()==3,"Three cases on the shelf")
	await view("shelf")
	s.touch = false
	root.size = Vector2i(1280,720)
	await frames(5)
	await click("open_")
	var d = s.store.data
	check(d.phase=="open","Open admission")
	for i in 420:
		if not d.queue.is_empty() and d.customers[d.queue[0]].settled: break
		await process_frame
	await frames(7)
	await view("checkout")
	var register = s.shop.register
	check(not register.laser.visible and not register.slip.visible and register.reader.text=="READY",
		"Idle equipment has no printed sale or active scan")
	await click("scan_day1-00")
	check(d.cash==7500 and s.scan_case!=null,"Scan does not charge")
	check(register.laser.visible and not register.slip.visible and register.reader.text=="SCANNED",
		"Muted scan lights the reader without issuing paper")
	await view("scan")
	await rotate("","scan")
	await click("page_Customer")
	await rotate("Customer","customer")
	await click("back_")
	await click("back_")
	await click("sale_day1-00")
	check(d.cash==9500 and d.sold==1 and s.shop.slots.size()==2,"Charge one case once")
	check(not register.laser.visible and register.slip.visible and register.reader.text=="PAID"
		and register.slip.scale.y==1.0 and not register.feed and d.receipts.size()==1,
		"Reduced motion and mute still show one paid receipt immediately")
	for i in 150:
		if d.seller.status=="ready": break
		await process_frame
	await click("trade_")
	await view("trade")
	await click("offer_672")
	check(d.seller.status=="counter","Seller counters a low bid")
	await rotate("Trade-in","counter")
	await click("back_")
	await frames()
	check(d.seller.status=="counter" and d.cash==9500,"Park counteroffer")
	await click("trade_")
	await click("offer_800")
	await rotate("Trade-in","quote")
	await click("purchase_")
	check(d.cash==8700 and d.seller.status=="completed","Confirmed trade payment once")
	for n in [1,2]:
		for i in 420:
			if d.queue and d.customers[d.queue[0]].settled: break
			await process_frame
		await click("scan_day1-0%d"%n)
		check(register.laser.visible and not register.slip.visible and d.receipts.size()==n,
			"A new scan clears the last slip without paying again")
		await click("sale_day1-0%d"%n)
	for i in 100:
		if d.customers.values().all(func(c): return c.state=="gone"): break
		await process_frame
	await frames()
	await click("close_")
	await click("finalize_")
	check(d.phase=="report" and d.rep==4 and d.cash==12700,"First day report and reputation")
	await view("report")
	await rotate("Report","report")
	root.size=Vector2i(1280,720)
	await frames(5)
	await click("advance_")
	await click("page_Upgrades")
	await click("preview_rack")
	check(d.cash==12700 and s.store.capacity()==8,"Preview is free")
	await click("upgrade_rack")
	check(d.day==2 and d.cash==7200 and s.store.capacity()==16,"Day two expansion")
	var saved = s.Store.new()
	check(saved.load_from(s.save_path) and saved.data.items==d.items and saved.data.cash==d.cash,"Resume inventory and cash")
	await test_aisle()
	print("SHOP_CHECKS ",checks," FAILURES ",failures)
	quit(int(failures>0))
