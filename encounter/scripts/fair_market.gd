extends SceneTree
## Public-information policies for #119. Run through fair_market.py.
## The driver owns arrival and settlement. Decisions never receive a roster.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
const Market = preload("res://first_person/market.gd")
const HORIZONS := [7, 28, 90, 365]
const STAPLES := ["rally", "orbit", "curb", "tide", "worm", "signal", "fury", "street", "glass", "kite", "ash", "reef"]

var shop
var policy: String
var failed := false
var quotes := {}
var launches := {}
var cash_trade_count := 0
var bad_bids := 0
var stress := ""
var shortages := 0


func check(ok: bool, action: String) -> bool:
	if not ok:
		failed = true
		push_error("%s day %d %s %s" % [policy, shop.data.day, action, shop.error])
	return ok


func quote(product: String) -> Dictionary:
	if product not in quotes:
		quotes[product] = Market.public_quote(shop.data, product)
	return quotes[product]


func sticker(id: String) -> int:
	var item: Dictionary = shop.data.items[id]
	var guide: int = shop.resale(item.product, item.condition)
	if shop.data.day == 1 or shop.catalog[item.product].type != "Game":
		return guide
	var target := guide
	match policy:
		"markup": target = roundi(item.cost * 1.7)
		"discount":
			var rival: int = quote(item.product).rival
			target = mini(guide - 100, rival - 100) if rival else guide - 100
		"premium": target = roundi(guide * 1.1)
		"reader":
			var ad := quote(item.product)
			if ad.signal == "wanted" and (not ad.rival or ad.rival > guide):
				target += 100
			elif ad.signal == "quiet" or (ad.rival and ad.rival < guide):
				target = maxi(item.cost + 100, guide - 200)
		"pricing", "selective":
			# Never discount a promised copy because of a mall ad. Stay
			# at guide for the January appointments and for open copies.
			if shop.data.day <= 28 or shop.data.hold.get("unit") == id or item.kind != "new":
				return guide
			var ad := quote(item.product)
			if ad.get("featured",false) or (ad.signal == "wanted" and not ad.mainstream):
				target += 200
			elif ad.mainstream and ad.mainstream < guide and (
					ad.signal == "quiet" or ad.cause in ["Budget reprint", "Weekend clearance"]):
				# Match a new-box ad only if at least half the guide spread remains.
				var match_price := guide - ceili((guide - ad.mainstream) / 100.0) * 100
				if match_price > item.cost and 2 * match_price >= guide + item.cost:
					target = match_price
		"used":
			if item.kind == "used" and item.product != "curb":
				target -= 100
		"collector":
			var variant: Dictionary = item.get("variant", {})
			if variant.get("printing") == 1 and variant.get("manual", false):
				target += 200
		"speculator":
			if item.product in ["glass", "ash", "vector"] or quote(item.product).signal == "wanted":
				target = roundi(guide * 1.5)
		"cash":
			if shop.data.day % 7 in [6, 0] and shop.data.cash < shop.RENT:
				target -= 200
	# The in-store buttons start from guide and change prices by whole dollars.
	var steps := roundi((target - guide) / 100.0)
	return guide + maxi(steps, ceili((100 - guide) / 100.0)) * 100


func reserve_cash() -> int:
	var day: int = shop.data.day % 7
	if policy == "cash" and shop.data.day >= 7:
		return shop.RENT if day in [6, 0] else 6000
	return shop.RENT if day == 0 else 8000 if day == 6 else 0


func refill(product: String, owned: Dictionary, count := 1) -> void:
	if owned.get(product, 0) >= count:
		return
	var title: Dictionary = shop.catalog[product]
	if title.release > shop.data.day and product not in ["gx", "zip", "arc"]:
		return
	var cost: int = quote(product).wholesale if title.type == "Game" else title.cost
	if not cost or cost > shop.data.cash - reserve_cash():
		return
	# Only the stress harness restricts purchasing to two order days.
	# The same public stock sheet applies in every condition.
	if shop.data.day > 28 and stress in ["scarce", "combined", "severe"] and shop.data.day % 7 not in [1,4]:
		return
	if shop.supply_status(product):
		shortages += 1
		return
	if shop.order(product, 1):
		owned[product] = owned.get(product, 0) + 1


