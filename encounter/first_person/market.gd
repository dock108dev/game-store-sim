extends RefCounted
## Local shop district. Only settlements and the overnight boundary write here.
## Quotes, loading and looking in the paper never advance the district.
const Catalog = preload("res://first_person/catalog.gd")
static var products := Catalog.products()
const TAP_LAST_ORDER = 365
# Retired same-day orders can still be in inventory or on receipts.
const LEGACY_EXPRESS_FEE = 400
const LOCAL = {"chain":0, "used":0, "club":0, "fulfilled":{}}


# Stable product history. Audience measures potential reach, print limits stock.
# Replay keeps a game in circulation. Collector following attracts specialists
# independently of production numbers. The last column is a playable alternative.
enum { AUDIENCE, PRINT, REPLAY, FANS, PITCH, SUBSTITUTE }
const PROFILE = {
	"curb":   [9, 6, 3, 2, "School racing league", "rally"],
	"rally":  [6, 4, 3, 1, "Weekend time trials", "curb"],
	"tide":   [7, 4, 2, 2, "Map hunters", "reef"],
	"orbit":  [8, 6, 3, 0, "Family co-op", "bug"],
	"signal": [2, 1, 0, 2, "One-night mystery", "glass"],
	"fury":   [8, 5, 3, 1, "Arcade fighters", "street"],
	"street": [7, 5, 3, 1, "Four-player clubs", "fury"],
	"glass":  [2, 1, 1, 3, "Small-press puzzle fans", "signal"],
	"skate":  [6, 4, 2, 1, "Trick score chasers", "rally"],
	"bug":    [4, 5, 1, 0, "Young puzzlers", "orbit"],
	"nova":   [6, 6, 1, 1, "Big-budget space saga", "tide"],
	"reef":   [3, 2, 2, 2, "Fishing enthusiasts", "tide"],
	"kite":   [7, 5, 2, 0, "Bus commuters", "camp"],
	"worm":   [7, 4, 3, 1, "Speed runners", "turbo"],
	"pearl":  [4, 3, 2, 2, "Pocket adventures", "camp"],
	"camp":   [2, 1, 0, 0, "Short campfire stories", "pearl"],
	"turbo":  [8, 5, 3, 1, "Portable high scores", "worm"],
	"comet":  [6, 3, 3, 2, "Kitchen challenges", "worm"],
	"ring":   [6, 5, 3, 1, "Arcade boxing", "lake"],
	"grid":   [8, 6, 3, 1, "Split-screen racers", "ring"],
	"pet":    [5, 6, 2, 0, "Family pet care", ""],
	"ash":    [5, 2, 1, 3, "Strategy clubs", "vector"],
	"lake":   [6, 6, 1, 0, "This season’s rosters", "ring"],
	"vector": [2, 1, 1, 3, "Cult space tactics", "ash"],
}


static func _opening(product: String, day: int) -> Dictionary:
	var local := LOCAL.duplicate(true)
	var age: int = day - products[product].release
	if age >= 0:
		local.chain = 0 if age >= _end(product) else mini(2, PROFILE[product][PRINT])
		local.used = int(age > 4 or product == "curb")
	if product == "curb" and day == 3:
		local.chain = 0
	return local


static func _read(d: Dictionary, product: String) -> Dictionary:
	return d.market[product] if d.market.has(product) else _opening(product, d.day)


static func _row(d: Dictionary, product: String) -> Dictionary:
	if not d.market.has(product):
		d.market[product] = _opening(product, d.day)
	return d.market[product]


static func sold(d: Dictionary, product: String) -> void:
	if products[product].type != "Game":
		return
	var units: Dictionary = _row(d, product).fulfilled
	var key := str(d.day)
	units[key] = units.get(key, 0) + 1


static func refund(d: Dictionary, product: String, sale_day := 0) -> void:
	# A return from a business predating local history must not cancel a
	# different buyer. Ignore unknown or already expired sale days.
	if not d.market.has(product):
		return
	var units: Dictionary = d.market[product].fulfilled
	var key := str(sale_day)
	if units.has(key):
		units[key] -= 1
		if not units[key]:
			units.erase(key)


static func valid(store, d: Dictionary) -> bool:
	for product in d.market:
		if not PROFILE.has(product) or d.day < products[product].release:
			return false
		var local = d.market[product]
		if not store._fields(local, LOCAL) or local.chain > 6 or local.used > 4 or local.club > 7:
			return false
		for key in local.fulfilled:
			if not key is String or not key.is_valid_int() or str(int(key)) != key or int(key) < maxi(1, d.day - 7) or int(key) > d.day:
				return false
			var count = local.fulfilled[key]
			if not (count is int or count is float) or not is_finite(count) or count < 1 or count > 48 or count != int(count):
				return false
			local.fulfilled[key] = int(count)
	return true


