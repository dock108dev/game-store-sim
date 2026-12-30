extends "res://first_person/test_adaptive.gd"
## Real viewport input with disposable saves. Run with --fixed-fps 30.

func pointer(p: Vector2, down: bool):
	var e = InputEventMouseButton.new()
	e.position = p
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	root.push_input(e,true)


func center(cmd: String) -> Vector2:
	var b = button(s.hud,cmd)
	check(b!=null,cmd+" present")
	return b.get_global_transform_with_canvas()*(b.size/2) if b else Vector2.ZERO


func walk_in():
	if not await input_ready("resume register walk"): return
	if s.shop.path.is_empty() and s.store.data.queue:
		s.act("visit","register")
	for i in 120:
		if s.shop.path.is_empty(): break
		await process_frame
	await frames()


func press_key(code: Key):
	for down in [true,false]:
		var key = InputEventKey.new()
		key.pressed = down
		key.keycode = code
		root.push_input(key,true)
		await frames(2)


func check_desk():
	await click("page_Desk")
	for index in 24:
		await press_key(KEY_TAB)
		var focused = root.gui_get_focus_owner()
		check(focused and s.hud.overlay.is_ancestor_of(focused),"Tab stays in Desk")
		if index==2 and focused and not s.hud.overlay.is_ancestor_of(focused):
			await press_key(KEY_ENTER)
	check(s.store.data.cash==7500 and s.store.data.receipts.is_empty() and s.scan_ready(),"Desk cannot settle Alex")
	await press_key(KEY_ESCAPE)
	await press_key(KEY_ESCAPE)
	await press_key(KEY_TAB)
	var first = root.gui_get_focus_owner()
	check(first and s.hud.overlay.is_ancestor_of(first),"Desk opened by keyboard has reachable controls")
	await press_key(KEY_ESCAPE)


func run():
	Engine.time_scale = 2
	for size in [Vector2i(390,844), Vector2i(1024,700)]:
		root.size = size
		s = Shop.instantiate()
		s.save_path = "user://intent-%d.json"%Time.get_ticks_usec()
		root.add_child(s)
		var st = s.store
		st.data.settings.mute = true
		st.data.seed = 7
		check(st.receive() and st.pick("1") and st.price(2000) and st.stock(0) and st.open(),"Starter fixture")
		s.visitors.step(11)
		s.save_progress()
		await restart()
		await walk_in()
		var scan := center("scan_day1-00")
		await click("scan_day1-00")
		pointer(scan,true)
		pointer(scan,false)
		await frames()
		check(s.scan_ready() and s.store.data.cash==7500,"Second tap cannot charge")
		await restart()
		await walk_in()
		await check_desk()
		s.touch = true
		s.refresh_hud()
		await frames()
		var d = s.store.data
		var cam = s.shop.camera
		var face = cam.unproject_position(s.crowd.TILL_LINE+Vector3.UP*1.53)
		check(root.get_visible_rect().has_point(face),"Face is visible before the negative tap")
		print(size," face ",face," charge ",center("sale_day1-00"))
		for p in [face, cam.unproject_position(s.scan_case.get_child(-1).global_position), Vector2(100,124)]:
			finger(1,p,true)
			finger(1,p,false)
			pointer(p,true)
			pointer(p,false)
		await frames()
		await view("unpaid-"+str(size.x))
		var charge := center("sale_day1-00")
		pointer(charge,true)
		var motion = InputEventMouseMotion.new()
		motion.position = charge + Vector2(45,0)
		root.push_input(motion,true)
		pointer(charge,false)
		pointer(charge,true)
		root.size = Vector2i(850,760)
		await frames()
		pointer(charge,false)
		root.size = size
		await frames()
		check(d.cash==7500 and s.scan_ready(),"Face, case, drag and fold cannot charge")
		if not await input_ready("charge key"): return
		var e = InputEventKey.new()
		e.keycode = KEY_E
		e.pressed = true
		e.echo = true
		root.push_input(e,true)
		check(d.cash==7500,"Held key cannot pay")
		if size.x==390:
			e.echo = false
			root.push_input(e,true)
			e.pressed = false
			root.push_input(e,true)
		else:
			await click("sale_day1-00")
		await frames()
		check(d.cash==9500 and d.items.size()==5 and d.receipts.size()==1,"Charge once")
		await click("trade_")
		await click("offer_672")
		var accept := center("offer_800")
		await click("offer_800")
		print(size," Accept ",accept," Pay ",center("purchase_")," Pass ",center("refuse_"))
		pointer(accept,true)
		pointer(accept,false)
		finger(1,accept,true)
		finger(1,accept,false)
		await frames()
		check(d.seller.status=="accepted" and d.cash==9500,"Second tap preserves quote")
		await view("agreed-"+str(size.x))
		await rotate("Trade-in","accepted")
		await click("back_")
		s._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		s._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		await restart()
		await walk_in()
		d = s.store.data
		check(d.seller.name=="Sam" and d.seller.accepted==800,"Park and reload")
		await click("trade_")
		if size.x==390:
			await click("purchase_")
			check(d.cash==8700 and d.items["7"].available_day==2,"One next-day copy")
		else:
			await click("refuse_")
			check(d.cash==9500 and d.seller.status=="refused","Deliberate refusal")
			await casey()
		s.queue_free()
		await frames()
	for display in [Vector2i(320,568),Vector2i(568,320),Vector2i(844,390),Vector2i(382,644),Vector2i(390,844),Vector2i(960,600),Vector2i(1024,700)]:
		await direct_offer(display,display.x==382)
	await check_decline()
	await check_returns()
	print("INTENT ",checks," failures ",failures)
	quit(int(failures>0))


