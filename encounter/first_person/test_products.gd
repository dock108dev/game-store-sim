extends SceneTree
## Renderable packaging is independent from release and supplier eligibility.
const Art = preload("res://first_person/fixtures.gd")
const Interior = preload("res://first_person/interior.gd")

func _initialize():
	var models := []
	var prints := []
	var categories := {}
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
		assert(product in Art.PANELS and art not in prints,"Unique print for "+product)
		prints.append(art)
		categories[p.type] = categories.get(p.type,0)+1
		var skin: MeshInstance3D = model.find_children("*","MeshInstance3D",false,false).front()
		assert(matches_panel(skin.mesh,art),"Front matches the supplier panel for "+product)
		var slot: AABB = Interior.slot_bounds(0,p.width)
		var bounds := skin.get_aabb()
		bounds.position += Interior.slot_position(0,p.width)
		assert(slot.encloses(bounds),"Shelf clearance for "+product)
		if p.type=="Game":
			assert(Rect2(0,0,1,1).encloses(Art.region(product)))
			assert(Art.sleeve(product).get_width()>0)
		models.append(model)
	await process_frame
	for model in models: root.add_child(model)
	await process_frame # Label3D shapes glyphs on a deferred update.
	assert(models.size()==48)
	assert(categories=={"Game":24,"Accessory":15,"Console":3,"Print":4,"Care":2})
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
	await check_print_runs()
	print("Product shapes, platforms and covers passed: ",models.size())
	quit()


# Read the actual forward-facing triangles. A correct panel on the reverse
# alone must not mask a mix-up between two fronts on the same atlas.
func matches_panel(mesh: Mesh, panel: Array) -> bool:
	for surface in mesh.get_surface_count():
		if mesh.surface_get_material(surface).albedo_texture != panel[0]: continue
		var arrays = mesh.surface_get_arrays(surface)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var corners := []
		for index in uv.size():
			if arrays[Mesh.ARRAY_NORMAL][index].z > .99:
				corners.append(uv[index])
		return panel[1].position in corners and panel[1].end in corners
	return false


func check_print_runs():
	var room := preload("res://first_person/floor.gd").new()
	root.add_child(room)
	var data := {"carried":"","items":{}}
	for slot in [0,1,2,3,8]:
		data.items[str(slot)] = {"slot":slot,"product":"curb","location":"shelf",
			"price":1900 if slot!=3 else 1925}
	room.sync(data)
	var models := room.display_models
	var first = models["0"]
	var second = models["1"]
	var price: Label3D = first.get_node("Price")
	var run = first.print_runs.filter(func(batch): return price in batch.labels).front()
	assert(run.multimesh.visible_instance_count==3 and not price.visible)
	assert(models["3"].get_node("Price").visible and models["8"].get_node("Price").visible)
	assert(not room.stock.get_node("Ticket0").visible and room.stock.get_node("Ticket3").visible)
	first.update_print(Vector3.INF)
	assert(price in run.labels and not price.visible and run.multimesh.visible_instance_count==3)
	# Take the mesh owner off its rack, then browse the next copy in place.
	first.reparent(room)
	models.erase("0")
	assert(price.visible and run.multimesh.visible_instance_count==2 and not price in run.labels)
	first.free()
	second.rotate_y(.2)
	second.update_print(Vector3.BACK)
	assert(second.get_node("Price").visible and run.multimesh.visible_instance_count==1)
	data.items.erase("0")
	data.items["1"].price = 1875
	room.sync(data)
	assert(room.display_models["1"].get_node("Price").text=="$18.75")
	assert(room.display_models["2"].get_node("Price").visible)
	# Verify the new price and visibility again after the deferred glyph
	# updates and retirement of the previous shelf's shared meshes.
	await process_frame
	assert(room.display_models["1"].get_node("Price").text=="$18.75")
	assert(room.display_models["2"].get_node("Price").visible)
	room.free()
