extends RefCounted
## Store.items is the only inventory. The archive records identity and custody
## across the end of a return right. A blank owner means the shop owns the ID.
const RUN := 12
const HISTORY := 12
const ATTRIBUTES = {"printing":0, "revision":0, "edition":"", "region":"", "manual":false,
	"seal":false, "packaging":"", "inserts":false, "confidence":"", "serial":0, "run":0, "inaugural":0}
const RECORD = {"product":"", "variant":{}, "owner":"", "history":[]}
const EVENT = {"day":0, "action":"", "party":"", "basis":0, "amount":0}


static func variant(printing: int, manual: bool, seal: bool) -> Dictionary:
	return {"printing":printing, "revision":printing, "edition":"Standard" if printing == 1 else "Budget",
		"region":"US", "manual":manual, "seal":seal, "packaging":"Case", "inserts":manual,
		"confidence":"Matched", "serial":0, "run":0, "inaugural":0}


static func describe(v: Dictionary) -> String:
	if not v:
		return "Printing unverified"
	if v.printing == 0:
		return "1/1 First tournament, day %d • Printing unverified" % v.inaugural
	var printing := "First print" if v.printing==1 else "Reissue"
	if v.confidence=="Unverified": printing = "Claimed "+printing.to_lower()
	var mark := "%s · %s · %s" % [printing,v.edition,v.region]
	if v.revision != v.printing: mark += " · Revision %d"%v.revision
	if v.serial:
		mark += " • #%02d/%d" % [v.serial,v.run]
	if v.inaugural:
		mark += " • 1/1 First tournament, day %d" % v.inaugural
	return "%s\n%s • %s • %s • %s • %s" % [mark,v.packaging,"Manual" if v.manual else "No manual",
		"Inserts" if v.inserts else "No inserts","Factory sealed" if v.seal else "Open",v.confidence]


static func _record(d: Dictionary, id: String, action: String, party: String, basis: int, amount: int):
	var history: Array = d.archive[id].history
	# Keep the original invoice and Jo's tournament entry through later resales.
	if history.size() == HISTORY:
		history.remove_at(2 if history[1].action == "First tournament" else 1)
	history.append({"day":d.day, "action":action, "party":party, "basis":basis, "amount":amount})


static func _register(d: Dictionary, id: String):
	var item: Dictionary = d.items[id]
	if not id in d.archive:
		d.archive[id] = {"product":item.product,"variant":{},"owner":"","history":[]}
		_record(d,id,"Received",item.seller,item.cost,item.cost)
		d.archive[id].history.front().day = item.acquired
	d.archive[id].variant = item.variant.duplicate()


# One mall-wide twelve-copy promotion. Each number can be issued once.
static func numbered(d: Dictionary, id: String, serial: int) -> bool:
	if not id in d.items or id in d.archive or serial < 1 or serial > RUN:
		return false
	for r in d.archive.values():
		if r.variant.serial == serial:
			return false
	var item: Dictionary = d.items[id]
	if not item.variant:
		item.variant = variant(1,true,false)
	item.variant.edition = "Collector"
	item.variant.serial = serial
	item.variant.run = RUN
	_register(d,id)
	return true


static func opened(d: Dictionary, id: String):
	var v: Dictionary = d.items[id].variant
	if v:
		v.seal = false
	if id in d.archive:
		d.archive[id].variant = v.duplicate()


static func inaugural(d: Dictionary):
	if d.events_hosted != 1 or not d.event_done or d.demo.size() < 2:
		return
	var id: String = d.demo[1]
	var item: Dictionary = d.items[id]
	if item.product != "curb" or d.archive.values().any(func(r): return r.variant.inaugural > 0):
		return
	if not item.variant:
		item.variant = ATTRIBUTES.duplicate()
		item.variant.merge({"edition":"Unverified","region":"Unknown","packaging":"Unknown","confidence":"Witnessed"},true)
	item.variant.inaugural = d.day
	_register(d,id)
	_record(d,id,"First tournament",d.event,item.cost,0)


static func sold(d: Dictionary, id: String, buyer: String, basis: int, amount: int):
	if id in d.archive:
		d.archive[id].owner = buyer
		_record(d,id,"Sold",buyer,basis,amount)


static func returned(d: Dictionary, id: String, action: String, amount: int):
	opened(d,id)
	if id in d.archive:
		_record(d,id,action,d.archive[id].owner,d.items[id].cost,amount)
		d.archive[id].owner = ""


static func repair(d: Dictionary, id: String, parts: int):
	opened(d,id)
	if id in d.archive:
		_record(d,id,"Repair","",d.items[id].cost,parts)


# Once the receipt expires the former owner can offer to sell the actual
# copy back. Its last paid price anchors a new quote, never the original basis.
static func buyback_quote(d: Dictionary, id: String) -> int:
	if not id in d.archive or not d.archive[id].owner or id in d.items or id in d.service.sales:
		return 0
	return maxi(100, floori(d.archive[id].history.back().amount * 0.6))


static func buyback(store, id: String, price: int) -> bool:
	var d: Dictionary = store.data
	if d.phase != "prep" or price < 100 or price != buyback_quote(d,id) or price > d.cash or d.items.size() >= store.MAX_COPIES:
		return store._fail("Check the owner's quote, available cash and storage before buying back.")
	var r: Dictionary = d.archive[id]
	var item: Dictionary = store.COPY.duplicate(true)
	item.merge({"seller":r.owner, "product":r.product, "variant":r.variant.duplicate(), "acquired":d.day,
		"condition":"fair", "kind":"used", "cost":price, "location":"backroom", "available_day":d.day + 1},true)
	store._pay(price)
	d.total_sold -= 1
	d.items[id] = item
	returned(d,id,"Bought back",price)
	store._reserve_hold()
	return true


