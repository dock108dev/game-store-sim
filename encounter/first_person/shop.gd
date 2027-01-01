extends Node3D

const Floor = preload("res://first_person/floor.gd")
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
const Crowd = preload("res://first_person/crowd.gd")
const HUD = preload("res://first_person/hud.gd")
const Demo = preload("res://first_person/demo.gd")
const Art = preload("res://first_person/fixtures.gd")
const Interior = preload("res://first_person/interior.gd")
const SAVE = "user://shop-floor.json"

var store = Store.new()
var shop = Floor.new()
var visitors = Visitors.new(store)
var crowd = Crowd.new()
var hud = HUD.new()
var layer = CanvasLayer.new()
var touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
var demo: Control
var pending = []
var scan_case: Node3D
var failed_save = false
var loading = true
var save_path = SAVE
var simulated_insets := Vector4.ZERO
var looking = {}
var touch_origin = {}
var touched_slot = {}
var cache = []
var paused = false
var page_hidden := false
var page_listener
var receipt = ""
var preview = preload("res://first_person/preview.gd").new()
var walk_offer := ""
var aimed := -1
var aimed_width := 1
const REACH := 1.85
var placed = []
var sounds = preload("res://first_person/shop_audio.gd").new()


func _ready():
	# Scale the touch HUD independently of the 3D view. Desktop and phone use
	# the same scene, and a fold must never restart the shop.
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	add_child(shop)
	add_child(crowd)
	add_child(layer)
	layer.add_child(hud)
	hud.furniture.preview = preview
	add_child(sounds)
	hud.action.connect(act)
	failed_save = not await store.open_profile(save_path)
	loading = false
	get_viewport().size_changed.connect(resize)
	restore_shop()
	if OS.has_feature("web"):
		var document = JavaScriptBridge.get_interface("document")
		page_listener = JavaScriptBridge.create_callback(page_visibility_changed)
		document.addEventListener("visibilitychange",page_listener)
		document.addEventListener("replaydisplaychange",page_listener)
		if AudioServer.get_driver_name()=="Dummy":
			hud.toast("Playing without sound this session.")
		page_visibility_changed([])


func _exit_tree():
	if page_listener != null:
		var document = JavaScriptBridge.get_interface("document")
		document.removeEventListener("visibilitychange",page_listener)
		document.removeEventListener("replaydisplaychange",page_listener)


# WKWebView can continue drawing without sending Godot an app focus event.
func page_visibility_changed(_args):
	set_page_hidden(JavaScriptBridge.eval("document.hidden || !!window.replayDisplayLost || !!window.replayHoldInput"))


func set_page_hidden(hidden: bool):
	if page_hidden == hidden:
		return
	page_hidden = hidden
	_notification(NOTIFICATION_APPLICATION_PAUSED if hidden else NOTIFICATION_APPLICATION_RESUMED)


func restore_shop():
	cancel_walk()
	receipt = ""
	placed.clear()
	hud.hide_page()
	rebuild_floor()
	apply_owner()
	restore_scan()
	resize()
	refresh()
	if store.needs_load(save_path):
		hud.show_page("Load shop")
		return
	if hud.narrow and hud.count_at("box"):
		shop.camera.rotation = Vector3(-.18,-.32,0)
	if not store.data.carried.is_empty():
		shop.camera.position = shop.targets.box[0]
		shop.camera.look_at(shop.targets.box[1])
	if store.data.phase in ["report","bankrupt"]:
		store.offer_replay(save_path)
		hud.show_page("Report")
	elif store.data.phase in ["open","closing"] and not store.event_active():
		shop.travel("register")


func rebuild_floor():
	var d = store.data
	shop.rebuild(d.upgrades,d.plan,d.walnut,d.plaque,d.design)
	crowd.configure(shop)
	placed.clear()
	aimed = -1
	shop.highlight(-1)


func apply_owner():
	var options = store.data.settings
	var color = {"Teal":"156463","Navy":"22355c","Rust":"aa492e"}.get(options.sleeve,"156463")
	shop.handling(options.left, options.slow)
	shop.owner(options.badge, Color(color), options.sign)


func scan_ready() -> bool:
	var d = store.data
	if not d.queue:
		return false
	var buyer = d.customers[d.queue.front()]
	return buyer.scanned > 0 and buyer.scanned == buyer.basket.size()


