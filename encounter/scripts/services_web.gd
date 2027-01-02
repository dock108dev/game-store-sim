extends "res://first_person/test_week_input.gd"
## Test-only, fixed-step, accelerated control runs. Model setup ends before the scene opens.
const Store = preload("res://first_person/store.gd")


func run():
	var args = OS.get_cmdline_user_args()
	var route = args[0]
	var web = OS.has_feature("web")
	if web:
		if not await Store.new().acquire_web() or (route not in ["refund","repair"] and JavaScriptBridge.eval("localStorage.length") != 0):
			print("STOP expected a fresh disposable profile")
			return
	else:
		root.size = Vector2i(402,778)
	s = Shop.instantiate()
	if not web: s.save_path = args[1]
	s.touch = true
	var d = s.store.data
	d.seed = 9
	match route:
		"trade":
			d.upgrades = ["bench","mat"]
		"staff":
			d.rep = 40
			d.cash = 35000
			d.opening_cash = d.cash
			await need(s.store.receive(),"seed backroom")
			for i in 6:
				await quiet()
		"flight":
			d.day = 19
			d.cash = 32000
			d.opening_cash = d.cash
			await need(s.store.receive() and s.store.order("zip",1),"seed Zip")
			await quiet()
			await need(s.store.order("turbo",1) and s.store.receive(),"seed launch cartridge")
		"booking":
			var data = JavaScriptBridge.eval("window.bookingFixture") if web else FileAccess.get_file_as_string(args[2])
			s.store.data = s.store._parse(data)
	Engine.time_scale = 4
	root.add_child(s)
	await frames(12)
	while web and JavaScriptBridge.eval("window.replaySimulator && !window.replayWeekReady"):
		await process_frame
	d = s.store.data
	await need(not s.failed_save and not s.loading,"loaded shop")
	print("RUN ",route," seed ",d.seed," day ",d.day," cash ",d.cash," ",root.size)
	match route:
		"trade": await sell(d)
		"refund": await refund(d)
		"repair": await repair(d)
		"flight": await flight(d)
		"staff": await staff(d)
		"booking": await booking(d)
		_: await need(false,"unknown route")
	await frames(4)
	var cold = Store.new()
	await need(not failures and not s.failed_save and cold.load_from(s.save_path) and cold.data.cash==d.cash,"durable shop")
	print("PASS services ",route," day ",d.day," cash ",d.cash," checks ",checks)
	if not web: quit()


func quiet():
	await need(s.store.open() and s.store.close() and s.store.finalize() and s.store.advance(),"fixture shift")


func shot(label: String):
	print("FRAME ",label," day ",s.store.data.day," cash ",s.store.data.cash)


func click(cmd: String):
	if OS.has_feature("web"):
		await RenderingServer.frame_post_draw
		while JavaScriptBridge.eval("window.replayHoldInput && !window.replayDisplayLost"):
			await process_frame
		await need(JavaScriptBridge.eval("!document.hidden && !window.replayDisplayLost") and not s.paused,"visible game")
	# Replay the same pointer after the panel closes. A queued second
	# confirmation must neither restore more credit nor pay out again.
	var target = button(s.hud,cmd)
	var location = target.get_global_transform_with_canvas()*(target.size/2)
	await super.click(cmd)
	if cmd.begins_with("refund_"):
		press_button(location)
		await frames(4)
		print("TAP repeated refund position")


func read_label(text: String):
	for label in s.hud.list.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and text in label.text:
			s.hud.scroll.ensure_control_visible(label)
			await frames(3)
			var center = label.get_global_transform_with_canvas()*(label.size/2)
			await need(root.get_visible_rect().has_point(center),"readable "+text)
			print("READ ",text)
			return
	await need(false,"missing "+text)


func page(name: String):
	await tap("page_Desk")
	await tap("page_"+name)


func open_empty():
	await tap("open_")
	await tap("open_empty")


func finish_shift():
	var d = s.store.data
	for i in 1000:
		if d.queue and d.customers[d.queue.front()].settled:
			var id = d.queue.front()
			var before = d.cash
			await tap("scan_"+id)
			await need(d.cash==before and s.scan_ready(),"unpaid scan")
			await tap("sale_"+id)
			print("RECEIPT ",JSON.stringify(d.receipts.back()))
		elif button(s.hud,"trade_"):
			await tap("trade_")
			await tap("refuse_")
			await leave()
		elif button(s.hud,"close_"):
			await tap("close_")
		elif button(s.hud,"finalize_"):
			await tap("finalize_")
			break
		await frames(2)
	await need(d.phase=="report","shift closed")


func sell(d):
	await tap("receive_")
	await tap("pick_")
	for i in 5: await tap("adjust_1")
	await tap("stock_")
	await tap("open_")
	for i in 200:
		if button(s.hud,"trade_"): break
		await process_frame
	await need(d.customers["day1-00"].decision=="decline" and d.items["1"].price==2500
		and d.items["1"].location=="shelf" and d.cash==7500 and not d.receipts,"Alex refused #1")
	await tap("trade_")
	await tap("offer_800")
	await tap("credit_")
	await need(d.cash==7500 and d.service.balances.Sam==960 and d.service.credit_units["7"]==960,"issued credit")
	await finish_shift()
	await tap("advance_")
	await page("Stock")
	await tap("pick_1")
	await tap("suggest_")
	await tap("adjust_-1")
	await tap("stock_")
	await page("Stock")
	await tap("pick_3")
	await tap("stock_")
	await tap("open_")
	await finish_shift()
	await paid(d)


