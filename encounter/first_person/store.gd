extends RefCounted
## Endless shop. Prices, costs, bills and payments are integer cents. Keep only
## live copies and today's visitors so the checkpoint stays bounded over time.
const LATER_RELEASES = {
	"street": {"name":"Street Five","cost":1800,"reference":3200,"release":7},
	"glass": {"name":"Glasswing","cost":2400,"reference":4400,"release":8},
	"skate": {"name":"Kickflip FM","cost":1600,"reference":3000,"release":9},
	"bug": {"name":"Bug Parade","cost":900,"reference":2100,"release":10},
	"nova": {"name":"Nova Delta","cost":2600,"reference":4600,"release":12},
	"reef": {"name":"Danger Reef","cost":2000,"reference":3800,"release":14},
}
const Week = preload("res://week_content.gd")
const RENT = 15000
const MAX_COPIES = 128
const MAX_SAVE = 512 * 1024
const CONDITION = {"good": 80, "fair": 60, "worn": 40}

var catalog: Dictionary = Week.CATALOG.duplicate(true)
var upgrades := {
	"rack": {"name": "Second rack", "cost": 5500, "rep": 7,
		"description": "Eight more display slots."},
	"demo": {"name": "Demo booth", "cost": 9500, "rep": 16,
		"description": "Two extra customers each day."},
	"expand": {"name": "Next unit", "cost": 21000, "rep": 40,
		"description": "Open the next room with 16 more slots. Requires a second rack."},
	"remodel": {"name": "Remodel", "cost": 31000, "rep": 70,
		"description": "New lighting, fresh paint and 8 reputation."},
}
var error := ""
var data: Dictionary

const NEW_DAY = {
	"version": 1, "day": 1, "phase": "prep", "cash": 7500, "rep": 0,
	"items": {}, "carried": "", "next_id": 1, "upgrades": [], "total_sold": 0,
	"queue": [], "customers": {}, "seller": {}, "clock": 0.0,
	"sold": 0, "revenue": 0, "margin": 0, "missed": 0,
	"opening_cash": 7500, "spent": 0, "rent": 0,
}
const COPY = {
	"product": "", "kind": "new", "condition": "new", "price": 0, "cost": 0,
	"location": "box", "slot": -1, "available_day": 1,
}
const CUSTOMER = {
	"name": "", "product": "", "appearance": 0, "arrival": 0.0, "state": "waiting",
	"settled": false, "offer": 0, "decision": "pending", "item": "",
	"fixture": 0, "t": 0.0, "line": 2.0, "budget_percent": 100,
}
const SELLER = {
	"status": "waiting", "product": "", "condition": "", "asking": 0,
	"resale": 0, "accepted": 0, "floor": 0, "t": 0.0,
}


func _init():
	catalog["fury"] = {"name": "Fury Strike", "cost": 1400, "reference": 2900, "release": 2}
	catalog["gx"] = {"name": "GX Console", "cost": 6800, "reference": 11000, "release": 3}
	catalog.merge(LATER_RELEASES)
	data = NEW_DAY.duplicate(true)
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
	return _capacity(data.upgrades)


func free_slot() -> int:
	var occupied := {}
	for item in data.items.values():
		occupied[item.slot] = true
	for slot in capacity():
		if not occupied.has(slot):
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


func pick(id: String) -> bool:
	error = ""
	if data.phase != "prep":
		return _fail("Handle stock before opening.")
	if id == "":
		data.carried = ""
		return true
	if data.carried != "":
		return _fail("Put down the current case first.")
	var item: Dictionary = data.items.get(id, {})
	if item.is_empty() or item.location not in ["shelf", "backroom"]:
		return _fail("Receive the delivery first.")
	if item.available_day > data.day:
		return _fail("Trade-ins are ready tomorrow.")
	item.location = "backroom"
	item.slot = -1
	data.carried = id
	return true


func price(cents: int) -> bool:
	error = ""
	if data.phase != "prep" or data.carried == "":
		return _fail("Pick up a case before pricing.")
	if cents < 100 or cents > 99999:
		return _fail("Choose a price from $1 to $999.99.")
	data.items[data.carried].price = cents
	return true


func stock() -> bool:
	error = ""
	if data.phase != "prep" or data.carried == "":
		return _fail("Pick up a case before stocking.")
	var item: Dictionary = data.items[data.carried]
	if item.price == 0:
		return _fail("Set a price first.")
	var slot := free_slot()
	if slot < 0:
		return _fail("All displays are full.")
	item.slot = slot
	item.location = "shelf"
	data.carried = ""
	return true


