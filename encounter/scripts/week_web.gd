extends "res://first_person/test_week_input.gd"
## Diagnostic export only. Must start on an empty, disposable origin.
const Store = preload("res://first_person/store.gd")
# Day, sales, misses, revenue, gross, cash, reputation, rent, cumulative pickups.
const REPORTS = [
	[1,3,0,6000,3500,12700,4,0,0],
	[2,4,1,7900,4400,11600,8,0,1],
	[3,2,3,15400,6600,26800,11,0,2],
	[4,2,5,3700,1900,27700,13,0,3],
	[5,2,5,3000,1800,30700,14,0,3],
	[6,1,3,2400,1400,32100,14,0,3],
	[7,1,2,3200,1400,18500,15,15000,3]
]
# Baseline 3ed33afb, seed 174288. Each physical copy has its own cost and price.
const RECEIPTS = [
	["day1-00","Alex",["1","curb","new",2000,800]],
	["day1-01","Devon",["2","tide","new",2600,1200]],
	["day1-02","Frankie",["3","orbit","new",1400,500]],
	["day2-00","Blair",["7","curb","good",1600,800]],
	["day2-01","Jo",["8","fury","new",2900,1400]],
	["day2-03","Frankie",["4","curb","new",2000,800]],
	["day2-04","Taylor",["6","orbit","new",1400,500]],
	["day3-00","Casey",["9","gx","new",11000,6800],["10","pad","new",1800,800]],
	["day3-02","Frankie",["5","tide","new",2600,1200]],
	["day4-00","Dee",["12","signal","new",3000,1600]],
	["day4-01","Morgan",["11","av","new",700,200]],
	["day5-01","Casey",["13","card","new",1000,400]],
	["day5-03","Frankie",["14","curb","new",2000,800]],
	["day6-01","Jules",["15","rally","new",2400,1000]],
	["day7-01","Jules",["16","street","new",3200,1800]]
]
# Acquisition day by physical copy ID (1–16), independent of the day sold.
# Sam's used Curb is the only trade purchase in this reference week.
const ACQUIRED = [1,1,1,1,1,1,1,2,2,2,3,4,4,4,6,7]
var receipts := []
var sparse := false
var reload_scene := false
var original_reload := false
var blank_with_shop := 0
var probe_count := 0
var blank := 0


# Read the voice when the action actually dispatches, including after a walk.
# At accelerated speed, another customer can arrive before click() returns.
class ObservedShop extends "res://first_person/shop.gd":
	var cue := ""

	func dispatch(cmd: String, arg: String):
		super.dispatch(cmd,arg)
		if cmd in ["scan","sale","trade","offer","purchase"]:
			var clip = sounds.clips.find_key(sounds.cue.stream)
			var live = sounds.enabled and sounds.room.playing and sounds.get_child_count()==3
			cue = str(clip) if live else ""
			print("AUDIO ",cmd," ",arg," ",clip," enabled ",sounds.enabled," loop ",sounds.room.playing)


func opening_shop():
	return ObservedShop.new()


func run():
	var storage = Store.new()
	if not OS.has_feature("web") or not await storage.acquire_web() or JavaScriptBridge.eval("localStorage.length") != 0:
		print("STOP Use an empty disposable origin or isolated app.")
		return
	var args = OS.get_cmdline_user_args()
	sparse = "--skip-idle-draws" in args
	original_reload = "--original-reload" in args
	reload_scene = original_reload or "--reload" in args
	out = "user://"
	print("RUN ", Engine.get_version_info().string, " ", root.size, " audio ", AudioServer.get_driver_name(), " ", args)
	if "--singles" in args or "--tray" in args:
		await controls("--tray" in args)
		return
	if "--refusal" in args:
		await decline()
		return
	await play_week(174288)
	RenderingServer.frame_post_draw.disconnect(probe)
	Engine.time_scale = 1
	var d = s.store.data
	await need(d.day==8 and d.cash==18500 and d.phase=="prep" and d.books.size()==1,"Day 8 business")
	var book = d.books[0]
	await need([book.opening,book.closing,book.served,book.missed,book.promises,
		book.sales,book.cost,book.rent]==[7500,18500,15,19,3,41600,20600,15000],"weekly books")
	await need(receipts==RECEIPTS,"15 exact receipts")
	await need(probe_count>1 and blank_with_shop==0,"flat frame with active shop")
	await need(blank>0 if original_reload else blank==0,"expected display during advance")
	print("PASS Day 8 $185, receipts ",receipts.size()," blank ",blank,"/",probe_count," checks ",checks)