func paid(d):
	await need(d.day==2 and d.phase=="report" and d.cash==9840 and d.receipts.size()==2,"Day 2 tender")
	var first = d.receipts[0]
	await need(first.name=="Devon" and first.lines[0].id=="1" and first.total==1900 and not d.items.has("1"),"later sale #1")
	var line = d.service.sales["3"]
	await need(line.buyer=="Sam" and line.price==1400 and line.credit==960 and line.cash_paid==440
		and d.service.balances.Sam==0 and not d.items.has("3"),"split tender #3")


func refund(d):
	await paid(d)
	await tap("advance_")
	await page("Service desk")
	var ticket = "3|"+d.service.sales["3"].receipt
	await tap("review_return_"+ticket)
	await need(d.cash==9840 and not d.service.refunds,"review before refund")
	await read_label("Pay back $4.40 cash")
	await read_label("Restore $9.60 store credit")
	await tap("refund_"+ticket)
	await refunded(d)
	await page("Service desk")
	await read_label("Sam • $9.60")


func refunded(d):
	await need(d.day==3 and d.cash==9400 and d.service.balances.Sam==960 and d.service.refunds==1400
		and d.service.credit_restored==960 and not d.service.sales.has("3") and d.items["3"].location=="quarantine"
		and d.items["3"].product=="orbit" and d.items["3"].seller=="Sam","refund cash, credit and original copy")


func repair(d):
	await refunded(d)
	await page("Service desk")
	await need(not button(s.hud,"review_return_3|day2-04"),"no duplicate refund")
	await leave()
	await page("Stock")
	await need(button(s.hud,"pick_3").disabled,"quarantine blocks sale")
	await leave()
	for i in 3:
		await open_empty()
		await tap("page_Close")
		await tap("close_")
		await finish_shift()
		await tap("advance_")
	await page("Service desk")
	await tap("repair_3")
	await need(d.cash==9200 and d.service.parts==200 and d.service.jobs["3"].ready==7,"one cleaning kit")
	await page("Service desk")
	await need(not button(s.hud,"repair_3") and button(s.hud,"retest_3").disabled,"no early retest or second kit")
	await leave()
	await open_empty()
	await tap("page_Close")
	await tap("close_")
	await finish_shift()
	await tap("advance_")
	await page("Service desk")
	await tap("retest_3")
	await need(d.items["3"].condition=="fair" and d.items["3"].cost==700 and d.service.jobs.is_empty(),"retested")
	await page("Stock")
	await tap("pick_3")
	await tap("stock_")
	await tap("open_")
	for i in 1000:
		if d.queue and d.customers[d.queue.front()].settled: break
		await frames(2)
	await need(not d.queue.is_empty(),"buyer for repaired Orbit")
	var id = d.queue.front()
	await tap("scan_"+id)
	await need(d.cash==9200 and not d.receipts,"unpaid repaired Orbit")
	await tap("sale_"+id)
	print("RECEIPT ",JSON.stringify(d.receipts.back()))
	var sale = d.receipts[0]
	await need(d.cash==10040 and d.receipts.size()==1 and sale.lines[0].id=="3" and not d.items.has("3")
		and sale.name=="Devon" and sale.total==840 and sale.cost==700 and sale.lines[0].condition=="fair","repaired copy sold")


func staff(d):
	await page("Upgrades")
	await tap("furniture_Service")
	await tap("hire_")
	await need(d.clerk and d.cash==33800 and d.spent==1200,"single wage")
	await leave()
	await open_empty()
	await finish_shift()
	var book = d.books.back()
	print("REPORT ",JSON.stringify(book)," moved ",d.restocked)
	await need(d.restocked==6 and book.wages==1200 and book.rent==15000 and book.opening==35000
		and book.closing==20200 and d.cash==20200 and book.sales==1400 and d.items.size()==5
		and d.receipts[0].lines[0].id=="3","clerk ledger")
	for id in ["1","2","4","5","6"]:
		await need(d.items[id].location=="shelf" and d.items[id].slot==int(id)-1,"restocked #"+id)
	await tap("advance_")
	await page("Weekly books")
	await need(not d.clerk and not d.restocked,"shift expired")
	await read_label("Wages $12")
	await read_label("Cash $350 to $202")


func flight(d):
	await page("Handhelds")
	await tap("handheld_finch")
	var game = s.demo
	await need(game!=null,"challenge")
	press_button(game.launch.get_global_transform_with_canvas()*(game.launch.size/2))
	for i in 900:
		if not game.running: break
		if game.progress>=.58 and game.hits.size()==game.gate:
			press_button(game.launch.get_global_transform_with_canvas()*(game.launch.size/2))
		await process_frame
	await need(d.handheld.best==12 and d.handheld.rematch==21,"12 rings")
	press_button(game.leave.get_global_transform_with_canvas()*(game.leave.size/2))
	await frames(4)
	await leave()
	await page("Personal collection")
	await tap("collect_8")
	await leave()
	await page("Stock")
	await need(button(s.hud,"pick_8").disabled and d.items["8"].location=="collection","kept Turbo Finch cannot be stocked")
	await leave()
	await page("Handhelds")
	await read_label("12/12")


func booking(d):
	await need(d.day==66 and d.cash==6960 and not d.demo and not d.event,"earned unbooked morning")
	await page("Race nights")
	await tap("setup_demo_")
	await need(d.demo==["104","44"] and d.cash==6960,"first booth")
	await tap("book_cup")
	await need(d.demo==["104","44","193","195"] and d.booked==12 and d.event=="cup" and d.cash==960,"$60 cup, 12 entries")
	await page("Race nights")
	await need(not button(s.hud,"book_cup"),"booking locked")
	await read_label("12 racers")
