extends RefCounted
## Endless shop. Prices, costs, bills and payments are integer cents. Keep only
## live copies and today's visitors so the checkpoint stays bounded over time.
const Collection = preload("res://first_person/collection.gd")
const Finance = preload("res://first_person/finance.gd")
const Provenance = preload("res://first_person/provenance.gd")
const Market = preload("res://first_person/market.gd")
const Plan = preload("res://first_person/floor_plan.gd")
const Service = preload("res://first_person/aftercare.gd")
const Catalog = preload("res://first_person/catalog.gd")
const Regulars = preload("res://first_person/regulars.gd")
const Week = preload("res://week_content.gd")

const Campaign = preload("res://first_person/campaign.gd")
const RENT = 15000
const WAGE = 1200
const MAX_COPIES = 128
const MAX_SAVE = 512 * 1024
const CONDITION = {"good": 80, "fair": 60, "worn": 40}

# Ticket receipts stay separate from sales of inventory.
const EVENTS = {
	"qualifier": {"name":"Jo’s time trial", "cost":1000, "rep":16, "attendance":4, "income":1600,
		"description":"Jo wants to start a racing club. Four friends take turns on one GX at $4 each."},
	"league": {"name":"Jo’s league", "cost":2500, "rep":52, "attendance":8, "income":4000,
		"description":"Jo brings eight racers for a Curb bracket at $5 each."},
	"cup": {"name":"Community cup", "cost":6000, "rep":85, "attendance":12, "income":8400,
		"description":"Twelve local challengers race for the mall title at $7 each."},
}

# Model is cosmetic. Keep the entitlement, addresses and used-stock rules on "rack".
const RACKS = {
	"wire":{"name":"Wire cart","total":5500},
	"blueberry":{"name":"Blueberry","total":9500},
	"halo":{"name":"Halo tower","total":16500},
}
const DESIGN = {"model":"wire","finishes":{},"window":"gx","walls":"cream","floor":"blue","lights":"warm"}


var catalog: Dictionary = Catalog.products()
var upgrades := {
	"rack": {"name": "Second rack", "cost": RACKS.wire.total, "rep": 4,
		"description": "Eight more spaces. Display used games here to draw bargain hunters and a second seller."},
	"posters": {"name": "Game posters", "cost": 800, "rep": 1,
		"description": "Hang a collection of cover art on the walls."},
	"plants": {"name": "Potted palms", "cost": 1500, "rep": 3,
		"description": "Put a palm in each back corner."},
	"signs": {"name": "Shop signs", "cost": 2800, "rep": 7,
		"description": "Dress up the shop with professional signs."},
	"demo": {"name": "Demo booth", "cost": 9500, "rep": 16,
		"description": "Assign a GX and Curb for racing trials. Keep a spare copy to sell."},
	"expand": {"name": "Next unit", "cost": 21000, "rep": 40,
		"description": "16 more slots after a second rack. Rent rises from $150 to $185 starting next full week."},
	"booth": {"name": "Second booth", "cost": 14500, "rep": 52,
		"description": "Another screen for race nights. Requires the next unit and demo booth. Supply two GX sets and two Curb copies."},
	"remodel": {"name": "Remodel", "cost": 31000, "rep": 70,
		"description": "New lighting, fresh paint and 8 reputation."},
}
var error := ""
var data: Dictionary

const NEW_DAY = {
	"design":DESIGN,
	"archive":{}, "market":{},
	"bonus_tickets":0, "handheld":{"best":0, "rival":6, "rematch":0},
	"service":Service.EMPTY, "plan":{}, "walnut":false, "plaque":false,
	"books":[], "invested":0, "kept_today":0,
	"version": 2, "seed": 1, "rush_day": 0, "demo": [], "best": 0,
	"history": {}, "hold": {}, "kept": 0, "broken": 0, "regulars": 0,
	"rep_gain": 0, "empty_days": 0, "receipts": [], "legacy_sales": 0,
	"legacy_margin": 0, "extra_seller": false, "appraised": false,
	"trials": 0, "conversions": 0, "demo_margin": 0, "stockouts": 0,
	"fair_declines":0, "no_shows":0, "demo_wait":0.0, "reorder":"",
	"settings": {"left":false, "assist":true, "mute":false, "large":false,
		"contrast":false, "haptic":false, "slow":false, "hints":true,
		"badge":"Jamie", "sign":"Replay Junction", "sleeve":"Teal"},
	"day": 1, "phase": "prep", "cash": 7500, "rep": 0,
	"items": {}, "carried": "", "stack": [], "next_id": 1, "upgrades": [], "total_sold": 0,
	"queue": [], "customers": {}, "seller": {}, "clock": 0.0,
	"sold": 0, "revenue": 0, "margin": 0, "missed": 0,
	"lease_day":0, "clerk":false, "restocked":0, "booked":0,
	"opening_cash": 7500, "spent": 0, "rent": 0,
	"event": "", "event_done": false, "attendance": 0, "event_income": 0,
	"events_hosted": 0, "cups": 0,
}
const COPY = {
	"variant":{}, "acquired":0,
	"seller": "", "product": "", "kind": "new", "condition": "new", "price": 0, "cost": 0,
	"location": "box", "slot": -1, "available_day": 1,
}
const CUSTOMER = {
	"missing":"", "reason":"", "basket": [], "scanned": 0, "budget": 0, "addon": "", "used_only": false,
	"asked": false, "demo": false, "name": "", "product": "", "appearance": 0, "arrival": 0.0, "state": "waiting",
	"settled": false, "offer": 0, "decision": "pending", "item": "",
	"fixture": 0, "t": 0.0, "line": 2.0, "budget_percent": 100,
}
const SELLER = {
	"terms":{}, "variant":{},
	"name": "Sam", "unsafe":false, "parts":0, "inspected": false, "unit": "", "status": "waiting", "product": "", "condition": "", "asking": 0,
	"resale": 0, "accepted": 0, "floor": 0, "t": 0.0,
}


func _init():
	upgrades.merge(Service.TOOLS)
	upgrades.merge(Plan.OFFERS)
	data = NEW_DAY.duplicate(true)
	data.seed = randi_range(1, 999999)

	for pack in 2:
		for product in ["curb", "tide", "orbit"]:
			_add_copy(product, catalog[product].cost)


func _fail(reason: String) -> bool:
	error = reason
	return false


func _add_copy(product: String, cost: int, condition := "new") -> void:
	var item := COPY.duplicate()
	item.product = product
	item.cost = cost
	item.acquired = data.day
	item.condition = condition
	item.available_day = data.day
	if condition != "new":
		item.kind = "used"
		item.location = "backroom"
		item.available_day += 1
	data.items[str(data.next_id)] = item
	data.next_id += 1


func _capacity(owned: Array) -> int:
	return 32 if "expand" in owned else 16 if "rack" in owned else 8


func capacity() -> int:
	return _capacity(data.upgrades) + (6 if "hooks" in data.upgrades else 0) + (8 if "cabinet" in data.upgrades else 0) + (8 if "bin" in data.upgrades else 0)


func display_slots() -> Array:
	var slots := []
	for rack in Plan.fixtures(data.upgrades):
		for col in 8:
			if rack!=4 or col%4!=3: slots.append(rack*8+col)
	return slots


static func _money(cents: int) -> String:
	return "$%d" % (cents/100) if cents%100==0 else "$%.2f" % (cents*.01)


static func rent_day(day: int) -> int:
	return day + (7-day%7)%7


func budget(cost: int) -> Dictionary:
	var left: int = data.cash-cost
	var rent := rent_due(data)
	return {"left":left, "due":rent_day(data.day), "rent":rent,
		"gap":maxi(0,rent-left), "shortfall":maxi(0,-left)}


func budget_text(cost: int) -> String:
	var b := budget(cost)
	var balance := "%s short" % _money(b.shortfall) if b.shortfall else "%s left" % _money(b.left)
	var risk := "need "+_money(b.gap) if b.gap else "covered"
	return "%s  •  Day %d rent %s  •  %s" % [balance,b.due,_money(b.rent),risk]


func rack_quote(model: String) -> Dictionary:
	if model not in RACKS:
		return {"name":"","cost":0,"total":0,"blocker":"Unknown model."}
	var q: Dictionary = RACKS[model].duplicate()
	var credit: int = RACKS[data.design.model].total if "rack" in data.upgrades else 0
	q.cost = maxi(0,q.total-credit)
	q.blocker = ""
	if data.phase!="prep":
		q.blocker = "Change displays before opening."
	elif q.total<=credit:
		q.blocker = "Installed" if q.total==credit else "Higher tier installed."
	elif data.rep<upgrades.rack.rep:
		q.blocker = "Requires %d reputation." % upgrades.rack.rep
	elif q.cost>data.cash:
		q.blocker = "Short by %s." % _money(q.cost-data.cash)
	return q


func _valid_design(draft: Dictionary, owned: Array) -> bool:
	if not _fields(draft,DESIGN) or not draft.model in RACKS or not draft.window in ["gx","zip"]:
		return false
	if draft.model!="wire" and "rack" not in owned:
		return false
	for key in draft.finishes:
		if key not in ["0","1","2","3"] or int(key)*8>=_capacity(owned):
			return false
		if draft.finishes[key] not in ["cobalt","jade","plum","orange"]:
			return false
	if draft.walls not in ["cream","cobalt"] or draft.floor not in ["blue","charcoal"] or draft.lights not in ["warm","cool"]:
		return false
	for key in ["walls","floor","lights"]:
		if draft[key]!=DESIGN[key] and "remodel" not in owned:
			return false
	return true


func design_blocker(id: String, plan: Dictionary, design: Dictionary) -> String:
	if data.phase!="prep": return "Change displays before opening."
	var owned: Array = data.upgrades.duplicate()
	if id and id not in owned: owned.append(id)
	if not _valid_design(design,owned): return "Choose a compatible finish or unlock the remodel."
	if id=="rack":
		var quote := rack_quote(design.model)
		if quote.blocker: return quote.blocker
	elif design.model!=data.design.model:
		return "Choose the new rack in Displays first."
	elif id:
		var blocker := _upgrade_reason(id)
		if blocker: return blocker
	return Plan.problem(plan,owned)


# No save, signal or yield between validation and publishing the finished room.
func install(id: String, plan: Dictionary, design: Dictionary) -> bool:
	error = design_blocker(id,plan,design)
	if error: return false
	if id:
		var cost: int = rack_quote(design.model).cost if id=="rack" else upgrades[id].cost
		_pay(cost)
		data.invested += cost
		if id not in data.upgrades:
			data.upgrades.append(id)
		if id=="expand":
			data.lease_day = rent_day(data.day)+7
		if id=="remodel":
			data.rep = mini(100, data.rep+8)
			if data.rep==100: data.plaque = true
	data.plan = plan.duplicate(true)
	data.design = design.duplicate(true)
	return true


func arrange(plan: Dictionary) -> bool:
	if data.phase!="prep" or not Plan.valid(plan, data.upgrades):
		return _fail("Leave the aisles clear. Choose another marked position.")
	data.plan = plan.duplicate(true)
	return true


func print_labels() -> bool:
	if data.phase!="prep" or "printer" not in data.upgrades:
		return _fail("Install a printer before opening.")
	for id in data.items:
		var i = data.items[id]
		if i.location=="shelf" and i.kind=="new" and i.slot<32 and catalog[i.product].type=="Game" and id!=data.hold.get("unit",""):
			i.price = catalog[i.product].reference
	return true


