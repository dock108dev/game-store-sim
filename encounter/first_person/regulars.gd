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
	"Nell": [5, 2600, "Did someone send you?", "Blair got a great deal on Curb here. I’ve got $26 for Tidebound Atlas."],
	"Chris": [4, 1600, "Another racer?", "We’re passing Curb around the dorm. I’m after a tested copy."],
	"Jamie": [5, 1600, "New or used?", "Used, please. I’m saving the rest for a second pad."],
	"Drew": [4, 1600, "Local competition?", "Just a few friends. We all want to practice on the same track."],
	"Leon": [4, 4300, "Can you get here before close?", "I'll come straight over after my shift."],
}


static func profile(customer: String, previous := "") -> Dictionary:
	var info: Array = PROFILES.get(customer, [4, 0, "Looking for something?", "Just browsing, thanks."])
	var reply: String = info[3]
	match previous:
		"sold": reply = "You came through last time! " + reply
		"decline": reply = "I’m checking the sticker again. " + reply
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


# Blair shops on Sunday, then again on Tuesday. The last outcome on record
# before Tuesday admission is Sunday's. The referral never consumes a hold.
static func _referral(data: Dictionary) -> bool:
	return "rack" in data.upgrades and data.history.get("Blair") == "sold"


static func _second_chance(data: Dictionary) -> bool:
	return data.history.get("Nell") in ["decline", "unavailable", "cancelled"]


# Installed equipment and practical jobs drive repeat orders independently of
# what the player bought. Budgets belong to these visits, even at a discount.
const JOBS = {
	"gx": ["Robin", "The kids are sharing a GX. We need the boxed set."],
	"pad": ["Robin", "My spare GX pad drifts to the left."],
	"card": ["Casey", "We need somewhere to save both kids’ Orbit games."],
	"av": ["Morgan", "GX to the yellow jack. Just the video lead."],
	"power": ["Robin", "I left my GX power brick at the hotel."],
	"tap": ["River", "Four of us brought GX pads for Street Five."],
	"stick": ["River", "I play Fury at the arcade. A stick feels right."],
	"wheel": ["Alex", "The GX pad is fine. I want to steer through those turns."],
	"zip": ["Sunny", "I need a handheld with batteries for the bus ride."],
	"case": ["Fran", "My Zip screen scratches in my bag."],
	"link": ["Kit", "Two Zips, two games. We just need a link lead."],
	"light": ["Fran", "It gets dark on the bus. Will this fit my Zip?"],
	"cells": ["Sunny", "My Zip just ran flat."],
	"arc": ["Dale", "An Arc with video, power and a pad should do."],
	"apad": ["Dale", "We play Gridline split screen on Arc."],
	"acard": ["Rae", "My niece needs an Arc save card for Cloud Kennel."],
	"remote": ["Dale", "We play movies on the Arc."],
	"aav": ["Morgan", "Arc this time. The GX plug won’t fit."],
	"guide": ["Pat", "I missed a Tidebound side quest. Does this have maps?"],
	"guide2": ["Dee", "Still stuck at the lighthouse. I give up!"],
	"guide3": ["Pat", "Trying to find the last fish in Danger Reef."],
	"zine": ["Lou", "I collect first issues."],
	"cloth": ["Lou", "The GX discs are covered in fingerprints."],
	"wallet": ["Lou", "I’m taking my Arc discs on the road."],
}


