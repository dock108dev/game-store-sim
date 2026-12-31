extends SceneTree
## Renderable packaging is independent from release and supplier eligibility.
const Art = preload("res://first_person/fixtures.gd")

func _initialize():
	var models := []
	for product in Art.products:
		var p: Dictionary = Art.products[product]
		var model := Art.make_case(product,"$9.00",p.trade,"worn")
		assert(model and model.get_child_count()>2)
		assert(model.has_meta("console") == (p.width==2))
		var labels := model.get_children().filter(func(n): return n is Label3D).map(func(n): return n.text)
		assert(p.name in labels and "$9.00" in labels)
		assert(labels.any(func(t): return p.platform in t))
		if p.model:
			assert(model.find_children("*", "Label3D", true, false).any(func(n): return n.text==p.model))
		var art := Art.package_art(product)
		assert(art[0] is Texture2D and art[0].get_width()>0)
		assert(art[1].has_area() and Rect2(0,0,1,1).encloses(art[1]))
		if p.type=="Game":
			assert(Rect2(0,0,1,1).encloses(Art.region(product)))
			assert(Art.sleeve(product).get_width()>0)
		models.append(model)
	await process_frame
	for model in models: root.add_child(model)
	await process_frame # Label3D shapes glyphs on a deferred update.
	assert(models.size()==48)
	for model in models:
		model.update_print(Vector3.BACK)
		assert(model.back.size()==5 and model.back.all(func(label): return not label.visible))
		for eye in [Vector3.FORWARD,Vector3.RIGHT,Vector3(.76,0,.25)]:
			model.update_print(eye)
			assert(model.back.all(func(label): return label.visible))
		model.update_print(Vector3.BACK)
		model.rotate_y(.1)
		model.update_print(Vector3.BACK)
		assert(model.back.all(func(label): return label.visible))
		model.transform = model.rack
		model.update_print(Vector3.BACK)
		assert(model.hidden)
		root.remove_child(model)
		assert(model.back.all(func(label): return label.visible))
		model.free()
	print("Product shapes, platforms and covers passed: ",models.size())
	quit()