func _pay(cents: int) -> void:
	data.spent += cents
	data.cash -= cents


func order(product: String, qty: int) -> bool:
	error = ""
	if data.phase != "prep" or not catalog.has(product):
		return _fail("Order available games during preparation.")
	var title: Dictionary = catalog[product]
	if title.release > data.day:
		return _fail("Releases on day %d." % title.release)
	if qty < 1 or qty > MAX_COPIES - data.items.size():
		return _fail("Choose at least one copy. Space left: %d." % (MAX_COPIES - data.items.size()))
	if qty * title.cost > data.cash:
		return _fail("Not enough cash for this order.")
	_pay(qty * title.cost)
	for i in qty:
		_add_copy(product, title.cost)
	return true


func upgrade(id: String) -> bool:
	error = ""
	if data.phase != "prep" or not upgrades.has(id) or id in data.upgrades:
		return _fail("This improvement is unavailable.")
	var option: Dictionary = upgrades[id]
	if id == "expand" and "rack" not in data.upgrades:
		return _fail("Buy the second rack first.")
	if data.rep < option.rep:
		return _fail("Requires %d reputation." % option.rep)
	if data.cash < option.cost:
		return _fail("Not enough cash.")
	_pay(option.cost)
	data.upgrades.append(id)
	if id == "remodel":
		data.rep = mini(100, data.rep + 8)
	return true


func demand() -> Array:
	# Freeze the forecast at opening. Sales shouldn't change today's roster.
	var wants := []
	if data.phase != "prep":
		for customer in data.customers.values():
			wants.append(customer.product)
		return wants
	var available := []
	for id in catalog:
		var release: int = catalog[id].release
		if release <= data.day:
			available.append(id)
		if release == data.day and data.day != 1:
			wants.append(id)
	var count := 3 + mini(5, floori(data.rep / 20.0)) + wants.size()
	# Day 1 is Wednesday, January 1, 2003.
	if data.day % 7 in [4, 5]:
		count += 1
	if "demo" in data.upgrades:
		count += 2
	var index: int = data.day - 1
	while wants.size() < count:
		var id: String = available[index % available.size()]
		if id not in wants or wants.size() >= available.size():
			wants.append(id)
		index += 1
	return wants


func open() -> bool:
	error = ""
	if data.phase != "prep" or data.carried != "":
		return _fail("Finish stocking or put the case back.")
	if data.items.values().any(func(item): return item.location == "box"):
		return _fail("Receive your delivery before opening.")
	for product in demand():
		var i: int = data.customers.size()
		var buyer := CUSTOMER.duplicate()
		buyer.appearance = (i + data.day - 1) % Week.NAMES.size()
		buyer.name = Week.NAMES[buyer.appearance]
		buyer.product = product
		buyer.arrival = 9.0 * i
		buyer.budget_percent = [100, 110, 105, 115][(i + data.day - 1) % 4]
		data.customers["day%d-%02d" % [data.day, i]] = buyer
	var pool := []
	for id in catalog:
		if id != "gx" and catalog[id].release <= data.day:
			pool.append(id)
	var seller := SELLER.duplicate()
	seller.product = pool[(data.day - 1) % pool.size()]
	seller.condition = CONDITION.keys()[(data.day - 1) % CONDITION.size()]
	seller.resale = resale(seller.product, seller.condition)
	seller.asking = floori(seller.resale * 70 / 100.0)
	seller.floor = floori(seller.resale * 0.5)
	data.seller = seller
	data.phase = "open"
	return true


func resale(product: String, condition: String) -> int:
	return int(catalog[product].reference * CONDITION.get(condition, 100) / 100.0)


func sale(id: String) -> bool:
	error = ""
	if data.phase not in ["open", "closing"] or data.queue.is_empty() or data.queue.front() != id:
		return _fail("Serve the front of the line.")
	var buyer: Dictionary = data.customers[id]
	if not buyer.settled:
		return _fail("Wait for the customer at the register.")
	data.cash += buyer.offer
	data.revenue += buyer.offer
	data.margin += buyer.offer - data.items[buyer.item].cost
	data.items.erase(buyer.item)
	data.sold += 1
	data.total_sold += 1
	data.rep = mini(100, data.rep + 2)
	buyer.item = ""
	buyer.settled = false
	buyer.decision = "sold"
	buyer.state = "leaving"
	buyer.t = 0.0
	data.queue.pop_front()
	for other in data.queue:
		data.customers[other].settled = false
	return true


