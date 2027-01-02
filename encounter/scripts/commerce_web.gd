extends "res://scripts/services_web.gd"
## Accelerated setup stops before the quoted order, catalog, or failed close.
func run():
	var args = OS.get_cmdline_user_args()
	var route = args[0]
	var web = OS.has_feature("web")
	if web:
		if not await Store.new().acquire_web() or JavaScriptBridge.eval("localStorage.length") != 0:
			print("STOP expected clean shop")
			return
	else:
		root.size = Vector2i(402,778)
	s = Shop.instantiate()
	if not web: s.save_path = args[1]
	s.touch = true
	var d = s.store.data
	d.seed = 7
	if route=="rent":
		await need(s.store.save_to(s.save_path),"protected Day 1")
		await need(s.store.receive(),"unpack")
		for i in 6: await quiet()
		await need(s.store.save_to(s.save_path),"empty week")
	else:
		d.day = 2 if route=="orders" else 23
		d.rep = 4
		d.cash = 12700 if route=="orders" else 20000
		d.opening_cash = d.cash
		await need(s.store.receive(),"unpack")
	Engine.time_scale = 4
	root.add_child(s)
	await frames(12)
	while web and JavaScriptBridge.eval("window.replaySimulator && !window.replayWeekReady"):
		await process_frame
	d = s.store.data
	await need(not s.loading and not s.failed_save,"loaded")
	print("RUN ",route," seed ",d.seed," day ",d.day," cash ",d.cash)
	match route:
		"orders": await orders(d)
		"catalog": await catalog(d)
		"rent": await rent(d)
		_: await need(false,"unknown scenario")
	await need(not failures and not s.failed_save,"checkpoint")
	print("PASS services ",route," day ",s.store.data.day," cash ",s.store.data.cash)
	if not web: quit()


func visible_text(fragment):
	for label in s.hud.overlay.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and fragment in label.text:
			print("FRAME ",label.text)
			return true
	return false


func orders(d):
	await page("Supplier")
	var original = d.duplicate(true)
	for option in [["small",14,113],["used",69,58],["hardware",90,37]]:
		await tap("bundle_"+option[0])
		await tap("invest_"+option[0])
		await need(button(s.hud,"pay_order_").text=="Pay $%d"%option[1] and
			visible_text("$%d left"%option[2]),"visible quote")
		await tap("discard_")
		await need(d==original,"cancel without debit")
	await tap("invest_hardware")
	await tap("pay_order_")
	await need(d.cash==3700 and d.spent==9000 and d.items.size()==9 and
		d.items["7"].product=="fury" and d.items["9"].product=="pad" and
		d.items["7"].location=="box" and d.items["9"].location=="box" and
		d.items["8"].product=="gx" and d.items["8"].location=="transit" and
		d.items["8"].available_day==3,"split delivery")
	await leave()
	await tap("receive_")
	await need(d.items["7"].location=="backroom" and d.items["9"].location=="backroom","Fury and pad")
	await open_empty()
	await finish_shift()
	await tap("advance_")
	await need(d.items["8"].location=="box" and d.cash==3700,"prepaid arrival")
	await tap("receive_")
	await need(d.items["8"].location=="backroom","receive GX")


func orientation(wide):
	if OS.has_feature("web"):
		var direction = "landscape" if wide else "portrait"
		JavaScriptBridge.eval("if(window.replaySimulator) window.report('%s'); else window.rotateTo='%s';"%[direction,direction])
		var deadline := Time.get_ticks_msec()+30000
		while (root.size.x>root.size.y)!=wide or JavaScriptBridge.eval("window.replayHoldInput"):
			await need(Time.get_ticks_msec()<deadline,"rotate "+direction)
			await process_frame
	else:
		root.size = Vector2i(778,402) if wide else Vector2i(402,778)
	await frames(8)
	print("FRAME rotated ",root.size)


func catalog(d):
	await page("Supplier")
	await tap("filter_Zip")
	var early = button(s.hud,"order_comet")
	await need(s.hud.supplier_filter=="Zip" and early and early.disabled,"locked before launch")
	s.hud.scroll.ensure_control_visible(early)
	await frames(4)
	press_button(early.get_global_transform_with_canvas()*(early.size/2))
	await frames(4)
	await need(d.cash==20000 and not s.hud.supplier.reviewing,"no early order")
	for wide in [true,false]:
		await orientation(wide)
		var locked = button(s.hud,"order_comet")
		print("FRAME filter ",s.hud.supplier_filter," locked ",locked and locked.disabled," cash ",d.cash," copies ",d.items.size())
		await need(s.hud.supplier_filter=="Zip" and locked and locked.disabled and
			d.cash==20000 and d.items.size()==6,"rotate preserves selection and stock")
	await tap("filter_Gear")
	await tap("order_pad")
	var pay = button(s.hud,"pay_order_")
	var point = pay.get_global_transform_with_canvas()*(pay.size/2)
	press_button(point)
	press_button(point)
	await frames(8)
	await need(s.hud.scroll.scroll_vertical>0 and d.cash==19200 and d.items.size()==7 and
		d.items["7"].product=="pad","rapid payment once")
	print("TAP double pay $8 once")
	while Time.get_ticks_msec()<=s.hud.repeat_until: await process_frame
	await tap("order_pad")
	await tap("pay_order_")
	await need(d.cash==18400 and d.items.size()==8 and d.items["8"].product=="pad","intentional second order")


func rent(d):
	await need(d.day==7 and d.cash==7500,"insolvent setup")
	await open_empty()
	for i in 1000:
		if button(s.hud,"close_"): break
		if button(s.hud,"trade_"):
			await tap("trade_")
			await tap("refuse_")
			await leave()
		await frames(2)
	await tap("close_")
	for i in 600:
		if button(s.hud,"finalize_"): break
		await process_frame
	await tap("finalize_")
	await need(d.phase=="bankrupt" and d.rent==15000 and visible_text("$150 rent unpaid"),"unpaid rent")
	await tap("page_Replay week")
	await need(d.phase=="bankrupt","confirm before restart")
	await tap("retry_week_confirm")
	d = s.store.data
	await need(d.day==1 and d.seed==7 and d.cash==7500 and d.items.size()==6 and
		d.receipts.is_empty() and s.hud.count_at("box")==6,"protected morning")
	await tap("receive_")
	await tap("pick_")
	await tap("stock_")
	await tap("open_")
	for i in 500:
		if d.queue and d.customers[d.queue.front()].settled: break
		await process_frame
	await serve()
	await need(d.cash==9500 and d.receipts.size()==1 and d.receipts[0].lines[0].id=="1","first resale")