static func takes_rival(d: Dictionary, product: String, price: int) -> bool:
	# Only call once when the visitor commits to leaving, never for previews.
	var quote := public_quote(d, product)
	if price <= 0 or price not in [quote.mainstream, quote.specialist]:
		return false
	var local := _row(d, product)
	if price == quote.mainstream:
		local.chain -= 1
	else:
		local.used -= 1
	return true


# The distributor retires shorter runs sooner. Reprints bring new supply at a
# lower cost. Neither event changes a paid acquisition or an original printing.
static func _end(product: String) -> int:
	return 365 + 180 * PROFILE[product][PRINT]


const REPRINTS = ["curb", "glass", "nova", "tide", "worm", "pet"]


static func printing(product: String, day: int) -> int:
	return 2 if product in REPRINTS and day >= products[product].release + 120 else 1


static func _reprint(product: String, age: int) -> bool:
	return product in REPRINTS and age >= 120 and age < 210


# The distributor runs out between shipments. Stagger the schedule by
# title and world, independently of looking at the sheet or changing stickers.
# Small print runs stay unavailable longer. Reprints restore normal ordering.
static func restock_day(d: Dictionary, product: String) -> int:
	if d.day <= 29 or not PROFILE.has(product):
		return 0
	var age: int = d.day - products[product].release
	if age < 7 or age >= _end(product) or _reprint(product, age):
		return 0
	var duration := maxi(1, 5 - PROFILE[product][PRINT])
	var phase: int = (d.day + hash([d.seed, Catalog.seed_id(product), "distributor"])) % 13
	if phase >= duration:
		return 0
	var wait_days := duration - phase
	if product in REPRINTS and age < 120:
		wait_days = mini(wait_days, 120 - age)
	# Never promise a future delivery after publication ends.
	return d.day + wait_days if age + wait_days < _end(product) else 0


static func _rediscovered(product: String, age: int) -> bool:
	return (product == "glass" and age >= 1750 and age < 1860) or (
			product == "vector" and age >= 3600 and age < 3710)


static func _percent(base: int, percent: int) -> int:
	return int(base * percent / 100.0)


# Only local stock can vary within a day. A historical invoice must fit its
# dated supply window, even though today's stock cannot recover the old mix.
const GLUT = 90
const STANDARD = 100
const SHORTAGE = 110


static func _rate(product: String, day: int, age: int, local_rate: int) -> int:
	if age < 0 or age >= _end(product):
		return 0
	if day <= 28:
		return STANDARD
	if _reprint(product, age):
		return 70
	return 80 if age > 180 else local_rate


static func allowed_basis(product: String, acquired_day: int, cost: int) -> bool:
	if not products.has(product) or acquired_day < 0 or cost <= 0:
		return false
	var title: Dictionary = products[product]
	# Migrated stock has no order date and predates variable wholesale.
	if acquired_day == 0:
		return cost == title.cost or (title.type == "Game" and cost == title.cost + LEGACY_EXPRESS_FEE)
	var age: int = acquired_day - title.release
	if title.type != "Game":
		return (product != "tap" or acquired_day <= TAP_LAST_ORDER) and cost == title.cost and (age >= 0 or (title.type == "Console" and age == -1))
	for local_rate in [GLUT, STANDARD, SHORTAGE]:
		var rate := _rate(product, acquired_day, age, local_rate)
		if not rate:
			return false
		var wholesale := _percent(title.cost, rate)
		if cost == wholesale or (age > 0 and cost == wholesale + LEGACY_EXPRESS_FEE):
			return true
	return false


static func advance(d: Dictionary) -> void:
	var day: int = d.day + 1
	for product in PROFILE:
		var age: int = day - products[product].release
		if age < 0:
			continue
		var local := _row(d, product)
		local.fulfilled.erase(str(day - 8))
		local.club = maxi(0, local.club - 1)
		if (product == "curb" and d.get("event_done", false)) or (product == "comet" and d.get("bonus_tickets", 0) > 0):
			local.club = 7
		if product == "curb" and day <= 4:
			local.chain = 0 if day == 3 else 2
			continue
		# One stable draw for purchases elsewhere in town. Shop floor choices
		# have already consumed rival stock when those visitors left.
		var roll := hash([d.seed, day, Catalog.seed_id(product), "mall"])
		var profile: Array = PROFILE[product]
		if roll % 14 < profile[AUDIENCE]:
			local.chain = maxi(0, local.chain - 1)
		if (roll >> 8) % 11 < profile[REPLAY]:
			local.used = maxi(0, local.used - 1)
		if age == 0 or day % 7 == 1 or (_reprint(product, age) and age == 120):
			if age < _end(product):
				local.chain = 6 if _reprint(product, age) else profile[PRINT]
		# Used specialist buys small batches on Saturdays, often after a launch.
		if age >= 4 and day % 7 == 4 and (roll >> 16) % 7 < profile[PRINT]:
			local.used = mini(4, local.used + (2 if age < 365 else 1))


