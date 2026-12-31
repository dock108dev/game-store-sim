extends RefCounted
## One bounded, read-only summary of receipts and daily close figures per week.
## Money only changes hands in Store. A checkpoint replay rolls these back too.
const Finance = preload("res://first_person/finance.gd")
const WEEK = {
	"detail":{},
	"first":0, "last":0, "opening":0, "closing":0, "sales":0, "cost":0, "tickets":0,
	"fees":0, "rent":0, "wages":0, "investment":0, "purchases":0, "refunds":0,
	"returned_cost":0, "issued":0, "redeemed":0, "restored":0, "outstanding":0,
	"used":0, "bundles":0, "promises":0, "events":0, "served":0, "missed":0,
	"weekend":0, "returning":[], "visits":0, "trials":0, "conversions":0
}


static func number(day: int) -> int:
	return 1 + floori((day - 1) / 7.0)


static func profit(w: Dictionary) -> int:
	return Finance.gross(w) + w.tickets - w.fees - w.rent - w.wages


static func valid(store, d: Dictionary) -> bool:
	if d.invested > d.spent or d.kept_today > d.kept or d.books.size() > 4:
		return false
	var previous := 0
	for w in d.books:
		if w is Dictionary and not w.has("detail"):
			w["detail"] = {}
		if not store._fields(w, WEEK) or w.first <= previous or w.last < w.first or w.last > d.day:
			return false
		if number(w.first) != number(w.last) or w.returning.size() > 64:
			return false
		for who in w.returning:
			if not who is String or who.length() > 80 or w.returning.count(who) > 1:
				return false
		var cash: int = w.opening + w.sales + w.tickets - w.fees - w.rent - w.wages
		cash -= w.investment + w.purchases + w.refunds + w.redeemed - w.restored
		if cash != w.closing or not Finance.valid(store,w):
			return false
		previous = w.last
	return true


static func close_day(store, repeats: Array) -> void:
	var d: Dictionary = store.data
	if not d.books or number(d.books.back().first) != number(d.day):
		var fresh := WEEK.duplicate(true)
		fresh.first = d.day
		fresh.opening = d.opening_cash
		d.books.append(fresh)
		if d.books.size() > 4:
			d.books.pop_front()
	var w: Dictionary = d.books.back()
	var fees: int = store.EVENTS[d.event].cost if d.event else 0
	var wage: int = store.WAGE if d.clerk else 0
	w.last = d.day
	w.closing = d.cash
	w.sales += d.revenue
	w.cost += d.revenue - d.margin + d.service.exchange_basis
	w.tickets += d.event_income + d.bonus_tickets
	w.fees += fees
	w.events += int(d.event_done) + int(d.bonus_tickets > 0)
	w.rent += d.rent
	w.wages += wage
	w.investment += d.invested
	w.purchases += d.spent - d.invested - wage - fees
	w.promises += d.kept_today
	w.served += d.sold
	w.missed += d.missed
	w.trials += d.trials
	w.conversions += d.conversions
	if d.day % 7 in [4,5]:
		w.weekend += d.sold
	for name in repeats:
		w.visits += 1
		if name not in w.returning:
			w.returning.append(name)
	for receipt in d.receipts:
		w.bundles += int(receipt.lines.size() > 1)
		for line in receipt.lines:
			w.used += int(line.condition != "new" and line.price > line.cost)
	var service: Dictionary = d.get("service", {})
	w.refunds += service.get("refunds", 0)
	w.returned_cost += service.returned_cost + service.replaced_basis
	w.issued += service.get("credit_issued", 0)
	w.redeemed += service.get("credit_used", 0)
	w.restored += service.get("credit_restored", 0)
	w.outstanding = 0
	for balance in service.get("balances", {}).values():
		w.outstanding += balance
	Finance.close(store,w)


