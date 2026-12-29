extends "res://first_person/test_adaptive.gd"
## Compare six single pickups with the same delivery in a tray at 30 Hz.

func fresh(left: bool):
	root.size = Vector2i(390,844)
	s = Shop.instantiate()
	s.save_path = "user://tray-%d.json"%Time.get_ticks_usec()
	s.touch = true
	root.add_child(s)
	s.store.data.settings.left = left
	s.store.data.settings.mute = true
	await frames()
	await click("receive_")


func place(slot: int):
	var p = s.shop.camera.unproject_position(s.Interior.slot_position(slot))
	finger(2,p,true)
	finger(2,p,false)
	await frames()


func run():
	Engine.time_scale = 1
	await frames(8)
	await fresh(false)
	await view("single-received")
	var start = Engine.get_process_frames()
	for i in 6:
		await click("pick_")
		await click("stock_")
		check(s.store.data.items[str(i+1)].slot==i,"Single pickup")
	print("Singles 12 taps, 6 trips, frames ",Engine.get_process_frames()-start)
	s.queue_free()
	await frames()
	for left in [false,true]:
		await fresh(left)
		start = Engine.get_process_frames()
		await click("stack_")
		var d = s.store.data
		check(d.carried=="1" and d.stack==["2","3","4","5","6"] and not s.shop.tray,"Six IDs leave table")
		if left:
			await click("adjust_-1")
			s.act("to_bay","")
			s.turn(Vector2(4,1))
			check(not s.pending and not s.shop.path and d.carried=="1","Look cancels guide")
		await click("to_bay_")
		var before = s.shop.camera.transform
		if left:
			var visitor = Node3D.new()
			s.crowd.add_child(visitor)
			visitor.position = before.origin.lerp(s.Interior.slot_position(2),.5)
			visitor.position.y = 0
			s.crowd.actors["blocked"] = visitor
			await place(2)
			check(d.carried=="1" and not s.shop.slots,"Shopper obscures slot")
			s.crowd.actors.erase("blocked")
			visitor.queue_free()
		await view("tray-loaded")
		for i in [2,1,6,5,3,0]:
			var id = d.carried
			if left and i==6:
				var p = s.shop.camera.unproject_position(s.Interior.slot_position(i))
				finger(2,p,true)
				root.size = Vector2i(1024,700)
				await frames()
				finger(2,p,false)
				s._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
				s._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
				root.size = Vector2i(390,844)
				await frames()
				check(d.carried==id,"Stale touch cannot place")
				await place(2)
				check(d.carried==id,"Occupied target retained")
				var cold = s.Store.new()
				check(cold.load_from(s.save_path) and cold.data.stack==d.stack and cold.data.carried==id and cold.data.items["1"].price==1900,"Resume with exact stack")
				var bad = d.duplicate(true)
				bad.stack[0] = id
				check(not cold._valid(bad),"Duplicate held ID rejected")
			await place(i)
			check(d.items[id].slot==i and s.shop.camera.transform==before,"Exact slot, no camera movement")
		if not left:
			print("Tray 8 taps, 1 trip, frames ",Engine.get_process_frames()-start)
		check(not d.carried and not d.stack and s.shop.slots.size()==6,"Six placed once")
		await view("tray-finished")
		s.queue_free()
		await frames()
	var st = preload("res://first_person/store.gd").new()
	st.data.day = 4
	check(st.order("gx",1) and st.receive(),"GX shipment")
	for i in 6:
		check(st.pick(str(i+1)) and st.price(1900) and st.stock(i),"Fill slots")
	check(st.open() and st.close() and st.finalize() and st.advance() and st.receive(),"Receive GX")
	check(st.pick("1") and st.pick("") and st.load_stack() and st.stock(0),"Load one game and a GX")
	check(st.data.carried=="7" and not st.stock(7) and st.stock(6),"GX needs two spaces")
	print("TRAY ",checks," failures ",failures)
	quit(int(failures>0))
