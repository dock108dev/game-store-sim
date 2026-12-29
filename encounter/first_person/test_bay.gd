extends SceneTree
## Fixture dimensions, visitor lanes, reach and stock identity use the real floor.
const Floor = preload("res://first_person/floor.gd")
const Interior = preload("res://first_person/interior.gd")
const Crowd = preload("res://first_person/crowd.gd")
const Art = preload("res://first_person/fixtures.gd")
var errors := 0


func _initialize():
	call_deferred("_run")


func check(valid: bool, label: String):
	if not valid:
		push_error(label)
		errors += 1


func _run():
	var floor_node := Floor.new()
	root.add_child(floor_node)
	var crowd := Crowd.new()
	root.add_child(crowd)
	check(Art.footprint("gx")==2 and Art.footprint("pad")==1,"Carton footprints")
	for count in [1,2,4]:
		var purchases := [] if count==1 else (["rack"] if count==2 else ["rack","expand","demo"])
		floor_node.rebuild(purchases)
		var data := {"items":{}, "carried":""}
		floor_node.sync(data)
		check(floor_node.slots.is_empty(),"Empty shelf has no copies")
		for i in count*8:
			var slot := Interior.slot_bounds(i)
			check(Interior.rack_bounds(i/8).encloses(slot),"Slot %d fits bay"%i)
			for j in i:
				check(not slot.intersects(Interior.slot_bounds(j)),"Overlapping slots %d %d"%[i,j])
			if i%4<3:
				var wide := Interior.slot_bounds(i,2)
				check(wide.has_point(slot.get_center()) and wide.has_point(Interior.slot_position(i+1)),
						"Double-width box centred over adjacent pair")
			data.items[str(i)] = {"kind":"new", "product":"curb", "price":1900, "location":"shelf", "slot":i}
			if i==2:
				floor_node.sync(data)
				check(floor_node.slots.size()==3,"Partial stock")
		floor_node.sync(data)
		check(floor_node.slots.size()==count*8,"No missing or decorative copies")
		for i in count:
			var key := "rack"+str(i)
			var target: Vector3 = floor_node.targets[key][0]
			var body := Interior.rack_bounds(i)
			check(not floor_node.clear(Vector2(body.position.x,body.position.z)),"Cannot walk into fixture")
			floor_node.travel(key)
			check(not floor_node.path.is_empty() and floor_node.path[-1]==target,"Reach "+key)
			for col in 8:
				var slot: int = i*8+col
				var pos: Vector3 = floor_node.slots[str(slot)]
				check(pos==Interior.slot_position(slot),"Placement "+str(slot))
				check(Interior.slot_bounds(slot).intersects_ray(target,(pos-target).normalized())!=null,"Ray "+str(slot))
				floor_node.highlight(slot)
				check(is_equal_approx(floor_node.highlight_mesh.position.x,pos.x),"Cue "+str(slot))
			for route in ["in","to_counter","out"]:
				for frame in 51:
					var pos := crowd._position({"route":route,"fixture":i,"t":frame/50.0,"carrying":false})
					for j in count:
						var other := Interior.rack_bounds(j).grow(.27)
						check(not other.has_point(pos),"Visitor clips bay %d on %s for rack %d"%[j,route,i])
		floor_node.highlight(-1)
		check(not floor_node.highlight_mesh.visible,"Deselect")
		await process_frame
	var box := {"kind":"new","product":"gx","price":11000,"location":"demo","slot":-1}
	var demo_game := {"kind":"new","product":"curb","price":2000,"location":"demo","slot":-1}
	floor_node.sync({"items":{"gx":box,"disc":demo_game},"carried":"","demo":["gx","disc"]})
	check(floor_node.slots.is_empty() and floor_node.tray.is_empty(),"Gear off shelves during trial")
	for i in 4:
		for frame in 101:
			var pos := crowd._position({"route":"browse","fixture":i,"t":frame/100.0,"demo":true})
			if frame==10:
				check(pos==Crowd.BOOTH,"Visitor stops at active booth")
			if frame==100:
				check(pos.distance_to(Interior.browsing_point(i))<.01,"Visitor returns to shelf")
			for j in 4:
				check(not Interior.rack_bounds(j).grow(.27).has_point(pos),"Trial route avoids racks")
	var buyer := {"id":"casey","appearance":2,"product":"gx","route":"queue","line":0,"t":1.0,
		"unit":box,"extra":{"product":"pad","kind":"new","price":1800},"carrying":true}
	box.location = "customer"
	floor_node.sync({"items":{"gx":box},"carried":"","demo":[]})
	crowd.people([buyer],.2)
	var hand = crowd.actors.casey.hand
	check(hand.visible and hand.get_child_count()==2,"Buyer carries exactly two units")
	crowd.scanning_id = "casey"
	crowd.people([buyer],.2)
	check(not hand.visible,"No duplicates on scan")
	buyer.route = "out"
	buyer.from_till = true
	buyer.carrying = false
	buyer.t = 0.0
	check(crowd._position(buyer).distance_to(Crowd.TILL_LINE)<.01,"Counter refusal exits from till")
	# Shop identity and the label survive a case inspection and layout event.
	var copy := {"kind":"used","condition":"good","product":"curb","price":1600,"location":"backroom","slot":-1}
	floor_node.owner("Jo",Color.TEAL,"JO'S GAMES")
	floor_node.sync({"items":{"a":copy},"carried":"a"})
	check(floor_node.badge.text=="Jo" and floor_node.sign_board.text=="JO'S GAMES","Identity")
	var held := floor_node.held
	floor_node.flip()
	floor_node.frame_hand()
	check(floor_node.flipped and floor_node.held==held and held.has_node("Grip"),"Turn same copy")
	var labels := held.get_children().filter(func(n): return n is Label3D).map(func(n): return n.text)
	check("$16.00" in labels and "USED\nGOOD" in labels,"Condition and sticker")
	print("Bay geometry, walk routes and identity: %d error(s)"%errors)
	quit(1 if errors else 0)