# Slow software renderers can omit draws while waiting for a shopper or a walk.
# Draw before every click and shelf tap. Always draw the full Day 7/8 transition.
func present():
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await process_frame
	# A held native probe needs a new draw. Keep rendering until both
	# the initial snapshot and any later hold have cleared.
	while JavaScriptBridge.eval("window.replaySimulator && (!window.replayWeekReady || window.replayHoldInput) && !window.replayDisplayLost"):
		await process_frame
	if sparse: RenderingServer.render_loop_enabled = false
	await need(JavaScriptBridge.eval("!window.replayDisplayLost && !document.hidden") and not s.paused,"display available")


func ready():
	while JavaScriptBridge.eval("location.protocol==='replay:' && !window.replayWeekReady"):
		await process_frame
	await need(s.shop.camera.environment and s.shop.lights.is_inside_tree(),"shop lighting initialized")
	await need(s.store.data.seed==174288 and not s.failed_save,"fresh seeded profile")
	print("READY ",root.size," HUD ",s.hud.size," scale ",s.layer.scale," offset ",s.layer.offset,
		" seam ",s.hud.fold_gap," settings ",JSON.stringify(s.store.data.settings))


func click(cmd: String):
	await present()
	var b = button(s.hud,cmd)
	await need(b!=null,"visible "+cmd)
	var bounds = b.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,b.size)
	var css_scale = JavaScriptBridge.eval("document.getElementById('canvas').getBoundingClientRect().width") / root.size.x
	print("BOUNDS ",cmd," ",bounds," CSS ",bounds.size*css_scale)
	await need(Rect2(Vector2.ZERO,root.size).grow(1).encloses(bounds),"control in viewport "+cmd)
	await need(minf(bounds.size.x,bounds.size.y)*css_scale>=43.99,"44 CSS pixel control "+cmd)
	if s.store.data.day==1: s.cue = ""
	await super.click(cmd)
	if s.store.data.day==1:
		var expected = {"trade_":"trade","offer_800":"offer","purchase_":"purchase",
			"scan_day1-00":"scan","sale_day1-00":"receipt"}.get(cmd,"")
		if expected:
			await need(s.cue==expected,"feedback "+cmd)


func press_button(center: Vector2):
	if not JavaScriptBridge.eval("!!window.replayInterrupted"):
		super.press_button(center)
		return
	# A resumed Web page needs a new DOM press, even if the engine
	# receives fresh synthetic input. Use the measured on-screen bounds.
	var sent = JavaScriptBridge.eval("""
		(() => {
			if (document.hidden || window.replayHoldInput || window.replayDisplayLost) return false;
			const canvas = document.getElementById('canvas');
			const bounds = canvas.getBoundingClientRect();
			canvas.focus();
			for (const type of ['mousedown', 'mouseup']) {
				canvas.dispatchEvent(new MouseEvent(type, {
					clientX: bounds.left + %f * bounds.width, clientY: bounds.top + %f * bounds.height,
					button: 0, buttons: type === 'mousedown' ? 1 : 0, bubbles: true, cancelable: true
				}));
			}
			return !window.replayInterrupted;
		})()
	""" % [center.x/root.size.x, center.y/root.size.y])
	check(sent,"fresh visible canvas input")


func place(slot: int):
	await present()
	await super.place(slot)


func shot(label: String):
	await present()
	var d = s.store.data
	print("FRAME ",d.day," ",label," ",d.cash)
	if label=="empty": await ready()
	if label!="report": return
	await need([d.day,d.sold,d.missed,d.revenue,d.margin,d.cash,d.rep,d.rent,d.kept]==REPORTS[d.day-1],
		"report day "+str(d.day))
	var revenue := 0
	var gross := 0
	for r in d.receipts:
		var row = [r.id,r.name]
		var price := 0
		var cost := 0
		for item in r.lines:
			var copy := int(item.id)
			await need(copy>=1 and copy<=ACQUIRED.size() and item.acquired==ACQUIRED[copy-1]
				and item.seller==("Sam" if copy==7 else ""),"acquisition history "+item.id)
			row.append([item.id,item.product,item.condition,item.price,item.cost])
			price += item.price
			cost += item.cost
		await need(price==r.total and cost==r.cost,"line totals "+r.id)
		revenue += price
		gross += price-cost
		receipts.append(row)
	await need(revenue==d.revenue and gross==d.margin and d.receipts.size()==d.sold,
		"daily receipt reconciliation "+str(d.day))
	if d.day==2:
		await tap("page_Shift details")
		await tap("page_Receipt math")
		await reveal("$16.00 less $8.00 cost = $8.00 gross profit")
		await tap("page_Report")
	if d.day==7:
		sparse = false
		RenderingServer.render_loop_enabled = true
		RenderingServer.frame_post_draw.connect(probe)
		await frames(3)