func fits(slot: int, width: int, product := "", price := 0) -> bool:
	if slot < 0 or slot/8 not in Plan.fixtures(data.upgrades) or slot % 4 + width > 4:
		return false
	if not product and data.carried:
		var held = data.items[data.carried]
		product = held.product
		price = held.price
	if product and not Plan.accepts(slot,catalog[product],price): return false
	for item in data.items.values():
		if item.slot >= 0 and slot < item.slot + catalog[item.product].width and slot + width > item.slot:
			return false
	return true


func occupied_spaces(location := "shelf") -> int:
	var spaces := 0
	for item in data.items.values():
		if item.location == location:
			spaces += catalog[item.product].width
	return spaces


func free_slot() -> int:
	var width: int = catalog[data.items[data.carried].product].width if data.carried else 1
	if data.carried and data.items[data.carried].kind == "used" and "rack" in data.upgrades:
		for slot in range(8, 16):
			if fits(slot, width):
				return slot
	for slot in display_slots():
		if fits(slot, width):
			return slot
	return -1


func receive() -> bool:
	error = ""
	if data.phase != "prep":
		return _fail("Receive stock before opening.")
	var received := false
	for item in data.items.values():
		if item.location == "box":
			item.location = "backroom"
			received = true
	return received or _fail("No delivery waiting.")


# The front copy stays in carried. Reserve up to six case widths from the
# received stock, preserving all individual sticker prices and identities.
const STACK_WIDTH := 6


func load_stack() -> bool:
	error = ""
	if data.phase != "prep" or data.carried:
		return _fail("Finish handling the current case first.")
	var room := STACK_WIDTH
	for id in data.items:
		var item = data.items[id]
		if item.location != "backroom" or item.available_day > data.day:
			continue
		var width: int = catalog[item.product].width
		if width > room:
			continue
		room -= width
		if not data.carried:
			pick(id)
		else:
			data.stack.append(id)
		if room == 0:
			break
	if not data.carried:
		return _fail("No received cases ready.")
	_default_sticker()
	return true


func _default_sticker():
	var item = data.items[data.carried]
	if not item.price:
		price(resale(item.product,item.condition))


func pick(id: String) -> bool:
	error = ""
	if data.phase not in ["prep","open"]:
		return _fail("Finish closing before handling stock.")
	if id == "":
		data.stack.clear()
		data.carried = ""
		return true
	if data.carried != "":
		return _fail("Put down the current case first.")
	var item: Dictionary = data.items.get(id, {})
	if data.hold.get("name") == "Rory" and data.hold.unit == id:
		return _fail("That is the signed tournament pickup.")
	if item.is_empty() or item.location not in ["shelf", "backroom"]:
		return _fail("Receive the delivery first.")
	if data.phase == "open" and item.location != "backroom":
		return _fail("While open, fetch a copy from the backroom.")
	if item.available_day > data.day:
		return _fail("Trade-ins are ready tomorrow.")
	item.location = "backroom"
	item.slot = -1
	data.carried = id
	return true


func price(cents: int) -> bool:
	error = ""
	if data.phase not in ["prep","open"] or data.carried == "":
		return _fail("Pick up a case before pricing.")
	if cents < 100 or cents > 99999:
		return _fail("Choose a price from $1 to $999.99.")
	data.items[data.carried].price = cents
	return true


func stock(slot := -1) -> bool:
	error = ""
	if data.phase not in ["prep","open"] or data.carried == "":
		return _fail("Pick up a case before stocking.")
	var item: Dictionary = data.items[data.carried]
	if item.price == 0:
		return _fail("Set a price first.")
	if slot == -1:
		slot = free_slot()
	if not fits(slot, catalog[item.product].width):
		return _fail("Choose free space on the same row. Consoles need two slots.")
	item.slot = slot
	item.location = "shelf"
	_reserve_hold()
	data.carried = data.stack.pop_front() if data.stack else ""
	if data.carried:
		_default_sticker()
	return true


func _pay(cents: int) -> void:
	data.spent += cents
	data.cash -= cents


func wholesale(product: String) -> int:
	if product == "tap" and data.day > Market.TAP_LAST_ORDER: return 0
	return Market.public_quote(data,product).wholesale if catalog[product].type == "Game" else catalog[product].cost


# A quoted wholesale price is not a guarantee of supply. A dated invoice
# remains valid even when today's distributor cannot fill the order.
func supply_status(product: String) -> String:
	var day := Market.restock_day(data, product)
	return "Sold out • orders reopen day %d" % day if day else ""


func order_blocker(product: String, qty: int) -> String:
	if data.phase != "prep" or not catalog.has(product) or not catalog[product].active:
		return ("Order active titles before opening.")
	var title: Dictionary = catalog[product]
	var advance: bool = product in ["gx","zip","arc"] and data.day == title.release - 1
	if advance or (product in ["zip","arc"] and data.day == title.release):
		if qty != 1 or data.items.values().any(func(i): return i.product == product):
			return ("Only one launch allocation. Reorder the day after launch.")
	elif title.release > data.day or (product == "gx" and data.day == 3):
		return ("Next delivery window starts day %d." % (4 if product == "gx" else title.release))
	if qty < 1 or qty > MAX_COPIES - data.items.size():
		return ("Check the order size and storage.")
	var cost := wholesale(product)
	if not cost:
		return ("Discontinued. Look for a trade instead.")
	var unavailable := supply_status(product)
	if unavailable:
		return (unavailable)
	if qty * cost > data.cash:
		return ("Short by $%.2f. Remove an item or wait." % ((qty * cost - data.cash) * .01))
	return ""


func order(product: String, qty: int) -> bool:
	error = order_blocker(product,qty)
	if error: return false
	var title: Dictionary = catalog[product]
	var cost := wholesale(product)
	_pay(qty * cost)
	if data.reorder == product:
		data.reorder = ""
	for i in qty:
		_add_copy(product, cost)
		if title.type == "Game":
			data.items[str(data.next_id-1)].variant = Provenance.variant(Market.printing(product,data.day),true,true)
			Collection.arrival(data,str(data.next_id-1))
		if title.release != data.day:
			var unit: Dictionary = data.items[str(data.next_id - 1)]
			unit.location = "transit"
			unit.available_day += 1
	_reserve_hold()
	return true


const CARTS = {
	"small":["fury"],
	"hardware":["fury", "gx", "pad"],
	"used":["rack", "fury"],
	"both":["rack", "fury", "gx"],
}


func cart_lines(route: String) -> Dictionary:
	var lines := {}
	for id in CARTS.get(route,[]): lines[id] = 1
	return lines


func cart_cost(route: String) -> int:
	return invoice(cart_lines(route)).cost


func invoice(lines: Dictionary) -> Dictionary:
	var cost := 0
	var count := 0
	var blocker := "" if lines else "Choose a product."
	for id in lines:
		var qty = lines[id]
		if not qty is int or qty<1 or qty>MAX_COPIES or (id not in catalog and id!="rack"):
			return {"cost":0,"blocker":"Invalid order."}
		if id=="rack":
			cost += upgrades.rack.cost
			if qty!=1 or data.day!=2: blocker = "Wire bundle only available on Day 2."
			elif not blocker: blocker = upgrade_blocker(id)
		else:
			count += qty
			cost += wholesale(id)*qty
			if not blocker: blocker = order_blocker(id,qty)
	if count+data.items.size()>MAX_COPIES: blocker = "Not enough storage."
	if cost>data.cash: blocker = "Short by $%.2f for this cart." % ((cost-data.cash)*.01)
	return {"cost":cost,"blocker":blocker}


func invest(route: String) -> bool:
	if not CARTS.has(route) or data.phase != "prep" or data.day != 2:
		return _fail("Choose a Thursday order before opening.")
	return place_order(cart_lines(route))


func place_order(lines: Dictionary) -> bool:
	error = invoice(lines).blocker
	if error: return false
	# Stage away from live references. A blocked allocation cannot leave a
	# partial debit, reserve a copy or install one piece of a bundle.
	var live := data
	data = live.duplicate(true)
	for id in lines:
		if not (upgrade(id) if id=="rack" else order(id,lines[id])):
			data = live
			return false
	live.merge(data,true)
	data = live
	return true


func upgrade_blocker(id: String) -> String:
	if not upgrades.has(id): return "This improvement is unavailable."
	if id=="rack" and "rack" in data.upgrades: return "Installed"
	var reason := design_blocker(id,data.plan,data.design)
	if id in ["rack","expand","hooks","cabinet","bin"] and id not in data.upgrades and not Plan.valid(data.plan,data.upgrades+[id]):
		return "Move a bay to clear this display first."
	return reason


func _upgrade_reason(id: String) -> String:
	if data.phase != "prep" or not upgrades.has(id) or id in data.upgrades:
		return "This improvement is unavailable."
	var option: Dictionary = upgrades[id]
	if id == "expand" and "rack" not in data.upgrades:
		return "Buy the second rack first."
	if id == "booth" and ("expand" not in data.upgrades or "demo" not in data.upgrades):
		return "Install a demo booth and open the next unit first."
	if data.rep < option.rep:
		return "Requires %d reputation." % option.rep
	if data.cash < option.cost:
		return "Not enough cash."
	return ""


func can_upgrade(id: String) -> bool:
	return upgrade_blocker(id).is_empty()


func upgrade(id: String) -> bool:
	if not upgrades.has(id) or id in data.upgrades:
		return _fail("This improvement is unavailable.")
	return install(id,data.plan,data.design)


func rent_due(d: Dictionary) -> int:
	var next_close := rent_day(d.day)
	return RENT + (3500 if d.lease_day and next_close >= d.lease_day else 0)


func hire_clerk() -> bool:
	if data.phase != "prep" or data.rep < 30 or data.clerk or data.cash < WAGE:
		return _fail("Hire once before opening at 30 rep with $12 available.")
	_pay(WAGE)
	data.clerk = true
	return true


# The owner delegates shelf work only. A single synchronous pick/price/stock
# uses the same ownership, pricing and geometry rules as the player.
func clerk_stock() -> bool:
	if not data.clerk or data.phase != "open" or data.carried or data.get("stack", []):
		return false
	for id in data.items:
		var unit: Dictionary = data.items[id]
		if unit.location != "backroom" or unit.available_day > data.day or id == data.hold.get("unit"):
			continue
		for slot in display_slots():
			if not fits(slot, catalog[unit.product].width,unit.product,unit.price if unit.price else resale(unit.product,unit.condition)):
				continue
			if not pick(id):
				break
			if not unit.price:
				price(resale(unit.product, unit.condition))
			if stock(slot):
				data.restocked += 1
				return true
			pick("")
			break
	return false


func forecast() -> String:
	return Regulars.forecast(self)


func profile(who: String) -> Dictionary:
	return Regulars.profile(who, data.history.get(who, ""))


const PICKUPS = Campaign.PICKS


func request_name() -> String:
	if data.day > 28:
		return ""
	if data.stockouts and data.day >= 4 and not data.hold:
		return "Sid"
	return Campaign.appointment(data.day + 1)


func pin(who: String) -> bool:
	if not who or who != request_name() or data.hold or data.phase not in ["prep","open"]:
		return _fail("One active promise at a time. Check the pickup date.")
	data.hold = {"name":who, "product":PICKUPS[who],
		"day":data.day + 1, "unit":""}
	_reserve_hold()
	return true


func _reserve_hold():
	if not data.hold or data.hold.unit:
		return
	for id in data.items:
		var item: Dictionary = data.items[id]
		if item.product != data.hold.product or item.available_day > data.hold.day \
				or item.location in ["customer","demo","quarantine","collection"]:
			continue
		if data.hold.name == "Blair" and item.kind != "used":
			continue
		data.hold.unit = id
		return