func offer(cents: int) -> bool:
	error = ""
	var row: Dictionary = data.seller
	if data.phase != "open" or row.status not in ["ready", "counter"]:
		return _fail("No trade awaiting an offer.")
	if cents < 100 or cents > row.asking:
		return _fail("Offer $1 up to the asking price.")
	if cents >= row.floor:
		row.status = "accepted"
		row.accepted = cents
	elif row.status == "counter":
		row.status = "refused"
	else:
		row.status = "counter"
	return true


func purchase_used() -> bool:
	error = ""
	var row: Dictionary = data.seller
	if data.phase != "open" or row.status != "accepted":
		return _fail("Agree on a price before paying.")
	if data.cash < row.accepted or data.items.size() >= MAX_COPIES:
		return _fail("Not enough cash or storage for this trade.")
	_pay(row.accepted)
	_add_copy(row.product, row.accepted, row.condition)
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
	data.phase = "closing"
	for buyer in data.customers.values():
		if buyer.state == "waiting":
			buyer.state = "cancelled"
	if data.seller.status not in ["completed", "refused"]:
		data.seller.status = "refused"
	return true


func can_finalize() -> bool:
	return data.phase == "closing" and data.seller.t == 0.0 and data.queue.is_empty() \
		and data.customers.values().all(func(c): return c.state in ["cancelled", "gone"])


func finalize() -> bool:
	error = ""
	if not can_finalize():
		return _fail("Close admission and finish serving everyone first.")
	if data.sold == data.customers.size():
		data.rep = mini(100, data.rep + 1)
	data.rent = RENT if data.day % 7 == 0 else 0
	if data.cash < data.rent:
		data.phase = "bankrupt"
	else:
		data.cash -= data.rent
		data.phase = "report"
	return true


func advance() -> bool:
	error = ""
	if data.phase != "report":
		return _fail("Finish the day first.")
	data.day += 1
	for key in ["phase", "clock", "sold", "missed", "margin", "revenue", "rent", "spent"]:
		data[key] = NEW_DAY[key]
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
					if value != int(value) or (value < 0 and key not in ["slot", "margin"]):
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
	if d.items.size() > MAX_COPIES or (d.carried != "" and not d.items.has(d.carried)):
		return false
	if d.total_sold + d.items.size() != d.next_id - 1:
		return false
	var used_slots := {}
	for id in d.items:
		var item = d.items[id]
		if not id.is_valid_int() or id != str(int(id)) or int(id) < 1 or int(id) >= d.next_id:
			return false
		if not _fields(item, COPY) or not catalog.has(item.product):
			return false
		if item.kind == "new":
			if item.condition != "new" or item.cost != catalog[item.product].cost:
				return false
		elif item.kind != "used" or not CONDITION.has(item.condition) or item.cost < 100:
			return false
		if item.available_day < catalog[item.product].release or item.available_day > d.day + 1:
			return false
		if item.available_day > d.day and (item.kind != "used" or item.location != "backroom" or item.price != 0):
			return false
		if item.price > 99999 or (item.price != 0 and item.price < 100):
			return false
		if id == d.carried and (item.location != "backroom" or d.phase != "prep" or item.available_day > d.day):
			return false
		if item.location in ["shelf", "customer"]:
			if item.slot < 0 or item.slot >= _capacity(d.upgrades) or used_slots.has(item.slot) or item.price == 0:
				return false
			used_slots[item.slot] = true
		elif item.location not in ["backroom", "box"] or item.slot != -1:
			return false
		elif item.location == "box" and d.phase != "prep":
			return false
	return true