func casey():
	var st = s.store
	var d = st.data
	check(st.close(),"Close Wednesday")
	s.visitors.step(10)
	check(st.finalize() and st.advance(),"Thursday")
	check(st.order("gx",1) and st.order("pad",1) and st.receive(),"Friday allocation")
	check(st.open() and st.close() and st.finalize() and st.advance() and st.receive(),"Friday")
	for unit in [["7",11000,0],["8",1800,2],["2",2600,3]]:
		check(st.pick(unit[0]) and st.price(unit[1]) and st.stock(unit[2]),"Set up Friday shelf")
	check(st.open(),"Open for Casey")
	s.visitors.step(17.5)
	s.refresh()
	s.save_progress()
	await restart()
	await walk_in()
	d = s.store.data
	var id = d.queue.front()
	await click("scan_"+id)
	check(not s.scan_ready() and d.cash==1900,"One of two")
	await click("scan_"+id)
	var face = s.shop.camera.unproject_position(s.crowd.TILL_LINE+Vector3.UP*1.53)
	pointer(face,true)
	pointer(face,false)
	check(s.scan_ready() and d.cash==1900,"Two of two, still unpaid")
	await view("casey-unpaid")
	await click("sale_"+id)
	check(d.cash==14700 and d.receipts.size()==1 and d.receipts[0].lines.size()==2,"Two lines once")
	for i in 80:
		if d.queue and d.customers[d.queue.front()].settled: break
		await process_frame
	id = d.queue.front()
	await click("scan_"+id)
	await click("sale_"+id)
	check(d.receipts.size()==2,"Serve next customer")