# The order is part of the checkpoint. A handheld includes its own AA pair.
const RACE_KIT = ["gx", "curb"]
const FINCH_KIT = ["zip", "turbo"]


func _equipment(products: Array) -> Array:
	var gear := []
	for product in products:
		var found := false
		for id in data.items:
			var i = data.items[id]
			if i.product == product and i.location in ["backroom","shelf"] and i.available_day <= data.day \
					and id != data.carried and id not in data.stack and id != data.hold.get("unit","") and id not in gear:
				gear.append(id)
				found = true
				break
		if not found:
			return []
	return gear


func _install(gear: Array, allocation: Array):
	for id in gear:
		Provenance.opened(data,id)
		allocation.append(id)
		data.items[id].location = "demo"
		data.items[id].slot = -1


func _release(allocation: Array):
	for id in allocation:
		data.items[id].location = "backroom"
	allocation.clear()


func can_fly() -> bool:
	return data.phase == "prep" and data.day >= catalog.turbo.release and not _equipment(FINCH_KIT).is_empty()


func record_finch(score: int) -> bool:
	if score < 0 or score > 12 or not can_fly():
		return _fail("Use an available Zip Pocket and Turbo Finch before opening.")
	var h: Dictionary = data.handheld
	h.best = maxi(h.best,score)
	if score > h.rival and not h.rematch:
		h.rematch = data.day + 1
	return true


func _valid_gear(d: Dictionary, gear: Array, products: Array) -> bool:
	if gear.size() != products.size():
		return false
	for idx in gear.size():
		var id = gear[idx]
		if not id is String or gear.count(id) != 1 or id == d.carried or id in d.stack or id == d.hold.get("unit",""):
			return false
		var unit = d.items.get(id, {})
		if not unit is Dictionary or unit.get("location") != "demo" or unit.get("product") != products[idx]:
			return false
		if unit.slot != -1 or unit.available_day > d.day:
			return false
	return true


func _valid_handheld(d: Dictionary) -> bool:
	var h: Dictionary = d.handheld
	if not _fields(h, NEW_DAY.handheld) or h.best > 12 or h.rival < 6 or h.rival > 12:
		return false
	if d.day < catalog.turbo.release and h != NEW_DAY.handheld:
		return false
	# Beating six takes at least seven. Kit adds a ring on the return visit.
	if h.rival == 7 or (h.rematch == d.day and h.rival < 8):
		return false
	if h.rival > 6 and (d.day <= catalog.turbo.release or h.rival > h.best + 1):
		return false
	if h.rematch:
		if h.rematch not in [d.day, d.day + 1] or h.rematch <= catalog.turbo.release or h.best <= 6:
			return false
		if h.rematch > d.day and h.best <= h.rival:
			return false
	return true


func assign_demo() -> bool:
	error = ""
	if data.phase != "prep" or "demo" not in data.upgrades or data.demo:
		return _fail("Set up an empty booth before opening.")
	var gear := _equipment(RACE_KIT)
	if not gear:
		return _fail("Unpack one spare GX with its pad and one Curb first.")
	_install(gear, data.demo)
	return true


func _event_blocker(id: String, spare: Array) -> String:
	if data.event:
		return "Tonight is already booked."
	if data.phase != "prep":
		return "Book before opening."
	var event: Dictionary = EVENTS[id]
	if data.rep < event.rep:
		return "Requires %d reputation." % event.rep
	if data.demo.size() != 2 or not _valid_event(data):
		return "Set up the racing demo first."
	if id != "qualifier":
		if "booth" not in data.upgrades:
			return "Install the second booth first."
		if not spare:
			return "Unpack a second unreserved GX and Curb."
	if data.cash < event.cost:
		return "Not enough cash for the event fee."
	return ""


# A booking locks in the actual head count. A store that stops serving
# customers loses two guests per idle day after one slow shift, down to half the normal field.
func turnout(id: String) -> int:
	var full: int = EVENTS[id].attendance
	return maxi(full / 2, full - 2 * maxi(0, data.empty_days - 1))


func event_price(id: String, count: int) -> int:
	return int(EVENTS[id].income / EVENTS[id].attendance) * count


func event_options() -> Array:
	var rows := []
	var spare := _equipment(RACE_KIT)
	for id in EVENTS:
		var row: Dictionary = EVENTS[id].duplicate()
		row.id = id
		row.attendance = turnout(id)
		row.income = event_price(id, row.attendance)
		row.reason = _event_blocker(id, spare)
		rows.append(row)
	return rows


func schedule_event(id: String) -> bool:
	error = ""
	if not EVENTS.has(id):
		return _fail("Choose an available event.")
	var spare := _equipment(RACE_KIT)
	var reason := _event_blocker(id, spare)
	if reason:
		return _fail(reason)
	# Commit the fee only after both stations and all unclaimed units check out.
	if id != "qualifier":
		_install(spare, data.demo)
	_pay(EVENTS[id].cost)
	data.event = id
	data.booked = turnout(id)
	return true


func demand() -> Array:
	var rows: Array = Regulars.roster(self) if data.phase == "prep" else data.customers.values()
	return rows.map(func(c): return c.product)


func open() -> bool:
	error = ""
	if data.phase != "prep" or data.carried != "":
		return _fail("Finish stocking or put the case back.")
	if data.items.values().any(func(item): return item.location == "box"):
		return _fail("Receive your delivery before opening.")
	_reserve_hold()
	var roster: Array = Regulars.roster(self)
	if data.hold.get("name") == "Rory":
		roster.push_front({"name":"Rory","product":"curb","appearance":1,"budget":Collection.OFFER})
	if data.day == 3 and data.items.values().any(func(i): return i.product == "curb" and i.seller == "Sam" and i.variant and i.acquired == 2):
		roster.push_front({"name":"Pip","product":"curb","appearance":3,"budget":1300})
		roster.push_front({"name":"June","product":"curb","appearance":4,"budget":2700})
	elif data.day == 3 and data.history.get("Sam referral") == "June":
		roster.push_front({"name":"June","product":"curb","appearance":4,"budget":2700})
	for visit in Market.visits(data):
		if roster.size() < 20:
			roster.append(visit)
	# Bring one creditor back without displacing an appointment.
	if data.day > 1 and roster.size() < 22:
		for who in data.service.balances:
			if data.service.balances[who] and not roster.any(func(c): return c.name == who):
				roster.append({"name":who,"product":"orbit","budget":1400,"appearance":6 if who == "Sam" else 5})
				break
	if data.hold.get("name") in Campaign.CLUB and data.hold.day == data.day:
		roster.append({"name":data.hold.name, "appearance":4, "product":data.hold.product,
			"budget":catalog[data.hold.product].reference})
	for row in roster:
		var i: int = data.customers.size()
		var buyer := CUSTOMER.duplicate(true)
		for field in ["name","appearance","product","budget","addon","used_only","demo"]:
			buyer[field] = row.get(field, buyer[field])
		buyer.arrival = 9.0 * i
		data.customers["day%d-%02d" % [data.day, i]] = buyer
	# Sid sometimes misses an agreed pickup.
	if data.hold.get("name") == "Sid" and data.hold.day == data.day and (data.seed + data.day) % 5 != 0:
		var callback := CUSTOMER.duplicate(true)
		callback.name = "Sid"
		callback.appearance = 5
		callback.product = "curb"
		callback.budget = 2000
		callback.arrival = 9.0 * data.customers.size()
		data.customers["day%d-return" % data.day] = callback
	data.extra_seller = Regulars.advertised(self)
	data.seller = _seller("Pat" if roster.any(func(entry): return entry.name == "Sam") else "Sam")
	data.phase = "open"
	return true


const MORGAN_TRADE := "Morgan trade"
const OPEN_ASK := 1400


func _seller(who: String) -> Dictionary:
	var row := _seller_for_day(who, data.day)
	if "mat" in data.upgrades and who == "Sam" and data.day in [12,18,25,26]:
		row.product = {12:"pad",18:"gx",25:"arc",26:"apad"}[data.day]
		row.unsafe = data.day == 26
		row.parts = catalog.aav.cost if data.day == 25 else 0
		row.condition = "good"
		row.resale = resale(row.product,row.condition)
		row.asking = floori(row.resale * 70 / 100.0)
		row.floor = 0 if row.unsafe else trade_value(row.product,row.condition,row.parts)
	if data.day > 28 and catalog[row.product].type == "Game" and not row.unsafe:
		var print_no := Market.printing(row.product,data.day)
		row.variant = Provenance.variant(print_no,row.condition == "good",false)
		if who == "Morgan":
			row.asking = row.resale
			row.floor = maxi(row.floor,roundi(row.resale*.7))
			if data.history.get(MORGAN_TRADE) == "trusted":
				# One visit with the spare launch copy. It came from home,
				# so today's distributor printing has no bearing on it.
				row.variant = Provenance.variant(1,true,true)
				row.condition = "good"
				row.resale = catalog[row.product].reference
				row.asking = 1800
				row.floor = 1400
		elif who == "Pat":
			row.asking = roundi(row.resale*1.2)
			row.variant.confidence = "Unverified"
		elif who == "Sam":
			row.floor = maxi(100,roundi(row.resale*.35))
	if who == "Sam" and data.day == 2 and row.product == "curb":
		row.variant = Provenance.variant(2,false,false)
		row.floor = 600
	_freeze(row)
	return row


# A quote travels with the seller. New valuation rules apply only to new visits.
const TERMS := {"name":"","variant":{},"product":"","condition":"","resale":0,"floor":0,"asking":0,"parts":0,"unsafe":false}


func _freeze(row: Dictionary):
	row.terms = {}
	for field in TERMS:
		row.terms[field] = row.variant.duplicate() if field == "variant" else row[field]


func open_trade_wrap() -> bool:
	var row: Dictionary = data.seller
	if data.phase != "open" or row.get("status") != "ready" or row.name != "Morgan" \
			or not row.inspected or not row.variant.get("seal") or row.unsafe:
		return _fail("Check the wrap before making an offer.")
	# The seller consents before bidding. Neither a counter nor an
	# agreement can be reopened for an inspection at a different price.
	row.variant.seal = false
	row.asking = OPEN_ASK
	row.resale = resale(row.product,row.condition)
	row.floor = roundi(row.resale * .7)
	_freeze(row)
	return true


func compare_trade(early: bool) -> bool:
	var row: Dictionary = data.seller
	if data.phase != "open" or row.get("status") != "ready" or not row.inspected or row.name != "Sam" or data.day != 2 or not row.variant:
		return _fail("Finish this quote first.")
	row.variant = Provenance.variant(1 if early else 2,early,false)
	row.condition = "good" if early else "fair"
	row.resale = 2400 if early else 1200
	row.asking = 1800 if early else 840
	row.floor = 1200 if early else 600
	_freeze(row)
	return true


# A referral is a visit, never an order or a promise of payment.
func advise_sam() -> bool:
	var row: Dictionary = data.seller
	if data.day != 2 or row.get("name") != "Sam" or row.status != "ready" or not row.inspected or row.variant.get("printing") != 1:
		return _fail("Ask about the original map before bidding.")
	if not refuse(): return false
	data.history["Sam referral"] = "June"
	return true