func restore_scan():
	var prior := scan_case
	clear_scan()
	var d = store.data
	if not d.queue:
		return
	var id = d.queue.front()
	var buyer = d.customers[id]
	if not buyer.scanned:
		return
	crowd.scanning_id = id
	scan_case = Node3D.new()
	add_child(scan_case)
	var stack_height := 1.013
	for i in buyer.scanned:
		var key = buyer.basket[i]
		var model := Art.unit(d.items[key])
		model.set_meta("unit_id",key)
		scan_case.add_child(model)
		if i == buyer.scanned-1:
			shop.scan(model, crowd.presented(id,key))
		else:
			# Place earlier scans beside the scanner until the player pays.
			model.rotation = Vector3(-PI/2,-PI/2,0)
			var depth := float(model.get_meta("half_depth"))
			model.position = Interior.TILL+Vector3(-.315,stack_height+depth,-.308)
			stack_height += 2*depth+.003
			if prior and not shop.reduced_motion and i<prior.get_child_count():
				var target := model.transform
				model.global_transform = prior.get_child(i).global_transform
				model.create_tween().tween_property(model,"transform",target,.22).set_trans(Tween.TRANS_SINE)
	var total := 0
	for i in buyer.scanned:
		total += d.items[buyer.basket[i]].price
	receipt = "SCAN %d/%d\n%s" % [buyer.scanned, buyer.basket.size(), HUD.money(total)]


func resize():
	var area = Rect2(Vector2.ZERO,get_viewport().get_visible_rect().size)
	# iOS safe areas and the native viewport are in display pixels.
	if OS.has_feature("mobile"):
		var inset = Rect2(DisplayServer.get_display_safe_area())
		if inset.has_area() and area.intersects(inset):
			area = area.intersection(inset)
	var cut = simulated_insets
	area = area.grow_individual(-cut.x,-cut.y,-cut.z,-cut.w)
	if not area.has_area():
		return
	var ratio = area.size.aspect()
	var scale_factor = 1.0
	if ratio < .8:
		scale_factor = area.size.x / 390.0
	elif minf(area.size.x,area.size.y)>850 or OS.has_feature("mobile"):
		scale_factor = minf(area.size.x/860.0,area.size.y/720.0) if ratio < 1.6 else area.size.y/(412.0 if OS.has_feature("mobile") else 720.0)
	scale_factor = minf(scale_factor,minf(area.size.x/370,area.size.y/350))
	if OS.has_feature("web") and touch:
		# Godot sizes the canvas backing store in drawable pixels. Tap
		# targets are measured in CSS pixels, including on Retina displays.
		var css_width = JavaScriptBridge.eval("document.getElementById('canvas').clientWidth")
		if css_width: hud.pixels_per_point = get_viewport().get_visible_rect().size.x / css_width
		if ratio>=.8:
			scale_factor = minf(area.size.x/720,area.size.y/420)
	shop.camera.fov = clampf(76-ratio*6,64,80) if ratio>=.8 else 86
	shop.frame_hand()
	preview.resize(self)
	layer.scale = Vector2.ONE*scale_factor
	layer.offset = area.position
	hud.size = (area.size/scale_factor).floor()
	hud.reset_stick()
	hud.cancel_press()
	looking.clear()
	touch_origin.clear()
	touched_slot.clear()
	refresh_hud()


func refresh_hud():
	hud.rebuild(store,not pending.is_empty(),scan_ready(),touch,failed_save)
	if demo:
		hud.main.hide()
		demo.move_to_front()


func refresh():
	var d = store.data
	var active := store.event_active()
	if active and not shop.league:
		# Rebuild once below, after both the camera and the actions change.
		_clear_walk()
		cancel_drag()
	shop.show_league(d.booked if active else 0,d.demo.size()==4,d.event=="cup",0 if d.event_done else d.booked)
	# Baskets leave the display on reservation. Paying for one changes
	# the crowd and receipt, but cannot change any remaining shelf mesh.
	var physical = [d.carried,d.cups,d.stack,d.hold,d.demo]
	for id in d.items:
		var item = d.items[id]
		if item.location in ["shelf","backroom","box","demo","collection"]:
			physical.append([id,item])
	if physical!=placed:
		shop.sync(store.data)
		placed = physical.duplicate(true)
	crowd.reduced_motion = d.settings.slow
	crowd.people(visitors.people(),0.0)
	if receipt.begins_with("PAID ") and d.queue and d.customers[d.queue.front()].settled:
		receipt = ""
	shop.terminal.get_node("Calendar").text = Store.Campaign.poster(store)
	shop.terminal.text = receipt if receipt else "REPLAY POS\n"+HUD.money(store.data.cash)
	shop.register_feedback(scan_case != null,receipt.begins_with("PAID "))
	cache = status()
	refresh_hud()