func prepare() -> void:
	var d: Dictionary = shop.data
	quotes.clear()
	if d.day == 1:
		check(shop.pin("Blair"), "first request")
	elif d.day == 2:
		check(shop.invest("used" if policy == "used" else "hardware"), "Thursday order")
	else:
		if "rack" not in d.upgrades and d.cash >= 16000 and shop.can_upgrade("rack"):
			check(shop.upgrade("rack"), "second rack")
		var owned := {}
		for unit in d.items.values():
			owned[unit.product] = owned.get(unit.product, 0) + 1
		if d.hold:
			refill(d.hold.product, owned)
		if d.day >= 10 and d.day % 7 == 4 and "Charlie" in shop.forecast():
			refill("gx", owned)
			refill("pad", owned)
		for product in launches.get(d.day, []):
			refill(product, owned)
		var selective := policy == "selective"
		if policy == "reader" or (selective and d.day > 28):
			if selective:
				for product in shop.catalog:
					if shop.catalog[product].type == "Game" and quote(product).get("featured",false):
						if d.items.size() < shop.capacity() - 2 and quote(product).signal != "quiet":
							refill(product,owned)
						break
			for product in shop.catalog:
				var title: Dictionary = shop.catalog[product]
				if d.items.size() >= shop.capacity() - 2:
					break
				if title.type == "Game" and title.release <= d.day and quote(product).signal == "wanted":
					refill(product, owned)
		if policy == "speculator":
			for product in ["glass", "ash", "vector"]:
				refill(product, owned, 4)
		for product in STAPLES:
			if d.items.size() >= shop.capacity() - 2:
				break
			if policy == "cash" and shop.catalog[product].release <= d.day and quote(product).wholesale > 1500:
				continue
			refill(product, owned)
	if d.items.values().any(func(i): return i.location == "box"):
		check(shop.receive(), "receive")
	# Preserve existing positions unless the display needs rebalancing.
	var slots := range(shop.capacity())
	var crowded: bool = d.items.size() > slots.size() or d.items.values().any(
		func(i): return shop.catalog[i.product].width > 1)
	var groups := [[], [], [], []]
	for id in d.items:
		var item: Dictionary = d.items[id]
		if item.location == "shelf":
			if not crowded:
				var old_slot: int = item.slot
				slots.erase(old_slot)
				var price := sticker(id)
				if item.price != price:
					check(shop.pick(id) and shop.price(price) and shop.stock(old_slot), "reprice")
				continue
			check(shop.pick(id) and shop.pick(""), "put away")
		if item.location != "backroom" or item.available_day > d.day:
			continue
		var group := 3
		if id == d.hold.get("unit"):
			group = 0
		elif item.product in ["gx", "pad", "arc", "apad", "zip"]:
			group = 1
		elif item.kind == "used":
			group = 2
		groups[group].push_front(id)
	for group in groups:
		for id in group:
			if slots.is_empty():
				break
			var item: Dictionary = d.items[id]
			var width: int = shop.catalog[item.product].width
			var slot: int = slots.front()
			if width == 2:
				slot = -1
				for offset in slots:
					if offset % 4 != 3 and offset + 1 in slots:
						slot = offset
						break
				if slot == -1:
					continue
			elif item.kind == "used" and slots.back() >= 8:
				slot = slots.back()
			if not check(shop.pick(id) and shop.price(sticker(id)) and shop.stock(slot), "stock"):
				return
			slots.erase(slot)
			if width == 2:
				slots.erase(slot + 1)


func appraise() -> void:
	var d: Dictionary = shop.data
	check(shop.inspect_trade(), "inspect")
	var seller: Dictionary = d.seller
	var interested: bool = d.day == 1
	if policy in ["used", "reader", "collector"]:
		var product: String = seller.product
		var available: bool = not d.items.values().any(func(i): return i.product == product)
		if policy == "used":
			interested = product == "curb" or available
		elif policy == "reader":
			interested = interested or (available and quote(product).signal == "wanted")
		else:
			if d.day == 2 and seller.name == "Sam" and seller.variant:
				check(shop.compare_trade(true), "inspect first printing")
			var variant: Dictionary = seller.get("variant", {})
			interested = interested or (variant.get("printing") == 1 and variant.get("manual", false))
	var bid: int = 0
	var choices: Array = shop.bid_choices()
	for choice in choices:
		if choice <= roundi(seller.resale * 0.55):
			bid = maxi(choice, bid)
	if interested and bid and not seller.unsafe and bid + seller.parts < seller.resale \
			and d.cash >= reserve_cash() + bid + seller.parts and d.items.size() < shop.capacity():
		check(shop.offer(bid), "cash bid")
		if seller.status == "counter":
			var counter: int = shop.bid_choices().front()
			if counter + seller.parts <= seller.resale * 0.65 and d.cash >= reserve_cash() + counter + seller.parts:
				check(shop.offer(counter), "accept counter")
		if seller.status == "accepted":
			check(shop.purchase_used(), "pay")
			cash_trade_count += 1
		else:
			bad_bids += 1
	if seller.status in ["ready", "accepted", "counter"]:
		check(shop.refuse(), "pass")


func checkout(id: String) -> void:
	for unit in shop.data.customers[id].basket:
		check(shop.scan(id), "scan")
	check(shop.sale(id), "payment")