static func conversation(store, c: Dictionary) -> Dictionary:
	var profile_row: Dictionary = store.profile(c.name)
	var reason := ""
	if c.name in store.Market.WALK_INS:
		var interest = {
			"Lena":"I check Second Spin first. I’ll take a cheaper game for the same system.",
			"Hal":"I collect first runs. Does this one still have the original manual?",
			"Vida":"Only an intact factory seal on the first printing. I can wait.",
			"Gus":"I sell at the flea market. There has to be room for my cut.",
			"Mari":"I’ve been following this one in Joystick Monthly.",
			"Belle":"It’s for a birthday. I check Big Box for the price of a new copy.",
			"Max":"Can I keep playing with friends after I finish it?"
		}
		reason = store.catalog[c.product].name+"? "+interest[c.name]
	elif c.name == "Rory":
		reason = "I was at your first tournament. That’s the very disc we raced on!"
	elif c.name == "June":
		reason = "I saved up for the original track notes. Look for the first run with the booklet."
		if store.data.history.get("Sam referral") == "June":
			reason = "Sam said you know the good ones! Got another Curb with the original booklet?"
	elif c.name in store.Campaign.CLUB and store.data.day > 29 and not store.data.hold:
		reason = {
			"Pip":"We need another Orbit for the club’s co-op night.",
			"Em":"Someone in our map club still needs Tidebound.",
			"Jax":"Curb is the prize at our next race night.",
			"Nico":"I’m picking up Rally for a new driver in the club."
		}[c.name]
	elif c.name == "Pip":
		reason = "I just want something cheap for my GX. Orbit works too."
	elif c.name == "Quinn":
		reason = "I’ve got $90 for an Arc. A used GX in good shape works too. I only need one pad."
	elif c.name == "Charlie":
		reason = "We play Orbit together at a friend’s. We need a GX with two pads at home."
	elif c.name == "Kit" and c.product == "turbo":
		reason = "I hit %d rings this morning! Got a copy for my Zip? I want to practice on the bus." % store.data.handheld.rival
	elif c.name == "Kit" and c.product == "worm":
		reason = "Two Zips at home. I need two copies and a lead." if c.addon else "Only one Zip. One solo copy is plenty."
	elif c.product in JOBS and not c.addon:
		reason = JOBS[c.product][1]
	elif c.name == "Casey" and c.product == "gx" and store.data.day > 3:
		reason = "Still looking for the two-player GX kit. We have Orbit."
	elif c.name == "Harper":
		reason = "I have a GX. If Rally is too pricey, Curb will do."
	elif c.name == "Dale" and c.addon:
		reason = "Two players on Arc. We need an Arc Pad with the set."
	elif c.name not in PROFILES:
		reason = "I’m shopping for %s on %s." % [store.catalog[c.product].name, store.catalog[c.product].platform]
	if reason:
		profile_row.ask = "What are you playing at home?"
		var history = store.data.history.get(c.name)
		var memory := "Thanks for last time! " if history == "sold" else "Trying again. " if history in ["unavailable","decline","declined"] else ""
		profile_row.reply = memory + reason
	return profile_row


static func job(store, product: String) -> Dictionary:
	var customer: String = JOBS[product][0]
	var look: int = PROFILES.get(customer, [4])[0]
	return _buyer(customer, product, store.catalog[product].reference, look)