func bid_choices() -> Array:
	var row: Dictionary = data.seller
	if row.get("status") == "counter":
		return [row.floor]
	if row.get("status") != "ready" or row.unsafe:
		return []
	var choices := []
	for bid in [int(row.asking*.6),roundi(row.asking*.007)*100,row.asking,int(row.asking*.4)]:
		if bid >= 100 and bid <= row.asking and bid not in choices:
			choices.append(bid)
	return choices


func _seller_for_day(who: String, day: int) -> Dictionary:
	var row := SELLER.duplicate()
	row.name = who
	row.product = "curb"
	row.condition = "good" if day <= 7 else CONDITION.keys()[(day - 1) % 3]
	# Sam returns with different discs, while the used-rack club supplies racers.
	# The actual quoted item stays in the saved seller record until settlement.
	if who == "Sam":
		match day:
			2: row.condition = "fair"
			3: row.product = "tide"
			5:
				row.product = "orbit"
				row.condition = "worn"
			7: row.product = "signal"
		if day > 7:
			var games := catalog.keys().filter(func(key):
				return catalog[key].type == "Game" and catalog[key].release < day)
			row.product = games[day % games.size()]
	elif who == "Morgan" and day % 2 == 0:
		row.condition = "fair"
	elif who == "Pat":
		row.product = "fury"
	row.resale = resale(row.product, row.condition)
	row.asking = floori(row.resale * 70 / 100.0)
	if who == "Kit":
		row.unsafe = day % 2 == 1
		row.parts = 0 if row.unsafe else 200
	elif row.product == "orbit" and row.condition == "worn":
		# Replacing the split case makes the asking price a loss.
		row.parts = 180
	row.floor = 0 if row.unsafe else trade_value(row.product, row.condition, row.parts)
	return row


func can_invite() -> bool:
	return data.day >= 2 and data.phase == "open" and data.seller.name != "Kit" and not data.extra_seller \
		and data.seller.status in ["refused","completed"] and data.seller.t == 0


func invite_seller() -> bool:
	if not can_invite():
		return _fail("Finish the current appraisal and let the seller leave.")
	data.seller = _seller("Kit")
	return true


func next_seller():
	if data.phase == "open" and data.extra_seller and data.seller.t == 0 and data.seller.status in ["completed","refused"]:
		# Saturday and Sunday bring an extra seller to the advertised rack.
		var after_sam: bool = data.seller.name == "Sam"
		data.extra_seller = after_sam and data.day % 7 in [4, 5]
		data.seller = _seller("Morgan" if after_sam else "Pat")
		if data.seller.variant.get("seal"):
			data.history[MORGAN_TRADE] = "shown"


func _reward(points: int):
	var earned := mini(points, 4 - data.rep_gain)
	data.rep_gain += earned
	data.rep = clampi(data.rep + earned, 0, 100)
	if data.rep == 100: data.plaque = true


func inspect_trade() -> bool:
	if data.phase != "open" or data.seller.status not in ["ready","counter","accepted"]:
		return _fail("Wait for the seller at the trade counter.")
	data.seller.inspected = true
	if not data.appraised:
		data.appraised = true
		_reward(1)
	return true


func trade_value(product: String, condition: String, parts: int) -> int:
	if not catalog.has(product) or not catalog[product].trade or not CONDITION.has(condition) or parts < 0:
		return 0
	return maxi(0, roundi(resale(product, condition) * .5) - parts)


func resale(product: String, condition: String) -> int:
	return int(catalog[product].reference * CONDITION.get(condition, 100) / 100.0)


func _eligible(id: String, c: Dictionary, product: String) -> bool:
	var unit: Dictionary = data.items[id]
	if unit.product != product or unit.location != "shelf" or unit.available_day > data.day or catalog[product].release > data.day:
		return false
	if c.used_only and unit.kind != "used":
		return false
	return data.hold.get("unit","") != id or (data.hold.name == c.name and data.hold.day == data.day)


func shopping_list(c: Dictionary) -> Array:
	if c.name == "Kit" and c.product == "worm" and c.addon == "stand":
		return ["worm", "worm", "stand"]
	return [c.product, c.addon] if c.addon else [c.product]


func _valid_addon(c: Dictionary) -> bool:
	if not c.addon:
		return true
	if not catalog.has(c.product) or c.addon not in catalog[c.product].accessories:
		return false
	match c.product:
		"gx": return c.addon == "pad"
		"fury": return c.name == "Jo" and c.addon == "pad"
		"worm": return c.name == "Kit" and c.addon == "stand"
		"kite": return c.name == "Fran" and c.addon == "light"
		"arc": return c.addon == "apad"
	return false


func _alternative(c: Dictionary) -> String:
	if c.name in ["Lena","Belle","Max"] and not c.addon:
		return Market.substitute(c.product)
	if c.name == "Pip" and c.product == "curb":
		return "orbit"
	if c.name == "Quinn" and c.product == "arc" and not c.addon:
		return "gx"
	if c.name == "Harper" and c.product == "rally" and not c.addon and data.hold.get("name") != c.name:
		return "curb"
	return ""


# Apply the same rule to shelf choices, reserved baskets and paid receipts.
# A cheaper new box or a repaired fair-grade set cannot stand in for this trade.
func _suitable(c: Dictionary, unit: Dictionary) -> bool:
	if c.name == "Vida":
		return unit.get("variant",{}).get("seal",false) and unit.variant.printing == 1
	if c.name == "Hal":
		return unit.get("variant",{}).get("manual",false)
	if c.name == "Rory":
		return unit.get("variant",{}).get("inaugural",0) > 0
	if c.name == "Quinn" and unit.product == "gx":
		return unit.kind == "used" and unit.condition == "good" and unit.price <= c.budget
	return true


func _preference(c: Dictionary, item: Dictionary) -> int:
	var v: Dictionary = item.variant
	if c.name in ["June","Ellis","Hal"] and item.price <= c.budget and v.get("manual") and v.printing == 1:
		return item.price - 1400
	return item.price


func _best(product: String, c: Dictionary, taken: Array) -> String:
	var best := ""
	for id in data.items:
		if id in taken or not _eligible(id, c, product) or not _suitable(c, data.items[id]):
			continue
		if id == data.hold.get("unit",""):
			return id
		if best == "" or _preference(c,data.items[id]) < _preference(c,data.items[best]):
			best = id
	return best


func selection(c: Dictionary) -> Array:
	var ids := []
	for product in shopping_list(c):
		var best := _best(product, c, ids)
		var alternative := _alternative(c)
		if alternative and (not best or data.items[best].price > c.budget or c.name == "Lena"):
			var replacement := _best(alternative, c, ids)
			if replacement and data.items[replacement].price <= c.budget and (not best or data.items[replacement].price < data.items[best].price):
				best = replacement
		if not best:
			return []
		ids.append(best)
	return ids


func _compatible(c: Dictionary, units: Array) -> bool:
	var expected := shopping_list(c)
	if units.size() != expected.size() or not _valid_addon(c):
		return false
	for i in expected.size():
		if not _suitable(c, units[i]):
			return false
		if units[i].product != expected[i] and units[i].product != _alternative(c):
			return false
	return not c.used_only or units[0].kind == "used"


# Record the reason before a later sale, cancellation or refill changes the shelf.
func _record_miss(c: Dictionary, over_budget: bool) -> void:
	if over_budget:
		c.reason = "budget"
		return
	var taken := []
	for product in shopping_list(c):
		if product == c.addon and not _valid_addon(c):
			c.reason = "incompatible"
			c.missing = product
			return
		var eligible := false
		var reason := "used" if c.used_only else "absent"
		for key in data.items:
			var item = data.items[key]
			if item.product != product or (c.used_only and item.kind != "used"):
				continue
			if key not in taken and _eligible(key, c, product):
				taken.append(key)
				eligible = true
				break
			if data.hold.get("unit", "") == key and data.hold.name != c.name:
				reason = "held"
			elif item.location == "backroom" and item.available_day <= data.day:
				var width: int = catalog[product].width
				reason = "stock" if display_slots().any(func(n): return fits(n, width,product,item.price)) else "space"
		if not eligible:
			c.missing = product
			c.reason = reason
			return
	c.reason = "incompatible"


func miss_text(c: Dictionary) -> String:
	var title: String = catalog[c.missing if c.missing else c.product].name
	match c.reason:
		"rival": return "Bought elsewhere • Check mall ads for " + title
		"budget": return "Over budget • " + title
		"held": return "On hold • " + title
		"stock": return "Still in back • " + title
		"space": return "No room to display " + title
		"used": return "Needs used " + title
		"incompatible":
			if c.name == "Vida": return "Wanted a factory-sealed first run • " + title
			if c.name == "Hal": return "Wanted the booklet • " + title
			if c.name == "Rory": return "Wanted the tournament disc"
			return "Wrong fit • " + title
		"absent": return "Missing " + title
	# Older saves do not have a line-level reason.
	return "Over budget" if c.decision == "decline" else "Unavailable • " + title


func reserve(id: String) -> bool:
	if data.phase not in ["open","closing"] or not data.customers.has(id) or data.queue.size() >= 3:
		return false
	var c: Dictionary = data.customers[id]
	if c.state != "browsing":
		return false
	var ids := selection(c)
	var units := ids.map(func(k): return data.items[k])
	var total := 0
	for unit in units:
		total += unit.price
	if c.demo:
		data.trials += 1
		if not ids:
			data.stockouts += 1
	if units.size() == 1 and not c.addon and data.hold.get("name") != c.name:
		var compared: String = units[0].product
		var rival := Market.competing_price(data,c.name,compared)
		if rival and rival <= c.budget and rival < total and Market.takes_rival(data,compared,rival):
			c.missing = compared
			c.reason = "rival"
			c.decision = "decline"
			c.state = "leaving"
			data.missed += 1
			return false
	if not _compatible(c, units) or total > c.budget:
		_record_miss(c, _compatible(c, units) and total > c.budget)
		c.decision = "decline" if c.reason == "budget" else "unavailable"
		c.state = "leaving"
		data.missed += 1
		return false
	for unit in units:
		unit.location = "customer"
	c.basket = ids
	c.item = ids[0]
	c.offer = total
	c.decision = "buy"
	c.state = "queued"
	data.queue.append(id)
	return true


func _front(id: String) -> bool:
	return data.phase in ["open","closing"] and not data.queue.is_empty() \
		and data.queue.front() == id and data.customers[id].settled


func offer_extra(id: String) -> bool:
	if not _front(id):
		return _fail("Serve the front customer first.")
	var buyer = data.customers[id]
	if buyer.name != "Jo" or buyer.product != "fury" or buyer.addon or buyer.scanned:
		return _fail("Review extras before scanning.")
	var pad := ""
	for key in data.items:
		if _eligible(key, buyer, "pad") and (not pad or data.items[key].price < data.items[pad].price):
			pad = key
	if not pad or buyer.offer + data.items[pad].price > buyer.budget:
		return _fail("No affordable second pad. Fury is still reserved.")
	data.items[pad].location = "customer"
	buyer.addon = "pad"
	buyer.basket.append(pad)
	buyer.offer += data.items[pad].price
	return true


func drop_extra(id: String) -> bool:
	if not _front(id):
		return _fail("Wait for the customer.")
	var buyer = data.customers[id]
	if buyer.name != "Jo" or buyer.product != "fury" or buyer.addon != "pad" or buyer.scanned:
		return _fail("This item is required or already scanned.")
	var pad = data.items[buyer.basket.pop_back()]
	buyer.offer -= pad.price
	pad.location = "shelf"
	buyer.addon = ""
	return true