func save_progress():
	if loading or store.needs_load(save_path):
		return
	failed_save = not store.save_to(save_path)
	if store.needs_load(save_path):
		hud.show_page("Load shop")
	elif failed_save:
		hud.toast(store.error,true)


func status() -> Array:
	var d = store.data
	var result = [d.phase,d.restocked,d.seller.get("status",""),store.can_invite()]
	for c in d.customers.values():
		result.append(c.state)
		result.append(c.settled)
	result.append(store.event_active())
	result.append(store.can_finalize())
	return result


func _notification(what):
	if loading or not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT:
			paused = true
			# Walking to the register can outlive the press that requested
			# payment. Require fresh intent once the shop is visible again.
			if pending and pending[0]=="sale":
				cancel_walk()
			sounds.update(true,true,false,0.0)
			if preview.id:
				preview.cancel(self)
				hud.show_page("Upgrades")
				refresh_hud()
			if demo: demo.set_process(false)
			cancel_drag()
			save_progress()
		NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN:
			if page_hidden: return
			paused = false
			if demo: demo.set_process(true)
			refresh_hud()


func _process(delta):
	if loading or store.needs_load(save_path): return
	if shop.league:
		shop.league.set_process(not paused and not demo and hud.page=="")
	if paused or demo or hud.page!="":
		sounds.update(store.data.settings.mute,paused or demo!=null,false,delta)
		return
	var move = Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	move += Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))+hud.stick
	if move and pending:
		cancel_walk()
	var previous: Vector3 = shop.camera.position
	shop.walk(move,delta)
	sounds.update(store.data.settings.mute,false,shop.camera.position!=previous,delta)
	if not pending and (store.data.phase == "prep" or store.data.carried) and shop.path.is_empty():
		var aim := target_slot(get_viewport().get_visible_rect().get_center())
		if aim >= 0 and store.data.carried and not store.fits(aim, aimed_width):
			aim = -1
		if aim != aimed:
			aimed = aim
			shop.highlight(aimed, aimed_width)
	elif aimed >= 0:
		aimed = -1
		shop.highlight(-1)
	if pending and shop.path.is_empty():
		var request = pending
		pending = []
		dispatch(request[0],request[1])
	if store.data.phase in ["open","closing"] and not shop.league:
		var missed = store.data.missed
		visitors.step(delta)
		crowd.people(visitors.people(),delta)
		if cache!=status():
			save_progress()
			if cache.size() == status().size() and cache.count("waiting") > status().count("waiting"):
				feedback("door")
			if store.data.missed > missed:
				for buyer in store.data.customers.values():
					if buyer.state == "leaving" and buyer.decision in ["decline","unavailable"]:
						hud.toast(buyer.name + " • " + store.miss_text(buyer), true)
						break
			refresh()


func _clear_walk():
	shop.path.clear()
	pending.clear()


func cancel_walk():
	_clear_walk()
	refresh_hud()


func cancel_drag():
	hud.reset_stick()
	hud.cancel_press()
	looking.clear()
	touch_origin.clear()
	touched_slot.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(e):
	if loading or demo or paused:
		return
	if e is InputEventScreenTouch and not touch:
		touch = true
		refresh_hud()
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if pending:
					cancel_walk()
				elif hud.page!="":
					act("back","")
				else:
					act("page","Desk")
				get_viewport().set_input_as_handled()
			KEY_E:
				if hud.page=="" and aimed >= 0:
					use_slot(aimed)
				elif hud.page=="" and hud.primary and not hud.primary.disabled:
					hud.primary.pressed.emit()
			KEY_F:
				if hud.page=="":
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if hud.page!="":
		return
	if e is InputEventScreenDrag and e.index==hud.finger or e is InputEventMouseMotion and hud.finger==-2:
		if is_instance_valid(hud.pad):
			hud.set_stick(hud.pad.get_global_transform_with_canvas().affine_inverse()*e.position)
	if e is InputEventScreenTouch and not e.pressed and e.index==hud.finger or e is InputEventMouseButton and not e.pressed and hud.finger==-2:
		hud.reset_stick()
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		turn(e.relative)
	if e is InputEventMouseMotion and looking.has(-1):
		drag(-1,e.position,e.relative)
	if e is InputEventScreenDrag and looking.has(e.index):
		drag(e.index,e.position,e.relative)
	if e is InputEventScreenTouch and not e.pressed:
		if e.canceled:
			looking.erase(e.index)
			touch_origin.erase(e.index)
			touched_slot.erase(e.index)
		else:
			release(e.index,e.position)
	if e is InputEventMouseButton and not e.pressed:
		release(-1,e.position)