static func _appointments(store, rows: Array) -> void:
	var d: Dictionary = store.data
	match d.day:
		4: rows.append(job(store, "av"))
		5:
			if d.history.get("Casey") == "sold":
				rows.append(job(store, "card"))
		9:
			# Sunday’s memory card visit can replace Friday’s outcome in history.
			# Day three is still in the returns window. An exchange keeps the
			# paid line under its new ID, and a refund removes it.
			var owns_gx: bool = d.service.sales.values().any(func(line):
				return line.buyer=="Casey" and line.product=="gx")
			if not owns_gx and d.history.get("Casey") in ["unavailable","decline","cancelled","declined"]:
				rows.append(_regular("Casey", "gx", false, "pad"))
		10: rows.append(job(store, "zip"))
		11: rows.append(_regular("Kit", "worm", false, "link"))
		13: rows.append(_regular("Fran", "kite", false, "light"))
		15: rows.append(_buyer("Dale", "arc", 11500, 4, false, "apad"))
		16: rows.append(job(store, "aav"))
		17: rows.append(_regular("Rae", "pet"))
		18: rows.append(_buyer("Alex", "wheel", 4900, 0))
		19:
			if "mat" in d.upgrades:
				rows.append(_buyer("Quinn", "arc", 9000, 5))
		27: rows.append(_regular("Leon", "vector"))
	# After January the club shops off the rack. A saved commitment takes
	# priority and Store.open still admits its owner with the agreed terms.
	if d.day > 29 and d.day % 2 == 0 and not d.hold:
		var regulars := RandomNumberGenerator.new()
		regulars.seed = hash([d.seed, d.day, "club shoppers"])
		var name: String = store.Campaign.CLUB[regulars.randi_range(0, store.Campaign.CLUB.size() - 1)]
		var game: String = store.Campaign.PICKS[name]
		var limit := regulars.randi_range(9, 11)
		rows.append(_buyer(name, game, roundi(store.catalog[game].reference * limit / 10.0), 4))
	if d.handheld.rematch == d.day:
		rows.append(_buyer("Kit", "turbo", store.catalog.turbo.reference, 4))
	if d.day >= 8:
		# Keep hardware demand alive between launches. The interest roll uses
		# its own seed so it cannot displace a promised pickup or redraw budgets.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([d.seed, d.day, "service"])
		var jobs := JOBS.keys().filter(func(key): return store.catalog[key].release <= d.day)
		if rng.randi_range(0, 99) < 60 + mini(35, d.rep):
			var next := job(store, jobs[rng.randi_range(0, jobs.size() - 1)])
			if not rows.any(func(c): return c.name == next.name):
				rows.append(next)
		if d.day % 7 == 5:
			rows.append(_buyer("Charlie", "gx", 13000, 4, false, "pad"))
		if d.day % 7 == 2:
			rows.append(_buyer("Harper", "rally", 2000, 5))
		if d.day % 7 == 6:
			rows.append(_regular("Blair", "curb", true))
		if d.day > 11 and d.day % 7 == 4 and not rows.any(func(c): return c.name == "Kit"):
			rows.append(_buyer("Kit", "worm", 2700, 4))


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
	_appointments(store, rows)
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
		if title.release == day and day > 4 and count > 0 and not rows.any(func(c): return c.product == product):
			if product == "glass":
				rows.append(_regular("Ellis", product))
			else:
				rows.append(_buyer("Jules" if not rows.any(func(c): return c.name == "Jules") else "Ty", product, title.reference, 5))
			count -= 1
	var names := ["Devon", "Frankie", "Taylor", "Kai", "Lee"]
	for i in (count if day <= 28 else 0):
		var product: String = pool[rng.randi_range(0, pool.size() - 1)]
		var percent: int = [85, 100, 100, 110][rng.randi_range(0, 3)]
		var limit := roundi(store.catalog[product].reference * percent / 100.0)
		rows.append(_buyer(names[i], product, limit, 4 + i % 2))
	var has_demo_trial: bool = rng.randf() < 0.75 and store.data.hold.get("name") != "Sid"
	if advertised(store):
		rows.append(_regular("Chris", "curb", true))
		if rng.randf() < 0.75:
			rows.append(_regular("Jamie", "curb", true))
		if day % 7 in [5, 6]:
			rows.append(_regular("Drew", "curb", true))
		if day == 7 and _referral(store.data):
			rows.append(_regular("Nell", "tide"))
	if day == 9 and _second_chance(store.data):
		rows.append(_regular("Nell", "tide"))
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
		9:"GX sets and budget racers", 10:"Zip handhelds", 11:"link races on two Zips",
		13:"Zip travel games", 15:"two-player Arc sets", 16:"Arc repairs", 17:"gifts",
		18:"racing wheels", 27:"Vector collectors"
	}.get(day, "games and spares")
	var summary := "%s • %s%s" % [traffic, interest, " • Used sign up" if advertised(store) else ""]
	if day >= 10 and day % 7 in [3, 4]:
		summary += "\nSunday club • Charlie usually asks about a GX and spare pad."
	if store.data.phase == "prep":
		if day in [4,5] and store.data.history.get("Casey") == "sold":
			summary += "\nCasey needs a GX Save 8 by Sunday."
		if day in [6, 7] and _referral(store.data):
			summary += "\nBlair sent Nell for Tidebound ($26). Stock the used rack before opening Tuesday."
		elif day in [8, 9] and _second_chance(store.data):
			summary += "\nNell will try again Thursday for Tidebound ($26)."
	return summary