func reveal(fragment: String):
	for label in s.hud.list.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and fragment in label.text:
			s.hud.scroll.ensure_control_visible(label)
			await frames(3)
			await present()
			print("READ ",label.text)
			return
	await need(false,"missing "+fragment)


func trade():
	if s.store.data.day!=2:
		await super.trade()
		return
	await tap("trade_")
	await tap("page_Market notes")
	await reveal("$23  •  First printing")
	await reveal("$59  •  Sealed")
	await tap("page_Trade-in")
	await tap("refuse_")
	await leave()


func verify_save():
	if original_reload:
		await restart()
	elif reload_scene:
		# The Web profile lock is already held. Detach the previous
		# listeners, camera and mixer and attach their replacements
		# synchronously, with no process or draw between the shops.
		var path = s.save_path
		s.free()
		s = Shop.instantiate()
		s.save_path = path
		root.add_child(s)
		await frames(5)
	if reload_scene:
		await present()
	var d = s.store.data
	# Compare the exact full-precision bytes used by Store._commit before
	# comparing both decoded copies. The live simulation clock has not
	# passed through the JSON reader and can differ by a floating-point ULP.
	var encoded = s.store._read(s.save_path)
	if not reload_scene:
		await need(encoded==JSON.stringify(d,"",false,true),"primary bytes "+str(d.day))
	var expected = s.store._parse(encoded)
	await need(expected and expected.cash==18500 and expected.day==d.day,"valid earned shop")
	for i in 2:
		var copy = Store.new()
		await need(copy.load_from(s.save_path) and copy.data==expected,"saved business "+str(d.day))
	for key in d:
		if d[key]==expected[key]: continue
		print("REHYDRATE ",key," ",type_string(typeof(d[key]))," -> ",type_string(typeof(expected[key])))
		await need(key=="clock" and d[key] is float and expected[key] is float
			and absf(d[key]-expected[key])<1e-12,"restored "+key)
	print("CHECKPOINT ",d.day," ",d.phase," ",d.cash," rent ",d.rent)
	await frames(3)


# Same 16x16 grayscale range threshold as the host. This samples the Godot
# backbuffer, not a native WKSnapshot. Readback is excluded from timing runs.
func probe():
	var img = root.get_texture().get_image()
	img.resize(16,16,Image.INTERPOLATE_BILINEAR)
	var low := 255
	var high := 0
	for y in 16:
		for x in 16:
			var light = int(img.get_pixel(x,y).get_luminance()*255)
			low = mini(low,light)
			high = maxi(high,light)
	probe_count += 1
	var active = is_instance_valid(s)
	if high-low<=12:
		blank += 1
		if active: blank_with_shop += 1
	print("PROBE ",Engine.get_process_frames()," ",Time.get_ticks_msec()," range ",high-low,
		" wall_ms ",JavaScriptBridge.eval("Date.now()"),
		" shop ",active," paused ",s.paused if active else null,
		" pending ",s.pending if active else null," input ",JavaScriptBridge.eval(
		"!document.hidden && !window.replayDisplayLost && !window.replayHoldInput"))


func decline():
	Engine.time_scale = 4
	s = opening_shop()
	s.store.data.seed = 174288
	s.touch = true
	root.add_child(s)
	await frames(12)
	await ready()
	await tap("page_Desk")
	await tap("page_Settings")
	await tap("setting_mute")
	var muted = Store.new()
	await need(muted.load_from(s.save_path) and muted.data.settings.mute and not s.sounds.room.playing,
		"mute saved and loop stopped")
	await tap("setting_mute")
	await need(s.sounds.room.playing and s.sounds.get_child_count()==3,"single resumed loop")
	await leave()
	await tap("receive_")
	await tap("pick_")
	for i in 5: await tap("adjust_1")
	await tap("stock_")
	await tap("open_")
	var d = s.store.data
	for i in 180:
		await process_frame
		if d.customers["day1-00"].decision=="decline": break
	await present()
	await need(d.customers["day1-00"].decision=="decline" and d.items["1"].price==2500
		and d.items["1"].location=="shelf" and d.cash==7500 and d.receipts.is_empty(),"Alex declines $25")
	print("PASS Alex declined $25, unpaid $75")


func movement():
	await present()
	var camera = s.shop.camera
	var start = camera.transform
	var pad = s.hud.pad.get_global_transform_with_canvas()*Vector2(48,48)
	var look = Vector2(root.size)*Vector2(.5,.35)
	finger(0,pad,true)
	finger(1,look,true)
	drag(0,pad,Vector2(0,-28))
	drag(1,look,Vector2(56,-10))
	await frames()
	await need(camera.position!=start.origin and camera.basis!=start.basis,"simultaneous move and look")
	s.set_page_hidden(true)
	s.set_page_hidden(false)
	finger(0,pad,false)
	finger(1,look,false)
	await need(not s.looking and not s.pending and s.hud.stick==Vector2.ZERO,"gesture reset")


