extends "res://first_person/test_shop.gd"
## Disposable saves only. --shots captures rendered confirmation and resume.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
var base := "user://recovery-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]


func sell(shop):
	check(shop.receive() and shop.pick("1") and shop.price(2000) and shop.stock(0) and shop.open(),"Set out Curb")
	Visitors.new(shop).step(7)
	check(shop.scan("day1-00") and shop.sale("day1-00") and shop.data.cash == 9500,"Paid Alex")


func replay(seed_number):
	var path := base + str(seed_number)
	var model = Store.new()
	model.data.seed = seed_number
	check(model.save_to(path),"Viable start")
	var d = model.data
	d.day = 7
	d.items.clear()
	d.total_sold = 6
	d.cash = 15000
	d.opening_cash = d.cash
	for day in range(7,15):
		check(model.open() and model.close() and model.finalize() and model.save_to(path),"One rent settlement")
		check(not model.finalize() and model.data.cash == 0,"No repeated rent")
		if day != 14:
			check(model.advance() and model.save_to(path),"Advance without overwriting viable start")
		check(model.load_from(path),"Resume")
	check(model.data.phase == "bankrupt" and model.offer_replay(path),"Earlier viable prep")
	check(DirAccess.make_dir_absolute(path+".tmp")==OK and not model.retry_week(path),"Interrupt replay")
	check(model.data.day == 14 and model.data.phase=="bankrupt","Preserve failed run")
	DirAccess.remove_absolute(path+".tmp")
	check(model.retry_week(path) and model.load_from(path) and model.data.day==1,"Confirmed week reset")
	sell(model)
	check(model.save_to(path) and model.load_from(path) and model.data.receipts.size()==1,"Real receipt")


func run():
	for seed_number in range(1,31):
		replay(seed_number)
	var interrupted = Store.new()
	var new_path := base + "-new.json"
	DirAccess.make_dir_absolute(new_path+".tmp")
	check(not interrupted.save_to(new_path),"Interrupt first commit")
	DirAccess.remove_absolute(new_path+".tmp")
	check(not interrupted.load_from(new_path) and interrupted.has_backup and interrupted.recover(new_path),"Recover first prep")
	var path := base + ".json"
	var a = Store.new()
	a.data.seed = 7
	var stock = a.data.duplicate(true)
	stock.cash = 0
	stock.day = 8
	check(a.can_earn(stock),"Zero cash with merchandise")
	check(a.save_to(path),"New profile")
	var b = Store.new()
	check(b.load_from(path),"Second window")
	sell(b)
	check(a._lock(path) and not b.save_to(path),"Overlapping commit denied")
	a._unlock(path)
	check(DirAccess.make_dir_absolute(path+".tmp")==OK and not b.save_to(path),"Post-payment write failure")
	DirAccess.remove_absolute(path+".tmp")
	check(b.save_to(path) and b.save_to(path),"Retry without charging again")
	var paid = b._read(path)
	check(not a.save_to(path) and a.needs_load(path) and a._read(path)==paid and a._read(path,".bak")==paid,"Stale writer blocked")
	check(a.load_from(path) and a.data.cash==9500,"Retry stale load")
	if OS.get_name() in ["Linux","macOS"]:
		FileAccess.set_unix_permissions(path,0)
		var blocked = Store.new()
		check(not blocked.load_from(path),"Unreadable primary")
		FileAccess.set_unix_permissions(path,384)
		check(not blocked.save_to(path) and blocked.load_from(path) and blocked.data.cash==9500,"Read retry preserves money")
	DirAccess.remove_absolute(path)
	root.size = Vector2i(390,844)
	s = Shop.instantiate()
	s.save_path = path
	root.add_child(s)
	await frames(5)
	check(s.store.needs_load(path) and s.store.has_backup,"Present backup on missing primary")
	s.save_progress()
	s.act("reset","")
	await frames(5)
	check(not a.has_save(path),"No unintended creation")
	await view("recovery-load")
	await click("page_Recover")
	await view("recovery-confirm")
	await click("back_")
	check(s.hud.page=="Load shop" and not a.has_save(path) and a._read(path,".bak")==paid,"Back preserves the backup")
	await click("page_Recover")
	DirAccess.make_dir_absolute(path+".tmp")
	await click("recover_")
	check(not a.has_save(path) and a._read(path,".bak")==paid,"Interrupted recovery retained backup")
	DirAccess.remove_absolute(path+".tmp")
	await click("page_Recover")
	await click("recover_")
	check(s.store.data.cash==9500 and s.store.data.receipts.size()==1 and s.store.data.items.size()==5,"Restored settlement")
	await view("recovery-paid")
	check(a.load_from(path) and a.data.cash==9500,"Cold paid reopen")
	print("RECOVERY ",checks," failures ",failures)
	quit(int(failures>0))
