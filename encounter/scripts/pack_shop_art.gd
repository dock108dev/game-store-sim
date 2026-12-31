extends SceneTree
## Rebuild the three lossless, mipmapped game textures from the original
## 1254px master sheets. Only needed when changing the art. See APPLE.md.

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Expected master and output directories")
		quit(1)
		return
	for name in ["covers", "releases", "surfaces"]:
		var image := Image.load_from_file(args[0].path_join(name + ".png"))
		if not image or image.get_size() != Vector2i(1254, 1254):
			push_error("Review the UV layout of " + name)
			quit(1)
			return
		if name == "surfaces":
			# Only the blank kraft strip above y=730 is sampled by carton().
			image.fill_rect(Rect2i(0, 738, 627, 516), Color("bc834f"))
		else:
			# Replace the rating marks with shop trim in the lower left
			# of each 418x627 sleeve. Do this before generating mipmaps.
			for x in [0, 418, 836]:
				for bottom in [627, 1254]:
					for width in range(1, 129):
						var y: int = bottom - 129 + width
						image.fill_rect(Rect2i(x, y, width, 1), Color("f2692c"))
						if width > 9:
							image.fill_rect(Rect2i(x, y, width - 9, 1), Color("172134"))
		var texture := PortableCompressedTexture2D.new()
		texture.keep_compressed_buffer = true
		image.generate_mipmaps()
		texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		var path := args[1].path_join(name + ".res")
		if ResourceSaver.save(texture, path) != OK:
			push_error("Could not pack " + name)
			quit(1)
			return
		var packed := load(path) as Texture2D
		if not packed or packed.get_image().get_data() != image.get_data():
			push_error("Unexpected packed pixels in " + name)
			quit(1)
			return
	quit()
