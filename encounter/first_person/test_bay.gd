extends SceneTree
## Fixture dimensions, visitor lanes, reach and stock identity use the real floor.
const Floor = preload("res://first_person/floor.gd")
const Interior = preload("res://first_person/interior.gd")
const Crowd = preload("res://first_person/crowd.gd")
const Art = preload("res://first_person/fixtures.gd")
const Store = preload("res://first_person/store.gd")
var errors := 0


func _initialize():
	call_deferred("_run")


func check(valid: bool, label: String):
	if not valid:
		push_error(label)
		errors += 1


func check_routes(floor_node: Floor):
	var nav := floor_node.nav
	for x in range(nav.region.position.x,nav.region.end.x):
		for y in range(nav.region.position.y,nav.region.end.y):
			var id := Vector2i(x,y)
			if nav.is_point_solid(id) == floor_node.clear(nav.get_point_position(id)):
				check(false,"Guided route disagrees with walking at " + str(id))
				return


func check_growth(floor_node: Floor):
	var shop := Store.new()
	var original: Dictionary = shop.data.items.duplicate(true)
	check(original.size()==6 and original.values().all(func(item): return item.location=="box"),
		"Six prepaid copies still packed")
	check(shop.data.upgrades.is_empty() and shop.capacity()==8,"One starter rack")
	floor_node.rebuild(shop.data.upgrades)
	floor_node.sync(shop.data)
	var starter := floor_node.bounds
	var corner := Vector2(3.84,starter.position.y+.35)
	check(floor_node.slots.is_empty() and floor_node.tray.is_empty() and floor_node.clear(corner),
		"Empty floor and no invisible planter")
	# Vary reputation independently so no sales can change the six opening units.
	check(not shop.upgrade("posters"),"Posters require reputation")
	shop.data.rep = 1
	var short := Store.new()
	short.data.rep = 1
	short.data.cash = 799
	short.data.opening_cash = short.data.cash
	var before := short.data.duplicate(true)
	check(not short.upgrade("posters") and short.data==before,"One cent short cannot buy a poster")
	check(shop.upgrade("posters") and shop.data.cash==6700,"Buy posters for $8")
	shop.data.rep = 2
	check(not shop.upgrade("plants"),"Plants require three reputation")
	shop.data.rep = 3
	check(shop.upgrade("plants") and shop.data.cash==5200,"Buy plants for $15")
	var path := "user://growth-%d.json"%Time.get_ticks_usec()
	check(shop.save_to(path),"Save decorations")
	shop = Store.new()
	if not shop.load_from(path) or shop.data.upgrades!=["posters","plants"]:
		check(false,"Reload decorations")
		return
	check(not shop.upgrade("posters") and not shop.upgrade("plants"),"No duplicate purchases")
	shop.data.rep = 6
	check(not shop.upgrade("rack"),"Cannot spend $55 with $52 remaining")
	check(shop.capacity()==8 and shop.data.items==original and shop.data.cash==5200 and shop.data.spent==2300,
		"Decor preserves stock and slots, failed purchases preserve the ledger")
	floor_node.rebuild(shop.data.upgrades)
	check(not floor_node.clear(corner) and floor_node.bounds==starter,"Only the planter takes floor space")
	check(not shop.upgrade("signs"),"Signage requires seven reputation")
	shop.data.rep = 7
	check(shop.upgrade("signs") and shop.data.cash==2400 and shop.data.items==original,
		"Signage costs $28 without adding merchandise")
	# Fund the rack and expansion separately, with a real starter copy on display.
	shop.data.rep = 40
	shop.data.cash = 26500
	shop.data.opening_cash = shop.data.cash + shop.data.spent
	check(shop.receive() and shop.pick("1") and shop.price(1900) and shop.stock(7),"Stock before growth")
	check(not shop.upgrade("expand") and shop.upgrade("rack") and shop.capacity()==16,"Rack before expansion")
	check(shop.upgrade("expand") and shop.capacity()==32 and shop.data.cash==0,"Buy 16 more slots")
	check(shop.save_to(path),"Save expansion")
	shop = Store.new()
	check(shop.load_from(path) and "signs" in shop.data.upgrades,"Reopen larger shop with signage")
	floor_node.rebuild(shop.data.upgrades)
	floor_node.sync(shop.data)
	check(floor_node.bounds.get_area()>starter.get_area() and floor_node.clear(corner),
		"Former rear corner accessible in expanded room")
	check(floor_node.slots=={"1":Interior.slot_position(7)} and shop.data.items["1"].price==1900,
		"Expansion preserves the exact display copy and price")
	var booth := Vector2(Interior.SECOND_BOOTH.x,Interior.SECOND_BOOTH.z)
	check(floor_node.clear(booth) and not floor_node.targets.has("booth"),"No phantom second booth")
	floor_node.rebuild(shop.data.upgrades + ["demo","booth"])
	check(not floor_node.clear(booth),"Second booth blocks walking through its cabinet")
	for target in ["rack2","rack3","register","box","demo","booth"]:
		if not floor_node.targets.has(target):
			check(false,"Decorated shop target "+target)
			continue
		floor_node.travel(target)
		check(not floor_node.path.is_empty() and floor_node.path[-1]==floor_node.targets[target][0],
			"Decorated shop route to "+target)
	var day_energy = floor_node.overheads[0].light_energy
	floor_node.show_league(0,true,true,12)
	var reserved = floor_node._reserved
	check(not floor_node.league and floor_node.guests.is_empty() and reserved._feeds.size()==2,
		"Booked race has two idle screens without guests")
	floor_node.show_league(0,true,true,12)
	check(floor_node._reserved == reserved, "Refreshing a booking keeps both screens")
	floor_node.show_league(12,true,true)
	check_routes(floor_node)
	check(floor_node.league == reserved and reserved._spectators.visible,"Immediate close seats all guests on existing screens")
	check(floor_node.overheads.all(func(lamp): return not lamp.visible),
		"Dim event lights do not render a second crowd for shadows")
	check(floor_node.guests.size()==12,"Two drivers and ten spectators at the cup")
	for guest in floor_node.guests:
		check(not floor_node.clear(guest.get_center()),"Cannot walk through spectators")
	floor_node.travel("register")
	check(not floor_node.path.is_empty(),"Cup keeps counter route clear")
	floor_node.show_league(0,false,false)
	check_routes(floor_node)
	check(not is_instance_valid(reserved) and floor_node.overheads.all(func(lamp): return lamp.visible)
		and floor_node.overheads[0].light_energy == day_energy,
		"Finish releases feeds and restores lights")
	floor_node.show_league(12,true,true)
	check_routes(floor_node)
	check(floor_node.guests.size()==12, "Direct event resume needs no staging frames")
	floor_node.show_league(4,false,false)
	check_routes(floor_node)
	floor_node.show_league(0,false,false)
	check_routes(floor_node)
	floor_node.travel("booth")
	check(floor_node.guests.is_empty() and not floor_node.path.is_empty(),"Second booth reachable after the cup")


