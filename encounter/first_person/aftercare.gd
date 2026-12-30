extends RefCounted
## Lines stay returnable for the following seven shifts. Preserve their actual
## split tender even if the account changes before the item comes back.
const Provenance = preload("res://first_person/provenance.gd")
const Finance = preload("res://first_person/finance.gd")
const RETENTION_DAYS := 7
const EMPTY = {"adjustments":{}, "discarded":0, "balances":{}, "sales":{}, "jobs":{}, "credit_units":{},
	"credit_issued":0, "credit_used":0, "credit_restored":0,
	"refunds":0, "returned_cost":0, "opening_credit":0, "parts":0, "exchanges":0, "exchange_basis":0, "replaced_basis":0}
const LINE = {"day":0,"buyer":"","receipt":"","product":"","cost":0,"price":0,"credit":0,
	"cash_paid":0,"credit_left":0,"variant":{},"acquired":0}
const JOB = {"ready":0,"part":"","paid":0}
const TOOLS = {"mat":{"name":"Test mat","cost":2500,"rep":8,"description":"Check consoles, pads, leads and storage before resale."},
	"bench":{"name":"Cleaning bench","cost":7500,"rep":26,"description":"Two overnight repairs per evening. Parts cost extra."}}


# Older return rights have only the recorded split. Retain it without
# granting rights to pre-service receipts. Existing receipts still provide
# line order for checking allocation before the next morning.
static func migrate_legacy(d: Dictionary) -> bool:
	if not d.get("items") is Dictionary or not d.get("service") is Dictionary or not d.get("receipts") is Array:
		return false
	if not d.service.get("sales") is Dictionary or d.has("archive"):
		return false
	var copies: Array = d.items.values() + d.service.sales.values()
	for receipt in d.receipts:
		if not receipt is Dictionary or not receipt.get("lines") is Array:
			return false
		copies.append_array(receipt.lines)
	for unit in copies:
		if not unit is Dictionary or unit.has("variant") or unit.has("acquired") or unit.has("credit_left") or unit.has("cash_paid"):
			return false
		unit.merge({"variant":{},"acquired":0})
	for line in d.service.sales.values():
		if not (line.get("price") is float and line.get("credit") is float):
			return false
		line["credit_left"] = line.credit
		line["cash_paid"] = line.price - line.credit
	d["archive"] = {}
	return true


static func outstanding(s: Dictionary) -> int:
	var total := 0
	for amount in s.balances.values():
		total += amount
	return total


static func advance(d: Dictionary, catalog: Dictionary):
	var s: Dictionary = d.service
	for key in ["refunds","returned_cost","credit_issued","credit_used","credit_restored","parts","exchanges","exchange_basis","replaced_basis"]:
		s[key] = 0
	s.opening_credit = outstanding(s)
	s.credit_units = {}
	s.adjustments = {}
	for id in s.sales.keys():
		if s.sales[id].day + RETENTION_DAYS < d.day:
			s.sales.erase(id)
	# Opened supplies have no resale value. Retain the actual returned ID
	# through seven shifts for review, then release storage without a sale.
	for id in d.items.keys():
		var item: Dictionary = d.items[id]
		if item.location == "quarantine" and not catalog[item.product].trade and item.available_day + RETENTION_DAYS <= d.day:
			d.items.erase(id)
			s.discarded += 1


static func book_sale(d: Dictionary, buyer: String, receipt: String, lines: Array) -> int:
	var s: Dictionary = d.service
	var redeemed := 0
	for item in lines:
		var remaining: int = s.balances.get(buyer,0)
		var draw := mini(remaining,item.price)
		if draw:
			s.balances[buyer] -= draw
			s.credit_used += draw
			redeemed += draw
		s.sales[item.id] = {"day":d.day, "buyer":buyer, "receipt":receipt,
			"product":item.product, "cost":item.cost, "price":item.price, "credit":draw,
			"cash_paid":item.price-draw, "credit_left":remaining, "variant":item.variant.duplicate(), "acquired":item.acquired}
		Provenance.sold(d,item.id,buyer,item.cost,item.price)
	return redeemed


