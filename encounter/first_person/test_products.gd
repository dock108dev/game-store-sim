extends SceneTree
## Renderable packaging is independent from release and supplier eligibility.
const Art = preload("res://first_person/fixtures.gd")

func _initialize():
	var count := 0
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
		count += 1
		model.free()
	assert(count==48)
	print("Product shapes, platforms and covers passed: ",count)
	quit()