static func goal(d: Dictionary) -> String:
	var week := number(d.day)
	var w: Dictionary = d.books.back() if d.books and number(d.books.back().last) == week else WEEK
	match week:
		1:
			return "%d/2 promises kept • %d returning buyers. Ask about pickups before closing." % [w.promises, w.returning.size()]
		2:
			return "%d/3 profitable used copies or %d/3 bundles. Staying small? Serve 3 returning buyers (%d so far)." % [w.used, w.bundles, w.returning.size()]
		3:
			var last: String = str(d.books[-2].weekend) if d.books.size() >= 2 and w.first else str(d.books.back().weekend) if d.books else "?"
			return "Weekend sales %d vs %s last week. Try a race night at 16 rep or hire help at 30. Staying solo? Beat last weekend." % [w.weekend, last]
		4:
			return "%d events or %d/3 pickups • %d/3 returning buyers. Finish in profit. Next week, focus on regulars." % [w.events, w.promises, w.returning.size()]
		_:
			return "%d/3 returning buyers • Keep the racks moving and finish the week in profit." % w.returning.size()


# Named January requests include a handoff into the next month.
# The dates below are pickup days; the request is posted the day before.
const INQUIRIES = {
	2:"Blair", 3:"Casey", 4:"Dee", 8:"Ellis", 10:"Sunny", 11:"Kit",
	15:"Dale", 17:"Rae", 18:"Alex", 27:"Leon", 29:"Pip"
}
const CLUB = ["Pip", "Em", "Jax", "Nico"]
const PICKS = {
	"Rory":"curb",
	"Blair":"curb", "Casey":"gx", "Dee":"signal", "Sid":"curb", "Ellis":"glass",
	"Sunny":"zip", "Kit":"worm", "Dale":"arc", "Rae":"pet", "Alex":"wheel",
	"Leon":"vector", "Pip":"orbit", "Em":"tide", "Jax":"curb", "Nico":"rally"
}
const RELEASES = {"gx":"GX", "zip":"ZIP POCKET", "arc":"ARC DISC", "vector":"VECTOR"}
const DATES = [
	"Grand opening", "Two offers, one till", "Friday shipment", "First Saturday",
	"Sunday rush", "After school", "First rent", "Collector visit", "Skate night",
	"Handheld launch", "Kit’s shopping list", "Space weekend", "Late bus", "Second rent",
	"Arc arrival", "Cable mix-up", "Gift list", "Wheel trial", "RPG weekend",
	"Time trials", "Third rent", "League night", "Slow Thursday", "Comet Kitchen",
	"Trade weekend", "Returns desk", "Last launch", "Lease review"
]


static func appointment(day: int) -> String:
	if INQUIRIES.has(day):
		return INQUIRIES[day]
	if day >= 22 and day <= 28 and day % 2 == 0:
		return CLUB[floori((day - 22) * .5) % CLUB.size()]
	return ""


# Each two-day invitation highlights an existing event without charging a fee,
# reserving equipment or taking away the option of a small time trial.
static func invitation(day: int) -> String:
	if day < 29:
		return ""
	return ["qualifier", "league", "cup"][floori((day - 29) * 0.5) % 3]


static func poster(store) -> String:
	var day: int = store.data.day
	if day >= 29:
		var booked: String = store.data.event
		var event := booked if booked else invitation(day)
		var title: String = {"qualifier":"TIME TRIAL", "league":"JO’S LEAGUE", "cup":"MALL CUP"}[event]
		return title + ("\nBOOKED" if booked else "\nASK JO")
	if day in [19,20]:
		return "TURBO FINCH\nJAN 20"
	if day in [23,24]:
		return "COMET KITCHEN\nJAN 24"
	for key in RELEASES:
		var release: int = store.catalog[key].release
		if day <= release and day >= release - 2:
			return "%s\nJAN %02d" % [RELEASES[key], release]
	return "RACE NIGHT\nASK JO" if day >= 15 else "TRADE IN\nFOR CASH"
