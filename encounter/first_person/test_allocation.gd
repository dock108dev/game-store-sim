extends "res://first_person/test_shop.gd"
## Isolated pre-launch fixtures. Exercise real buttons and the ordinary save.

func run():
	for product in ["gx","zip","arc"]:
		root.size = Vector2i(1024,700)
		s = Shop.instantiate()
		s.save_path = "user://allocation-%s-%d.json"%[product,Time.get_ticks_usec()]
		root.add_child(s)
		await frames(5)
		var d = s.store.data
		var title = s.store.catalog[product]
		d.day = title.release-1
		var before = d.duplicate(true)
		s.act("page","Calendar")
		await frames()
		for commit in [false,true]:
			var action = button(s.hud,"review_delivery_"+product)
			if not action:
				push_error("Missing review "+product)
				quit(1)
				return
			s.hud.scroll.ensure_control_visible(action)
			await frames()
			await click("review_delivery_"+product)
			check(s.hud.page=="Review delivery" and d==before,"Review has no side effect")
			root.size = Vector2i(390,844)
			await frames(5)
			if not commit:
				await click("page_Calendar")
				check(d==before,"Cancel and keep the till intact")
				root.size = Vector2i(1024,700)
				await frames(5)
			else:
				await click("order_"+product)
				check(d.cash==before.cash-title.cost and d.items["7"].location=="transit","One payment")
				check(not s.store.order(product,1),"Cannot promise a second box")
				var cold = s.Store.new()
				check(cold.load_from(s.save_path) and cold.data==d,"Cold resume allocation")
		s.queue_free()
		await frames()
	print("Allocations ",checks," failures ",failures)
	quit(int(failures>0))