func check_tickets(floor_node: Floor):
	var copy := {"product":"curb","price":1675,"location":"collection"}
	var box := {"product":"gx","price":11000,"location":"shelf","slot":0}
	var data := {"items":{"1":copy,"2":box},"carried":""}
	floor_node.sync(data)
	var cabinet = floor_node.stock.get_node("Ticket2")
	check(cabinet.text=="$110" and is_equal_approx(cabinet.position.x,Interior.slot_position(0,2).x),
		"One ticket centred under the two-slot box")
	var ledge = floor_node.stock.get_children().filter(func(child): return child.has_meta("display_id"))
	check(ledge.size()==1 and not ledge[0].has_node("Price") and not floor_node.stock.has_node("Ticket1"),
		"Protected copy has neither a sale sticker nor a shelf ticket")
	copy.location = "shelf"
	copy.slot = 3
	data.hold = {"name":"Blair","unit":"1"}
	floor_node.sync(data)
	check(floor_node.stock.get_node("Pickup").text=="For Blair" and floor_node.stock.get_node("Ticket1").text=="$16.75"
		and copy.price==1675,"Returning a personal copy restores every cent and the pickup name")

	var calendar := floor_node.terminal.get_node("Calendar") as Label3D
	var eye: Vector3 = floor_node.targets.trade[0]
	# The old launch card blocked the seller's copy from the guided trade view.
	var crossed = Plane(Vector3.BACK,0).intersects_segment(calendar.to_local(eye),
		calendar.to_local(Crowd.INTAKE+Vector3(-.4,1.18,0)))
	check(crossed==null or absf(crossed.x)>.32 or absf(crossed.y)>.23,
		"Calendar clears the trade handoff")


func check_steps(crowd: Crowd):
	# Compare the same path at two speeds. Once planted, the shoe stays
	# on the same floor tile until the next step.
	var visitor := {"id":"alex","appearance":0,"route":"in","fixture":0,"t":0.0,"carrying":false}
	crowd.people([visitor],0)
	var alex = crowd.actors.alex
	var length: float = crowd._racks[0]["in"].get_baked_length()
	for dt in [.04,.06]:
		visitor.t = 0.0
		crowd.people([visitor],0)
		alex._phase = 0
		var heel: Vector3
		for n in range(1,11):
			visitor.t = .05*n/length
			crowd.people([visitor],dt)
			var foot: Vector3 = alex._feet[0].global_position
			if n==4: heel = foot
			if n>4: check(foot.distance_to(heel)<.004,"Grounded foot follows route distance")
	crowd.people([],0)