static func refund(store, id: String, receipt: String) -> bool:
	var d: Dictionary = store.data
	var s: Dictionary = d.service
	var line: Dictionary = s.sales.get(id,{})
	if d.phase != "prep" or not line or line.receipt != receipt or line.day >= d.day or d.items.has(id):
		return store._fail("Check the original receipt and copy. Returns open next morning for seven days.")
	var cash: int = line.cash_paid
	if d.cash < cash or d.items.size() >= store.MAX_COPIES:
		return store._fail("You need cash and a free stock position for this return.")
	var item: Dictionary = store.COPY.duplicate(true)
	item.merge({"variant":line.variant.duplicate(), "acquired":line.acquired,
		"product":line.product, "cost":line.cost, "kind":"used", "seller":line.buyer,
		"condition":"worn","location":"quarantine","available_day":d.day},true)
	d.items[id] = item
	Finance.reverse(store,line)
	Provenance.returned(d,id,"Refund",line.price)
	store.Market.refund(d,line.product,line.day)
	d.total_sold -= 1
	d.cash -= cash
	if line.credit:
		s.balances[line.buyer] = s.balances.get(line.buyer,0) + line.credit
	s.credit_restored += line.credit
	s.refunds += line.price
	if store.catalog[line.product].trade:
		s.returned_cost += line.cost
	s.sales.erase(id)
	return true


static func replacement(d: Dictionary, id: String) -> String:
	var line = d.service.sales.get(id)
	if not line: return ""
	for key in d.items:
		var item = d.items[key]
		if item.product == line.product and item.location == "backroom" and item.available_day <= d.day \
				and item.kind == "new" and key != d.carried and key not in d.stack and key != d.hold.get("unit"):
			return key
	return ""


# An even exchange passes the same tender to the substitute. Returning
# the original ID twice cannot produce a second refund or another item.
static func exchange(store, id: String, receipt: String, substitute: String) -> bool:
	var d = store.data
	var s = d.service
	var line = s.sales.get(id)
	if d.phase != "prep" or not line or line.receipt != receipt or line.day >= d.day or not substitute or replacement(d,id) != substitute:
		return store._fail("Choose a matching, unreserved replacement from the backroom.")
	var replacement_item: Dictionary = d.items[substitute]
	var basis: int = replacement_item.cost
	d.items.erase(substitute)
	var item: Dictionary = store.COPY.duplicate(true)
	item.merge({"variant":line.variant.duplicate(), "acquired":line.acquired,
		"product":line.product,"cost":line.cost,"kind":"used","condition":"worn",
		"location":"quarantine","seller":line.buyer,"available_day":d.day},true)
	d.items[id] = item
	Finance.reverse(store,line,basis)
	Provenance.returned(d,id,"Exchange",line.price)
	Provenance.sold(d,substitute,line.buyer,basis,line.price)
	s.exchanges += 1
	s.exchange_basis += basis
	if store.catalog[line.product].trade:
		s.replaced_basis += line.cost
	s.sales.erase(id)
	line.cost = basis
	line.variant = replacement_item.variant.duplicate()
	line.acquired = replacement_item.acquired
	s.sales[substitute] = line
	return true


static func part_for(product: String) -> String:
	return {"arc":"aav","gx":"av","zip":"cells","pad":"pad","apad":"apad"}.get(product,"cloth")


static func repair(store, id: String) -> bool:
	var d: Dictionary = store.data
	var item: Dictionary = d.items.get(id,{})
	var s: Dictionary = d.service
	if d.phase != "prep" or item.get("location") != "quarantine" or id in s.jobs or "bench" not in d.upgrades:
		return store._fail("Choose an unserviced return at the cleaning bench before opening.")
	if not store.catalog[item.product].trade:
		return store._fail("This item cannot be resold after opening.")
	if s.jobs.values().filter(func(j): return j.ready > d.day).size() >= 2:
		return store._fail("Both evening repair slots are taken.")
	var part = part_for(item.product)
	var cost: int = store.catalog[part].cost
	if cost > d.cash or store.catalog[part].release > d.day:
		return store._fail("Wait for parts or raise cash before repairing.")
	store._pay(cost)
	s.parts += cost
	item.cost += cost
	Provenance.repair(d,id,cost)
	s.jobs[id] = {"ready":d.day + 1,"part":part,"paid":cost}
	return true