func tray_delivery():
	await tap("stack_")
	await tap("adjust_-1")
	await tap("to_bay_")
	var d = s.store.data
	var p = s.shop.camera.unproject_position(s.Interior.slot_position(4))
	finger(2,p,true)
	s.set_page_hidden(true)
	s.set_page_hidden(false)
	finger(2,p,false)
	await frames()
	await need(d.carried=="1" and not s.shop.slots,"stale shelf release")
	# Place a shopper in front of the same destination, then clear it.
	var blocker = Node3D.new()
	s.crowd.add_child(blocker)
	blocker.position = s.shop.camera.position.lerp(s.Interior.slot_position(4),.5)
	blocker.position.y = 0
	s.crowd.actors["blocked"] = blocker
	await place(4)
	await need(d.carried=="1" and not s.shop.slots,"blocked shelf")
	s.crowd.actors.erase("blocked")
	blocker.queue_free()
	await place(4)
	await place(4)
	await need(d.carried=="2" and d.items["1"].slot==4,"occupied destination")
	for slot in [0,1,2,3,5]:
		await place(slot)


func controls(tray: bool):
	# Separate funded fixture. Carry the same six starter copies and a paid GX
	# into the supplier's January 23 assortment. No grant enters the week.
	Engine.time_scale = 4
	s = opening_shop()
	s.touch = true
	var st = s.store
	var d = st.data
	d.seed = 174288
	d.day = 22
	d.rep = 90
	d.cash = 100000
	d.opening_cash = d.cash
	for setting in ["left","large","contrast","slow"]:
		d.settings[setting] = tray
	await need(st.receive() and st.order("gx",1) and st.order("pad",1) and st.open() and st.close()
		and st.finalize() and st.advance(),"synthetic hardware delivery")
	root.add_child(s)
	await frames(12)
	await ready()
	await movement()
	await tap("receive_")
	var start := pressed
	if tray:
		await tray_delivery()
	else:
		for i in 6:
			await tap("pick_")
			if i==0: await tap("adjust_-1")
			await tap("stock_")
	await need(s.shop.slots.size()==6 and d.items["1"].price==1900 and
		d.items["1"].slot==(4 if tray else 0),"same $19 sticker on selected row")
	print("STOCK buttons ",pressed-start," slot taps ",8 if tray else 0)
	await tap("pick_")
	await need(d.carried=="7" and not st.fits(7,2),"GX cannot cross row")
	await tap("stock_")
	await need(st.capacity()==8 and st.occupied_spaces()==8 and d.items["7"].slot==6,"all eight spaces")
	# Fetch the spare paid pad via Stock after the last two spaces fill.
	await tap("page_Stock")
	await tap("pick_8")
	var full = button(s.hud,"stock_")
	await need(d.carried=="8" and full and full.disabled and full.text=="Racks full","full rack action")
	var before = d.items.duplicate(true)
	var center = full.get_global_transform_with_canvas()*(full.size/2)
	finger(2,center,true)
	finger(2,center,false)
	await frames()
	await need(d.carried=="8" and d.items==before and not s.pending,"full rack keeps pad in hand")
	await tap("put_")
	await tap("page_Desk")
	await tap("page_Supplier")
	await tap("filter_Gear")
	var cash = d.cash
	await tap("order_pad")
	await tap("pay_order_")
	await need(s.hud.scroll.scroll_vertical>0 and d.cash==cash-800,"one scrolled accessory")
	# The accidental-double-tap guard uses wall time, independent of game speed.
	while Time.get_ticks_msec()<=s.hud.repeat_until:
		await process_frame
	await tap("order_pad")
	await tap("pay_order_")
	await need(d.items["9"].product=="pad" and d.items["10"].product=="pad"
		and d.cash==cash-1600,"intentional repeat")
	await leave()
	var stock = d.items.duplicate(true)
	for id in ["rack","expand","remodel"]:
		await tap("page_Desk")
		await tap("page_Upgrades")
		if id!="rack": await tap("furniture_Expansion")
		if id=="remodel": await tap("furniture_remodel")
		await tap("preview_"+id)
		await tap("upgrade_"+id)
		await need(id in d.upgrades and st.capacity()==(16 if id=="rack" else 32)
			and d.items==stock,"preserve stock through "+id)
		print("CAPACITY ",st.capacity()," ",id)
	var copy = Store.new()
	await need(copy.load_from(s.save_path) and copy.data==d,"reopen remodeled shop")
	await present()
	print("PASS controls ","tray" if tray else "singles"," checks ",checks)
