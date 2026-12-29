extends RefCounted
## Local shop district. Only settlements and the overnight boundary write here.
## Quotes, loading and looking in the paper never advance the district.
const Catalog = preload("res://first_person/catalog.gd")
static var products := Catalog.products()
const LOCAL = {"chain":0, "used":0, "club":0, "fulfilled":{}}


static func _opening(product: String, day: int) -> Dictionary:
	var local := LOCAL.duplicate(true)
	if product == "curb":
		local.chain = 0 if day == 3 else 2
		local.used = 1
	return local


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
		if not products.has(product) or products[product].type != "Game":
			return false
		var local = d.market[product]
		if not store._fields(local, LOCAL) or local.chain > 6 or local.used > 4 or local.club > 7:
			return false
		for key in local.fulfilled:
			if not key is String or str(int(key)) != key or int(key) < maxi(1, d.day - 7) or int(key) > d.day:
				return false
			var count = local.fulfilled[key]
			if not (count is int or count is float) or not is_finite(count) or count < 1 or count > 48 or count != int(count):
				return false
			local.fulfilled[key] = int(count)
	return true


static func advance(d: Dictionary) -> void:
	var curb := _row(d, "curb")
	if d.day == 2:
		curb.chain = 0
	elif d.day == 3:
		curb.chain = 2
	for local in d.market.values():
		local.fulfilled.erase(str(d.day - 7))


static func public_quote(d: Dictionary, product: String) -> Dictionary:
	var title: Dictionary = products[product]
	var quote := {"day":d.day, "wholesale":title.cost, "mainstream":0,
		"specialist":0, "rival":0, "signal":"steady", "cause":"Distributor list"}
	if product != "curb":
		return quote
	var local: Dictionary = d.market[product] if d.market.has(product) else _opening(product, d.day)
	quote.mainstream = (1400 if d.day == 2 else title.reference) if local.chain else 0
	quote.specialist = 1600 if local.used else 0
	quote.rival = mini(quote.mainstream, quote.specialist) if local.chain and local.used else maxi(quote.mainstream, quote.specialist)
	if d.day == 2:
		quote.cause = "One-day racer sale"
	elif not local.chain:
		quote.cause = "Racer sale sold out"
	else:
		quote.cause = "After-school racers"
	return quote


static func visits(_d: Dictionary) -> Array:
	return []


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