func _valid_visits(d: Dictionary) -> bool:
	if d.queue.size() > 3 or d.customers.size() > 12:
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
		if not _fields(c, CUSTOMER) or not catalog.has(c.product) or c.appearance >= Week.NAMES.size():
			return false
		if c.t > 1 or c.line > 2 or c.fixture * 8 >= _capacity(d.upgrades):
			return false
		if c.state not in ["waiting", "arriving", "browsing", "queued", "leaving", "gone", "cancelled"]:
			return false
		if (c.state == "queued") != (id in d.queue) or (c.state == "waiting" and d.phase != "open"):
			return false
		if d.phase in ["report", "bankrupt"] and c.state not in ["gone", "cancelled"]:
			return false
		if c.state == "queued":
			if c.decision != "buy" or not d.items.has(c.item) or reserved.has(c.item):
				return false
			var item: Dictionary = d.items[c.item]
			if item.location != "customer" or item.product != c.product or item.price != c.offer:
				return false
			if c.settled and (c.line != d.queue.find(id) or c.t != 1.0):
				return false
			reserved[c.item] = true
		elif c.item != "" or c.settled:
			return false
		elif c.state in ["leaving", "gone"]:
			if c.decision == "sold":
				sold += 1
				revenue += c.offer
			elif c.decision in ["decline", "unavailable"]:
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
	if not catalog.has(row.product) or not CONDITION.has(row.condition) or row.product == "gx":
		return false
	if row.resale != resale(row.product, row.condition) or row.floor != floori(row.resale * 0.5) \
			or row.asking != floori(row.resale * 70 / 100.0):
		return false
	if row.status not in ["waiting", "arriving", "ready", "counter", "accepted", "completed", "refused"]:
		return false
	if d.phase != "open" and row.status not in ["completed", "refused"]:
		return false
	if row.status in ["accepted", "completed"] and (row.accepted < row.floor or row.accepted > row.asking):
		return false
	if row.status == "completed":
		# Trade-ins are the only purchase during trading. Today's is always
		# the latest copy, held off the floor until tomorrow.
		var item: Dictionary = d.items.get(str(d.next_id - 1), {})
		if item.is_empty() or item.cost != row.accepted or item.product != row.product \
				or item.condition != row.condition or item.available_day != d.day + 1:
			return false
	return true


func _valid(d) -> bool:
	if not _fields(d, NEW_DAY) or d.version != NEW_DAY.version or d.day < 1 or d.rep > 100:
		return false
	if d.phase not in ["prep", "open", "closing", "report", "bankrupt"]:
		return false
	if d.upgrades.size() > upgrades.size() or ("expand" in d.upgrades and "rack" not in d.upgrades):
		return false
	for upgrade_id in d.upgrades:
		if not upgrade_id is String or not upgrades.has(upgrade_id) or d.upgrades.count(upgrade_id) != 1:
			return false
	var due := RENT if d.phase in ["report", "bankrupt"] and d.day % 7 == 0 else 0
	var balance: int = d.opening_cash + d.revenue - d.spent
	if d.rent != due or (d.phase == "bankrupt") != (balance < due):
		return false
	if d.cash != (balance if balance < due else balance - due) or d.total_sold < d.sold:
		return false
	return _valid_stock(d) and _valid_visits(d)


# The web filesystem flushes asynchronously. Use one synchronous origin-local
# value for this small checkpoint so an immediate reload keeps the last sale.
const WEB_KEY = "replay-junction.shop-floor.v1"


func has_save(path: String) -> bool:
	if OS.has_feature("web"):
		var storage = JavaScriptBridge.get_interface("localStorage")
		return storage != null and storage.getItem(WEB_KEY) != null
	return FileAccess.file_exists(path)


func _parse(encoded: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(encoded) != OK or not _valid(json.data):
		return {}
	return json.data


func _read(path: String) -> Dictionary:
	if OS.has_feature("web"):
		var storage = JavaScriptBridge.get_interface("localStorage")
		var encoded = storage.getItem(WEB_KEY) if storage != null else null
		if encoded is String and encoded.length() <= MAX_SAVE:
			return _parse(encoded)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var length := file.get_length()
	if length > MAX_SAVE:
		return {}
	var bytes := file.get_buffer(length + 1)
	file.close()
	if bytes.size() != length:
		return {}
	return _parse(bytes.get_string_from_utf8())


func load_from(path: String) -> bool:
	error = ""
	var restored := _read(path)
	if restored.is_empty():
		return _fail("Cannot read this checkpoint. The current shop is unchanged.")
	data = restored
	return true


func save_to(path: String) -> bool:
	error = ""
	if not _valid(data):
		return _fail("Shop data failed validation. The prior save is unchanged.")
	if has_save(path) and _read(path).is_empty():
		return _fail("The previous checkpoint is unreadable. It was not replaced.")
	var encoded := JSON.stringify(data, "", false, true)
	var bytes := encoded.to_utf8_buffer()
	if bytes.size() > MAX_SAVE:
		return _fail("This save is too large.")
	if OS.has_feature("web"):
		var storage = JavaScriptBridge.get_interface("localStorage")
		if storage != null:
			storage.setItem(WEB_KEY, encoded)
			if storage.getItem(WEB_KEY) == encoded:
				return true
		return _fail("Browser storage unavailable. Keep this tab open.")
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return _fail("Could not open the save location.")
	file.store_buffer(bytes)
	file.flush()
	var written := file.get_error() == OK
	file.close()
	if not written or DirAccess.rename_absolute(temp, path) != OK:
		return _fail("Could not save. Check storage and try again.")
	return true
