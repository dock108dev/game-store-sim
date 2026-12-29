extends RefCounted
## The same seed and date always draw the same walk-ins. A promotion can add
## customers but cannot redraw the people already planning to visit.

const PROFILES = {
	"Alex": [0, 2000, "Fast turns or local play?", "Fast. Can I beat my brother's lap?"],
	"Blair": [1, 1600, "Need the manual?", "No, just a tested racer. Sixteen is my limit."],
	"Casey": [2, 13000, "Do you own a game?", "We have Orbit. Two kids, so two pads. $130 tops."],
	"Dee": [3, 3200, "Hints or no spoilers?", "No spoilers! All I know is there's a lighthouse."],
	"Ellis": [4, 4500, "Does the booklet matter?", "Yes. I collect complete copies."],
	"Fran": [5, 3600, "How long is your bus ride?", "Half an hour. I want a short game for my Zip."],
	"Sam": [6, 0, "Cash or credit?", "Cash. Can you test it while I wait?"],
	"Kit": [4, 6500, "Two Zips already?", "Yes. Can we race each other?"],
	"Morgan": [5, 1200, "Which socket?", "GX to the yellow jack on my TV."],
	"Jo": [4, 5000, "Got a second pad?", "One works. If you have a spare, I can spend $50 for both."],
	"Rae": [5, 2500, "Which system is at home?", "Arc. My niece wants a pet game."],
	"Leon": [4, 4300, "Can you get here before close?", "I'll come straight over after my shift."],
}


static func profile(customer: String, previous := "") -> Dictionary:
	var info: Array = PROFILES.get(customer, [4, 0, "Looking for something?", "Just browsing, thanks."])
	var reply: String = info[3]
	match previous:
		"sold": reply = "You came through last time! " + reply
		"decline": reply = "Is it any cheaper today? " + reply
		"unavailable", "cancelled": reply = "Any luck this time? " + reply
	return {"ask":info[2], "reply":reply, "limit":info[1]}


static func advertised(store) -> bool:
	if "rack" not in store.data.upgrades:
		return false
	for item in store.data.items.values():
		if item.location == "shelf" and item.kind == "used" and item.slot >= 8:
			return true
	return false


static func _buyer(customer: String, product: String, limit: int, look: int,
		used := false, addon := "", demo := false) -> Dictionary:
	return {"name":customer, "appearance":look, "product":product, "budget":limit,
		"addon":addon, "used_only":used, "demo":demo}


static func _regular(customer: String, product: String, used := false, addon := "") -> Dictionary:
	var info: Array = PROFILES[customer]
	return _buyer(customer, product, info[1], info[0], used, addon)


static func roster(store) -> Array:
	var day: int = store.data.day
	if day == 1:
		return [_regular("Alex", "curb"), _buyer("Devon", "tide", 2600, 4),
			_buyer("Frankie", "orbit", 1400, 5)]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([store.data.seed, day])
	var rows := []
	match day:
		2, 5, 7: rows.append(_regular("Blair", "curb", true))
		3: rows.append(_regular("Casey", "gx", false, "pad"))
		4: rows.append(_regular("Dee", "signal"))
		6: rows.append(_regular("Alex", "curb"))
	var count := rng.randi_range(2, 4) + int(day % 7 in [4, 5])
	# Featured game counts toward walk-ins. Accessories never auto-create a buyer.
	if day == 2:
		rows.append(_regular("Jo", "fury"))
		count -= 1
	var pool := []
	for product in store.catalog:
		var title: Dictionary = store.catalog[product]
		if not title.active or title.type != "Game" or title.release > day:
			continue
		pool.append(product)
		if title.release == day and day > 4 and count > 0:
			if product == "glass":
				rows.append(_regular("Ellis", product))
			else:
				rows.append(_buyer("Jules", product, title.reference, 5))
			count -= 1
	var names := ["Devon", "Frankie", "Taylor", "Kai", "Lee"]
	for i in count:
		var product: String = pool[rng.randi_range(0, pool.size() - 1)]
		var percent: int = [85, 100, 100, 110][rng.randi_range(0, 3)]
		var limit := roundi(store.catalog[product].reference * percent / 100.0)
		rows.append(_buyer(names[i], product, limit, 4 + i % 2))
	var has_demo_trial: bool = rng.randf() < 0.75 and store.data.hold.get("name") != "Sid"
	if advertised(store):
		rows.append(_buyer("Chris", "curb", 1600, 4, true))
		if rng.randf() < 0.75:
			rows.append(_buyer("Jamie", "curb", 1600, 5, true))
		if day % 7 in [5, 6]:
			rows.append(_buyer("Drew", "curb", 1600, 4, true))
	if not store.data.demo.is_empty() and has_demo_trial:
		rows.append(_buyer("Sid", "curb", 2000, 5, false, "", true))
	return rows


static func forecast(store) -> String:
	var day: int = store.data.day
	if day == 1:
		return "Opening day • Curb, Tidebound and Orbit"
	var traffic := "3–5 weekend walk-ins" if day % 7 in [4, 5] else "2–4 walk-ins"
	var interest: String = {
		2:"Fury launch", 3:"two-player sets", 4:"puzzles", 5:"used racing",
		6:"Rally launch", 7:"Street Five launch",
	}.get(day, "GX games")
	return "%s • %s%s" % [traffic, interest, " • Used sign up" if advertised(store) else ""]
