extends "res://first_person/test_league.gd"
## Two Godot processes. Test files stand in for spoken callouts. Only the
## shipping socket can deliver selections, advance the turn or settle a shop.
const Game = preload("res://first_person/toast_patrol.gd")
const Link = preload("res://first_person/toast_link.gd")
const LOCAL := "127.0.0.1"
var game
var session: String
var payouts := 0
var deadline: int


func _initialize():
	run.call_deferred()


func run():
	shop = Store.new()
	var args := OS.get_cmdline_user_args()
	if "--guest" in args:
		session = args[-1]
		await play_guest("--rally" in args)
	else:
		for address in ["example.com","::1","0.0.0.0","172.32.1.2","8.8.8.8","10.1.2.03"]:
			check(not Link.local_address(address),"Decline non-LAN or ambiguous destinations")
		for rally in [false,true]:
			await play_host(rally)
		print("Linked play ",checks," checks, ",failures," failures")
	quit(int(failures > 0))


func _process(_delta):
	if deadline and Time.get_ticks_msec() > deadline:
		push_error("Linked test timed out")
		quit(1)


func begin(rally: bool, hosting: bool):
	deadline = Time.get_ticks_msec() + 20000
	game = Game.new()
	game.rally = rally
	game.hosting = hosting
	game.completed.connect(settle)
	root.add_child(game)


func settle(score: int):
	payouts += 1
	check(game.hosting and score == 5,"One deliberate missed pair")
	check(shop.finish_event() if game.rally else shop.finish_toast(score),"Settle host only")


func speak(key: String, value: int):
	var file := FileAccess.open(session + key,FileAccess.WRITE)
	file.store_32(value)
	file.close()


func listen(key: String) -> int:
	while true:
		if FileAccess.file_exists(session + key):
			var file := FileAccess.open(session + key,FileAccess.READ)
			if file and file.get_length() == 4:
				return file.get_32()
		await process_frame
	return 0


func play_guest(rally: bool):
	begin(rally,false)
	var pin := str(await listen("pair"))
	var mismatch := Link.new(not rally)
	check(mismatch.join(LOCAL,pin),"Try the other game")
	while mismatch.peer:
		mismatch.poll()
		check(not mismatch.playing,"Game mismatch rejected")
		await process_frame
	game.address.text = LOCAL
	game.pin.text = "111111" if pin != "111111" else "222222"
	game.start.pressed.emit()
	while game.link.peer:
		check(not game.link.playing,"Wrong code rejected")
		await process_frame
	game.pin.text = pin
	game.start.pressed.emit()
	await six_pairs()
	check(payouts == 0 and shop.data.cash == 7500,"Guest business unchanged")
	speak("done",int(failures == 0))


func six_pairs():
	var link = game.link
	var mine := "host" if game.hosting else "guest"
	var theirs := "guest" if game.hosting else "host"
	for turn in 6:
		while not link.playing or link.served < turn:
			await process_frame
		if turn == 2:
			# Replay the previous turn across the real link. The interrupted
			# pair cannot pay or advance, and the next guest resumes at two.
			if not game.hosting:
				link.peer.put_data(PackedByteArray(link.magic + [Link.PICK,1,1,0,0]))
			while link.playing:
				await process_frame
			if game.hosting:
				resume()
				check(payouts == 0 and (shop.event_active() if game.rally else shop.data.handheld.gear.size() == 5),
						"Disconnect keeps the booking unpaid")
				speak("ready",1)
			else:
				await listen("ready")
				game.start.pressed.emit()
			while not link.playing:
				await process_frame
			check(link.served == 2 and link.points == 2,"Resume both screens at the same turn")
		speak(mine+str(turn),link.hint)
		var choice := await listen(theirs+str(turn))
		if turn == 3 and not game.hosting:
			choice = choice % 3 + 1
		var button = game.choices.get_child(choice-1)
		while button.disabled:
			await process_frame
		button.pressed.emit()
		button.pressed.emit()
	while link.served < 6:
		await process_frame
	check(link.points == 5 and game.result.visible,"Both endpoints see 5 of 6")


func play_host(rally: bool):
	payouts = 0
	if rally:
		prepare(52,2)
		check(shop.assign_demo() and shop.schedule_event("lan"),"Pay for a real second booth league")
		check(shop.open() and shop.close() and shop.event_active(),"Finish the shift")
	else:
		path = "user://toast-%d.json" % Time.get_ticks_usec()
		shop.data.day = 23
		shop.data.cash = 50000
		shop.data.opening_cash = shop.data.cash
		check(shop.order("zip",2) and shop.order("link",1) and shop.receive(),"Order two Zips and a lead")
		check(shop.open() and shop.close() and shop.finalize() and shop.advance(),"Reach launch day")
		check(shop.order("toast",2) and shop.receive() and shop.reserve_toast(),"Reserve actual stock")
	resume()
	var gear: Array = (shop.data.demo if rally else shop.data.handheld.gear).duplicate()
	for unit in gear:
		check(not shop.pick(unit),"Unavailable while linked")
	var before: int = shop.data.cash
	var payout: int = shop.event_price("lan",shop.data.booked) if rally else 600
	var talk := DirAccess.create_temp("toast-test")
	session = talk.get_current_dir().path_join("turn-")
	begin(rally,true)
	while game.addresses.front() != LOCAL:
		game.setup.get_child(0).pressed.emit()
	game.start.pressed.emit()
	check(game.link.server.is_listening(),"Host on loopback only")
	speak("pair",int(game.link.code))
	var child := OS.create_process(OS.get_executable_path(),["--headless","--path",
			ProjectSettings.globalize_path("res://"),"--script","res://first_person/test_toast_link.gd",
			"--","--guest","--rally" if rally else "--toast",session])
	check(child > 0,"Launch independent guest")
	await six_pairs()
	check(await listen("done") == 1,"Guest confirmed final score")
	while OS.is_process_running(child):
		await process_frame
	check(payouts == 1 and not game.link.server.is_listening(),"One completion and listener closed")
	game.free()
	resume()
	check(not (shop.finish_event() if rally else shop.finish_toast(5)) and shop.data.cash == before + payout,
			"Reload and reject duplicate settlement")
	if rally:
		check(shop.finalize() and shop.advance(),"Collect after-hours gear")
	for unit in gear:
		check(shop.data.items[unit].location == "backroom","Returned exact equipment")
	print("GX" if rally else "Toast"," 5/6 • paid ",payout," cents once • returned ",gear.size()," units")
	var unit: String = gear[1]
	if rally:
		check(shop.order("street",1) and shop.receive(),"Stock Tuesday’s launch")
		unit = str(shop.data.next_id-1)
	var price: int = shop.catalog[shop.data.items[unit].product].reference
	before = shop.data.cash
	check(shop.pick(unit) and shop.price(price) and shop.stock(0) and shop.open(),"Display launch stock")
	Visitors.new(shop).step(60.0)
	check(not shop.data.queue.is_empty(),"Launch customer arrives")
	if shop.data.queue:
		var buyer = shop.data.queue.front()
		check(shop.scan(buyer) and shop.sale(buyer) and not shop.sale(buyer),"One ordinary checkout")
		resume()
		check(shop.data.cash == before + price and not shop.data.items.has(unit),"Keep payment and sold ID")
		print(shop.data.customers[buyer].name," paid ",price," cents for #",unit," after play")