func scan(id: String) -> bool:
	if not _front(id):
		return _fail("Wait for the front customer.")
	var c: Dictionary = data.customers[id]
	if c.scanned >= c.basket.size():
		return _fail("All items scanned. Confirm payment.")
	c.scanned += 1
	return true


func _dequeue(c: Dictionary, decision: String):
	c.item = ""
	c.basket = []
	c.scanned = 0
	c.settled = false
	c.decision = decision
	c.state = "leaving"
	c.t = 0.0
	data.queue.pop_front()
	for other in data.queue:
		data.customers[other].settled = false


func cancel_sale(id: String) -> bool:
	if not _front(id):
		return _fail("Wait for the front customer.")
	var c = data.customers[id]
	for key in c.basket:
		data.items[key].location = "shelf"
	data.missed += 1
	data.fair_declines += 1
	_dequeue(c, "declined")
	return true


func _basket_valid(d: Dictionary, c: Dictionary) -> bool:
	var units := []
	var total := 0
	for key in c.basket:
		if not d.items.has(key) or d.items[key].location != "customer" or c.basket.count(key) != 1:
			return false
		if d.hold.get("unit","") == key and (d.hold.name != c.name or d.hold.day != d.day):
			return false
		units.append(d.items[key])
		total += d.items[key].price
	return _compatible(c, units) and c.basket[0] == c.item and total == c.offer and total <= c.budget


func credit_tender(buyer: Dictionary) -> int:
	return mini(buyer.offer,data.service.balances.get(buyer.name,0))


func sale(id: String) -> bool:
	error = ""
	if not _front(id):
		return _fail("Serve the front of the line.")
	var buyer: Dictionary = data.customers[id]
	if buyer.scanned != buyer.basket.size() or not _basket_valid(data, buyer):
		return _fail("Scan the complete basket first.")
	var cost := 0
	var lines := []
	var used := false
	for key in buyer.basket:
		var unit = data.items[key]
		lines.append({"id":key, "product":unit.product, "price":unit.price,
			"cost":unit.cost, "condition":unit.condition, "seller":unit.seller,
			"variant":unit.variant.duplicate(true), "acquired":unit.acquired})
		Market.sold(data,unit.product)
		cost += unit.cost
		used = used or unit.kind == "used"
		data.items.erase(key)
	data.receipts.append({"id":id, "name":buyer.name, "total":buyer.offer, "cost":cost, "lines":lines})
	data.cash += buyer.offer - Service.book_sale(data,buyer.name,id,lines)
	data.revenue += buyer.offer
	data.margin += buyer.offer - cost
	data.sold += 1
	data.total_sold += lines.size()
	if buyer.demo:
		data.conversions += 1
		data.demo_margin += buyer.offer - cost
	if data.day == 1:
		_reward(1)
	if used and buyer.offer > cost and not data.receipts.slice(0, -1).any(
			func(r): return r.lines[0].condition != "new" and r.total > r.cost):
		_reward(1)
	if data.history.get(buyer.name) == "sold":
		data.regulars += 1
		if not used:
			_reward(1)
	if data.hold.get("name") == buyer.name and data.hold.day == data.day and data.hold.unit in buyer.basket:
		data.kept += 1
		data.kept_today += 1
		_reward(2)
		data.hold = {}
	_dequeue(buyer, "sold")
	return true


func offer(cents: int) -> bool:
	error = ""
	var row: Dictionary = data.seller
	if data.phase != "open" or row.status not in ["ready", "counter"]:
		return _fail("No trade awaiting an offer.")
	if not row.inspected:
		return _fail("Inspect the trade first.")
	if cents == 0:
		return refuse()
	if row.unsafe or not row.floor:
		return _fail("Failed boot test. Pass on this copy.")
	if cents < 100 or cents > row.asking:
		return _fail("Offer $1 up to the asking price.")
	if cents >= row.floor:
		row.status = "accepted"
		row.accepted = cents
	elif row.status == "counter" or (row.name != "Sam" and cents < row.floor * .75):
		row.status = "refused"
		if row.name == "Morgan" and data.day > 28 and not data.history.has(MORGAN_TRADE):
			data.history[MORGAN_TRADE] = "lost"
	else:
		row.status = "counter"
	return true


func credit_bid() -> int:
	return roundi(data.seller.accepted * 1.2)


func purchase_used(credit := false) -> bool:
	error = ""
	var row: Dictionary = data.seller
	if data.phase != "open" or row.status != "accepted":
		return _fail("Agree on a price before paying.")
	var total: int = (credit_bid() if credit else row.accepted) + row.parts
	var cash: int = row.parts if credit else total
	if not catalog[row.product].trade or row.unsafe or not row.floor or data.cash < cash or data.items.size() >= MAX_COPIES:
		return _fail("Not enough cash or storage for this trade.")
	_pay(cash)
	_add_copy(row.product, total, row.condition)
	row.unit = str(data.next_id - 1)
	data.items[row.unit].seller = row.name
	data.items[row.unit].variant = row.variant.duplicate(true)
	if row.name == "Morgan" and data.day > 28:
		if not data.history.has(MORGAN_TRADE):
			data.history[MORGAN_TRADE] = "trusted"
		elif data.history[MORGAN_TRADE] == "lost":
			data.history[MORGAN_TRADE] = "reconciled"
	if credit:
		var account = data.service
		account.balances[row.name] = account.balances.get(row.name,0) + credit_bid()
		account.credit_issued += credit_bid()
		account.credit_units[row.unit] = credit_bid()
	_reserve_hold()
	row.status = "completed"
	return true


func refuse() -> bool:
	error = ""
	if data.phase != "open" or data.seller.status not in ["ready", "counter", "accepted"]:
		return _fail("No trade waiting.")
	data.seller.status = "refused"
	return true


func close() -> bool:
	error = ""
	if data.phase != "open":
		return _fail("The shop is already closed.")
	data.carried = ""
	data.stack.clear()
	data.phase = "closing"
	for buyer in data.customers.values():
		if buyer.state == "waiting":
			buyer.state = "cancelled"
	if data.seller.status not in ["completed", "refused"]:
		data.seller.status = "refused"
	return true


func _shop_empty(d: Dictionary) -> bool:
	return d.phase == "closing" and d.seller.t == 0.0 and d.queue.is_empty() \
		and d.customers.values().all(func(c): return c.state in ["cancelled", "gone"])


func event_active() -> bool:
	return data.event != "" and not data.event_done and _shop_empty(data)


func finish_event() -> bool:
	error = ""
	if not event_active() or not _valid_event(data):
		return _fail("Close admission and finish serving shoppers before the race.")
	data.attendance = data.booked
	data.event_income = event_price(data.event, data.attendance)
	data.cash += data.event_income
	data.event_done = true
	data.events_hosted += 1
	Provenance.inaugural(data)
	if data.event == "cup":
		data.cups += 1
	_reward(1)
	return true


func can_finalize() -> bool:
	return (data.event == "" or data.event_done) and _shop_empty(data)


func finalize() -> bool:
	error = ""
	if not can_finalize():
		return _fail("Close admission and finish serving everyone first.")
	data.reorder = ""
	var repeats := []
	for c in data.customers.values():
		if c.decision == "sold" and data.history.get(c.name) == "sold":
			repeats.append(c.name)
		# The supplier ships new stock. Keep used requests in the report
		# without displacing the first shortage a delivery could fill.
		if not data.reorder and c.decision == "unavailable" and not c.used_only and c.reason in ["absent", ""]:
			data.reorder = c.missing if c.missing else c.product
		data.history[c.name] = c.decision if c.state != "cancelled" else "cancelled"
	data.empty_days = data.empty_days + 1 if data.sold == 0 else 0
	if data.empty_days > 2:
		data.rep = maxi(0, data.rep - 1)
	if data.hold and data.hold.day <= data.day:
		if data.hold.name == "Sid" and not data.customers.has("day%d-return" % data.day):
			data.no_shows += 1
		else:
			data.broken += 1
			data.rep = maxi(0, data.rep - 2)
		data.hold = {}
	_release(data.demo)
	_reserve_hold()
	data.rent = rent_due(data) if data.day % 7 == 0 else 0
	if data.cash < data.rent:
		data.phase = "bankrupt"
	else:
		data.cash -= data.rent
		data.phase = "report"
		Campaign.close_day(self, repeats)
	return true


func advance() -> bool:
	error = ""
	if data.phase != "report":
		return _fail("Finish the day first.")
	Market.advance(data)
	data.day += 1
	var h: Dictionary = data.handheld
	data.bonus_tickets = 0
	if h.rematch and h.best > h.rival:
		# A second win today must not replace today's scheduled customer.
		h.rematch = data.day
		h.rival = mini(12,h.best + 1)
	else:
		h.rematch = 0
	Service.advance(data,catalog)
	data.invested = 0
	data.kept_today = 0
	for key in ["phase", "clock", "sold", "missed", "margin", "revenue", "rent", "spent",
			"legacy_sales", "legacy_margin", "rep_gain","demo_wait","trials","conversions","demo_margin","stockouts"]:
		data[key] = NEW_DAY[key]
	data.receipts = []
	data.event = ""
	data.booked = 0
	data.clerk = false
	data.restocked = 0
	data.event_done = false
	data.event_income = 0
	data.attendance = 0
	for unit in data.items.values():
		if unit.location == "transit":
			unit.location = "box"
	data.customers.clear()
	data.queue.clear()
	data.seller.clear()
	data.opening_cash = data.cash
	return true


# JSON returns floats. Restore integer fields only after checking their shape,
# precision and sign. Never publish partially loaded state.
func _fields(row, schema: Dictionary) -> bool:
	if not row is Dictionary or row.size() != schema.size():
		return false
	for key in schema:
		var value = row.get(key)
		match typeof(schema[key]):
			TYPE_INT, TYPE_FLOAT:
				if not (value is float or value is int) or not is_finite(value) or absf(value) > 1e14:
					return false
				if schema[key] is int:
					if value != int(value) or (value < 0 and key not in ["slot", "margin","legacy_margin","demo_margin"]):
						return false
					row[key] = int(value)
				elif value < 0:
					return false
			TYPE_STRING:
				if not value is String or value.length() > 80:
					return false
			_:
				if typeof(value) != typeof(schema[key]):
					return false
	return true


