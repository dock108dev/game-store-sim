class_name ReplayWeekWeb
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
var receipts := []
var sparse := false
var reload_scene := false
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
	reload_scene = "--reload" in args
	out = "user://"
	print("RUN ", Engine.get_version_info().string, " ", root.size, " audio ", AudioServer.get_driver_name(), " ", args)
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
	await need(probe_count>1 and (reload_scene or blank==0),"continuous visible advance")
	print("PASS Day 8 $185, receipts ",receipts.size()," blank ",blank,"/",probe_count," checks ",checks)


# Slow software renderers can omit draws while waiting for a shopper or a walk.
# Draw before every click and shelf tap. Always draw the full Day 7/8 transition.
func present():
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await process_frame
	if sparse: RenderingServer.render_loop_enabled = false
	while JavaScriptBridge.eval("window.replayHoldInput && !window.replayDisplayLost"):
		await process_frame
	await need(JavaScriptBridge.eval("!window.replayDisplayLost && !document.hidden") and not s.paused,"display available")


func ready():
	while JavaScriptBridge.eval("location.protocol==='replay:' && !window.replayWeekReady"):
		await process_frame
	await need(s.store.data.seed==174288 and not s.failed_save,"fresh seeded profile")
	print("READY ",root.size," HUD ",s.hud.size," scale ",s.hud.get_global_transform_with_canvas().get_scale())


func click(cmd: String):
	await present()
	var b = button(s.hud,cmd)
	await need(b!=null,"visible "+cmd)
	var bounds = b.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,b.size)
	var css_scale = JavaScriptBridge.eval("document.getElementById('canvas').getBoundingClientRect().width") / root.size.x
	print("BOUNDS ",cmd," ",bounds," CSS ",bounds.size*css_scale)
	await need(minf(bounds.size.x,bounds.size.y)*css_scale>=43.99,"44 CSS pixel control "+cmd)
	if s.store.data.day==1: s.cue = ""
	await super.click(cmd)
	if s.store.data.day==1:
		var expected = {"trade_":"trade","offer_800":"offer","purchase_":"purchase",
			"scan_day1-00":"scan","sale_day1-00":"receipt"}.get(cmd,"")
		if expected:
			await need(s.cue==expected,"feedback "+cmd)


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
	for r in d.receipts:
		var row = [r.id,r.name]
		var price := 0
		var cost := 0
		for item in r.lines:
			row.append([item.id,item.product,item.condition,item.price,item.cost])
			price += item.price
			cost += item.cost
		await need(price==r.total and cost==r.cost,"line totals "+r.id)
		receipts.append(row)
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
	if reload_scene: await restart()
	var d = s.store.data
	for i in 2:
		var copy = Store.new()
		await need(copy.load_from(s.save_path) and copy.data==d,"saved business "+str(d.day))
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
	if high-low<=12: blank += 1
	print("PROBE ",Engine.get_process_frames()," ",Time.get_ticks_msec()," range ",high-low,
		" shop ",is_instance_valid(s)," visible ",JavaScriptBridge.eval("!document.hidden && !window.replayDisplayLost"))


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
