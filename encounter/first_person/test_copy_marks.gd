extends "res://first_person/test_week_input.gd"
## Three branches of the same synthetic shop. Use --fixed-fps 30 and optional -- --shots.
const P = preload("res://first_person/provenance.gd")
const MARKS = {"1":["1ST PRINT","OPEN"], "4":["REISSUE","SEALED"], "7":["#03/12","OPEN / WORN"]}
const COMPACT = Vector2i(390,844)
const WIDE = Vector2i(960,600)


func run():
	Engine.time_scale = 4
	if captures: RenderingServer.render_loop_enabled = false
	out = ProjectSettings.globalize_path("user://copies-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	await need(DirAccess.make_dir_absolute(out)==OK,"isolated review")
	print("OUTPUT ",out)
	check_seller_marks()
	check_guided_grip()
	await check_grip()
	for id in MARKS:
		await trace(id)
	print("Copy marks ",checks," checks, ",pressed," clicks, failures ",failures)
	quit(int(failures>0))


# A rotated rack catches screen-space offsets that only work facing north.
# Check the actual ray to each pocket against the carried package.
func check_guided_grip():
	root.size = WIDE
	var room := preload("res://first_person/floor.gd").new()
	root.add_child(room)
	room.rebuild([],{"0":[0,0,1]})
	var frame := room.Plan.transform(0,room.plan)
	for product in ["curb","gx"]:
		room.sync({"items":{"1":{"product":product,"location":"backroom","price":2000}},"carried":"1"})
		var half := Vector3(.145 if product=="gx" else .0725,.099,room.held.get_meta("half_depth"))
		var package := AABB(-half,half*2)
		for left in [false,true]:
			room.handling(left,true)
			room.travel("rack0")
			for i in 60:
				room.walk(Vector2.ZERO,1.0/30)
			check(room.path.is_empty(),"Guided approach completes")
			var eye := room.held.to_local(room.camera.global_position)
			for slot in 8:
				var point := frame*room.Interior.slot_position(slot)
				check(package.intersects_segment(eye,room.held.to_local(point))==null,
					"%s blocks slot %d, left=%s"%[product,slot,left])
	room.free()


func check_grip():
	s = Shop.instantiate()
	s.save_path = out.path_join("grip.json")
	root.add_child(s)
	await frames()
	await tap("receive_")
	await tap("pick_")
	var floor_node = s.shop
	for left in [false, true]:
		floor_node.handling(left,false)
		floor_node.flip()
		# Editing before the tween completes replaces the mesh. The new
		# grip must still turn over and the same copy must stay in hand.
		s.act("adjust","-1")
		await frames()
		check(floor_node.flipped and floor_node.held.basis.z.z<0,"Sticker preserves reverse")
		check(floor_node.held.get_node("Grip").scale.x==(-1 if left else 1),"Mirror only the grip")
		floor_node.flip()
		floor_node.handling(left,true)
		check(not floor_node.flipped and floor_node.held.basis.z.z>0,"Reduced motion ends flip")
		check(s.store.data.carried=="1" and s.store.data.items["1"].price==1900,"Same $19 copy")
		s.act("adjust","1")
		await frames()


func check_seller_marks():
	var crowd = preload("res://first_person/crowd.gd").new()
	root.add_child(crowd)
	var offer = {"id":"trade","kind":"used","product":"curb","price":0,
		"condition":"good","variant":P.variant(1,true,true)}
	var seller = {"id":"seller","appearance":2,"route":"seller","line":-1,
		"t":1.0,"unit":offer,"carrying":true}
	crowd.people([seller],0)
	check(crowd.presented("seller","trade").get_node("Binding").text=="SEALED","sealed offer")
	offer.variant.seal = false
	crowd.people([seller],0)
	check(crowd.presented("seller","trade").get_node("Binding").text=="OPEN","same condition after opening")
	offer.variant = P.ATTRIBUTES.duplicate()
	offer.variant.inaugural = 1
	crowd.people([seller],0)
	var cup = crowd.presented("seller","trade")
	check(cup.get_node("Jacket").text=="CUP 1/1" and not cup.has_node("Binding"),"unverified tournament copy")
	crowd.free()


func fixture(id: String):
	if s:
		s.queue_free()
		await frames()
	root.size = COMPACT
	s = Shop.instantiate()
	s.touch = true
	s.save_path = out.path_join(id+".json")
	var d: Dictionary = s.store.data
	d.seed = 7
	d.settings.mute = true
	d.items["1"].variant = P.variant(1,true,false)
	d.items["1"].kind = "used"
	d.items["1"].condition = "good"
	d.items["4"].variant = P.variant(2,true,true)
	s.store._add_copy("curb",600,"worn")
	d.items["7"].available_day = 1
	d.items["7"].variant = P.variant(1,false,false)
	await need(P.numbered(d,"7",3) and s.store.receive(),"numbered jacket")
	for key in MARKS:
		# Rotate only the discounted copy to exercise each exact buyer handoff.
		await need(s.store.pick(key) and s.store.price(1200 if key==id else 2000)
			and s.store.stock(),"place "+key)
	await need(s.store.save_to(s.save_path),"three live copies")
	root.add_child(s)
	await frames(8)


func marked(model: Node3D, id: String) -> bool:
	return model != null and model.get_meta("unit_id","") == id and model.has_node("Jacket") \
		and model.has_node("Binding") and model.get_node("Jacket").text == MARKS[id][0] \
		and model.get_node("Binding").text == MARKS[id][1]


func shelf(id: String) -> Node3D:
	for model in s.shop.stock.get_children():
		if model.get_meta("unit_id","") == id:
			return model
	return null


func compare(label: String):
	for dim in [COMPACT,WIDE]:
		root.size = dim
		await frames(5)
		if s.hud.page:
			await need(s.hud.list.size.x<=s.hud.scroll.size.x,"fit "+label)
		if captures:
			RenderingServer.render_loop_enabled = true
			await shot(label+"-"+str(dim.x))
			RenderingServer.render_loop_enabled = false
	root.size = COMPACT
	await frames(5)


func trace(id: String):
	await fixture(id)
	var d: Dictionary = s.store.data
	var variant = d.items[id].variant.duplicate()
	for key in MARKS:
		await need(marked(shelf(key),key),"shelf after reopening "+key)
	var original := shelf(id)
	s.shop.sync(d)
	await need(shelf(id)==original, "Keep unchanged shelf models")
	var preview := d.duplicate(true)
	preview.items[id].price = 1234
	s.shop.sync(preview)
	var replacement := shelf(id)
	await need(replacement!=original and replacement.get_children().any(
		func(n): return n is Label3D and n.text=="$12.34"), "Changed sticker replaces cached model")
	preview.items[id].variant.printing = 5
	s.shop.sync(preview)
	await need(shelf(id)!=replacement, "Nested jacket changes invalidate cached model")
	s.shop.sync(d)
	await need(marked(shelf(id),id), "Restore original copy after preview")
	await tap("page_Desk")
	await tap("page_Stock")
	await tap("pick_"+id)
	await need(marked(s.shop.held,id) and not shelf(id),"from shelf to hand "+id)
	await compare("held-"+id)
	await tap("page_Case")
	await compare("jacket-"+id)
	if variant.seal:
		await need(not button(s.hud,"case_side_inside"),"intact factory seal")
	else:
		await tap("case_side_inside")
		await compare("inside-"+id)
	await tap("back_")
	await tap("stock_")
	await need(marked(shelf(id),id) and not s.shop.held,"restore the same jacket")
	if id=="1":
		await compare("shelf")
	await tap("open_")
	for tick in 300:
		await process_frame
		if d.queue and d.customers[d.queue.front()].settled: break
	await need(d.queue.size()==1 and d.customers[d.queue.front()].basket==[id],"Alex selected "+id)
	var buyer: String = d.queue.front()
	await need(marked(s.crowd.presented(buyer,id),id) and not shelf(id),"shopper owns presentation")
	await tap("table_")
	await compare("presented-"+id)
	await tap("scan_"+buyer)
	await need(marked(s.scan_case.get_child(0),id) and not s.crowd.presented(buyer,id),"single scanned jacket")
	await restart()
	d = s.store.data
	await need(d.cash==7500 and s.scan_ready() and marked(s.scan_case.get_child(0),id),"unpaid on glass")
	await tap("table_")
	await compare("scan-"+id)
	await tap("sale_"+buyer)
	await restart()
	d = s.store.data
	await need(d.cash==8700 and d.receipts.size()==1 and d.receipts[0].lines[0].id==id
		and d.receipts[0].lines[0].variant==variant and not d.items.has(id),"paid once with marks")
	s.hud.show_page("Receipt math")
	var title = s.store.catalog[d.receipts[0].lines[0].product].name
	var expected = title+" · #03/12" if id=="7" else title
	var labels = s.hud.list.find_children("*","Label",true,false)
	await need(labels.any(func(l): return l.text==expected),"Receipt shows only a real copy number")