static func _clearance(d: Dictionary, product: String) -> bool:
	return (product == "curb" and d.day == 2) or (d.day > 28 and
			d.day % 7 in [4, 5] and hash([d.seed, floori((d.day - 1) / 7.0), Catalog.seed_id(product)]) % 4 == 0)


static var titles := PROFILE.keys()


# The game club prints one pick each Wednesday. Every game gets a turn,
# including slow titles. The offset is independent of shelves and visits.
static func featured(d: Dictionary) -> String:
	if d.day <= 28:
		return ""
	var week := floori((d.day - 29) / 7.0)
	return titles[(hash([d.seed, "club column"]) + week) % PROFILE.size()]


static func _interest(d: Dictionary, product: String, local: Dictionary, age: int) -> int:
	if age < 0:
		return 0
	var profile: Array = PROFILE[product]
	var title: Dictionary = products[product]
	var reach: int = profile[AUDIENCE]
	reach += hash([d.seed, title.platform]) % 3 - 1
	if title.platform != "GX" and day_since_console(d, title.platform) < 35:
		reach -= 2
	if age < 7:
		reach += 4
	elif age > 42:
		reach -= 3 - profile[REPLAY]
	if age > 365:
		reach -= 3
	if age > _end(product):
		reach -= 2
	if d.day % 365 >= 335:
		reach += 2
	if _reprint(product, age):
		reach -= 3
	if product == "lake" and age >= 300:
		reach -= 4
	if _rediscovered(product, age):
		reach += 11 + profile[FANS]
	if local.club:
		reach += 5
	if featured(d) == product:
		# More conversations, not a guaranteed visit. Previous purchases
		# still saturate the local audience during the feature.
		reach += 10
	if not local.chain and not local.used and age < _end(product):
		reach += 2
	if local.used >= 3:
		reach -= 2
	var alternative: String = profile[SUBSTITUTE]
	if alternative and d.market.has(alternative) and d.market[alternative].chain and _clearance(d, alternative):
		reach -= 2
	for count in local.fulfilled.values():
		reach -= int(count) if profile[REPLAY] >= 2 else 2 * int(count)
	return maxi(0, reach)


static func day_since_console(d: Dictionary, platform: String) -> int:
	return d.day - products[platform.to_lower()].release


static func public_quote(d: Dictionary, product: String) -> Dictionary:
	var title: Dictionary = products[product]
	var quote := {"day":d.day, "wholesale":title.cost, "mainstream":0,
		"specialist":0, "rival":0, "signal":"steady", "cause":"Distributor list",
		"featured":false, "bulletin":""}
	if not PROFILE.has(product):
		return quote
	var age: int = d.day - title.release
	var local := _read(d, product)
	var demand := _interest(d, product, local, age)
	quote.signal = "wanted" if demand >= 8 else ("quiet" if demand <= 3 else "steady")
	var expired := age >= _end(product)
	var reprint := _reprint(product, age)
	var sale := _clearance(d, product)
	if age < 0:
		quote.wholesale = 0
		quote.cause = "Due shortly" if age >= -3 else "Announced"
		return quote
	var local_rate := STANDARD
	if local.chain >= 4 or local.used >= 3:
		local_rate = GLUT
	elif not local.chain and not local.used:
		local_rate = SHORTAGE
	quote.wholesale = _percent(title.cost, _rate(product, d.day, age, local_rate))
	if local.chain:
		quote.mainstream = _percent(title.reference, 70 if sale else (80 if reprint or age > 180 else 100))
	if local.used:
		quote.specialist = _percent(title.reference, 65 if local.used >= 3 else 80)
	quote.rival = mini(quote.mainstream, quote.specialist) if local.chain and local.used else maxi(quote.mainstream, quote.specialist)
	quote.featured = featured(d) == product
	if d.day > 28:
		if quote.featured:
			quote.bulletin = "Club pick • Fans are hunting for this one. A feature can fade before you sell."
		elif quote.mainstream and quote.mainstream < title.reference:
			quote.bulletin = "Big Box has new copies below guide. Gift shoppers check the circular."
		elif not quote.mainstream and quote.signal == "wanted":
			quote.bulletin = "No new copies at Big Box. Some fans will pay extra to play tonight."
		elif quote.specialist:
			quote.bulletin = "Second Spin quotes used stock. A gift buyer may still want a sealed copy."
		elif quote.signal == "quiet":
			quote.bulletin = "Few inquiries. Check your sales before tying up more cash."
	quote.cause = PROFILE[product][PITCH]
	if _rediscovered(product, age):
		quote.cause = "Fanzine revival"
	elif local.club:
		quote.cause = "Club buzz • %d days" % local.club
	elif product == "curb" and d.day == 3:
		quote.cause = "Racer sale sold out"
	elif reprint:
		quote.cause = "Budget reprint"
	elif sale and local.chain:
		quote.cause = "Weekend clearance" if d.day > 28 else "One-day racer sale"
	elif expired:
		quote.cause = "Out of print"
	elif product == "lake" and age >= 300:
		quote.cause = "Next season released"
	elif age < 7:
		quote.cause = "Launch week"
	elif not quote.rival:
		quote.cause = "Both rivals sold out"
	elif local.used >= 3:
		quote.cause = "Flood of trade-ins"
	elif local.fulfilled and demand <= 3:
		quote.cause = "Regulars stocked up"
	elif d.day % 7 == 1 and local.chain:
		quote.cause = "Wednesday restock"
	return quote