func check_pickup(floor_node: Floor, crowd: Crowd):
	for offer in [2000,2500]:
		var store := Store.new()
		store.data.seed = 174288
		var visits := Crowd.Visitors.new(store)
		var slot := 0 if offer==2000 else 7
		check(store.receive() and store.pick("1") and store.price(offer) and store.stock(slot) and store.open(),
			"Actual opening price and slot")
		floor_node.sync(store.data)
		crowd.configure(floor_node)
		var model := crowd._shelf_copy("1")
		var rest := model.global_transform
		var contact := false
		var raised := false
		var previous := rest
		var customer: Dictionary = store.data.customers["day1-00"]
		for frame in 150:
			visits.step(1.0/30)
			crowd.people(visits.people(),1.0/30)
			var actor = crowd.actors["day1-00"]
			if customer.state=="browsing":
				if model.global_transform.is_equal_approx(rest):
					contact = contact or actor.hand.global_position.distance_to(rest.origin)<.001
				else:
					check(contact and store.data.items["1"].location=="shelf",
						"Contact precedes lift and does not reserve the stock")
					raised = true
			if customer.state=="queued":
				check(model == crowd.presented("day1-00","1") and model.global_transform.is_equal_approx(previous),
					"Exact product keeps its pose at reservation")
				break
			if frame==110:
				var live := model.global_transform
				crowd.reduced_motion = true
				crowd.people(visits.people(),0)
				check(model.global_transform.is_equal_approx(rest),"Reduced motion parks the copy")
				crowd.reduced_motion = false
				crowd.people([],0)
				crowd.people(visits.people(),0)
				check(model.global_transform.is_equal_approx(live),"Resume the saved inspection pose")
			previous = model.global_transform
		check(raised and store.data.cash==7500 and store.data.receipts.is_empty(),
			"Inspection never pays")
		if offer==2500:
			check(customer.decision=="decline" and model.global_transform.is_equal_approx(rest)
				and store.data.items["1"].location=="shelf","Overpriced copy returned to its stop")
		crowd.people([],0)


func check_web_frames():
	var viewport := SubViewport.new()
	check(Floor.WebFrameBudget.start_sampling(viewport,false)
		and viewport.msaa_3d == Viewport.MSAA_2X, "Start fresh with multisampling")
	Floor.WebFrameBudget.reduce_sampling(viewport)
	check(not Floor.WebFrameBudget.start_sampling(viewport,false)
		and viewport.msaa_3d == Viewport.MSAA_DISABLED, "Scene replacement preserves fallback")
	viewport.free()
	viewport = SubViewport.new()
	check(Floor.WebFrameBudget.start_sampling(viewport,false), "Fallback ends with the viewport")
	check(not Floor.WebFrameBudget.start_sampling(viewport,true)
		and viewport.msaa_3d == Viewport.MSAA_DISABLED, "Simulator always starts without MSAA")
	viewport.free()
	var fast := Floor.WebFrameBudget.new()
	for i in 120:
		check(not fast.observe(true,i,16000*i),"Preserve MSAA at 60 fps")
	var budget := Floor.WebFrameBudget.new()
	var now := 0
	for i in 6:
		now += 90000
		check(not budget.observe(true,i,now),"Ignore initial shader work")
	for i in 30:
		now += 33301 if i<23 else 33300
		check(not budget.observe(true,i+6,now),"Keep MSAA below the sustained threshold")
	for i in 30:
		now += 33301 if i<24 else 33300
		check(budget.observe(true,i+36,now)==(i==29),"Reduce MSAA on the thirtieth draw only")
	for i in 60:
		now += 16000 if i<30 else 60000
		check(not budget.observe(true,i+66,now),"No toggling within a session")
	for interruption in ["hidden","skipped","stalled"]:
		budget = Floor.WebFrameBudget.new()
		for i in 61:
			now += 2000000 if interruption=="stalled" and i==29 else 50000
			var frame := i+int(interruption=="skipped" and i>=29)
			var active: bool = interruption!="hidden" or i!=29
			var change := budget.observe(active,frame,now)
			var expected := 60 if interruption=="hidden" else 59
			check(change==(i==expected),"Reset on "+interruption)