static func _variant_valid(store, d: Dictionary, product: String, v: Dictionary) -> bool:
	if not v:
		return true
	if not store._fields(v,ATTRIBUTES) or not store.catalog[product].trade:
		return false
	if v.printing > 99 or v.revision > 99 or v.region not in ["US","Japan","Europe","Unknown"]:
		return false
	if v.edition not in ["Standard","Budget","Collector","Promo","Demo","Unverified"]:
		return false
	if v.packaging not in ["Case","Box","Loose","Unknown"] or v.confidence not in ["Matched","Witnessed","Unverified"]:
		return false
	if v.packaging == "Loose" and (v.manual or v.inserts or v.seal):
		return false
	if v.inaugural and (v.seal or product != "curb" or v.inaugural > d.day or not d.events_hosted):
		return false
	if v.serial:
		return v.edition == "Collector" and v.run == RUN and v.serial <= RUN
	return not v.run and (v.printing > 0 or v.inaugural > 0)


static func id_requires_archive(v: Dictionary) -> bool:
	return v.get("serial",0) > 0 or v.get("inaugural",0) > 0


static func _history_valid(store, d: Dictionary, record: Dictionary) -> bool:
	var full: bool = record.history.size() == HISTORY
	var witnessed := false
	var previous := {}
	for event in record.history:
		if not store._fields(event,EVENT) or event.day > d.day or not event.basis:
			return false
		if previous.is_empty():
			if event.action != "Received" or event.amount != event.basis:
				return false
			previous = event
			continue
		if event.day < previous.day:
			return false
		# Only the boundary between the permanent entries and the rolling
		# tail can be missing a predecessor. Validate every later handoff.
		var gap: bool = full and previous.action in ["Received","First tournament"] and event.action != "First tournament"
		match event.action:
			"First tournament":
				if witnessed or not record.variant.inaugural or event.day != record.variant.inaugural \
						or event.party not in store.EVENTS or event.amount or previous.action == "Sold" \
						or event.basis != previous.basis:
					return false
				if (d.cups if event.party == "cup" else d.events_hosted - d.cups) < 1:
					return false
				witnessed = true
			"Sold":
				if not event.party or event.amount < 100 or event.amount > 99999:
					return false
				if not gap and (previous.action == "Sold" or previous.basis != event.basis):
					return false
			"Refund", "Exchange", "Bought back":
				if not event.party or not event.amount:
					return false
				if not gap and (previous.action != "Sold" or previous.party != event.party):
					return false
				if event.action == "Bought back":
					if event.basis != event.amount:
						return false
				elif not gap and (event.basis != previous.basis or event.amount != previous.amount):
					return false
			"Repair":
				if event.party or not event.amount or event.basis <= event.amount:
					return false
				if not gap and (previous.action not in ["Refund","Exchange"] or event.basis != previous.basis + event.amount):
					return false
			_:
				return false
		previous = event
	# Older full archives could trim the race entry. Keep its date without
	# inventing a missing race or discarding the surviving custody history.
	return not record.variant.inaugural or witnessed or full


static func valid(store, d: Dictionary) -> bool:
	if d.seller and d.seller.get("variant"):
		var product = d.seller.get("product")
		if not store.catalog.has(product) or not d.seller.variant is Dictionary or not _variant_valid(store,d,product,d.seller.variant):
			return false
	if d.archive.size() > RUN + 1:
		return false
	var serials := {}
	var first := false
	var absent := 0
	for id in d.archive:
		var r = d.archive[id]
		if not id is String or str(int(id)) != id or int(id) < 1 or int(id) >= d.next_id:
			return false
		if not store._fields(r,RECORD) or not store.catalog.has(r.product) or not r.variant:
			return false
		var v: Dictionary = r.variant
		if not _variant_valid(store,d,r.product,v) or not (v.serial or v.inaugural):
			return false
		if v.serial:
			if serials.has(v.serial):
				return false
			serials[v.serial] = true
		if v.inaugural:
			if first:
				return false
			first = true
		if r.history.is_empty() or r.history.size() > HISTORY or r.owner.is_empty() != d.items.has(id):
			return false
		if not _history_valid(store,d,r):
			return false
		var last: Dictionary = r.history.back()
		if r.owner:
			absent += 1
			if last.action != "Sold" or r.owner != last.party or last.amount < 100 or last.amount > 99999:
				return false
			if id in d.service.sales:
				var line: Dictionary = d.service.sales[id]
				if line.buyer != r.owner or line.cost != last.basis or line.price != last.amount:
					return false
		elif last.action == "Sold" or d.items[id].cost != last.basis:
			return false
	for rows in [d.items,d.service.sales]:
		for id in rows:
			var unit: Dictionary = rows[id]
			if unit.acquired > d.day or not _variant_valid(store,d,unit.product,unit.variant):
				return false
			if id_requires_archive(unit.variant):
				if not d.archive.has(id):
					return false
			if id in d.archive and (d.archive[id].variant != unit.variant or d.archive[id].product != unit.product):
				return false
	for receipt in d.receipts:
		for unit in receipt.lines:
			if unit.acquired > d.day or not _variant_valid(store,d,unit.product,unit.variant):
				return false
			if id_requires_archive(unit.variant) and not d.archive.has(unit.id):
				return false
	return absent <= d.total_sold
