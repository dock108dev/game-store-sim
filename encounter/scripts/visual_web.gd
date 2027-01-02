extends "res://first_person/test_week_input.gd"
## Test-only scene. Named buttons go through viewport input, including the
## scroll, approach, preview and confirmation paths of the shipping shop.
const Store = preload("res://first_person/store.gd")
const LONG = "The Wonderful World of Games and Toys"
var web := OS.has_feature("web")
var stage := 0


func shot(label: String):
	if not web: return
	if label.begins_with("missing-"): label = "missing"
	await frames(6)
	await RenderingServer.frame_post_draw
	JavaScriptBridge.eval("window.visual.capture('%s')" % label)
	for i in 600:
		if JavaScriptBridge.eval("window.replayCaptureDone === '%s'" % label): return
		await process_frame
	await need(false,"capture "+label)


func click(cmd: String):
	var b = button(s.hud,cmd)
	var parent = b.get_parent()
	while parent:
		if parent is ScrollContainer:
			parent.ensure_control_visible(b)
			await frames(3)
		parent = parent.get_parent()
	var bounds = b.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,b.size)
	await need(Rect2(Vector2.ZERO,root.size).grow(1).encloses(bounds),"control in viewport "+cmd)
	await super.click(cmd)
	# The shared helper waits 120 frames. That is less than a long guided
	# walk on a high refresh display. Wait for dispatch before reading state.
	for n in 600:
		if not s.pending: break
		await process_frame
	await need(not s.pending,"unfinished walk "+cmd)


func run():
	s = Shop.instantiate()
	if web:
		if not await s.store.acquire_web():
			print("STOP storage unavailable")
			return
		stage = int(JavaScriptBridge.eval("window.visual.stage"))
		if stage<0:
			print("STOP use an isolated profile")
			return
	else:
		root.size = Vector2i(402,778)
		s.save_path = OS.get_cmdline_user_args()[0]
		stage = int(OS.get_cmdline_user_args()[1])
	s.touch = root.size.x<700
	root.add_child(s)
	await frames(12)
	if web:
		while JavaScriptBridge.eval("window.replaySimulator && !window.replayWeekReady && !window.replayDisplayLost"):
			await process_frame
		await need(JavaScriptBridge.eval("!window.replayDisplayLost && !document.hidden"),"foreground")
	await need(not s.loading and not s.failed_save,"loaded business")
	print("RJ VISUAL stage ",stage," surface ",root.size," input ","pointer (touch HUD)" if s.touch else "mouse")
	match stage:
		0: await arrange()
		1: await reopened()
		2: await expansion()
		3: await frontage()
		_: await need(false,"unknown launch")
	await need(not failures and not s.failed_save,"visual results")
	if web:
		JavaScriptBridge.eval("window.visual.finish(%d)"%stage)
	else:
		print("PASS visual ",stage)
		quit(0)


func catalog_page():
	await tap("page_Desk")
	await tap("page_Upgrades")


func arrange():
	var d = s.store.data
	await need(d.day==1 and d.cash==7500 and s.store.capacity()==8,"small shop")
	await mall("opening")
	# Fund only this design lab. The lease uses a separate earned business.
	d.cash = 50000
	d.opening_cash = d.cash
	d.rep = 85
	d.seed = 7
	d.settings.sign = LONG
	s.store._add_copy("curb",800,"good")
	await need(s.store.pin("Blair") and d.hold.unit=="7","reserve a different copy")
	s.restore_shop()
	await tap("receive_")
	await tap("pick_")
	await tap("adjust_-1")
	await tap("stock_")
	await need(d.items["1"].price==1900 and d.items["1"].slot==0,"original sticker")
	var original = d.duplicate(true)
	await catalog_page()
	await shot("catalog")
	await tap("preview_rack")
	await tap("plan_right")
	await tap("plan_right")
	await need(button(s.hud,"upgrade_rack").disabled,"blocked wall")
	await shot("blocked")
	await tap("plan_undo")
	await tap("back_")
	await need(d==original,"no cost on cancel")
	await tap("preview_rack")
	await tap("upgrade_rack")
	await need(d.cash==44500 and d.design.model=="wire" and s.store.capacity()==16,"Wire $55")
	for model in ["blueberry","halo"]:
		await catalog_page()
		await tap("furniture_"+model)
		await tap("preview_rack")
		await tap("upgrade_rack")
		await need(d.cash==(40500 if model=="blueberry" else 33500) and s.store.capacity()==16
			and d.design.model==model and d.items==original.items,"one exchange "+model)
		print("RJ VISUAL 11 ",model," cents ",d.cash," slots ",s.store.capacity())
	await catalog_page()
	await tap("page_Floor plan")
	await tap("plan_right")
	await tap("plan_rotate")
	await tap("plan_undo")
	await need(s.preview.plan["0"]==[1,0,0],"undo turn")
	await tap("plan_rotate")
	await tap("plan_jade")
	await shot("designer")
	await tap("plan_window")
	await tap("arrange_")
	await need(d.items==original.items and d.hold==original.hold and d.cash==33500,"layout keeps copies, hold, cash")


