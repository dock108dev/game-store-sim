extends SceneTree
## Synthetic prep state on an isolated save. Previewing locked fixtures must
## never install furniture, reserve merchandise or affect a later purchase.
const Shop = preload("res://first_person/shop.tscn")
const Preview = preload("res://first_person/preview.gd")
const Store = preload("res://first_person/store.gd")
var failures := 0


func _initialize():
	call_deferred("run")


func check(ok: bool, reason: String):
	if not ok:
		push_error(reason)
		failures += 1


func click(button: Button):
	var p := button.get_global_transform_with_canvas() * (button.size / 2)
	check(root.get_visible_rect().has_point(p), "The buy control is on screen")
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = p
		root.push_input(event,true)


func run():
	var game = Shop.instantiate()
	game.save_path = "user://preview-%d.json" % Time.get_ticks_usec()
	root.add_child(game)
	var store: Store = game.store
	var d := store.data
	d.rep = 1
	check(store.receive() and store.pick("1") and store.price(1900) and store.stock(4),
		"One priced unit on the floor")
	check(store.pick("2"),"Second case in hand")
	game.refresh()
	game.shop.flip()
	game.shop.camera.position = Vector3(.41,1.59,1.03)
	var room = game.shop.room
	var camera = game.shop.camera
	var transform: Transform3D = camera.transform
	var held = game.shop.held
	var snapshot := d.duplicate(true)
	var preview: Preview = game.preview
	game.act("page","Upgrades")
	await game.shop.turn.finished
	check(not preview.start(game,"unknown"),"Reject unknown preview")
	for key in store.upgrades:
		game.act("preview",key)
		check(preview.id == key and game.hud.page=="Preview","Preview "+key)
		var first := preview.model
		game.act("preview",key)
		game.act("upgrade","other")
		check(first == preview.model,"No duplicate scene or stale purchase")
		check(not game.shop.visible and first.camera.current,"Only preview on screen")
		check(first.slots == game.shop.slots and first.tray == game.shop.tray,"Actual stock only")
		check(store.capacity()==8 and game.shop.room == room and not game.shop.targets.has("rack1"),
			"Live floor and reach untouched")
		if key == "booth":
			check(first.targets.has("booth") and first.targets.has("demo"),"Show both cabinets")
			for size in [Vector2i(390,844),Vector2i(1100,680)]:
				root.size = size
				game.resize()
				await process_frame
				check(first.camera.current and d == snapshot,"Resize keeps preview and shop")
				var locked: Button = game.hud.overlay.find_child("upgrade_booth",true,false)
				check(locked.disabled,"Missing prerequisites disable purchase")
				click(locked)
				check(preview.id == "booth","Disabled purchase stays in preview")
			check(store.save_to(game.save_path),"Checkpoint during preview")
			var copy := Store.new()
			check(copy.load_from(game.save_path) and copy.data == snapshot,
				"Reopen without preview purchases")
			game.act("flip","")
			game.act("page","Stock")
			check(game.hud.page=="Preview" and game.shop.flipped,"Stale inputs are ignored")
		game.act("back","")
		check(game.hud.page=="Upgrades","Return to catalog")
		preview.cancel(game)
		check(d == snapshot and not preview.id and not is_instance_valid(first),"Cancel "+key)
		check(game.shop.visible and camera.current and camera.transform == transform,"Restore viewpoint")
		check(game.shop.flipped and game.shop.held == held,"Keep flipped case")
	game.act("preview","posters")
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not preview.id and camera.current and game.hud.page=="Upgrades","Pause cancels without purchase")
	game.act("preview","posters")
	await process_frame
	var buy: Button = game.hud.overlay.find_child("upgrade_posters",true,false)
	check(not buy.disabled, "Posters are affordable")
	click(buy)
	check(not preview.id and d.cash == 6700, "Purchase through the preview")
	game.act("upgrade","posters")
	check(not preview.id and game.shop.visible and d.upgrades == ["posters"],"Only one purchase")
	check(not preview.start(game,"posters") and d.cash == 6700 and d.items == snapshot.items,
		"Purchased decor stays paid once")
	var paid := Store.new()
	check(paid.load_from(game.save_path) and paid.data == d,"Reopen with exactly one paid improvement")
	print("Fixture previews: %d error(s)" % failures)
	quit(1 if failures else 0)
