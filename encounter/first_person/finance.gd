extends RefCounted
## Amounts are cents. Ratios are derived for display only. The books close
## once per paid day, while reading a report never changes the shop.
const PERIOD = {"stock":0, "units":0, "old":0, "old_cost":0, "unknown":0, "personal":0,
	"days":0, "dated":0, "sold":0, "loss":0, "categories":{}, "due":0, "rent":0,
	"pickup":"", "pickup_day":0}
const CATEGORY = {"sales":0, "cost":0, "refunds":0, "recovered":0}
const GROUPS = ["Game","Console","Accessory","Print","Care","Earlier"]


static func money(cents: int) -> String:
	return ("−" if cents < 0 else "") + "$%.2f" % (absi(cents) * 0.01)


static func percent(n: int, base: int) -> String:
	return "%.1f%%" % (100.0 * n / base) if base > 0 else "—"


# Assumes each additional sale contributes its gross profit toward rent.
static func break_even(rent: int, contribution: int) -> int:
	if rent <= 0:
		return 0
	return ceili(float(rent) / contribution) if contribution > 0 else -1


static func inspect(item: Dictionary, rent := 15000) -> String:
	if not item.price:
		return "Basis %s • Choose a sticker to see the spread." % money(item.cost)
	var profit: int = item.price - item.cost
	var copies := break_even(rent,profit)
	var result := "%s less %s basis = %s gross %s" % [
		money(item.price),money(item.cost),money(absi(profit)),"loss" if profit < 0 else "profit"]
	result += "\nMargin %s of price • Markup %s on cost" % [percent(profit,item.price),percent(profit,item.cost)]
	if copies > 0:
		result += "\n%d such sales cover %s rent alone." % [copies,money(rent)]
	else:
		result += "\nThis sale contributes nothing toward rent."
	return result


# The owner supplies assumptions. No access to visitors or future market state.
static func compare(basis: int, now: int, high: int, low: int, chance_pct: int, missed: int) -> Dictionary:
	if chance_pct < 0 or chance_pct > 100 or mini(mini(now,basis),mini(high,low)) < 0 or missed < 0:
		return {}
	var today := now - basis
	var waiting := roundi((high * chance_pct + low * (100 - chance_pct)) / 100.0) - basis
	return {"today":today, "waiting":waiting, "edge":waiting - today - missed}


static func choice(item: Dictionary, store = null) -> String:
	if not item.price:
		return ""
	var high: int = item.price + 1000
	var low: int = maxi(100,item.price - 400)
	var estimate := compare(item.cost,item.price,high,low,40,200)
	var text := ("Example only • Suppose 4 in 10 pay %s later and the rest pay %s on clearance. " +
		"Average gross %s against %s today. If waiting blocks a $2 refill profit, the difference is %s.") % [
		money(high),money(low),money(estimate.waiting),money(estimate.today),money(estimate.edge)]
	if store == null:
		return text
	var d: Dictionary = store.data
	var reserve: int = d.cash - store.rent_due(d)
	var refill: int = store.wholesale(item.product)
	if reserve < 0:
		text += "\n%s short of rent. Only cash paid now can close that gap." % money(-reserve)
	elif refill > reserve:
		text += "\nA %s refill would cut into rent." % money(refill)
	elif refill:
		text += "\nA %s refill leaves %s beyond rent." % [money(refill),money(reserve-refill)]
	else:
		text += "\nNo supplier refill. Check tomorrow’s requests before selling the last copy."
	if d.hold:
		text += "\n%s needs %s on day %d." % [d.hold.name,store.catalog[d.hold.product].name,d.hold.day]
	if store.occupied_spaces() + store.occupied_spaces("customer") >= store.capacity() - 1:
		text += "\nLittle space left. Which sticker would you take down?"
	return text


static func today_cost(d: Dictionary) -> int:
	var s: Dictionary = d.service
	return d.revenue - d.margin + s.exchange_basis - s.replaced_basis - s.returned_cost


static func today_gross(d: Dictionary) -> int:
	return d.revenue - d.service.refunds - today_cost(d)


static func gross(w: Dictionary) -> int:
	return w.sales - w.refunds - w.cost + w.returned_cost


static func _category(rows: Dictionary, name: String) -> Dictionary:
	if not rows.has(name):
		rows[name] = CATEGORY.duplicate()
	return rows[name]


# Exchange transfers the existing tender. Only the replacement cost and
# recoverable cost of the damaged copy affect gross profit in that case.
static func reverse(store, line: Dictionary, substitute_basis := 0):
	var title: Dictionary = store.catalog[line.product]
	var row := _category(store.data.service.adjustments,title.type)
	row.cost += substitute_basis
	if not substitute_basis:
		row.refunds += line.price
	if title.trade:
		row.recovered += line.cost