func reopened():
	var d = s.store.data
	await need(d.plan=={"0":[1,0,1]} and d.design.model=="halo" and d.design.finishes["0"]=="jade"
		and d.cash==33500 and s.store.capacity()==16 and d.settings.sign==LONG and d.design.window=="zip"
		and d.hold.unit=="7" and d.items["1"].slot==0 and d.items["1"].price==1900,"cold layout")
	await mall("long")
	Engine.time_scale = 3
	await charge("Alex",["1"],1900,"moved")
	await need(d.hold.unit=="7" and d.cash==35400,"sell original without taking Blair's copy")
	print("RJ VISUAL 12 Alex #1 $19, Blair #7 retained, $354")
	await goods("gx",3,"GX",2,"pad","Casey",12800)
	await goods("arc",15,"Arc",2,"apad","Dale",11100)
	await goods("zip",10,"Zip",1,"","Sunny",7500)
	await goods("curb",2,"GX",1,"","Blair",800)


func change_fixture(st):
	await need(s.store.reset_to(s.save_path,st),"fixture "+str(st.data.day))
	s.free()
	s = Shop.instantiate()
	if not web: s.save_path = OS.get_cmdline_user_args()[0]
	s.touch = root.size.x<700
	root.add_child(s)
	await frames(8)
	await need(not s.failed_save and s.store.data==st.data,"load synthetic business")


func goods(product: String, day: int, platform: String, width: int, extra: String, who: String, amount: int):
	var st = Store.new()
	var condition = "worn" if product=="curb" else "new"
	st.data.seed = 7
	st.data.day = day-1 if product=="curb" else day
	st._add_copy(product,400 if product=="curb" else st.catalog[product].cost,condition)
	st.data.day = day
	if extra: st._add_copy(extra,st.catalog[extra].cost)
	await need(st.receive(),"prepare packages")
	await change_fixture(st)
	var d = s.store.data
	var ids = ["7","8"] if extra else ["7"]
	for id in ids:
		await tap("page_Desk")
		await tap("page_Stock")
		await tap("pick_"+id)
		var item = d.items[id]
		if id=="7":
			var title = st.catalog[product]
			await need(d.carried==id and item.product==product and item.condition==condition
				and title.platform==platform and title.width==width and labelled(s.shop.held,title.name),"inspect "+product)
			await shot(product+"-front")
			await tap("flip_")
			await frames(20)
			await need(s.shop.held.basis.z.z<0,"back of "+product)
			await shot(product+"-back")
		await tap("stock_")
		await need(item.slot==(0 if id=="7" else width) and labelled(s.shop.display_models.get(id),st.catalog[item.product].name),"shelf "+id)
	await need(s.store.occupied_spaces()==width+int(extra!=""),"package footprint")
	await shot(product+"-shelf")
	await charge(who,ids,amount,product)
	print("RJ VISUAL 16 ",platform," ",product," ",condition," widths ",width," ",who," paid ",amount)


func labelled(model, title: String) -> bool:
	return model!=null and model.get_children().any(func(n): return n is Label3D and n.text==title)


