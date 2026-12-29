extends SceneTree
## Synthetic Monday fixture. simulate_week.gd also earns referrals from day one.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
const Regulars = preload("res://first_person/regulars.gd")
var shop
var path := "user://referral-%d.json" % Time.get_ticks_usec()
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label + " " + shop.error)


func resume() -> void:
	var next = Store.new()
	check(shop.save_to(path) and next.load_from(path), "Save and load " + next.error)
	shop = next


func visit(price: int) -> void:
	path = "user://test_referral.gd-%d.json" % Time.get_ticks_usec()
	shop = Store.new()
	var d: Dictionary = shop.data
	d.seed = 7
	d.day = 6
	d.cash = 26500
	d.opening_cash = d.cash
	d.rep = 4
	d.history = {"Blair":"sold"}
	check("Nell" not in shop.forecast(), "No special traffic on a single rack")
	check(shop.upgrade("rack") and shop.receive(), "Buy second rack")
	check("Nell" in shop.forecast() and shop.open(), "A day to prepare")
	Visitors.new(shop).step(11)
	check(shop.inspect_trade() and shop.offer(800) and shop.purchase_used(), "Sam’s copy")
	check(shop.close(), "Stop admission")
	Visitors.new(shop).step(12)
	check(shop.finalize() and shop.advance(), "Tuesday")
	var basic := Regulars.roster(shop)
	check(not basic.any(func(c): return c.name == "Nell"), "Empty rack attracts no referral")
	check(shop.pick("7") and shop.price(1600) and shop.stock(8), "Advertise tested copy")
	d.history.Blair = "unavailable"
	var advertised := Regulars.roster(shop)
	check("Nell" not in shop.forecast() and not advertised.any(func(c): return c.name == "Nell"),
		"Missed sale earns no referral")
	d.history.Blair = "sold"
	resume()
	check(Regulars.roster(shop).filter(func(c): return c.name != "Nell") == advertised,
		"Do not reroll other budgets or arrivals")
	check(shop.pick("2") and shop.price(price) and shop.stock(0) and shop.open(), "Display Tidebound")
	var friends: Array = shop.data.customers.keys().filter(func(id): return shop.data.customers[id].name == "Nell")
	check(friends.size() == 1 and shop.data.customers[friends[0]].budget == 2600, "One fixed budget")
	if friends.size() != 1:
		return
	check("Blair" in shop.profile("Nell").reply, "Explain who sent Nell")
	var visitors = Visitors.new(shop)
	for tick in 180:
		visitors.step(0.5)
		if shop.data.queue:
			var id: String = shop.data.queue.front()
			if shop.data.customers[id].settled:
				check(shop.scan(id), "Scan once")
				if id in friends:
					resume()
					visitors = Visitors.new(shop)
					check(shop.data.customers[id].item == "2", "The same copy after reload")
				check(shop.sale(id) and not shop.sale(id), "Single payment")
		if shop.data.customers.values().all(func(c): return c.state == "gone"):
			break
	var sold := price == 2600
	check(shop.data.customers[friends[0]].decision == ("sold" if sold else "decline"), "Respect $26 limit")
	check(("2" in shop.data.items) != sold, "Keep unsold stock")
	check(shop.close(), "Close admission")
	Visitors.new(shop).step(5)
	check(shop.finalize() and shop.advance(), "Pay rent")
	resume()
	check(("Nell" in shop.forecast()) != sold, "Try again after overpricing")
	check(shop.open() and shop.close() and shop.finalize() and shop.advance(), "Next delivery day")
	check(Regulars.roster(shop).any(func(c): return c.name == "Nell") != sold, "No duplicate sale on Thursday")


func _initialize() -> void:
	visit(2600)
	visit(2601)
	print("Blair referrals: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