func turn(motion: Vector2):
	if pending:
		cancel_walk()
	shop.look(motion/layer.scale.x * (.55 if store.data.settings.slow else 1.0))


func drag(id: int, p: Vector2, motion: Vector2):
	if p.distance_to(touch_origin[id])>6*layer.scale.x:
		looking[id] = true
	if looking[id]:
		turn(motion)


func release(id: int,p: Vector2):
	if looking.has(id) and not looking[id] and p.distance_to(touch_origin[id]) <= 6*layer.scale.x:
		if touched_slot.get(id,-1) == target_slot(p):
			tap(p)
	touched_slot.erase(id)
	looking.erase(id)
	touch_origin.erase(id)


func _unhandled_input(e):
	if demo or paused or hud.page!="":
		return
	if e is InputEventScreenTouch and e.pressed:
		looking[e.index] = false
		touch_origin[e.index] = e.position
		touched_slot[e.index] = target_slot(e.position)
		get_viewport().set_input_as_handled()
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION:
		looking[-1] = false
		touch_origin[-1] = e.position
		touched_slot[-1] = target_slot(e.position)


func target_slot(p: Vector2) -> int:
	var origin = shop.camera.position
	var ray = shop.camera.project_ray_normal(p)
	var d = store.data
	var distance := REACH
	var result := -1
	var width: int = store.catalog[d.items[d.carried].product].width if d.carried else 1
	for rack in shop.bays:
		var frame := Store.Plan.transform(rack,d.plan)
		var body := Interior.rack_bounds(rack)
		if (frame.inverse()*origin).z <= body.end.z or origin.distance_to(frame*body.get_center()) > REACH + .7:
			continue
		for slot in range(rack*8,rack*8+8):
			var bounds := frame*Interior.slot_bounds(slot)
			if d.settings.assist:
				bounds.position.y -= .028
				bounds.size.y += .056
			var hit = bounds.intersects_ray(origin,ray)
			if hit == null or origin.distance_to(hit) >= distance:
				continue
			var blocked := false
			for other in shop.bays:
				if other == rack: continue
				var obstruction = Store.Plan.body(other,d.plan).intersects_segment(origin,hit)
				if obstruction != null: blocked = true
			for actor in crowd.actors.values():
				var person = AABB(actor.global_position - Vector3(.23,0,.16),Vector3(.46,1.75,.32))
				if person.intersects_segment(origin,hit) != null:
					blocked = true
					break
			if blocked: continue
			distance = origin.distance_to(hit)
			result = slot
	aimed_width = width
	if result >= 0 and not d.carried:
		for id in shop.slots:
			var unit = d.items[id]
			var span = store.catalog[unit.product].width
			if result >= unit.slot and result < unit.slot + span:
				aimed_width = span
				return unit.slot
	return result


func use_slot(slot: int):
	if store.data.carried:
		dispatch("stock", str(slot))
	else:
		for id in shop.slots:
			if store.data.items[id].slot == slot:
				dispatch("pick", id)
				return


func tap(p: Vector2):
	if pending: return
	if store.data.phase == "prep" or store.data.carried:
		var exact := target_slot(p)
		if exact >= 0:
			use_slot(exact)
			return
	var origin = shop.camera.position
	var ray = shop.camera.project_ray_normal(p)
	var nearest = INF
	var target = ""
	for key in shop.targets:
		if key=="home": continue
		var center = shop.targets[key][1]
		var extent = Vector3(.84,.81,.34)
		match key:
			"box":
				extent = Vector3(.81,.67,.47)
				center.y = .63
			"register","trade":
				extent = Vector3(.52,.81,.98)
				center = Interior.TILL+Vector3(0,.8,1.3 if key=="trade" else -.52)
			"demo","booth":
				center = (Interior.SECOND_BOOTH if key=="booth" else Interior.DEMO)+Vector3.UP
				extent = Vector3(.55,1,.48)
			_:
				var body := Store.Plan.body(int(key.trim_prefix("rack")),store.data.plan)
				center = body.get_center()
				extent = body.size * .5
		var hit = AABB(center-extent,extent*2).intersects_ray(origin,ray)
		if hit!=null and origin.distance_to(hit)<nearest:
			nearest = origin.distance_to(hit)
			target = key
	var d = store.data
	if target and nearest > REACH:
		walk_offer = target
		cancel_drag()
		hud.show_page("Walk")
		return
	if target.begins_with("rack"):
		hud.toast("Aim at an individual shelf space.")
		return
	if target=="box" and d.phase in ["prep","open"] and d.carried=="":
		if hud.count_at("box"):
			act("receive","")
			return
		var selection = ""
		var distance = INF
		for id in shop.tray:
			var pos = shop.tray[id]
			var hit = AABB(pos-Vector3(.104,.112,.062),Vector3(.208,.224,.124)).intersects_ray(origin,ray)
			if hit!=null and origin.distance_to(hit)<distance:
				distance = origin.distance_to(hit)
				selection = id
		if selection:
			dispatch("pick",selection)
		else:
			act("page","Stock")
	elif d.carried:
		hud.toast("Place the item or return it first.")
	elif target=="trade" and d.seller.get("status") in ["ready","counter","accepted"]:
		act("trade","")
	elif target=="register" and d.queue and d.customers[d.queue[0]].settled:
		# The counter ray covers faces and held cases too. Only the explicit
		# Charge action may settle a scanned basket.
		if scan_ready():
			hud.toast("Review the total, then choose Charge.")
		else:
			dispatch("scan",d.queue.front())
	elif target=="booth":
		act("page","Race nights")
	elif target=="demo":
		act("demo","")
	elif target:
		act("visit",target)