func accelerated() -> void:
	# Skip motion only. Store still owns eligibility, reservation, scans and money.
	var d: Dictionary = shop.data
	for id in d.customers:
		var c: Dictionary = d.customers[id]
		c.state = "browsing"
		if shop.reserve(id):
			c.settled = true
			c.line = 0.0
			c.t = 1.0
			checkout(id)
		c.t = 1.0
		c.state = "gone"
	for visit in 4:
		d.seller.status = "ready"
		appraise()
		d.seller.t = 0.0
		shop.next_seller()
		if d.seller.status != "waiting":
			break
	check(d.seller.status in ["completed", "refused"], "seller queue")


func animated() -> void:
	var crowd = Visitors.new(shop)
	var d: Dictionary = shop.data
	for tick in 1200:
		crowd.step(0.25)
		if d.queue and d.customers[d.queue.front()].settled:
			checkout(d.queue.front())
		if d.customers.values().all(func(c): return c.state == "gone"):
			if d.seller.status == "ready":
				appraise()
			if d.seller.status in ["completed", "refused"] and d.seller.t == 0.0:
				return
	check(false, "motion timeout")


func inventory() -> int:
	var value := 0
	for item in shop.data.items.values():
		value += item.cost
	return value


func run(world: int, days: int, motion: bool) -> Array:
	shop = Store.new()
	shop.data.seed = world
	launches.clear()
	for product in shop.catalog:
		var title: Dictionary = shop.catalog[product]
		if title.type == "Game":
			if title.release not in launches:
				launches[title.release] = []
			launches[title.release].append(product)
	cash_trade_count = 0
	bad_bids = 0
	shortages = 0
	var draw := 0
	var lean_days := 0
	var recovered := 0
	var missed := 0
	var initial := inventory()
	var stock_sum := initial
	var profit := 0
	var fixtures := 0
	var costs := 0
	var rows := []
	var failed_day := 0
	for day in range(1, days + 1):
		var d: Dictionary = shop.data
		if not failed_day:
			# One synthetic equity withdrawal before the new week opens.
			# Keep unsold inventory and obligations. Never top up a struggling shop.
			if day == 29 and stress in ["tight", "combined", "severe"]:
				var cap := 1000 if stress == "severe" else 7500
				draw = maxi(0, d.cash - cap)
				d.cash -= draw
				d.opening_cash = d.cash
			prepare()
			if failed or not check(shop.open(), "admit"):
				break
			if motion:
				animated()
			else:
				accelerated()
			if not d.hold and shop.request_name():
				check(shop.pin(shop.request_name()), "pickup")
			if failed or not check(shop.close() and shop.finalize(), "close"):
				break
			if day in HORIZONS and not check(shop._valid(d.duplicate(true)), "invalid horizon checkpoint"):
				break
			if d.phase == "bankrupt":
				failed_day = day
			missed += d.missed
			if day > 28:
				if d.cash < shop.RENT:
					lean_days += 1
				elif lean_days and not recovered:
					recovered = day
			profit += d.margin - d.rent
			fixtures += d.invested
			costs += d.revenue - d.margin
			var stock := inventory()
			stock_sum += stock
			var unpaid: int = d.rent if failed_day else 0
			if not check(d.cash + stock + fixtures + draw - unpaid == 7500 + initial + profit, "asset reconciliation"):
				break
		if day in HORIZONS or day == days:
			var elapsed := failed_day if failed_day else day
			rows.append({"policy": policy + ("-" + stress if stress else ""), "seed": world, "day": day, "failed_day": failed_day,
				"profit": profit, "cash": d.cash, "stock": inventory(), "costs": costs,
				"trades": cash_trade_count, "lost_bids": bad_bids,
				"stock_sum": stock_sum, "elapsed": elapsed, "units": d.total_sold, "promises": d.kept,
				"broken":d.broken, "pending":int(not d.hold.is_empty()), "no_shows":d.no_shows,
				"draw":draw, "shortages":shortages, "missed":missed,
				"lean_days":lean_days, "recovered":recovered})
		if not failed_day and day < days and not check(shop.advance(), "next day"):
			break
	return rows


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	policy = args[0].get_slice("-", 0)
	stress = args[0].get_slice("-", 1) if "-" in args[0] else ""
	if policy in ["keeper", "reserve", "rescue"]:
		push_error("Pickup strategies retired. Use revision 79db00cc to reproduce them.")
		failed = true
		quit(1)
		return
	if stress and (stress not in ["scarce", "tight", "combined", "severe"] or policy not in ["guide", "selective"]):
		push_error("Unknown stress condition")
		failed = true
		quit(1)
		return
	var start := int(args[1])
	for world in range(start, start + int(args[2])):
		var rows := run(world, int(args[3]), false)
		if "parity" in args:
			check(rows == run(world, int(args[3]), true), "motion parity")
		if failed:
			quit(1)
			return
		for row in rows:
			print("MATCH ", JSON.stringify(row))
	print("MATCHES COMPLETE")
	quit(0)
