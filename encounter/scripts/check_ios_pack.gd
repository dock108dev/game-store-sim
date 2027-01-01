extends SceneTree
## Run externally against the freshly exported PCK, never from a shipped menu.
## argv[0] is a disposable save directory. argv[1] is the generated iOS
## icon set, or --web for a single-threaded Shop Web development pack.


func _initialize():
	call_deferred("verify")


# Exercise the shipped Store in the disposable export directory only.
func check_sale(path: String) -> bool:
	var store_script = load("res://first_person/store.gd")
	var shop = store_script.new()
	shop.data.seed = 7
	if shop.has_save(path) or not (shop.receive() and shop.pick("1") and shop.price(2000) and shop.stock(0) and shop.open()):
		return false
	load("res://first_person/visitors.gd").new(shop).step(7)
	var id := "day1-00"
	if not (shop.scan(id) and shop.data.cash == 7500 and shop.save_to(path)):
		return false
	var pending = store_script.new()
	if not (pending.load_from(path) and pending.data.cash == 7500 and pending.sale(id) and not pending.sale(id) and pending.save_to(path)):
		return false
	var paid = store_script.new()
	return paid.load_from(path) and paid.data.cash == 9500 and paid.data.items.size() == 5 and not paid.data.items.has("1") and paid.data.receipts.size() == 1


# The directory in the shipped Web pack is shared by the browser and Duo.
# A newly bundled script or asset needs review, even if never referenced.
func check_web_files() -> bool:
	for entry in ProjectSettings.get_global_class_list():
		if str(entry.path).begins_with("res://scripts/"):
			return false
	var expected := PackedStringArray([
		"shop.tscn.remap", "shop_icon.svg", "glazing.gdshader", "vinyl.gdshader",
		"covers.res", "releases.res", "surfaces.res",
	])
	for image in ["boxes_counter.png", "boxes_gear.png", "boxes_gx.png", "boxes_zip_arc.png",
			"furniture.svg", "bay.svg", "concourse.png", "january.svg", "mural.png", "packs.svg", "shop_icon.svg", "supplies.svg"]:
		expected.append(image + ".import")
		if not ResourceLoader.exists("res://first_person/" + image):
			return false
	for script in [
		"aftercare", "campaign", "catalog", "collection", "crowd", "demo", "finance",
		"furniture", "retail", "supplier", "fixtures", "floor", "floor_plan", "hand", "hud", "interior", "league", "market",
		"notices", "preview", "props", "provenance", "register", "regulars", "shop",
		"shop_audio", "shopper", "shopper_part", "store", "turbo_finch", "visitors", "workbench",
	]:
		expected.append(script + ".gd.remap")
		expected.append(script + ".gdc")
	expected.sort()
	return DirAccess.get_directories_at("res://first_person").is_empty() \
		and DirAccess.get_files_at("res://first_person") == expected


func verify():
	var args := OS.get_cmdline_user_args()
	var entry = ProjectSettings.get_setting("application/run/main_scene")
	if args.size() != 2 or entry != "res://first_person/shop.tscn":
		return reject("Expected the shop entry scene, save directory and iOS icon set or --web.")
	if ProjectSettings.get_setting("application/config/custom_user_dir_name.shop_floor") != "replay-junction-floor-v1":
		return reject("Shop save identity changed.")
	# The probe runs on desktop, so an iOS-only feature override would be
	# invisible to get_setting_with_override(). Inspect every packed variant.
	for property in ProjectSettings.get_property_list():
		var key: String = property.name
		if key.get_slice(".", 0) == "audio/driver/enable_input" and ProjectSettings.get_setting(key):
			return reject("Audio input enabled in shop pack. Review microphone access and privacy declarations.")
	for dir in DirAccess.get_directories_at("res://"):
		if dir not in [".godot","first_person"]:
			return reject("Unexpected directory in the shop pack: " + dir)
	for file in DirAccess.get_files_at("res://"):
		if file not in ["project.binary","week_content.gd.remap","week_content.gdc"]:
			return reject("Unexpected top-level file in the shop pack: " + file)
	for file in DirAccess.get_files_at("res://first_person"):
		if file.begins_with("test_"):
			return reject("Test code in the shop pack: " + file)
	# Texture masters include unapproved artwork outside the sampled regions.
	# Require the reviewed packs and reject stale copies of the masters.
	for sheet in ["covers", "releases", "surfaces"]:
		var stem: String = "res://first_person/" + sheet
		if ResourceLoader.exists(stem + ".png") or not ResourceLoader.exists(stem + ".res"):
			return reject("Unexpected shop artwork in the pack: " + sheet)
		var atlas: Texture2D = load(stem + ".res")
		if not atlas or atlas.get_size() != Vector2(1254, 1254):
			return reject("Unexpected shop atlas layout: " + sheet)
	var shop = load(entry).instantiate()
	shop.save_path = args[0].path_join("probe.json")
	root.add_child(shop)
	var ready: bool = not shop.failed_save and shop.store.data.cash == 7500 and shop.store.data.items.size() == 6
	shop.free()
	if not ready:
		return reject("Failed to open the $75 shop and save six units.")

	if not check_sale(args[0].path_join("sale.json")):
		return reject("Unable to restore and settle one interrupted scan.")

	if args[1] == "--web":
		if not check_web_files():
			return reject("Unexpected Web shop script or asset manifest.")
		print("Verified Web shop manifest, six-unit checkpoint and single payment")
		quit(0)
		return

	# The SVG is opaque but Godot 4.6.2 still exports four-channel PNGs.
	# Strip only redundant alpha, never flatten artwork with transparency.
	var marketing := false
	for file in DirAccess.get_files_at(args[1]):
		if file.get_extension() != "png":
			continue
		var path = args[1].path_join(file)
		var icon := Image.load_from_file(path)
		if icon == null or icon.detect_alpha() != Image.ALPHA_NONE:
			return reject("Invalid or transparent app icon: " + file)
		if file == "Icon-1024.png" and icon.get_size() == Vector2i(1024,1024):
			marketing = true
		icon.convert(Image.FORMAT_RGB8)
		if icon.save_png(path) != OK:
			return reject("Cannot encode app icon: " + file)
	if not marketing:
		return reject("Missing the 1024-pixel marketing icon.")
	print("Verified shop scene, six-unit checkpoint, single payment and opaque marketing icon")
	quit(0)


func reject(message: String):
	push_error(message)
	quit(1)