func charge(who: String, ids: Array, amount: int, label: String):
	await tap("open_")
	var d = s.store.data
	for i in 1600:
		if d.queue and d.customers[d.queue.front()].settled: break
		await process_frame
	await need(not d.queue.is_empty(),"arrival "+who)
	var key = d.queue.front()
	await need(d.customers[key].name==who and d.customers[key].basket==ids,"basket "+who)
	var before = d.cash
	for id in ids:
		await tap("scan_"+key)
		await need(d.cash==before and not d.receipts,"unpaid "+id)
	await need(s.scan_ready(),"ready to charge")
	if button(s.hud,"table_"): await tap("table_")
	while Time.get_ticks_msec()<=s.hud.repeat_until: await process_frame
	await shot(label+"-checkout")
	await tap("sale_"+key)
	await need(d.cash==before+amount and d.receipts.size()==1 and d.receipts[0].total==amount and
		d.receipts[0].lines.map(func(line): return line.id)==ids and ids.all(func(id): return not d.items.has(id)),"receipt "+who)
	var saved = Store.new()
	await need(saved.load_from(s.save_path) and saved.data.receipts==d.receipts and saved.data.cash==d.cash,"saved receipt")
	print("RJ VISUAL receipt ",who," ",ids," till ",d.cash)


func expansion():
	var st = Store.new()
	var encoded = JavaScriptBridge.eval("window.visual.seed") if web else FileAccess.get_file_as_string(OS.get_cmdline_user_args()[2])
	st.data = st._parse(encoded)
	await need(st.data and st.data.day==63 and st.data.rep==100 and st.data.cash==93860 and st.data.upgrades==["rack"]
		and st.data.design.model=="wire" and st.capacity()==16,"earned Wire upgrade")
	await change_fixture(st)
	var d = s.store.data
	await need(d.items["124"].slot==10 and s.store.rent_due(d)==15000,"loaded second rack with old rent")
	await catalog_page()
	await tap("furniture_Decor")
	await tap("furniture_signs")
	await tap("preview_signs")
	await tap("upgrade_signs")
	await mall("signed")
	await catalog_page()
	await tap("furniture_Expansion")
	await tap("preview_expand")
	await tap("upgrade_expand")
	await need(d.items==st.data.items and d.cash==70060 and s.store.capacity()==32 and d.lease_day==70 and
		s.store.rent_due(d)==15000,"lease price, inventory and protected rent")
	await mall("expanded")
	await catalog_page()
	await tap("furniture_Expansion")
	await tap("furniture_remodel")
	await tap("preview_remodel")
	await tap("upgrade_remodel")
	await need(d.cash==39060 and d.items==st.data.items and d.lease_day==70,"remodel keeps plan")
	await catalog_page()
	await tap("furniture_Decor")
	await tap("setting_sign")
	await need(d.settings.sign=="Pixel Plaza" and d.cash==39060,"free sign change")
	await tap("back_")
	await mall("remodeled")


func mall(label: String):
	var camera = s.shop.camera
	var saved = camera.transform
	camera.position = Vector3(0,1.59,10.1)
	camera.look_at(Vector3(0,1.7,4.8))
	await shot(label)
	if label in ["expanded","zip-window"]:
		for side in [-1,1]:
			camera.position = Vector3(side*2.84,1.59,10.1)
			camera.look_at(Vector3(side*2.84,1.9,4.8))
			await shot(label+("-left" if side<0 else "-right"))
	camera.transform = saved