func act(cmd: String, arg: String):
	if loading: return
	if store.needs_load(save_path):
		if cmd == "page" and arg == "Recover" and store.has_backup:
			hud.show_page("Recover")
		elif cmd in ["reload","save","recover"]:
			loading = true
			if cmd == "recover":
				failed_save = not store.recover(save_path)
			else:
				failed_save = not await store.open_profile(save_path)
			loading = false
			restore_shop()
		else:
			hud.show_page("Load shop")
		return
	if preview.id:
		match cmd:
			"plan":
				preview.edit(self,arg)
				hud.show_page(hud.page,true)
			"back":
				preview.cancel(self)
				hud.show_page("Upgrades")
			"upgrade","arrange":
				if (cmd=="arrange" and preview.id=="layout") or (cmd=="upgrade" and preview.id==arg and arg!="layout"):
					dispatch("install","" if cmd=="arrange" else arg)
		return
	# Ignore a delayed confirmation once its designer has closed.
	if cmd=="upgrade" and (hud.page or arg=="rack"): return
	if cmd=="furniture" and hud.page=="Upgrades":
		hud.furniture.select(hud,arg)
		return
	if cmd=="preview" or (cmd=="page" and arg=="Floor plan"):
		var option = "layout" if cmd=="page" else arg
		var tier = hud.furniture.selected if option=="rack" and hud.furniture.selected in hud.furniture.MODELS else ""
		if not demo and not paused and not pending and preview.start(self,option,tier):
			cancel_drag()
			hud.show_page("Floor plan" if option=="layout" else "Preview")
		return
	var d = store.data
	if demo or paused: return
	if hud.page=="Supplier":
		if cmd=="back" and hud.supplier.reviewing: cmd = "discard"
		if cmd in ["bundle","order","invest","review","more","less","continue","discard"]:
			hud.supplier.edit(hud,cmd,arg)
			return
	if cmd=="bill" and hud.page=="Tabletop":
		hud.cash_note = mini(999900,hud.cash_note+int(arg)*100) if arg!="0" else 0
		hud.show_page("Tabletop",true)
		return
	if cmd=="review_return" and hud.page=="Service desk":
		hud.return_line = arg
		hud.show_page("Exchange" if arg.count("|")==2 else "Refund")
		return
	if cmd in ["exchange","refund"] and (hud.page!=cmd.capitalize() or arg!=hud.return_line):
		return
	if cmd=="review_delivery":
		if arg in ["gx","zip","arc"] and d.phase=="prep" and d.day==store.catalog[arg].release-1:
			hud.allocation = arg
			hud.show_page("Review delivery")
		return
	if cmd=="walk":
		cmd = "visit"
		arg = walk_offer
	if cmd=="case_side":
		hud.case_side = arg
		hud.show_page("Case",true)
		return
	if cmd=="flip":
		shop.flip()
		return
	if cmd=="back" and (hud.page in ["Components","Godot license"] or hud.page.begins_with("License · ")):
		hud.show_page("Privacy & licenses")
		return
	if cmd=="stop":
		cancel_walk()
		return
	if cmd == "research" and arg in store.catalog:
		hud.research_id = arg
		hud.show_page("Market notes")
		hud.scroll.scroll_vertical = 0
		return
	if cmd=="page":
		hud.research_id = ""
		if pending: cancel_walk()
		cancel_drag()
		hud.show_page(arg)
		return
	if cmd=="back":
		if hud.page in ["Refund","Exchange"]:
			hud.show_page("Service desk")
		elif hud.page=="Shift details":
			hud.show_page("Report")
		elif hud.page=="Bundles":
			hud.show_page("Supplier")
		elif hud.page=="Break the seal?":
			hud.show_page("Trade-in")
		elif hud.page in ["Desk","Report","Close","Trade-in","Open","Walk","Case","Pocket","Tabletop"]:
			hud.hide_page()
		else:
			hud.show_page("Desk")
		return
	if cmd=="save":
		save_progress()
		refresh_hud()
		if not failed_save: hud.toast("Shop saved")
		return
	if pending: return
	var destination = ""
	match cmd:
		"receive","stack": destination = "box"
		"pick":
			if arg=="":
				for id in d.items:
					var item = d.items[id]
					if item.location=="backroom" and item.available_day<=d.day:
						arg = id
						break
			if arg=="":
				hud.show_page("Stock")
				return
			if not d.items.has(arg): return
			var i = d.items[arg]
			destination = "rack"+str(i.slot/8) if i.location=="shelf" else "box"
		"to_bay":
			var slot = store.free_slot()
			if slot >= 0:
				act("visit","rack"+str(slot/8))
			return
		"stock":
			var current = target_slot(get_viewport().get_visible_rect().get_center())
			if current >= 0 and not store.fits(current,aimed_width):
				hud.toast("Choose an empty space.")
				return
			if aimed >= 0 and aimed != current:
				hud.toast("Aim again to place this case.")
				return
			var slot = aimed if aimed >= 0 else store.free_slot()
			arg = str(slot)
			if slot >= 0 and aimed < 0:
				destination = "rack"+str(slot/8)
		"scan","sale","table": destination = "register"
		"trade": destination = "trade"
		"demo":
			if not store.event_active(): destination = "demo"
		"visit": destination = arg
		"open":
			if arg!="empty" and not hud.count_at("shelf"):
				hud.show_page("Open")
				return
	# A delayed tap can outlive its fixture. Keep the current page intact.
	if destination and not shop.targets.has(destination): return
	if destination and cmd != "visit" and shop.camera.position.distance_to(shop.targets[destination][0]) < .38:
		destination = ""
	if destination:
		hud.hide_page()
		shop.travel(destination)
		if shop.path.is_empty():
			hud.toast("Aisle blocked. Step away from the fixture.",true)
			return
		pending = [cmd,arg]
		refresh_hud()
	else:
		dispatch(cmd,arg)


