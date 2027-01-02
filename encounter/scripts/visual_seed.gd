extends "res://scripts/simulate_design.gd"
## The existing no-racing policy, saving rather than investing beyond Wire.
## Leave the occupied original rack in its pre-design v2 representation.

func _initialize():
	strategy = "small"
	store.data.seed = 5
	var d = store.data
	for day in range(1,63):
		if day<=7: prepare_first_week()
		else: prepare_growth()
		invest_surplus()
		stock_and_book()
		if failed or not check(store.open(),"open"): break
		serve()
		if failed or not check(store.finalize() and store.advance(),"next morning"): break
	if not failed and check(d.day==63 and store._valid(d),"earned shop"):
		var legacy = d.duplicate(true)
		legacy.erase("design")
		var encoded = JSON.stringify(legacy,"",false,true)
		if check(store._parse(encoded)==d,"original Wire rack"):
			print("VISUAL_SEED ",encoded)
	quit(int(failed))
