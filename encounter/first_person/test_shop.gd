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


func click(cmd: String):
	var b = button(s.hud,cmd)
	check(b!=null and not b.disabled,"Button available: "+cmd)
	if not b: return
	var center = b.get_global_transform_with_canvas()* (b.size/2)
	check(root.get_visible_rect().has_point(center),"Button on screen: "+cmd)
	for down in [true,false]:
		var mouse = InputEventMouseButton.new()
		mouse.position = center
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse,true)
	await frames()
	for i in 120:
		if s.pending.is_empty(): break
		await process_frame
	await frames(2)


func run():
	Engine.time_scale = 2
	root.size = Vector2i(1280,720)
	s = Shop.instantiate()
	s.save_path = "user://test-shop-%d.json"%Time.get_ticks_usec()
	root.add_child(s)
	await frames(5)
	await view("floor")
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
	for i in 200:
		if not d.queue.is_empty() and d.customers[d.queue[0]].settled: break
		await process_frame
	await frames(7)
	await view("checkout")
	await click("scan_day1-00")
	check(d.cash==7500 and s.scan_case!=null,"Scan does not charge")
	await view("scan")
	await click("sale_day1-00")
	check(d.cash==9500 and d.sold==1 and s.shop.slots.size()==2,"Charge one case once")
	for i in 150:
		if d.seller.status=="ready": break
		await process_frame
	await click("trade_")
	await view("trade")
	await click("offer_672")
	check(d.seller.status=="counter","Seller counters a low bid")
	await click("offer_800")
	await click("purchase_")
	check(d.cash==8700 and d.seller.status=="completed","Confirmed trade payment once")
	for n in [1,2]:
		for i in 200:
			if d.queue and d.customers[d.queue[0]].settled: break
			await process_frame
		await click("scan_day1-0%d"%n)
		await click("sale_day1-0%d"%n)
	for i in 100:
		if d.customers.values().all(func(c): return c.state=="gone"): break
		await process_frame
	await frames()
	await click("close_")
	await click("finalize_")
	check(d.phase=="report" and d.rep==7 and d.cash==12700,"First day report and reputation")
	await view("report")
	await click("advance_")
	await click("page_Upgrades")
	await click("upgrade_rack")
	check(d.day==2 and d.cash==7200 and s.store.capacity()==16,"Day two expansion")
	var saved = s.Store.new()
	check(saved.load_from(s.save_path) and saved.data.items==d.items and saved.data.cash==d.cash,"Resume inventory and cash")
	print("SHOP_CHECKS ",checks," FAILURES ",failures)
	quit(int(failures>0))
