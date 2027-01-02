extends "res://first_person/test_tray.gd"
## Rendered week. Use --fixed-fps 30. All transactions use visible controls.
var out := ""
var total := 0
var sold := 0
var missed := 0
var margin := 0
var pressed := 0

func shot(label: String):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("%02d-" % s.store.data.day + label + ".png"))

func need(ok: bool, why: String):
	check(ok, why)
	if not ok:
		print("STOP ",why," ",s.store.data.day," ",s.hud.page," ",s.store.error)
		quit(1)
		await process_frame

func button(node, cmd: String):
	if node==s.hud and s.hud.page and is_instance_valid(s.hud.overlay):
		return super.button(s.hud.overlay,cmd)
	return super.button(node,cmd)

func press_button(center: Vector2):
	if not OS.has_feature("web") or not JavaScriptBridge.eval("!!window.replayInterrupted"):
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


func tap(cmd: String):
	await frames(2)
	var b = button(s.hud,cmd)
	if not b or b.disabled:
		await shot("missing-"+cmd)
		await need(false,"missing or disabled "+cmd)
		return
	if is_instance_valid(s.hud.scroll) and s.hud.scroll.is_ancestor_of(b):
		s.hud.scroll.ensure_control_visible(b)
		await frames(3)
	print("TAP ",s.store.data.day," ",cmd," ",b.text)
	pressed += 1
	await click(cmd)
	await need(not failures and not s.failed_save, "click or save "+cmd)

func leave():
	for n in 3:
		if not s.hud.page: return
		await tap("back_")
	await need(s.hud.page=="","return to floor")

func order(items: Array):
	await tap("page_Desk")
	await tap("page_Supplier")
	await shot("supplier")
	for id in items:
		var previous = s.store.data.cash
		await tap("invest_hardware" if id=="hardware" else "order_"+id)
		await tap("pay_order_")
		await need(s.store.data.cash<previous,"purchase "+id)
	await leave()

func display():
	var d = s.store.data
	if s.hud.count_at("box"): await tap("receive_")
	if button(s.hud,"stack_"):
		await tap("stack_")
		await tap("to_bay_")
		await shot("tray")
		while d.carried and s.store.free_slot()>=0:
			var id = d.carried
			var slot = s.store.free_slot()
			if d.day == 2 and id == "7": await shot("held-blair")
			await place(slot)
			print("PLACED ", id," ",d.items[id].product," ",d.items[id].price," at ",d.items[id].slot)
			await need(d.items[id].slot==slot,"tray slot")
		if d.carried: await tap("put_")
	elif button(s.hud,"pick_"):
		await tap("pick_")
		if s.store.free_slot()>=0:
			await tap("stock_")
			await need(not d.carried,"guided placement")
		else:
			await tap("put_")
	await shot("stocked")

func pin(who: String):
	await tap("page_Desk")
	await tap("page_Requests")
	await tap("pin_"+who)
	await need(s.store.data.hold.get("name")==who,"hold "+who)
	await leave()

func trade():
	await tap("trade_")
	var d = s.store.data
	await shot("trade")
	if d.day == 1:
		await tap("pin_Blair")
		await shot("blair-promised")
		var before = d.cash
		await tap("offer_672")
		await need(d.seller.status=="counter" and d.cash==before,"Sam counters without payment")
		await tap("offer_800")
		await need(d.seller.status=="accepted" and d.seller.accepted==800 and d.cash==before,"$8 agreement only")
		await shot("accepted")
		await tap("purchase_")
		await need(d.cash==before-800 and d.hold.get("unit")=="7" and d.items["7"].cost==800,"Blair's #7")
	else:
		await tap("refuse_")
	await leave()

func serve():
	var d = s.store.data
	var id = d.queue.front()
	var buyer = d.customers[id]
	var before = d.cash
	if d.day==2 and buyer.name=="Blair": await shot("waiting-blair")
	if buyer.name == "Jo":
		await tap("page_Customer")
		await shot("jo")
		await leave()
	var basket = buyer.basket.duplicate()
	var count = d.receipts.size()
	for i in basket.size():
		await tap("scan_"+id)
	await need(before==d.cash and d.receipts.size()==count and s.scan_ready(),"unpaid scan")
	if d.day<4 or d.day==8: await shot("scan-"+buyer.name)
	await tap("sale_"+id)
	await need(d.cash==before+buyer.offer and d.receipts.size()==count+1,"charged once")
	var receipt = d.receipts.back()
	print("RECEIPT ",JSON.stringify(receipt))
	await need(receipt.lines.map(func(line): return line.id)==basket
		and basket.all(func(unit): return not d.items.has(unit)),"sold basket leaves inventory")
	if d.day==1 and buyer.name=="Alex":
		await need(d.cash==9500,"first sale")
	if d.day==2 and buyer.name=="Blair":
		await need(receipt.lines[0].id=="7" and receipt.total==1600,"held used copy sold")
		await pin("Casey")
	if d.day==3 and buyer.name=="Casey":
		await need(receipt.lines.size()==2 and receipt.total==12800 and receipt.cost==7600,"set and pad")
		await pin("Dee")

