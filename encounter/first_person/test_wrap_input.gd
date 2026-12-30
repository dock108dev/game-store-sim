extends "res://first_person/test_appraisal_input.gd"
## A screen-level replay of a real follow-up quote and the signed race disc.
const Seller = preload("res://first_person/test_seller_memory.gd")
const Race = preload("res://first_person/test_collection.gd")


func run():
	Engine.time_scale = 3
	if captures: RenderingServer.render_loop_enabled = false
	out = ProjectSettings.globalize_path("user://counter-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	await need(DirAccess.make_dir_absolute(out)==OK,"isolated output")
	print("OUTPUT ",out)
	var route = Seller.new()
	route.first_visit(41016)
	await need(route.shop.offer(route.shop.data.seller.asking) and route.shop.purchase_used(),"earn a visit")
	route.follow_up()
	await need(not route.failures,"follow-up ready")
	await mount(route.shop,"morgan")
	route.free()
	await tap("trade_")
	await need(shows("Seams intact") and not shows("Boot passed"),"untested disc")
	await reveal_label("Seams intact")
	await both("sealed")
	await tap("page_Break the seal?")
	await need(shows("permanent") and shows("$14"),"explain before consent")
	await both("consent")
	await tap("back_")
	await need(s.store.data.seller.variant.seal,"back leaves seal")
	await tap("page_Break the seal?")
	await tap("open_wrap_")
	await need(not s.store.data.seller.variant.seal and shows("Boot passed"),"tested")
	await reveal_label("Boot passed")
	await both("tested")
	await restart()
	await tap("trade_")
	await need(not button(s.hud,"page_Break the seal?") and shows("Boot passed"),"no second opening")
	await tap("offer_840")
	await need(shows("$11.20"),"actual counter")
	await tap("offer_1120")
	await restart()
	await tap("trade_")
	await need(shows("Agreed") and not s.store.data.seller.variant.seal,"agreed price on reload")
	await both("agreement")
	var cash: int = s.store.data.cash
	await tap("credit_")
	await restart()
	await need(s.store.data.cash==cash and s.store.data.items["10"].cost==1344
		and s.store.data.service.balances.Morgan==1344,"settled credit once")
	var race = Race.new()
	var id: String = race.race_disc()
	await need(not race.failures,"real event")
	await mount(race.store,"rory")
	race.free()
	await tap("page_Desk")
	await tap("page_Personal collection")
	await tap("collect_"+id)
	await reveal_label("Rory leaves")
	await both("deadline")
	await tap("decline_rory_"+id)
	await restart()
	await tap("page_Desk")
	await tap("page_Personal collection")
	await need(shows("passed on Rory") and not button(s.hud,"invite_rory_"+id)
		and s.store.data.items[id].location=="collection" and s.store.data.cash==23300,"declined permanently")
	await reveal_label("passed on Rory")
	await both("keep")
	print("Counter input ",checks," checks, ",pressed," clicks, failures ",failures)
	quit(int(failures>0))


func mount(st, label: String):
	if s:
		s.queue_free()
		await frames()
	s = Shop.instantiate()
	s.touch = true
	s.save_path = out.path_join(label+".json")
	st.data.settings.mute = true
	await need(st.save_to(s.save_path),"park "+label)
	root.size = Vector2i(390,844)
	root.add_child(s)
	await frames(10)


func both(label: String):
	for dim in [Vector2i(960,600),Vector2i(390,844)]:
		root.size = dim
		await frames(5)
		await need(panel_fits(),"fit "+label)
		if captures:
			RenderingServer.render_loop_enabled = true
			await shot(label+"-"+str(dim.x))
			RenderingServer.render_loop_enabled = false
