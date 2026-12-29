extends SceneTree
## Run externally against the freshly exported PCK, never from a shipped menu.
## argv[0] is a disposable save directory, argv[1] is the generated icon set.


func _initialize():
	call_deferred("verify")


func verify():
	var args := OS.get_cmdline_user_args()
	var entry = ProjectSettings.get_setting("application/run/main_scene")
	if args.size() != 2 or entry != "res://first_person/shop.tscn":
		return reject("Expected the shop entry scene and two output paths.")
	if ProjectSettings.get_setting("application/config/custom_user_dir_name.shop_floor") != "replay-junction-floor-v1":
		return reject("Shop save identity changed.")
	for dir in DirAccess.get_directories_at("res://"):
		if dir not in [".godot","first_person"]:
			return reject("Unexpected directory in the shop pack: " + dir)
	for file in DirAccess.get_files_at("res://"):
		if file not in ["project.binary","week_content.gd.remap","week_content.gdc"]:
			return reject("Unexpected top-level file in the shop pack: " + file)
	for file in DirAccess.get_files_at("res://first_person"):
		if file.begins_with("test_"):
			return reject("Test code in the shop pack: " + file)
	var shop = load(entry).instantiate()
	shop.save_path = args[0].path_join("probe.json")
	root.add_child(shop)
	var ready: bool = not shop.failed_save and shop.store.data.cash == 7500 and shop.store.data.items.size() == 6
	shop.free()
	if not ready:
		return reject("Failed to open the $75 shop and save six units.")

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
	print("Verified shop scene, six-unit checkpoint and opaque marketing icon")
	quit(0)


func reject(message: String):
	push_error(message)
	quit(1)