func _valid_stock(d: Dictionary) -> bool:
	var displayed := 0
	if d.items.size() > MAX_COPIES or (d.carried != "" and not d.items.has(d.carried)):
		return false
	if d.total_sold + d.items.size() + d.service.discarded != d.next_id - 1:
		return false
	if d.stack:
		if not d.carried or d.phase != "prep" or d.stack.size() >= STACK_WIDTH:
			return false
		var width_sum := 0
		for id in [d.carried] + d.stack:
			if not id is String or not d.items.has(id) or d.stack.count(id) != (0 if id == d.carried else 1):
				return false
			var copy = d.items[id]
			if not _fields(copy, COPY) or copy.location != "backroom" or copy.available_day > d.day or not catalog.has(copy.product):
				return false
			width_sum += catalog[copy.product].width
		if width_sum > STACK_WIDTH:
			return false
	var used_slots := {}
	for id in d.items:
		var item = d.items[id]
		if not id.is_valid_int() or id != str(int(id)) or int(id) < 1 or int(id) >= d.next_id:
			return false
		if not _fields(item, COPY) or not catalog.has(item.product) or not catalog[item.product].active:
			return false
		if item.kind == "new":
			if item.condition != "new" or item.cost < 1 or item.cost > 99999:
				return false
			if not Market.allowed_basis(item.product,item.acquired,item.cost):
				return false
		elif item.kind != "used" or not CONDITION.has(item.condition) or item.cost < 100:
			return false
		elif not catalog[item.product].trade and (item.location != "quarantine" or item.condition != "worn" or not item.seller):
			return false
		if item.available_day < catalog[item.product].release or item.available_day > d.day + 1:
			return false
		if item.location == "transit":
			if item.acquired not in [0,d.day] or d.carried == id or item.kind != "new" or item.available_day != d.day + 1 or item.slot != -1 or item.price != 0:
				return false
			continue
		if item.available_day > d.day and (item.kind != "used" or item.location != "backroom" or item.price != 0):
			return false
		if item.price > 99999 or (item.price != 0 and item.price < 100):
			return false
		if id == d.carried and (item.location != "backroom" or d.phase not in ["prep","open"] or item.available_day > d.day):
			return false
		if item.location in ["shelf", "customer"]:
			if item.slot < 0 or item.slot/8 not in Plan.fixtures(d.upgrades) or not Plan.accepts(item.slot,catalog[item.product],item.price) or used_slots.has(item.slot) or item.price == 0:
				return false
			var width: int = catalog[item.product].width
			if item.slot % 4 + width > 4:
				return false
			for index in range(item.slot, item.slot + width):
				if used_slots.has(index):
					return false
				used_slots[index] = true
		elif item.location == "quarantine":
			if item.slot != -1 or item.kind != "used" or item.price or item.available_day > d.day:
				return false
		elif item.location == "demo":
			if id not in d.demo or item.slot != -1:
				return false
		elif item.location == "collection":
			displayed += 1
			if displayed > Collection.LIMIT or item.slot != -1 or not Collection.fits_display(self,item.product):
				return false
		elif item.location not in ["backroom", "box"] or item.slot != -1:
			return false
		elif item.location == "box" and d.phase != "prep":
			return false
	return true


func _valid_visits(d: Dictionary) -> bool:
	if d.queue.size() > 3 or d.customers.size() > 24:
		return false
	for id in d.queue:
		if not id is String or not d.customers.has(id) or d.queue.count(id) != 1:
			return false
	var reserved := {}
	var sold := 0
	var revenue := 0
	var missed := 0
	for id in d.customers:
		var c = d.customers[id]
		if not _fields(c, CUSTOMER) or not catalog.has(c.product) or not catalog[c.product].active or c.appearance >= Week.NAMES.size() + 1 or (c.appearance == 6 and c.name != "Sam"):
			return false
		if c.reason not in ["", "rival", "budget", "incompatible", "stock", "space", "held", "used", "absent"]:
			return false
		if c.missing:
			if not catalog.has(c.missing) or catalog[c.missing].release > d.day:
				return false
			if c.missing not in [c.product, c.addon] and not (c.reason == "rival" and c.name in Market.WALK_INS and c.missing == _alternative(c)):
				return false
		if catalog[c.product].release > d.day or not _valid_addon(c) or (c.addon and catalog[c.addon].release > d.day):
			return false
		if c.t > 1 or c.line > 2 or c.fixture not in Plan.fixtures(d.upgrades):
			return false
		if c.state not in ["waiting", "arriving", "browsing", "queued", "leaving", "gone", "cancelled"]:
			return false
		if (c.state == "queued") != (id in d.queue) or (c.state == "waiting" and d.phase != "open"):
			return false
		if d.phase in ["report", "bankrupt"] and c.state not in ["gone", "cancelled"]:
			return false
		if c.state == "queued":
			if c.scanned and (not c.settled or id!=d.queue.front()):
				return false
			if c.decision != "buy" or not _basket_valid(d, c) or c.scanned > c.basket.size():
				return false
			for key in c.basket:
				if reserved.has(key):
					return false
				reserved[key] = true

			if c.settled and (c.line != d.queue.find(id) or c.t != 1.0):
				return false
		elif c.item != "" or c.settled or c.basket or c.scanned:
			return false
		elif c.state in ["leaving", "gone"]:
			if c.decision == "sold":
				sold += 1
				revenue += c.offer
			elif c.decision in ["decline", "unavailable", "declined"]:
				missed += 1
			else:
				return false
		elif c.decision != "pending":
			return false
	if sold != d.sold or missed != d.missed or revenue != d.revenue:
		return false
	if d.items.values().filter(func(i): return i.location == "customer").size() != reserved.size():
		return false
	if d.phase == "prep":
		return d.customers.is_empty() and d.seller.is_empty()
	var row: Dictionary = d.seller
	if d.customers.is_empty() or not _fields(row, SELLER) or row.t > 1:
		return false
	if not catalog.has(row.product) or not catalog[row.product].trade or not catalog[row.product].active or not CONDITION.has(row.condition):
		return false
	if catalog[row.product].release > d.day or not _fields(row.terms,TERMS):
		return false
	if row.terms.variant and not _fields(row.terms.variant,Provenance.ATTRIBUTES):
		return false
	if row.name not in ["Sam","Morgan","Kit","Pat"] or Provenance.id_requires_archive(row.variant):
		return false
	for field in TERMS:
		if row[field] != row.terms[field]:
			return false
	if row.asking < 100 or row.asking > 99999 or row.floor > row.asking or row.resale > 99999 or row.parts > 99999:
		return false
	if row.unsafe and row.floor:
		return false
	if row.variant.get("seal") and (row.name != "Morgan" or row.product != "curb" or row.condition != "good" \
			or d.history.get(MORGAN_TRADE) != "shown" or row.variant != Provenance.variant(1,true,true)):
		return false
	if row.variant and d.day <= 28:
		if row.name != "Sam" or d.day != 2 or row.product != "curb":
			return false
		var early: bool = row.condition == "good"
		if row.variant != Provenance.variant(1 if early else 2,early,false):
			return false
	if row.status not in ["waiting", "arriving", "ready", "counter", "accepted", "completed", "refused"]:
		return false
	# A paid copy cannot also be an outstanding quote.
	if row.unit and row.status != "completed":
		return false
	if d.phase != "open" and row.status not in ["completed", "refused"]:
		return false
	if row.status in ["accepted", "completed"] and (not row.inspected or row.unsafe or not row.floor or row.accepted < row.floor or row.accepted > row.asking):
		return false
	if row.status == "completed":
		var item: Dictionary = d.items.get(row.unit, {})

		var basis: int = d.service.credit_units.get(row.unit, row.accepted)
		if d.service.credit_units.has(row.unit) and basis != roundi(row.accepted * 1.2):
			return false
		if item.is_empty() or item.variant != row.variant or item.cost != basis + row.parts or item.product != row.product \
				or item.condition != row.condition or item.available_day != d.day + 1:
			return false
	return true


func _valid(d) -> bool:
	if not _fields(d, NEW_DAY) or d.version != NEW_DAY.version or d.day < 1 or d.rep > 100:
		return false
	if not _valid_design(d.design,d.upgrades) or not Plan.valid(d.plan,d.upgrades) or (d.walnut and "remodel" not in d.upgrades):
		return false
	if not Campaign.valid(self, d):
		return false
	if d.reorder and (not catalog.has(d.reorder) or not catalog[d.reorder].active):
		return false
	if not _fields(d.settings, NEW_DAY.settings) or d.history.size() > 64 or d.rep_gain > 4:
		return false
	for value in d.history.values():
		if not value is String:
			return false
	if d.history.has(MORGAN_TRADE) and d.history[MORGAN_TRADE] not in ["trusted","lost","shown","reconciled"]:
		return false
	if d.hold:
		if not _fields(d.hold, {"name":"", "product":"", "unit":"", "day":0}) or d.hold.day not in [d.day, d.day + 1]:
			return false
		if PICKUPS.get(d.hold.name) != d.hold.product:
			return false
		if d.hold.name == "Rory" and (not d.hold.unit or d.hold.day != d.day):
			return false
		if d.hold.name=="Blair" and d.hold.unit:
			var promised = d.items.get(d.hold.unit)
			if not promised is Dictionary or promised.get("kind")!="used":
				return false
		if d.hold.unit and not d.items.has(d.hold.unit):
			return false
	if "booth" in d.upgrades and ("expand" not in d.upgrades or "demo" not in d.upgrades):
		return false
	if not Service.valid(self,d) or not _valid_receipts(d):
		return false
	if d.phase not in ["prep", "open", "closing", "report", "bankrupt"]:
		return false
	if d.upgrades.size() > upgrades.size() or ("expand" in d.upgrades and "rack" not in d.upgrades):
		return false
	for upgrade_id in d.upgrades:
		if not upgrade_id is String or not upgrades.has(upgrade_id) or d.upgrades.count(upgrade_id) != 1:
			return false
	if d.lease_day and ("expand" not in d.upgrades or d.lease_day % 7 != 0 or d.lease_day > d.day + 13):
		return false
	if (d.clerk and d.spent < WAGE) or (not d.clerk and d.restocked) or d.restocked > MAX_COPIES:
		return false
	var due := rent_due(d) if d.phase in ["report", "bankrupt"] and d.day % 7 == 0 else 0
	if d.bonus_tickets and (d.day < catalog.comet.release or d.bonus_tickets > 700 or d.bonus_tickets % 100):
		return false
	var balance: int = d.opening_cash + d.revenue + d.event_income + d.bonus_tickets - d.spent
	balance -= d.service.credit_used + d.service.refunds - d.service.credit_restored
	if d.rent != due or (d.phase == "bankrupt") != (balance < due):
		return false
	if d.cash != (balance if balance < due else balance - due) or d.total_sold < d.sold:
		return false
	if not _valid_stock(d) or not Provenance.valid(self,d) or not Market.valid(self,d):
		return false
	if d.hold and d.hold.unit:
		var held = d.items[d.hold.unit]
		if d.hold.name == "Rory" and (not held.variant.get("inaugural") or held.price != Collection.OFFER or held.location not in ["customer","shelf"]):
			return false
		if held.product != d.hold.product or held.location in ["demo","quarantine","collection"] or held.available_day > d.hold.day:
			return false
	return _valid_visits(d) and _valid_event(d) and _valid_handheld(d)


func _valid_event(d: Dictionary) -> bool:
	var reported: bool = d.phase in ["report", "bankrupt"]
	if d.cups > d.events_hosted or d.events_hosted > d.day:
		return false
	if (d.events_hosted and "demo" not in d.upgrades) or (d.cups and "booth" not in d.upgrades):
		return false
	if not d.event_done and (d.event_income or d.attendance or d.events_hosted >= d.day):
		return false
	if d.event:
		if not EVENTS.has(d.event) or d.spent < EVENTS[d.event].cost:
			return false
		if d.booked < EVENTS[d.event].attendance / 2 or d.booked > EVENTS[d.event].attendance:
			return false
		if d.event != "qualifier" and "booth" not in d.upgrades:
			return false
		if d.event_done:
			if not reported and not _shop_empty(d):
				return false
			if (d.cups if d.event == "cup" else d.events_hosted - d.cups) < 1:
				return false
			if d.event_income != event_price(d.event,d.booked) or d.attendance != d.booked:
				return false
		elif reported:
			return false
	elif d.event_done or d.booked:
		return false
	if reported:
		return d.demo.is_empty()
	if not d.demo:
		return d.event == ""
	var two_booths: bool = d.event in ["league", "cup"]
	return "demo" in d.upgrades and _valid_gear(d,d.demo,RACE_KIT + RACE_KIT if two_booths else RACE_KIT)