func direct_offer(size: Vector2i, credit: bool):
	root.size = size
	s = Shop.instantiate()
	s.save_path = "user://direct-offer-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	var st = s.store
	var d = st.data
	d.seed = 7
	d.settings.large = size.x in [320,568,844]
	d.settings.contrast = d.settings.large
	check(st.receive() and st.pick("1") and st.price(2000) and st.stock(0) and st.open(),"Direct offer fixture")
	s.visitors.step(11)
	check(st.scan("day1-00") and st.sale("day1-00"),"One paid sale before Sam")
	s.refresh()
	await frames()
	await click("trade_")
	var panel = s.hud.scroll.get_parent().get_parent()
	var bounds = panel.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,panel.size)
	var eye = root.get_camera_3d()
	for height in [1.42,1.53,1.68]:
		var face = eye.unproject_position(s.crowd.INTAKE+Vector3.UP*height)
		check(root.get_visible_rect().has_point(face) and not bounds.has_point(face),"Sam clear of trade at "+str(size))
	if size.x==960:
		await click("pin_Blair")
		await click("offer_672")
		check(d.seller.status=="counter" and d.hold.get("name")=="Blair","Promise before the counter")
		panel = s.hud.scroll.get_parent().get_parent()
		var area = panel.size.x*panel.size.y/s.hud.size.x/s.hud.size.y
		print("Counter coverage ",100*area,"%")
		check(area<=.25 and s.hud.list.size.y<=s.hud.scroll.size.y,"Compact counter fits without scrolling")
		var quote = d.duplicate(true)
		await click("inspect_")
		check(s.hud.show_details and d==quote,"Inspect without changing the quote")
		await click("inspect_")
		check(not s.hud.show_details and d==quote,"Collapse inspection without settling")
	var offer = button(s.hud,"offer_800")
	if not offer:
		check(false,"Visible offer")
		return
	s.hud.scroll.ensure_control_visible(offer)
	await frames(5)
	var pt = center("offer_800")
	# An old offer may have been anywhere inside this scrolling panel.
	var prior = s.hud.scroll.get_global_rect()
	for b in s.hud.overlay.find_children("*","Button",true,false):
		var target = b.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,b.size)
		check(minf(target.size.x,target.size.y)>=43.99,"Trade target "+b.name+" at "+str(size))
	check(prior.has_point(pt),"Offer visible in panel")
	await view("direct-offer-"+str(size.x))
	await click("offer_800")
	check(d.seller.status=="accepted","Direct $8 quote")
	s.hud.toast("Keep the shop open. Retry the save at the desk.",true)
	await frames()
	for control in ["purchase_","credit_","refuse_"]:
		var b = button(s.hud,control)
		check(b and not b.disabled and not b.get_global_rect().intersects(prior),"No overlap with previous offers "+control)
		check(b and not b.get_global_rect().intersects(s.hud.alert.get_global_rect()),"Error clear of "+control)
	# Expire the rapid-tap guard to reproduce a 4.81-second delayed repeat.
	s.hud.repeat_until = 0
	for pos in [pt, pt+Vector2(0,20), Vector2(size)*Vector2(.42,.78)]:
		if not prior.has_point(pos): continue
		pointer(pos,true)
		pointer(pos,false)
		await frames()
	check(d.seller.status=="accepted" and d.cash==9500 and d.items.size()==5 and not d.service.balances,"No delayed commitment")
	await view("direct-agreed-"+str(size.x))
	await click("credit_" if credit else "purchase_")
	check(d.items.size()==6 and d.seller.unit=="7" and d.cash==(9500 if credit else 8700),"Intentional tender only")
	check(d.service.balances.get("Sam",0)==(960 if credit else 0),"One liability")
	s.queue_free()
	await frames()


func check_decline():
	root.size = Vector2i(720,450)
	s = Shop.instantiate()
	s.save_path = "user://decline-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	await frames()
	s.set_process(false)
	var st = s.store
	var d = st.data
	d.settings.mute = true
	d.seed = 174288
	check(st.receive() and st.pick("1") and st.price(2500) and st.stock() and st.open(),"Overpriced Curb")
	s.refresh()
	var alex = d.customers["day1-00"]
	for i in 120:
		s._process(.1)
		if alex.state=="leaving": break
	check(alex.decision=="decline" and d.items["1"].location=="shelf" and d.cash==7500,"Alex leaves the $25 copy")
	var notices = s.hud.main.find_children("*","Label",true,false).filter(func(l):
		return l.is_visible_in_tree() and "Alex" in l.text and "Over budget" in l.text)
	check(notices.size()==1 and (not is_instance_valid(s.hud.alert) or not s.hud.alert.visible),"One reason below the scene")
	# A status change can precede the end of the original banner timer.
	for i in 100:
		s._process(.1)
		if alex.state=="gone": break
	check(alex.state=="gone" and (not is_instance_valid(s.hud.alert) or not s.hud.alert.visible),"No stale banner on departure")
	s.hud.toast("Retry the save",true)
	s.refresh_hud()
	check(s.hud.alert.visible,"A new failure remains visible")
	s.queue_free()
	await frames()


func check_returns():
	root.size = Vector2i(390,844)
	s = Shop.instantiate()
	s.save_path = "user://returns-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	await frames(5)
	var st = s.store
	var d = st.data
	check(st.receive() and st.pick("1") and st.price(2000) and st.stock() and st.open(),"Return fixture")
	s.visitors.step(11)
	check(st.scan("day1-00") and st.sale("day1-00") and st.close(),"Alex paid before return")
	s.visitors.step(10)
	check(st.finalize() and st.advance(),"Next morning")
	s.refresh()
	var line = "1|"+d.service.sales["1"].receipt
	var spare = st.Service.replacement(d,"1")
	var before = d.duplicate(true)
	await click("page_Desk")
	await click("page_Service desk")
	await click("review_return_"+line+"|"+spare)
	check(s.hud.page=="Exchange" and before==d,"Preview the specific replacement")
	await click("back_")
	await click("review_return_"+line)
	await click("back_")
	s.act("refund",line)
	check(before==d,"Back cancels both and prevents a stale refund")
	await click("review_return_"+line)
	check(s.hud.page=="Refund" and before==d,"Review tender without spending")
	await click("refund_"+line)
	s.act("refund",line)
	check(d.cash==7500 and not d.service.sales.has("1") and d.items["1"].location=="quarantine","Refund once")
