extends RefCounted
## Optional display. The case is a protected location in Store, never another inventory.
const P = preload("res://first_person/provenance.gd")
const LIMIT := 4
const OFFER := 21000
const SET := ["curb","tide","orbit"]


static func eligible(d: Dictionary, id: String) -> bool:
	var unit = d.items.get(id)
	return unit != null and d.phase == "prep" and unit.available_day <= d.day and id != d.carried \
		and id not in d.stack and id != d.hold.get("unit") and unit.location in ["shelf","backroom","collection"]


static func displayed(d: Dictionary) -> Array:
	var ids: Array = d.items.keys().filter(func(id): return d.items[id].location == "collection")
	ids.sort_custom(func(a,b): return int(a)<int(b))
	return ids


static func fits_display(store, product: String) -> bool:
	return product == "tap" or store.catalog[product].type == "Game"


static func move(store, id: String, keep: bool) -> bool:
	var d: Dictionary = store.data
	if not eligible(d,id) or not fits_display(store,d.items[id].product):
		return store._fail("Finish the current job or pickup before moving this copy.")
	var item: Dictionary = d.items[id]
	if keep == (item.location == "collection"):
		return store._fail("Check where that copy is now.")
	if keep and displayed(d).size() >= LIMIT:
		return store._fail("Four stands full. Return one to the backroom first.")
	item.location = "collection" if keep else "backroom"
	item.slot = -1
	if not keep: store._reserve_hold()
	return true


static func offer_deadline(inaugural: int) -> int:
	return inaugural + 3


# Only new invitations expire. Store settles already accepted pickups, including
# older businesses where Rory agreed to come more than three days after the race.
static func can_offer(d: Dictionary, id: String) -> bool:
	if not eligible(d,id) or d.hold or not d.archive.has(id) or d.history.has("Rory"):
		return false
	var day := int(d.items[id].variant.get("inaugural",0))
	return day > 0 and day < d.day and d.day <= offer_deadline(day)


static func decline(store, id: String) -> bool:
	if not can_offer(store.data,id):
		return store._fail("No open offer for this copy.")
	store.data.history["Rory"] = "declined"
	return true


# This is a pickup, not a cash grant. Require a real rack slot and normal settlement.
static func invite(store, id: String) -> bool:
	var d: Dictionary = store.data
	if not can_offer(d,id):
		return store._fail("Check Rory’s deadline and any existing pickup.")
	var item: Dictionary = d.items[id]
	var slot: int = item.slot
	if slot < 0:
		for candidate in store.display_slots():
			if store.fits(candidate,1,item.product,OFFER):
				slot = candidate
				break
	if slot < 0 or slot >= 32:
		return store._fail("Make one regular rack space for the signed pickup.")
	item.location = "shelf"
	item.slot = slot
	item.price = OFFER
	d.hold = {"name":"Rory","product":"curb","unit":id,"day":d.day}
	return true


static func arrival(d: Dictionary, id: String):
	var item: Dictionary = d.items[id]
	if item.product == "glass" and d.day == 8:
		# A single numbered launch sleeve per mall. Retain the number offsite too.
		P.numbered(d,id,1 + d.seed % P.RUN)
	elif item.product == "turbo" and d.day == 20:
		item.variant.edition = "Promo"
		item.variant.packaging = "Box"
	elif item.product == "vector" and d.day == 27:
		item.variant.revision = 1
		item.variant.inserts = true