func _run():
	check_web_frames()
	check(Art.sheet(null)==Art.sheet(null) and Art.sheet(Art.COVERS)==Art.sheet(Art.COVERS)
		and Art.sheet(null)!=Art.sheet(Art.COVERS),"Shared immutable fixture materials by shop sheet")
	var ephemeral := ImageTexture.new()
	check(Art.sheet(ephemeral)!=Art.sheet(ephemeral),"Do not retain generated textures between shops")
	var floor_node := Floor.new()
	root.add_child(floor_node)
	check_growth(floor_node)
	check_tickets(floor_node)
	var crowd := Crowd.new()
	root.add_child(crowd)
	check_steps(crowd)
	check_pickup(floor_node,crowd)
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
	crowd.people([buyer],0)
	var hand = crowd.actors.casey.hand
	check(hand.visible and hand.get_child_count()==2,"Buyer carries exactly two units")
	check(hand.global_position.y>1.1 and hand.global_basis.get_scale().is_equal_approx(Vector3.ONE),
		"Reload presents the set at chest height without scaling it")
	check(hand.get_child(1).position.x+.0725 < -.12,"Spare pad clears the GX lettering")
	var initial: Vector3 = hand.get_child(1).global_position
	var relative: Vector3 = crowd.actors.casey._body.to_local(initial)
	box.id = "gx"
	buyer.extra.id = "spare"
	buyer.lines = [box,buyer.extra]
	buyer.scanned = 1
	crowd.scanning_id = "casey"
	crowd.people([buyer],0)
	var spare := crowd.presented("casey","spare")
	check(spare!=null and not crowd.presented("casey","gx") and spare.global_position.distance_to(initial)<.005,
		"Scanning the console leaves the pad in the supporting hand")
	crowd.people([],0)
	crowd.reduced_motion = true
	crowd.people([buyer],0)
	hand = crowd.actors.casey.hand
	var grip: Vector3 = crowd.actors.casey._body.to_local(hand.get_child(0).global_position)
	check(hand.get_child_count()==1 and grip.distance_to(relative)<.005,
		"Reduced motion restores the same grip after the first scan")
	buyer.scanned = 2
	crowd.people([buyer],.2)
	check(not hand.visible,"No duplicates on scan")
	crowd.reduced_motion = false
	var tray := Node3D.new()
	root.add_child(tray)
	for unit in buyer.lines:
		var parcel := Art.unit(unit)
		tray.add_child(parcel)
		floor_node.scan(parcel)
	crowd.paid_order("casey",tray)
	tray.free()
	var paid := buyer.duplicate()
	paid.merge({"route":"out","scanned":0,"t":.07},true)
	crowd.people([paid],.07)
	for parcel in hand.get_children():
		check(parcel.has_node("Grip") and parcel.get_node("Grip").get_child_count()==1,
			"Clerk supports each paid parcel with one hand")
	crowd.reduced_motion = true
	crowd.people([paid],0)
	check(hand.get_child_count()==2 and not hand.get_child(0).has_node("Grip")
		and not hand.get_child(1).has_node("Grip") and hand.get_child(0).position==Vector3.ZERO,
		"Interrupted return clears both sleeves and restores the paid basket")
	crowd.reduced_motion = false
	# Kit has two separate copies of the same cartridge and a stand.
	buyer.lines = [
		{"id":"21","product":"worm","price":2700},
		{"id":"22","product":"worm","price":2700},
		{"id":"23","product":"stand","price":1100},
	]
	for scanned in 4:
		buyer.scanned = scanned
		crowd.people([buyer],.2)
		var remaining = hand.get_children().map(func(n): return n.get_meta("unit_id"))
		check(remaining==["21","22","23"].slice(scanned),"Only unscanned IDs remain with Kit")
		check(hand.visible==(scanned<3),"Last line releases the grip")
		if scanned==1:
			var source := crowd.presented("casey","22")
			check(source==hand.get_child(0) and crowd.presented("casey","21")==null,
				"Scanner targets the outstanding cartridge by ID, not by product")
			var model := Art.unit(buyer.lines[1])
			root.add_child(model)
			floor_node.scan(model,source)
			check(model.global_transform.is_equal_approx(source.global_transform),
				"Scan starts at the offered copy")
			model.free()
			var restored := Art.unit(buyer.lines[1])
			root.add_child(restored)
			floor_node.scan(restored)
			check(not restored.has_node("Grip") and restored.basis.z.is_equal_approx(Vector3.UP)
				and restored.position.is_equal_approx(Interior.TILL+Vector3.UP*1.1115),
				"Interrupted scan restores on glass without replaying a handoff")
			restored.free()
	buyer.route = "out"
	buyer.from_till = true
	buyer.carrying = false
	buyer.t = 0.0
	check(crowd._position(buyer).distance_to(Crowd.TILL_LINE)<.01,"Counter refusal exits from till")
	# The old roster alternated just two models for every walk-in.
	var silhouettes := []
	for visitor in [["Devon",4],["Taylor",4],["Frankie",5],["Kai",5],["Pat",4],["Pat",5]]:
		var actor := Crowd.Shopper.new(visitor[1],visitor[0])
		var shape := [actor._look,actor._height]
		if visitor==["Pat",5]:
			check(shape==silhouettes.back(),"Pat returns to trade with the same build")
		else:
			check(shape not in silhouettes,"Distinct walk-in silhouette for "+visitor[0])
		silhouettes.append(shape)
		actor.free()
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