func dispatch(cmd: String, arg: String):
	if loading or store.needs_load(save_path): return
	var d = store.data
	var ok = true
	var msg = ""
	var keep = false
	match cmd:
		"handheld":
			if arg == "finch": start_finch()
			return
		"visit": pass
		"table":
			cancel_drag()
			hud.show_page("Tabletop")
			return
		"receive":
			ok = store.receive()
		"stack":
			ok = store.load_stack()
			if ok: msg = "Tray ready · Tap a spot for each item"
		"pick":
			ok = store.pick(arg)
			if ok:
				hud.cleanup(hud.alert)
			if ok and d.items[arg].price==0:
				var item = d.items[arg]
				store.price(store.resale(item.product,item.condition))
		"stock":
			ok = store.stock(int(arg) if arg else -1)
			if ok:
				feedback("stock")
		"put": ok = store.pick("")
		"adjust","suggest":
			keep = hud.page=="Case"
			var i = d.items[d.carried]
			ok = store.price(i.price+int(arg)*100 if cmd=="adjust" else store.resale(i.product,i.condition))
		"open":
			ok = store.open()
			if ok:
				shop.travel("register")
		"scan":
			keep = hud.page=="Tabletop"
			ok = store.scan(arg)
			if ok:
				restore_scan()
				feedback("scan")
		"sale":
			if not scan_ready() or arg!=crowd.scanning_id: return
			var received = d.customers[arg].offer - store.credit_tender(d.customers[arg])
			ok = store.sale(arg)
			if ok:
				receipt = "PAID %s\n%s" % [d.customers[arg].name,HUD.money(d.customers[arg].offer)]
				msg = d.customers[arg].name+" paid "+HUD.money(received)
				if received < d.customers[arg].offer:
					msg += " + "+HUD.money(d.customers[arg].offer-received)+" credit"
				crowd.paid_order(arg,scan_case)
				clear_scan()
				feedback("receipt")
		"trade":
			if not store.inspect_trade():
				hud.toast(store.error,true)
				return
			save_progress()
			sounds.play("trade")
			hud.show_page("Trade-in")
			refresh_hud()
			return
		"collect","release_copy":
			ok = Store.Collection.move(store,arg,cmd == "collect")
			keep = true
			msg = "Off sale · On display" if cmd=="collect" else "Back in stock"
		"invite_rory":
			ok = Store.Collection.invite(store,arg)
			msg = "Reserved • Open up and serve Rory"
		"decline_rory":
			ok = Store.Collection.decline(store,arg)
			msg = "Rory’s offer passed • You kept the disc"
		"buyback":
			var offer = arg.split("|")
			ok = offer.size() == 2 and Store.Provenance.buyback(store,offer[0],int(offer[1]))
			msg = "Bought back • Ready tomorrow"
		"advise_sam":
			ok = store.advise_sam()
			msg = "Sam • Thanks! I’ll send June over tomorrow."
		"compare":
			ok = store.compare_trade(arg == "first")
			keep = true
		"open_wrap":
			if hud.page != "Break the seal?": return
			ok = store.open_trade_wrap()
			if ok: hud.show_page("Trade-in")
			keep = true
			msg = "Boot passed • Open copy"
		"offer":
			ok = store.offer(int(arg))
			keep = d.seller.status!="refused"
			if not keep:
				msg = "Morgan • I’ll take it to Second Spin." if d.seller.name == "Morgan" and d.day > 28 else "Offer declined"
		"exchange":
			var fields = arg.split("|")
			ok = fields.size() == 3 and Store.Service.exchange(store,fields[0],fields[1],fields[2])
			msg = "Exchanged · Returned item off sale"
		"refund":
			var fields = arg.split("|")
			ok = fields.size() == 2 and Store.Service.refund(store,fields[0],fields[1])
			msg = "Refunded · Returned item off sale"
		"repair":
			ok = Store.Service.repair(store,arg)
			msg = "Parts bought • Retest tomorrow"
		"retest":
			ok = Store.Service.retest(store,arg)
			msg = "Passed • Saves wiped • Ready to label"
		"purchase","credit":
			ok = store.purchase_used(cmd == "credit")
			msg = "Purchased. Ready to sell tomorrow."
			if d.seller.name == "Morgan" and d.history.get(Store.MORGAN_TRADE) == "trusted":
				msg = "Morgan • Fair deal. I’ll bring my sealed copy next time."
		"refuse": ok = store.refuse()
		"close": ok = store.close()
		"finalize": ok = store.finalize()
		"advance":
			ok = store.advance()
			receipt = ""
			shop.travel("home")
			for title in store.catalog.values():
				if title.active and title.release==d.day: msg = "New release  /  "+title.name
		"hire":
			ok = store.hire_clerk()
			msg = "Clerk hired • $12 paid for this shift"
		"book":
			ok = store.schedule_event(arg)
			if ok: msg = Store.EVENTS[arg].name+" booked for closing time"
		"finish_event":
			ok = store.finish_event()
			if ok:
				receipt = "RACE NIGHT\n+"+HUD.money(d.event_income)
				msg = "Tickets collected  •  "+HUD.money(d.event_income)
		"setting":
			var opts = d.settings
			var choices := {"badge":["Jamie","Rae","Lee","Max"], "sign":["Replay Junction","Pixel Plaza","Game Stopover"], "sleeve":["Teal","Rust","Navy"]}
			if choices.has(arg):
				var options = choices[arg]
				opts[arg] = options[(options.find(opts[arg])+1)%options.size()]
				apply_owner()
			elif opts.has(arg):
				opts[arg] = not opts[arg]
				shop.handling(opts.left,opts.slow)
			keep = true
		"pin":
			ok = store.pin(arg)
			if ok and hud.page!="Trade-in": msg = "Promised to "+arg+"  •  Day "+str(d.hold.day)
			keep = true
		"ask":
			if d.customers.has(arg): d.customers[arg].asked = true
			keep = true
		"invite":
			ok = store.invite_seller()
			msg = "Kit’s next at the trade counter."
		"offer_extra","drop_extra":
			ok = store.offer_extra(arg) if cmd=="offer_extra" else store.drop_extra(arg)
			keep = true
		"cancel_sale":
			ok = store.cancel_sale(arg)
			if ok:
				clear_scan()
				receipt = ""
		"setup_demo":
			ok = store.assign_demo()
			keep = hud.page=="Race nights"
			msg = "GX + Curb at the booth until close."
		"retry_week":
			ok = arg == "confirm" and store.retry_week(save_path)
			if ok:
				d = store.data
				rebuild_floor()
				apply_owner()
				restore_scan()
				placed.clear()
		"pay_order":
			if hud.page!="Supplier" or not hud.supplier.reviewing: return
			ok = store.place_order(hud.supplier.lines)
			keep = true
			if ok:
				if "rack" in hud.supplier.lines:
					rebuild_floor()
					apply_owner()
				hud.supplier.lines.clear()
				hud.supplier.show_catalog(hud)
				msg = "Order confirmed · "+HUD.money(d.cash)+" left"
		"order":
			if hud.page!="Review delivery" or arg!=hud.allocation: return
			ok = store.order(arg,1)
			keep = true
			if ok:
				hud.show_page("Calendar")
				msg = "Arrives tomorrow · "+HUD.money(d.cash)+" left"
		"install":
			if not preview.id: return
			ok = store.install(arg,preview.plan,preview.design)
			if ok:
				preview.cancel(self)
				rebuild_floor()
				apply_owner()
				msg = "Design saved · " + HUD.money(d.cash) + " left"
		"labels":
			ok = store.print_labels()
			msg = "New games labelled at guide"
		"finish":
			if d.phase!="prep" or "remodel" not in d.upgrades: return
			d.walnut = not d.walnut
			rebuild_floor()
			apply_owner()
		"upgrade":
			ok = store.upgrade(arg)
			if ok:
				rebuild_floor()
				apply_owner()
				msg = store.upgrades[arg].name+" installed"
		"demo":
			if not d.demo:
				hud.toast("Assign GX and Curb to the demo at the desk.",true)
				return
			hud.hide_page()
			cancel_drag()
			demo = Demo.new()
			demo.best_ms = d.best
			hud.add_child(demo)
			hud.main.hide()
			demo.improved.connect(record_lap)
			demo.finished.connect(end_demo)
			return
		"reset":
			var fresh = Store.new()
			if not store.reset_to(save_path, fresh):
				if store.needs_load(save_path): hud.show_page("Load shop")
				else: hud.toast(store.error,true)
				return
			clear_scan()
			receipt = ""
			store = fresh
			visitors = Visitors.new(store)
			rebuild_floor()
			apply_owner()
			shop.travel("home")
		_: return
	if not ok:
		if store.needs_load(save_path):
			hud.show_page("Load shop")
			return
		hud.toast(store.error,true)
		refresh_hud()
		return
	if cmd == "credit": sounds.play("purchase")
	if cmd in ["receive","pick","offer","purchase","refuse"]:
		sounds.play(cmd)
	if cmd=="setting" and arg=="mute":
		sounds.update(d.settings.mute,paused,false,0.0)
	if not keep: hud.hide_page()
	if cmd not in ["visit", "retry_week", "reset"]:
		save_progress()
	if store.needs_load(save_path): return
	if cmd == "finalize":
		store.offer_replay(save_path)
	if msg and not failed_save: hud.toast(msg)
	refresh()
	if cmd=="finalize":
		hud.show_page("Report")