static func clue(d: Dictionary, item: Dictionary) -> String:
	var v: Dictionary = item.variant
	if v.get("inaugural"):
		var story := "Jo wrote the winning lap on this very case."
		if d.hold.get("name") == "Rory":
			return story + " Reserved for Rory today."
		if d.history.get("Rory") == "declined":
			return story + " You passed on Rory’s offer."
		var last := offer_deadline(v.inaugural)
		if d.history.has("Rory") or d.day > last:
			return story + " Rory’s visit is over."
		return story + " Rory leaves town after day %d. Decide before opening." % last
	if v.get("serial"):
		return "Check the foil number under the sleeve. Only twelve Glasswing launch jackets were signed."
	if item.product == "curb" and v:
		return "The first run’s foldout has shortcuts missing from the budget booklet." if v.printing == 1 else "A working racer for the club. The original map is missing."
	if item.product == "turbo" and v.get("edition") == "Promo":
		return "Replay Junction exclusive. Kit wants practice time, even if it means breaking the wrap."
	if item.product == "tap":
		return "The Four Tap is out of production. Dee needs one for four-player nights." if d.day > 365 else "Distributor circular • Last Four Tap orders day 365. Four-player clubs are a small market."
	if item.product == "signal":
		return "Dee’s lighthouse club swaps endings. A small run, but few want a second play."
	if item.product == "glass":
		return "The puzzle column is running Glasswing again. Ask about the original." if d.day >= 1758 and d.day < 1868 else "A few puzzle fans collect the tiny press’s first editions."
	if item.product == "vector" and v.get("inserts") and v.printing == 1:
		return "Behind the plain cover is the foldout city map Leon asked about."
	if item.product == "toast":
		return "Two copies and a link lead can earn tickets. Keep the pair together or sell one today."
	if item.product == "tide" and d.history.get("Blair") == "sold":
		return "Blair’s friends compare map notes. Ask who sent them before breaking up the launch set."
	return ""


static func page(h):
	var store = h.store
	var d: Dictionary = store.data
	var ids := displayed(d)
	var found := []
	for id in ids:
		var product: String = d.items[id].product
		if product in SET and product not in found: found.append(product)
	h.note(h.list,"Behind the counter  •  %d / %d"%[ids.size(),LIMIT],h.GOLD,18)
	h.note(h.list,"Opening lineup  •  %d/3   Curb, Tidebound, Orbit"%found.size(),h.MINT)
	h.note(h.list,"Displayed copies stay off sale. Moving one leaves cash and cost unchanged. Rearrange before opening.")
	for id in d.archive:
		var r: Dictionary = d.archive[id]
		if r.owner:
			h.note(h.list,"#%s  •  With %s  /  %s"%[id,r.owner,store.catalog[r.product].name],h.GOLD)
			var quote := P.buyback_quote(d,id)
			if quote and d.phase == "prep":
				h.button(h.list,"Buy back #%s for %s"%[id,h.money(quote)],"buyback",id+"|"+str(quote))
	var rest: Array = d.items.keys().filter(func(key): return key not in ids)
	rest.sort_custom(func(a,b): return int(d.archive.has(a)) > int(d.archive.has(b)))
	for id in ids + rest:
		var item: Dictionary = d.items[id]
		if not fits_display(store,item.product): continue
		var box = h.item_card(item.product,"#%s  •  %s  /  %s basis  /  %s"%[id,item.location.capitalize(),h.money(item.cost),"Day %d"%item.acquired if item.acquired else "Date unknown"])
		h.note(box,P.describe(item.variant) if item.product != "tap" else "GX • Four controller sockets",h.WHITE)
		if id in ids and item.product in SET and found.size() == SET.size() and item.product == "curb":
			h.note(box,"Blair • You kept the whole opening lineup! We used to pass that shortcut map around at lunch.",h.MINT)
		var story := clue(d,item)
		if story: h.note(box,story,h.GOLD)
		if eligible(d,id):
			h.button(box,"Return to backroom" if id in ids else "Display behind counter","release_copy" if id in ids else "collect",id)
			if can_offer(d,id):
				h.note(box,"Rory • I’ll pay %s for the disc we raced on."%h.money(OFFER),h.GOLD)
				h.button(box,"Reserve for Rory today • "+h.money(OFFER),"invite_rory",id)
				h.button(box,"Pass on Rory’s offer for good","decline_rory",id)
		if d.archive.has(id):
			for entry in d.archive[id].history:
				h.note(box,"Day %s  •  %s %s  /  %s basis"%[str(entry.day) if entry.day else "?",entry.action,entry.party,h.money(entry.basis)])