static func valid_categories(store, rows: Dictionary, sales: int, cost: int, refunds: int, recovered: int) -> bool:
	for key in rows:
		if not key in GROUPS or not store._fields(rows[key],CATEGORY):
			return false
		var row: Dictionary = rows[key]
		sales -= row.sales
		cost -= row.cost
		refunds -= row.refunds
		recovered -= row.recovered
	return not (sales or cost or refunds or recovered)


static func valid(store, w: Dictionary) -> bool:
	if not w.detail:
		return true # Existing summaries without enough history for unit metrics.
	var p: Dictionary = w.detail
	if not store._fields(p,PERIOD) or p.units > store.MAX_COPIES or p.old + p.unknown > p.units:
		return false
	if p.old_cost > p.stock or p.personal > p.stock or p.dated > p.sold or p.loss > w.cost:
		return false
	if p.due <= w.last or p.due > w.last + 7 or p.due % 7 or not p.rent:
		return false
	return valid_categories(store,p.categories,w.sales,w.cost,w.refunds,w.returned_cost)


static func close(store, w: Dictionary):
	var d: Dictionary = store.data
	if not w.detail:
		if w.first != d.day:
			return # Don't backfill an earlier partial week with today's stock.
		w.detail = PERIOD.duplicate(true)
	var p: Dictionary = w.detail
	for key in ["stock","units","old","old_cost","unknown","personal"]:
		p[key] = 0
	for item in d.items.values():
		if item.location == "quarantine" and not store.catalog[item.product].trade:
			continue # Written off on return.
		p.units += 1
		p.stock += item.cost
		if item.location == "collection":
			p.personal += item.cost
		if not item.acquired:
			p.unknown += 1
		elif d.day - item.acquired >= 7:
			p.old += 1
			p.old_cost += item.cost
	for receipt in d.receipts:
		for line in receipt.lines:
			p.sold += 1
			if line.acquired:
				p.dated += 1
				p.days += d.day - line.acquired
			p.loss += maxi(0,line.cost - line.price)
			var group := _category(p.categories,store.catalog[line.product].type)
			group.sales += line.price
			group.cost += line.cost
	for key in d.service.get("adjustments",{}):
		var group := _category(p.categories,key)
		for field in CATEGORY:
			group[field] += d.service.adjustments[key][field]
	if d.legacy_sales:
		# v1 supplied totals only. Never invent a date or category.
		var earlier := _category(p.categories,"Earlier")
		earlier.sales += d.revenue
		earlier.cost += d.revenue - d.margin
		for receipt in d.receipts:
			earlier.sales -= receipt.total
			earlier.cost -= receipt.cost
	p.due = d.day + 7 - d.day % 7
	p.rent = store.rent_due({"day":p.due,"lease_day":d.lease_day})
	p.pickup = d.hold.get("name","")
	p.pickup_day = d.hold.get("day",0)


# Inventory bridge includes all owned stock at cost, including prepaid
# transit and personal copies. Repairs and credit purchases add basis.
static func opening_stock(w: Dictionary) -> int:
	return w.detail.stock + w.cost - w.returned_cost - w.purchases - w.issued


static func summary(_store, w: Dictionary) -> String:
	var result := "Net revenue %s • Gross profit %s" % [money(w.sales-w.refunds),money(gross(w))]
	if not w.detail:
		return result + "\nEarlier books have no per-copy figures."
	var p: Dictionary = w.detail
	var average: float = (opening_stock(w) + p.stock) * 0.5
	var turns := "%.2f×" % ((w.cost - w.returned_cost) / average) if average > 0 else "—"
	var days := "%.1f days" % (float(p.days) / p.dated) if p.dated else "—"
	result += "\nStock %s at cost • %d %s" % [money(p.stock),p.units,"unit" if p.units == 1 else "units"]
	if p.personal:
		result += " • includes %s personal" % money(p.personal)
	result += "\nPeriod turnover %s • net cost sold ÷ average opening and closing stock" % turns
	result += "\nSell-through %s • %d sold ÷ sold plus stock left" % [percent(p.sold,p.sold+p.units),p.sold]
	result += "\nTime to sell %s (%d dated sales) • Below-cost losses at checkout %s" % [days,p.dated,money(p.loss)]
	result += "\nHeld 7+ days • %d copies tying up %s" % [p.old,money(p.old_cost)]
	if p.unknown:
		result += " • %d undated" % p.unknown
	for key in p.categories:
		var row: Dictionary = p.categories[key]
		result += "\n%s • %s net sales • %s gross" % [key,money(row.sales-row.refunds),money(row.sales-row.refunds-row.cost+row.recovered)]
	result += "\nRent %s on day %d" % [money(p.rent),p.due]
	if p.pickup:
		result += " • %s pickup day %d" % [p.pickup,p.pickup_day]
	if w.closing < p.rent:
		result += "\nShort %s at close. Check cash tied up in stock before ordering." % money(p.rent-w.closing)
	elif p.old:
		result += "\nCheck old stickers against the latest local sales."
	return result