# Lena and Gus will take used stock. A gift shopper compares boxed new
# copies. Max and Mari only detour for weekend clearance on the same new game.
# Collectors, explicit pickups and ordinary regulars have their own terms.
static func competing_price(d: Dictionary, who: String, product: String) -> int:
	if who not in ["Lena","Gus","Belle","Max","Mari"] or not PROFILE.has(product):
		return 0
	var ad := public_quote(d,product)
	if who in ["Lena","Gus"]:
		return ad.rival
	if who == "Belle" or _clearance(d, product):
		return ad.mainstream
	return 0


static func substitute(product: String) -> String:
	return PROFILE[product][SUBSTITUTE] if PROFILE.has(product) else ""


# Selection weights stay private and are recalculated at admission from the
# saved district. Each temperament samples its own compatible games.
const WALK_INS = ["Lena", "Hal", "Mari", "Gus", "Vida", "Belle", "Max"]


static func visits(d: Dictionary) -> Array:
	if d.day <= 28:
		return []
	var rows := []
	var interests := {}
	for product in PROFILE:
		var age: int = d.day - products[product].release
		interests[product] = _interest(d, product, _read(d, product), age)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([d.seed, d.day, "walk-ins"])
	var first := rng.randi_range(0, WALK_INS.size() - 1)
	var count := rng.randi_range(3, 4) + int(d.day % 7 in [4, 5])
	for index in count:
		var who: String = WALK_INS[(first + index) % WALK_INS.size()]
		var collector := who in ["Hal", "Vida"]
		var weights := PackedFloat32Array()
		var total := 0
		for product in PROFILE:
			var interest: int = interests[product]
			var weight: int = interest * PROFILE[product][FANS] if collector else interest
			if who == "Max":
				weight *= PROFILE[product][REPLAY] + 1
			elif who == "Belle" and products[product].reference <= 2500:
				weight *= 2
			if collector and _rediscovered(product, d.day - products[product].release):
				weight *= 3
			weights.append(weight)
			total += weight
		if not total:
			continue
		var product: String = titles[rng.rand_weighted(weights)]
		var age: int = d.day - products[product].release
		var percent := rng.randi_range(0, 3) * 5 + 85
		if collector:
			percent += 20 + PROFILE[product][FANS] * 5
			if _rediscovered(product, age):
				percent += 30
		elif who == "Mari":
			percent += 15
		elif who in ["Max", "Belle"]:
			percent += 10
		elif who == "Gus":
			percent -= 20
		if not collector and (_reprint(product, age) or age > 365):
			percent -= 20
		var local := _read(d, product)
		# Attention changes what enthusiasts will pay, not just which
		# aisle they visit. Dealers and bargain hunters keep their budgets.
		if who not in ["Lena","Gus"]:
			if not local.chain and interests[product] >= 8:
				percent += 10
			if featured(d) == product and who != "Belle":
				percent += 15
		rows.append({"name":who, "product":product, "appearance":WALK_INS.find(who) % 6,
			"budget":_percent(products[product].reference, percent)})
	return rows