func frontage():
	var d = s.store.data
	await need(d.cash==39060 and d.lease_day==70 and s.store.capacity()==32 and d.items["124"].slot==10,"cold lease")
	print("RJ VISUAL 13 Day 63 cash ",d.cash)
	await tap("receive_")
	await tap("open_")
	await tap("page_Close")
	await tap("close_")
	Engine.time_scale = 4
	for n in 1500:
		if button(s.hud,"finalize_"): break
		if d.queue and d.customers[d.queue.front()].settled:
			var key = d.queue.front()
			for unit in d.customers[key].basket: await tap("scan_"+key)
			while Time.get_ticks_msec()<=s.hud.repeat_until: await process_frame
			await tap("sale_"+key)
		await process_frame
	var before = d.cash
	await tap("finalize_")
	await need(d.rent==15000 and d.cash==before-15000,"Day 63 rent")
	await shot("current-rent")
	await tap("advance_")
	await need(d.day==64 and s.store.rent_due(d)==18500 and d.lease_day==70,"next full week rent")
	await shot("next-rent")
	print("RJ VISUAL 13 Day 63 paid 15000, next 18500 on Day 70")
	Engine.time_scale = 1
	await busy_floor()


func busy_floor():
	var st = Store.new()
	var d = st.data
	d.seed = 7
	d.rep = 90
	d.opening_cash = 300000
	d.cash = d.opening_cash
	for id in ["rack","posters","signs","plants","expand","remodel"]:
		await need(st.upgrade(id),"funded "+id)
	for i in 26:
		var product = ["tide","orbit","curb"][i%3]
		st._add_copy(product,st.catalog[product].cost)
	await need(st.receive(),"full floor delivery")
	for id in d.items:
		await need(st.pick(id) and st.price(st.catalog[d.items[id].product].reference) and st.stock(),"stock "+id)
	await change_fixture(st)
	d = s.store.data
	await need(s.shop.slots.size()==32 and s.store.free_slot()<0,"full shop")
	await shot("full")
	await catalog_page()
	await tap("page_Floor plan")
	await tap("plan_window")
	await tap("arrange_")
	await need(d.design.window=="zip" and d.items==st.data.items,"full window keeps every copy")
	await mall("zip-window")
	Engine.time_scale = 4
	await tap("open_")
	for n in 1800:
		if d.queue.size()==3 and d.customers[d.queue[0]].settled: break
		await process_frame
	await need(d.queue.size()==3 and s.crowd.actors.size()>=3,"three waiting buyers")
	Engine.time_scale = 1
	s.touch = true
	s.refresh_hud()
	await frames(8)
	for side in [-1,1]:
		await approach(side)
	await need(d.receipts.is_empty() and d.cash==st.data.cash and d.items.size()==32,"walk does not sell")


func move_to(to: Vector2):
	var camera = s.shop.camera
	var pad = s.hud.pad.get_global_transform_with_canvas()*Vector2(48,48)
	finger(2,pad,true)
	for n in 720:
		var diff = to-Vector2(camera.position.x,camera.position.z)
		if diff.length()<.09: break
		drag(2,pad,diff.normalized().rotated(camera.rotation.y)*32*s.layer.scale.x)
		await process_frame
	finger(2,pad,false)
	await need(Vector2(camera.position.x,camera.position.z).distance_to(to)<.09,"route "+str(to)+" ended "+str(camera.position))


func approach(side: int):
	var label = "left" if side<0 else "right"
	var camera = s.shop.camera
	camera.position = Vector3(side*3.7,1.59,10.1)
	camera.look_at(Vector3(0,2.3,4.8))
	await shot(label)
	if web: JavaScriptBridge.eval("window.visual.start('%s')"%label)
	await frames(30)
	# Thumbstick movement keeps the physical collision checks active.
	# Turn to the near window, then face the entrance while walking in.
	var point = Vector2(root.size)*.5
	finger(3,point,true)
	var delta = Vector2(camera.rotation.y,camera.rotation.x)*s.layer.scale.x/.005
	for n in 20:
		drag(3,point+delta*(n/20.),delta/20.)
		await process_frame
	finger(3,point,false)
	await frames(25)
	await move_to(Vector2(0,10.1))
	await move_to(Vector2(0,4.05))
	await tap("page_Desk")
	await tap("visit_register")
	await need(camera.position.distance_to(s.shop.targets.register[0])<.01,"till from "+label)
	if web: JavaScriptBridge.eval("window.visual.end()")
	await shot(label+"-till")
	print("RJ VISUAL 15 ",label," guests ",s.crowd.actors.size()," reached ",camera.position)