func start_finch():
	if demo or failed_save or store.needs_load(save_path):
		hud.toast("Retry the save at the desk first.",true)
		return
	var d = store.data
	if not store.can_fly(): return
	demo = preload("res://first_person/turbo_finch.gd").new()
	demo.best = d.handheld.best
	demo.rival = d.handheld.rival
	hud.hide_page()
	cancel_drag()
	demo.completed.connect(finch_result.bind(demo))
	demo.finished.connect(leave_finch.bind(demo))
	hud.add_child(demo)
	hud.main.hide()


func finch_result(score: int, source: Control):
	if not demo or source != demo or store.needs_load(save_path): return
	if not store.record_finch(score): return
	save_progress()


func leave_finch(source: Control):
	if not demo or source != demo: return
	demo.queue_free()
	demo = null
	refresh()
	if store.needs_load(save_path):
		hud.show_page("Load shop")
	elif failed_save:
		hud.show_page("Desk")
	else:
		hud.show_page("Handhelds")


func record_lap(ms: int):
	if not demo or demo.race != Demo.Race.WIN or ms <= 0 or (store.data.best and ms >= store.data.best):
		return
	store.data.best = ms
	save_progress()


func end_demo(score: int):
	if not demo:
		return
	if failed_save:
		save_progress()
	demo.queue_free()
	demo = null
	refresh_hud()
	if not failed_save:
		hud.toast("Curb Circuit 02  /  %d passed"%score)


func clear_scan():
	crowd.scanning_id = ""
	if scan_case:
		scan_case.hide()
		scan_case.queue_free()
		scan_case = null


func feedback(id: String):
	if store.data.settings.haptic and OS.has_feature("mobile"):
		Input.vibrate_handheld(22)
	sounds.play(id)