func run():
	root.size = Vector2i(390,844)
	var args := OS.get_cmdline_user_args()
	var replay := 0
	if args.size():
		if args.size()!=2 or args[0]!="--seed" or not args[1].is_valid_int() or int(args[1])<1 or int(args[1])>999999:
			push_error("Expected --seed 1 through 999999")
			quit(1)
			return
		replay = int(args[1])
	var base := OS.get_environment("RJ_WEEK_OUTPUT")
	if not base: base = ProjectSettings.globalize_path("res://.godot")
	out = base.path_join("input-week-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	if not out.is_absolute_path() or DirAccess.make_dir_absolute(out)!=OK:
		push_error("Expected a fresh disposable output path")
		quit(1)
		return
	print("OUTPUT ",out)
	await play_week(replay)


func opening_shop():
	return Shop.instantiate()


func play_week(replay: int):
	Engine.time_scale = 4
	s = opening_shop()
	# Optional replay selects only visitor randomness before first save.
	if replay: s.store.data.seed = replay
	s.touch = true
	s.save_path = out.path_join("business.json")
	root.add_child(s)
	await frames(12)
	print("SEED ",s.store.data.seed)
	await need(s.store.data.cash == 7500 and s.hud.count_at("box") == 6 and not s.shop.slots,"starter business")
	await shot("empty")
	for day in range(1,9):
		var d = s.store.data
		await need(d.day==day and d.phase=="prep","new morning")
		match day:
			2:
				await order(["hardware"])
				await need(d.cash==3700,"Thursday cart")
			3: await order(["av"])
			4: await order(["signal","card","curb"])
			6: await order(["rally"])
			7: await order(["street"])
			8: await order(["glass"])
		await display()
		if day==1: await need(s.shop.slots.size()==6,"six cases on the starting bay")
		if day==2: await need(d.items["7"].price==1600 and d.items["4"].price==2000,"used versus new")
		if day==3 and not OS.has_feature("web"):
			root.size = Vector2i(1024,700)
			await frames(8)
		await tap("open_")
		await need(d.phase=="open","admission")
		for i in 800:
			await frames(2)
			if d.queue and d.customers[d.queue.front()].settled:
				await serve()
				if day==8:
					await shot("new-sale")
					print("NEXT SALE ",d.cash, " CHECKS ", checks, " FAILURES ",failures)
					quit(int(failures>0))
					return
			elif button(s.hud,"trade_"):
				await trade()
			elif button(s.hud,"close_"):
				await tap("close_")
			elif button(s.hud,"finalize_"):
				await tap("finalize_")
				break
		await need(d.phase=="report","closed and solvent")
		await need(d.rent==(15000 if day==7 else 0),"Tuesday rent")
		await shot("report")
		total += d.revenue
		margin += d.margin
		sold += d.sold
		missed += d.missed
		print("REPORT day ",day," sold ",d.sold," missed ",d.missed," revenue ",d.revenue," margin ",d.margin," cash ",d.cash," rep ",d.rep," rent ",d.rent," kept ",d.kept," broken ",d.broken)
		if day==1: await need(d.cash==12700,"$127 till")
		if day==7:
			var balance = d.cash
			await verify_save()
			await need(s.store.data.cash==balance and s.store.data.phase=="report","rent reload")
			print("WEEK ",total," margin ",margin," sold ",sold," missed ",missed," taps ",pressed)
		await tap("advance_")
		if day==7:
			var expected = s.store.data.cash
			await verify_save()
			await need(s.store.data.cash==expected and s.store.data.day==8,"next-morning reload")
			if OS.has_feature("web"): return # Continue in the ordinary export.
	await need(false,"day eight sale missing")


func verify_save():
	await restart()
