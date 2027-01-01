extends SceneTree
## Exercise the same commit and checkpoint reader as the in-shop preview.
const Store = preload("res://first_person/store.gd")
var failures := 0


func check(ok: bool, reason: String):
	if not ok:
		push_error(reason)
		failures += 1


func _initialize():
	var s := Store.new()
	var d := s.data
	d.day = 2
	d.rep = 12
	d.cash = 12700
	d.opening_cash = d.cash
	for model in ["wire","blueberry","halo"]:
		var b := s.budget(s.rack_quote(model).cost)
		check(b.left=={"wire":7200,"blueberry":3200,"halo":-3800}[model] and b.due==7 and b.rent==15000,"Quoted "+model)
	var draft: Dictionary = d.design.duplicate(true)
	draft.model = "halo"
	var before := d.duplicate(true)
	check(not s.install("rack",{},draft) and d==before,"Reject overspend")
	draft.model = "wire"
	draft.finishes["1"] = "jade"
	check(not s.install("rack",{"1":[0,12,0]},draft) and d==before,"Reject blocked route")
	var layout := {"1":[-1,0,0]}
	check(s.install("rack",layout,draft) and d.cash==7200 and s.capacity()==16,"Place once")
	check(s.receive() and s.pick("1") and s.price(1900) and s.stock(9),"Fill second rack")
	var path := "user://designer-%d.json"%Time.get_ticks_usec()
	check(s.save_to(path),"Save rack")
	var cold := Store.new()
	check(cold.load_from(path) and cold.data==d,"Reload exact business")
	var units: Dictionary = d.items.duplicate(true)
	var original := d.duplicate(true)
	check(not s.install("rack",layout,draft) and d==original,"No duplicate")
	check(s.rack_quote("halo").cost==11000,"Skip a tier")
	draft.model = "blueberry"
	check(s.install("rack",layout,draft) and d.cash==3200 and s.rack_quote("halo").cost==7000,"Credit Wire once")
	check(not s.upgrade("rack") and s.capacity()==16,"No double capacity")
	check(s.install("",layout,draft) and d.cash==3200,"Free unchanged placement")
	var legacy := original.duplicate(true)
	legacy.erase("design")
	var restored := s._parse(JSON.stringify(legacy))
	check(restored.design.model=="wire" and restored.items==units and restored.plan==layout,"Read prior v2")
	legacy.design = {"model":"halo"}
	check(s._parse(JSON.stringify(legacy)).is_empty(),"Reject truncated style")
	d.cash += 40000
	d.opening_cash += 40000
	d.rep = 40
	draft.model = "halo"
	check(s.install("rack",layout,draft) and d.cash==36200,"Credit Blueberry")
	draft.model = "wire"
	check(not s.install("rack",layout,draft) and d.cash==36200,"No refund")
	check(s.upgrade("expand") and not s.upgrade("expand") and d.cash==15200,"Lease once")
	check(d.items==units and d.design.finishes["1"]=="jade" and d.plan==layout and s.capacity()==32,"Preserve identities and layout")
	check(d.lease_day==14 and s.rent_due(d)==15000 and s.rent_due({"day":8,"lease_day":14})==18500,"Delayed rent")
	check(s.save_to(path) and cold.load_from(path) and cold.data==d,"Reload expanded business")
	print("Store design failures ",failures)
	quit(int(failures!=0))