func _valid_receipts(d: Dictionary) -> bool:
	if d.legacy_sales + d.receipts.size() != d.sold or d.receipts.size() > 24:
		return false
	var redeemed := 0
	var ids := {}
	var orders := {}
	var gross: int = d.legacy_margin
	for receipt in d.receipts:
		if not _fields(receipt, {"id":"", "name":"", "lines":[], "total":0, "cost":0}):
			return false
		var c = d.customers.get(receipt.id)
		if not c is Dictionary or orders.has(receipt.id) or c.get("decision") != "sold" or c.get("offer") != receipt.total:
			return false
		orders[receipt.id] = true
		if receipt.lines.size() not in [1, 2, 3]:
			return false
		var cost := 0
		var total := 0
		for line in receipt.lines:
			if not _fields(line, {"id":"", "product":"", "price":0, "cost":0, "condition":"", "seller":"", "variant":{}, "acquired":0}):
				return false
			if ids.has(line.id) or d.items.has(line.id) or not catalog.has(line.product) or catalog[line.product].release > d.day \
					or int(line.id) < 1 or int(line.id) >= d.next_id:
				return false
			# Older receipts without a recorded tender have no return right.
			# When present it must describe this exact sale before the refund window opens.
			if d.service.sales.has(line.id):
				var right: Dictionary = d.service.sales[line.id]
				if right.day != d.day or right.receipt != receipt.id or right.buyer != receipt.name:
					return false
				if right.product != line.product or right.price != line.price or right.cost != line.cost:
					return false
				redeemed += right.credit
			ids[line.id] = true
			cost += line.cost
			total += line.price
		if not _fields(c, CUSTOMER) or receipt.name != c.name or not _compatible(c, receipt.lines.map(
				func(line): return {"product":line.product, "condition":line.condition, "price":line.price,
						"variant":line.variant, "kind":"new" if line.condition == "new" else "used"})):
			return false
		if total != receipt.total or cost != receipt.cost:
			return false
		gross += total - cost
	for id in d.service.sales:
		if d.service.sales[id].day == d.day and not ids.has(id):
			return false
	return gross == d.margin and redeemed == d.service.credit_used


# Keep the original key on web so a new install can find a v1 shop.
const WEB_KEY = "replay-junction.shop-floor.v1"
var has_backup := false


func _migrate(d: Dictionary) -> bool:
	# Only supply newly introduced fields. A truncated v1 must still fail.
	for key in NEW_DAY:
		if key not in ["version","day","phase","cash","rep","items","carried","next_id","upgrades",
				"total_sold","queue","customers","seller","clock","sold","revenue","margin","missed",
				"opening_cash","spent","rent"]:
			if d.has(key):
				return false
			d[key] = NEW_DAY.duplicate(true)[key]
	d.version = 2
	if not _fields(d, NEW_DAY) or d.items.size() > MAX_COPIES or d.customers.size() > 12:
		return false
	d.legacy_sales = d.sold
	d.legacy_margin = d.margin
	d.appraised = d.day > 1
	for i in d.items.values():
		if not i is Dictionary or i.has("seller") or i.get("location") in ["transit","demo"]:
			return false
		i.seller = ""
		i.variant = {}
		i.acquired = 0
		if not _fields(i, COPY) or not catalog.has(i.product):
			return false
		if i.kind == "new" and i.cost != catalog[i.product].cost:
			return false
	# Legacy consoles only occupied one space. Keep queued units first and
	# return displaced shelf stock to the backroom with its price intact.
	var taken := {}
	var consoles := []
	for key in d.items:
		var unit = d.items[key]
		if unit.location not in ["customer","shelf"]:
			continue
		if taken.has(unit.slot) or unit.slot < 0 or unit.slot >= _capacity(d.upgrades):
			return false
		taken[unit.slot] = key
		if unit.product == "gx":
			consoles.append(key)
	consoles.sort_custom(func(a,b): return d.items[a].location == "customer" and d.items[b].location != "customer")
	for key in consoles:
		var unit = d.items[key]
		if unit.slot == -1:
			continue
		taken.erase(unit.slot)
		var pos: int = unit.slot
		if pos % 4 == 3 or taken.has(pos + 1):
			pos = -1
			for n in _capacity(d.upgrades):
				if n % 4 == 3:
					continue
				if unit.location == "customer":
					if [n,n+1].any(func(j): return taken.has(j) and d.items[taken[j]].location == "customer"):
						continue
				elif taken.has(n) or taken.has(n+1):
					continue
				pos = n
				break
		unit.slot = pos
		if pos == -1:
			if unit.location == "customer":
				return false
			unit.location = "backroom"
			continue
		for n in [pos,pos+1]:
			if taken.has(n):
				var other = d.items[taken[n]]
				other.location = "backroom"
				other.slot = -1
			taken[n] = key
	for c in d.customers.values():
		if not c is Dictionary:
			return false
		for key in ["missing","reason","basket","scanned","budget","addon","used_only","asked","demo"]:
			if c.has(key):
				return false
			c[key] = CUSTOMER.duplicate(true)[key]
		if not _fields(c, CUSTOMER) or not catalog.has(c.product):
			return false
		c.budget = maxi(c.offer, floori(catalog[c.product].reference * c.budget_percent * .01))
		if c.item:
			c.basket = [c.item]
	if d.seller:
		if d.seller.has("unsafe") or d.seller.has("parts") or d.seller.has("name") or d.seller.has("unit") or d.seller.has("inspected"):
			return false
		d.seller.name = "Sam"
		d.seller.parts = 0
		d.seller.unsafe = false
		d.seller.inspected = d.seller.get("status") in ["accepted","completed","counter"]
		d.seller.unit = str(d.next_id - 1) if d.seller.get("status") == "completed" else ""
	return true


# Read earlier v2 ledgers only here. Product references and unit IDs have
# different meanings. Never rewrite user text, customer names or stock IDs.
func _read_previous_shop(d: Dictionary) -> bool:
	if d.has("bonus_tickets"):
		return d.has("handheld")
	const PRODUCTS := Catalog.PREVIOUS_IDS
	var old_game = PRODUCTS.find_key("comet")
	var old_part = PRODUCTS.find_key("stand")
	d.bonus_tickets = 0
	var earlier := d.has("handheld")
	if not earlier:
		d.handheld = NEW_DAY.handheld.duplicate(true)
	if not _fields(d, NEW_DAY) or not d.service.get("sales") is Dictionary:
		return false
	if earlier:
		var h: Dictionary = d.handheld
		if not _fields(h, {"best":0, "rival":6, "rematch":0, "gear":[], "round":0}):
			return false
		# The old till already includes this amount. Carry it to the books
		# without issuing a payment or disturbing the separate race booking.
		d.bonus_tickets = h.round * 100
		if h.gear:
			if h.gear.size() != 5 or h.round or d.phase != "prep" or d.day < catalog.comet.release:
				return false
			for id in h.gear:
				if not id is String or id in d.demo or not _fields(d.items.get(id), COPY):
					return false
			if not _valid_gear(d, h.gear, ["zip",old_game,"zip",old_game,old_part]):
				return false
			for id in h.gear:
				d.items[id].location = "backroom"
		h.erase("round")
		h.erase("gear")
	if "booth" in d.upgrades or d.event == "league" or d.market.has("comet"):
		return false
	if "link" in d.upgrades:
		d.upgrades[d.upgrades.find("link")] = "booth"
	if d.event == "lan":
		d.event = "league"
	if d.market.has(old_game):
		d.market.comet = d.market[old_game]
		d.market.erase(old_game)
	var rows := [d.hold, d.seller, d.seller.get("terms", {})]
	for group in [d.items, d.customers, d.archive, d.service.sales]:
		rows.append_array(group.values())
	for receipt in d.receipts:
		if not receipt is Dictionary or not receipt.get("lines") is Array:
			return false
		rows.append_array(receipt.lines)
	for row in rows:
		if not row is Dictionary:
			return false
		for field in ["product", "addon", "missing"]:
			if row.get(field) in PRODUCTS.values():
				return false
			if PRODUCTS.has(row.get(field)):
				row[field] = PRODUCTS[row[field]]
	if d.reorder in PRODUCTS.values():
		return false
	d.reorder = PRODUCTS.get(d.reorder, d.reorder)
	for record in d.archive.values():
		if not record.get("history") is Array:
			return false
		for entry in record.history:
			if not entry is Dictionary:
				return false
			if entry.get("action") is String and entry.action == "First tournament":
				if entry.get("party") is String and entry.party == "lan":
					entry.party = "league"
	return true