static func retest(store, id: String) -> bool:
	var d: Dictionary = store.data
	var s: Dictionary = d.service
	if d.phase != "prep" or "mat" not in d.upgrades or not s.jobs.has(id) or s.jobs[id].ready > d.day:
		return store._fail("Use the test mat after the overnight job finishes.")
	var item: Dictionary = d.items[id]
	item.location = "backroom"
	item.condition = "fair"
	s.jobs.erase(id)
	store._reserve_hold()
	return true


static func valid(store, d: Dictionary) -> bool:
	var s: Dictionary = d.service
	var earlier := not s.has("adjustments")
	if earlier:
		s["adjustments"] = {}
	if not store._fields(s, EMPTY) or s.balances.size()>64 or s.sales.size()>mini(d.total_sold,(RETENTION_DAYS+1)*24*3) or s.jobs.size()>store.MAX_COPIES:
		return false
	var recovered: int = s.returned_cost + s.replaced_basis
	if earlier and (s.exchange_basis or s.refunds or recovered):
		# A pre-upgrade refund has no remaining line proving its category.
		s.adjustments["Earlier"] = {"sales":0,"cost":s.exchange_basis,"refunds":s.refunds,"recovered":recovered}
	if not Finance.valid_categories(store,s.adjustments,0,s.exchange_basis,s.refunds,recovered):
		return false
	for name in s.balances:
		var amount = s.balances[name]
		if not name is String or name.is_empty() or name.length()>80 or not (amount is float or amount is int) or amount<0 or amount>1e12 or int(amount)!=amount:
			return false
		s.balances[name] = int(amount)
	if outstanding(s) != s.opening_credit + s.credit_issued - s.credit_used + s.credit_restored:
		return false
	if s.credit_used > d.revenue or s.credit_restored > s.refunds or s.parts > d.spent:
		return false
	var issued := 0
	for id in s.credit_units:
		var amount = s.credit_units[id]
		var item = d.items.get(id)
		if not item is Dictionary or not (item.get("cost") is float or item.get("cost") is int) or not (amount is int or amount is float) or amount != int(amount) or amount <= 0 or amount > item.get("cost",0):
			return false
		s.credit_units[id] = int(amount)
		issued += int(amount)
	if issued != s.credit_issued:
		return false
	for id in s.sales:
		var line = s.sales[id]
		if not id is String or not store._fields(line,LINE) or d.items.has(id) or id != str(int(id)) or int(id)<=0 or int(id)>=d.next_id:
			return false
		if not store.catalog.has(line.product) or not line.receipt or not line.buyer or line.day < maxi(1,d.day-RETENTION_DAYS) or line.day>d.day or line.credit>line.price or line.price<100 or line.price>99999 or not line.cost:
			return false
		# A right survives the receipt, exchanges and refunds of other lines.
		if line.cash_paid + line.credit != line.price or line.credit_left > 1e12 or line.credit != mini(line.credit_left,line.price):
			return false
	# Validate against basket order as well. Lexicographic ID order is not
	# scan order, and a single aggregate credit check permits shifted refunds.
	for receipt in d.receipts:
		if not receipt is Dictionary or not receipt.get("lines") is Array:
			return false
		var recorded := 0
		var exhausted := false
		for unit in receipt.lines:
			if not unit is Dictionary or not unit.get("id") is String:
				return false
			var right = s.sales.get(unit.id)
			if right == null:
				continue
			recorded += 1
			if right.variant != unit.get("variant") or right.acquired != unit.get("acquired"):
				return false
			if exhausted and right.credit:
				return false
			exhausted = right.credit < right.price
		if recorded and recorded != receipt.lines.size():
			return false
	var waiting := 0
	for id in s.jobs:
		var job = s.jobs[id]
		var item = d.items.get(id)
		if not store._fields(job,JOB) or not item is Dictionary or item.get("location")!="quarantine" or "bench" not in d.upgrades:
			return false
		if not store.catalog.has(item.get("product")) or not store.catalog[item.product].trade:
			return false
		if not store.catalog.has(job.part) or job.part != part_for(item.get("product","")) or job.paid != store.catalog[job.part].cost or job.ready>d.day+1 or job.ready<1:
			return false
		waiting += int(job.ready>d.day)
	return waiting <= 2
