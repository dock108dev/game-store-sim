extends "res://first_person/test_growth.gd"
## Paired seeds. Reuse the existing hardware route, restocking and customer policy.
## No races. Spend only after placing stock orders and setting aside next rent.
var strategy := ""
var days := {}


func buy_upgrades():
	# Defer until the rest of prepare_growth has replenished the shelves.
	pass


func invest_surplus():
	var d := store.data
	var free: int = d.cash - store.rent_due(d)
	if strategy=="defer": return
	if not days.has("rack"):
		var model := "wire" if strategy=="step" else strategy
		var q := store.rack_quote(model)
		if q.blocker or free<q.cost: return
		var design: Dictionary = d.design.duplicate(true)
		design.model = model
		check(store.install("rack",d.plan,design),"initial model")
		days.rack = d.day-1
		free -= q.cost
	if strategy=="step":
		for model in ["blueberry","halo"]:
			if days.has(model): continue
			var q := store.rack_quote(model)
			if q.blocker or free<q.cost: return
			var design: Dictionary = d.design.duplicate(true)
			design.model = model
			check(store.install("rack",d.plan,design),"replace")
			days[model] = d.day-1
			free -= q.cost
	for id in ["expand","remodel"]:
		if days.has(id): continue
		if not store.can_upgrade(id) or free<store.upgrades[id].cost: return
		check(store.upgrade(id),id)
		days[id] = d.day-1
		free -= store.upgrades[id].cost


func _initialize():
	for n in range(1,31):
		for mode in ["defer","wire","blueberry","halo","step"]:
			strategy = mode
			days = {}
			store = Store.new()
			var d := store.data
			d.seed = n
			for day in range(1,57):
				if day<=7: prepare_first_week()
				else: prepare_growth()
				invest_surplus()
				stock_and_book()
				if failed or not check(store.open(),"open"): break
				serve()
				if failed or not check(store.finalize(),"settle"): break
				check(d.cash==d.opening_cash+d.revenue-d.spent-(0 if d.phase=="bankrupt" else d.rent),"ledger")
				if d.phase=="bankrupt": break
				if day==7: days.first_cash = d.cash
				if not check(store.advance(),"advance"): break
			if failed:
				quit(1)
				return
			print("DESIGN ",JSON.stringify({"seed":n,"mode":mode,"after":days,"cash":d.cash,"day":d.day}))
	quit(0)