func _parse(encoded: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(encoded) != OK or not json.data is Dictionary or not json.data.get("version") is float:
		return {}
	# Market records were added after handheld scores. A later checkpoint
	# missing its scores is damaged, not an earlier edition of the shop.
	if json.data.version == 2 and json.data.has("market") and not json.data.has("handheld"):
		return {}
	# Early v2 checkpoints predate events. Never fill a partially written booking.
	if json.data.version == 2 and not json.data.has("event"):
		for key in ["event", "event_done", "attendance", "event_income", "events_hosted", "cups"]:
			if json.data.has(key):
				return {}
			json.data[key] = NEW_DAY[key]
	var v1: bool = json.data.get("version") == 1
	if v1 and not _migrate(json.data):
		return {}
	# Early v2 shops predate the optional service desk and trial metrics.
	if json.data.version == 2 and not json.data.has("fair_declines"):
		for field in ["fair_declines","no_shows","demo_wait","reorder"]:
			if json.data.has(field):
				return {}
			json.data[field] = NEW_DAY[field]
		var seller = json.data.get("seller")
		if seller is Dictionary and seller:
			if seller.has("parts") or seller.has("unsafe"):
				return {}
			seller.parts = 0
			seller.unsafe = false
	# Preserve the existing rent contract on previously purchased expansions.
	var early_lease: bool = not json.data.has("lease_day")
	if early_lease:
		for key in ["lease_day","booked","clerk","restocked"]:
			if json.data.has(key): return {}
			json.data[key] = NEW_DAY[key]
	if json.data.get("customers") is Dictionary:
		for c in json.data.customers.values():
			if c is Dictionary and not c.has("reason") and not c.has("missing"):
				c.merge({"reason":"", "missing":""})
	if json.data.version == 2 and not json.data.has("books"):
		if json.data.has("invested") or json.data.has("kept_today"):
			return {}
		json.data.merge({"books":[], "invested":0, "kept_today":0})
	if json.data.version == 2 and not json.data.has("stack"):
		json.data.stack = []
	if not json.data.has("plan"):
		if json.data.has("walnut") or json.data.has("plaque"): return {}
		json.data.merge({"plan":{}, "walnut":false, "plaque":json.data.get("rep",0)==100})
	if not json.data.has("service"):
		json.data.service = Service.EMPTY.duplicate(true)
	elif json.data.service is Dictionary and not json.data.service.has("discarded"):
		json.data.service.discarded = 0
	if v1 or not json.data.has("market"):
		if not v1:
			if json.data.has("archive") or not Service.migrate_legacy(json.data):
				return {}
			json.data.market = {}
		var quote = json.data.get("seller")
		if quote is Dictionary and quote:
			if quote.has("terms") or quote.has("variant"):
				return {}
			quote.variant = {}
			for key in TERMS:
				if not quote.has(key): return {}
			_freeze(quote)
	if not json.data.has("design"):
		json.data.design = DESIGN.duplicate(true)
	if json.data.version != 2 or not _read_previous_shop(json.data):
		return {}
	if early_lease and json.data.get("event") is String and EVENTS.has(json.data.event):
		json.data.booked = EVENTS[json.data.event].attendance
	return json.data if _valid(json.data) else {}


func _web(suffix: String, value = null):
	# DOMException (blocked or full localStorage) must not escape into the game.
	var key := JSON.stringify(WEB_KEY + suffix)
	var code := "return localStorage.getItem(%s)" % key
	if value != null:
		code = "localStorage.setItem(%s,%s);" % [key, JSON.stringify(value)] + code
	return JavaScriptBridge.eval("(()=>{try{%s}catch(e){return false}})()" % code)


func has_save(path: String, suffix := "") -> bool:
	if OS.has_feature("web"):
		return _web(suffix) != null
	return FileAccess.file_exists(path + suffix)


func _read(path: String, suffix := "") -> String:
	if OS.has_feature("web"):
		var encoded = _web(suffix)
		return encoded if encoded is String and encoded.length() <= MAX_SAVE else ""
	var file := FileAccess.open(path + suffix, FileAccess.READ)
	if file == null or file.get_length() > MAX_SAVE:
		return ""
	var length := file.get_length()
	var bytes := file.get_buffer(length + 1)
	return bytes.get_string_from_utf8() if bytes.size() == length else ""


func _write(path: String, suffix: String, encoded: String) -> bool:
	var bytes := encoded.to_utf8_buffer()
	if bytes.size() > MAX_SAVE:
		return false
	if OS.has_feature("web"):
		return _web(suffix, encoded) == encoded
	var temp := path + suffix + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.flush()
	var written := file.get_error() == OK
	file.close()
	return written and _read(temp) == encoded and DirAccess.rename_absolute(temp, path + suffix) == OK


# The exact source bytes are the optimistic token. A failed read is never a
# license to publish the in-memory starter shop. A failed write, in contrast,
# keeps the paid state live and can safely repeat the commit.
var _baseline := {}
var blocked_path := ""
var backup_summary := ""
var _offered_backup := ""
var _backup_suffix := ".bak"
var _damaged := ""
var replay_summary := ""


func needs_load(path: String) -> bool:
	return path == blocked_path


func _block(path: String, message: String) -> bool:
	blocked_path = path
	has_backup = false
	return _fail(message)


func _describe(d: Dictionary) -> String:
	return "Day %d • $%.2f • Units %d • Receipts %d" % [d.day, d.cash * .01, d.items.size(), d.receipts.size()]


# Web storage has no synchronous compare-and-swap. Own the profile for
# the tab lifetime. The browser releases this lock even on a crashed tab.
func acquire_web() -> bool:
	if not OS.has_feature("web"):
		return true
	var state = JavaScriptBridge.eval("""
		(() => {
			if (globalThis.rjOwner) return 1;
			// The standalone simulator has one WKWebView and a private
			// origin. Its custom scheme may not expose secure-context APIs.
			if (location.protocol === 'replay:' && location.hostname === 'shop') {
				globalThis.rjOwner = true;
				return 1;
			}
			if (!navigator.locks) return -1;
			globalThis.rjGranted = 0;
			navigator.locks.request('%s', {ifAvailable: true}, lock => {
				globalThis.rjGranted = lock ? 1 : -1;
				if (lock) {
					globalThis.rjOwner = true;
					return new Promise(() => {});
				}
			}).catch(() => globalThis.rjGranted = -1);
			return 0;
		})()
	""" % WEB_KEY)
	while state == 0:
		await Engine.get_main_loop().process_frame
		state = JavaScriptBridge.eval("globalThis.rjGranted")
	return state == 1


# Publish a non-empty directory so a second writer cannot rename over
# it. Only remove a dead PID's own marker, never another writer's lock.
func _lock(path: String) -> bool:
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("globalThis.rjOwner ? 1 : 0") == 1
	var guard := path + ".lock"
	var pid := str(OS.get_process_id())
	if DirAccess.dir_exists_absolute(guard):
		var owners := DirAccess.get_files_at(guard)
		if owners.size() == 1 and owners[0].is_valid_int():
			# Unix Godot tracks child processes via waitpid. It cannot
			# establish that a sibling editor or export is dead.
			var owner := int(owners[0])
			if owner <= 0 or owners[0] == pid:
				return false
			if OS.get_name() in ["macOS", "Linux"]:
				var out := []
				var status := OS.execute("/bin/ps", ["-p", str(owner), "-o", "pid="], out)
				if status != 1 or not "".join(out).strip_edges().is_empty():
					return false
			elif OS.get_name() != "iOS" and OS.is_process_running(owner):
				return false
			if DirAccess.remove_absolute(guard.path_join(owners[0])) != OK:
				return false
		DirAccess.remove_absolute(guard)
	var claim := guard + "." + pid + "." + str(Time.get_ticks_usec())
	if DirAccess.make_dir_absolute(claim) != OK:
		return false
	var marker := claim.path_join(pid)
	var file := FileAccess.open(marker, FileAccess.WRITE)
	if file:
		file.close()
		if DirAccess.rename_absolute(claim, guard) == OK:
			return true
		DirAccess.remove_absolute(marker)
	DirAccess.remove_absolute(claim)
	return false


func _unlock(path: String):
	if not OS.has_feature("web"):
		var guard := path + ".lock"
		DirAccess.remove_absolute(guard.path_join(str(OS.get_process_id())))
		DirAccess.remove_absolute(guard)


func _siblings(path: String) -> bool:
	for suffix in [".bak", ".week", ".v1", ".v2", ".damaged"]:
		if has_save(path, suffix):
			return true
	return false


func open_profile(path: String) -> bool:
	var acquired := await acquire_web()
	if not acquired:
		return _block(path, "Close the other shop tab and retry. Web Locks require HTTPS or localhost.")
	if has_save(path) or _siblings(path) or needs_load(path):
		return load_from(path)
	return save_to(path)


func load_from(path: String) -> bool:
	error = ""
	has_backup = false
	var original := _read(path)
	var restored := _parse(original)
	if restored.is_empty():
		_block(path, "Shop unavailable. Check storage and game version, then retry loading.")
		# An unreadable, oversized or future primary must not be replaced.
		if not original and has_save(path):
			return false
		var json := JSON.new()
		if json.parse(original) == OK and json.data is Dictionary and json.data.get("version") is float and json.data.version > 2:
			return false
		_backup_suffix = ".week" if not has_save(path) and not has_save(path,".bak") else ".bak"
		_offered_backup = _read(path, _backup_suffix)
		var previous := _parse(_offered_backup)
		if previous:
			has_backup = true
			backup_summary = _describe(previous)
			_damaged = original
		return false
	data = restored
	_baseline[path] = original
	blocked_path = ""
	return true


func recover(path: String) -> bool:
	if not needs_load(path) or not has_backup:
		return _fail("No verified backup selected.")
	if not _lock(path):
		return _fail("Cannot reserve storage. Close other windows and retry.")
	var ok := _restore(path)
	_unlock(path)
	return ok


func _restore(path: String) -> bool:
	if _read(path) != _damaged or has_save(path) != bool(_damaged.length()) or _read(path, _backup_suffix) != _offered_backup:
		return _block(path, "Storage changed. Reload before recovery.")
	if _damaged and _read(path, ".damaged") != _damaged and (has_save(path, ".damaged") or not _write(path, ".damaged", _damaged)):
		return _fail("Could not preserve the damaged file.")
	# Restore the exact backup, including v1, so normal migration still runs.
	if not _write(path, "", _offered_backup):
		return _fail("Recovery failed. Check free space. Backup retained.")
	return load_from(path)


# A refill must have a customer. A pad by itself cannot cover a GX bundle.
# Look through the week without advancing the live shop or changing its seed.
func can_earn(d: Dictionary) -> bool:
	var live := data
	data = d.duplicate(true)
	var viable := false
	var first_day: int = d.day + int(d.phase == "report")
	for day in range(first_day, first_day + 7):
		data.day = day
		for buyer in Regulars.roster(self):
			var cost := 0
			var claimed := []
			for product in shopping_list(buyer):
				if not product:
					continue
				var owned := false
				for id in d.items:
					var unit = d.items[id]
					if id in claimed or unit.location == "quarantine" or unit.available_day > day:
						continue
					if unit.product == product and (not buyer.used_only or unit.kind == "used"):
						claimed.append(id)
						owned = true
						break
				if not owned:
					if buyer.used_only or catalog[product].release > day or (day == first_day and catalog[product].release < day):
						cost = d.cash + 1
						break
					cost += catalog[product].cost
			if cost <= d.cash:
				viable = true
				break
		if viable:
			break
	data = live
	return viable


func _week_start(path: String) -> Dictionary:
	var start := _parse(_read(path, ".week"))
	if not start or start.seed != data.seed or start.day > data.day or start.phase != "prep" or start.day % 7 != 1 or not can_earn(start):
		return {}
	return start


func offer_replay(path: String) -> bool:
	var start := _week_start(path)
	replay_summary = _describe(start) if start else ""
	return not start.is_empty()


func retry_week(path: String) -> bool:
	var start := _week_start(path)
	if not start or (data.phase != "bankrupt" and not (data.phase == "report" and data.rent and not can_earn(data))):
		return _fail("No matching viable week.")
	var failed := data
	data = start
	if save_to(path):
		return true
	data = failed
	return false


func reset_to(path: String, fresh) -> bool:
	if needs_load(path) or not _baseline.has(path):
		return _fail("Reload before replacing this shop.")
	fresh._baseline[path] = _baseline[path]
	if fresh.save_to(path):
		return true
	if fresh.needs_load(path):
		return _block(path, fresh.error)
	return _fail(fresh.error)


func save_to(path: String) -> bool:
	if needs_load(path):
		return false
	if not _lock(path):
		return _fail("Cannot reserve storage. Check space and retry.")
	var ok := _commit(path)
	_unlock(path)
	return ok


func _commit(path: String) -> bool:
	error = ""
	var exists := has_save(path)
	var old := _read(path) if exists else ""
	if exists and _baseline.has(path) and not old:
		return _fail("Cannot read the previous save. Restore storage and retry saving.")
	if exists != _baseline.has(path) or (exists and old != _baseline[path]) or (not exists and _siblings(path)):
		return _block(path, "Shop changed in another window. Reload the latest save to continue.")
	if not _valid(data):
		return _fail("Shop data failed validation. The prior save is unchanged.")
	if exists:
		if _parse(old).is_empty():
			return _fail("Previous save protected. Check storage or recover via Desk.")
		# Pin the last pre-upgrade primary separately from the rotating backup.
		var previous: Dictionary = JSON.parse_string(old)
		if not previous.has("bonus_tickets"):
			var suffix := ".v1" if previous.version == 1 else ".v2"
			if has_save(path, suffix):
				if _read(path, suffix) != old:
					return _fail("A different backup exists. Preserve both before migrating.")
			elif not _write(path, suffix, old):
				return _fail("Cannot back up the old shop. Free space and retry.")
		if not _write(path, ".bak", old):
			return _fail("Cannot back up the last save. Check storage and retry.")
	var encoded := JSON.stringify(data, "", false, true)
	if data.phase == "prep" and data.day % 7 == 1 and data.spent == 0:
		var start := _parse(_read(path, ".week")) if has_save(path, ".week") else {}
		if (not start or start.day != data.day or start.seed != data.seed) and can_earn(data) and not _write(path, ".week", encoded):
			return _fail("Could not protect the start of this week.")
	if not _write(path, "", encoded):
		if not exists and has_save(path, ".week"):
			_block(path, "First save interrupted. Retry loading to restore the protected start.")
			return false
		return _fail("Could not save. Check storage and retry.")
	_baseline[path] = encoded
	return true
