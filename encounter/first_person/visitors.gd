extends RefCounted
## Route progress lives on the buyer/seller in Store.data so a resume can
## continue a walk without repeating a reservation, miss or trade.
const LINE_LIMIT = 3
const LINE_STEP = 0.45
# Seconds per leg on each of Crowd's four rack routes.
const DEMO_BROWSE := [4.5, 3.6, 6.8, 5.8, 6.2, 6.1, 5.1]
const ENTRY = [2.65, 3.65, 5.2, 4.55, 4.8, 4.2, 3.7]
const TO_COUNTER = [1.05, 1.9, 2.05, 2.75, 1.4, 1.1, 1.25]
const FROM_RACK = [2.8, 4.0, 4.6, 5.3, 4.7, 4.4, 3.8]
var state


func _init(store):
	state = store


func step(delta: float) -> void:
	if state.data.phase not in ["open", "closing"]:
		return
	while delta > 0.0:
		var dt := minf(delta, 0.05)
		delta -= dt
		var prior_tick := floori(state.data.clock / 3.0)
		state.data.clock += dt
		if state.data.clerk and floori(state.data.clock / 3.0) != prior_tick:
			state.clerk_stock()
		for id in state.data.customers:
			_buyer(id, state.data.customers[id], dt)
		_seller(state.data.seller, dt)
		state.next_seller()


func _buyer(id: String, c: Dictionary, dt: float) -> void:
	match c.state:
		"waiting":
			if state.data.clock < c.arrival:
				return
			var active := 0
			for other in state.data.customers.values():
				if other.state in ["arriving", "browsing"] or (other.state == "leaving" and other.decision != "sold"):
					return
				if other.state not in ["waiting", "gone", "cancelled"]:
					active += 1
			if active < LINE_LIMIT:
				c.state = "arriving"
				c.fixture = _rack_for(c)
		"arriving":
			c.t = minf(1.0, c.t + dt / (4.0 if c.demo else ENTRY[c.fixture]))
			if c.t == 1.0:
				c.t = 0.0
				c.state = "browsing"
		"browsing":
			c.t = minf(1.0, c.t + dt / (DEMO_BROWSE[c.fixture] if c.demo else 1.35))
			if c.t == 1.0:
				_choose(id, c)
		"queued":
			if c.demo:
				state.data.demo_wait += dt
			if c.t < 1.0:
				c.t = minf(1.0, c.t + dt / TO_COUNTER[c.fixture])
			elif not c.settled:
				var target: int = state.data.queue.find(id)
				c.line = move_toward(c.line, target, dt / LINE_STEP)
				c.settled = c.line == target
		"leaving":
			var duration: float = 2.5 if c.decision in ["sold","declined"] else FROM_RACK[c.fixture]
			c.t = minf(1.0, c.t + dt / duration)
			if c.t == 1.0:
				c.state = "gone"


func _rack_for(c: Dictionary) -> int:
	var ids: Array = state.selection(c)
	return floori(state.data.items[ids[0]].slot / 8.0) if ids else 0


func _choose(id: String, c: Dictionary) -> void:
	c.t = 0.0
	state.reserve(id)


func _seller(row: Dictionary, dt: float) -> void:
	match row.status:
		"waiting":
			if state.data.clock >= 7.0:
				row.status = "arriving"
		"arriving":
			row.t = minf(1.0, row.t + dt / 3.0)
			if row.t == 1.0:
				row.status = "ready"
		"completed", "refused":
			row.t = maxf(0.0, row.t - dt / 3.0)


func people() -> Array:
	var result := []
	for id in state.data.customers:
		var c: Dictionary = state.data.customers[id]
		if c.state in ["waiting", "cancelled", "gone"]:
			continue
		var route := ""
		match c.state:
			"arriving": route = "in"
			"browsing": route = "browse"
			"queued": route = "queue" if c.t == 1.0 else "to_counter"
			"leaving": route = "out"
		# Preserve basket order including repeated products. A paid buyer carries
		# the receipt lines on the way out after Store retires the live IDs.
		var lines := []
		for key in c.basket:
			var item: Dictionary = state.data.items[key].duplicate()
			item.id = key
			lines.append(item)
		if c.decision == "sold":
			for receipt in state.data.receipts:
				if receipt.id == id:
					for line in receipt.lines:
						lines.append(_sold_copy(line))
					break
		var unit = lines[0] if lines else {}
		var extra = lines[1] if lines.size()>1 else {}
		# Presentation only. Use Store's current choice, without pre-reserving
		# the unit or guessing whether the shopper will accept the sticker.
		var preview := []
		if (route=="in" and c.t>.8 and not c.demo) or route=="browse" or (route=="out" and c.decision=="decline"):
			for key in state.selection(c):
				if state.data.items[key].slot/8!=c.fixture:
					break
				preview.append(key)
		result.append({
			"id": id, "name": c.name, "appearance": c.appearance, "product": c.product,
			"preview":preview, "fixture": c.fixture, "slot": state.data.queue.find(id), "line": c.line,
			"lines":lines, "scanned":c.scanned, "demo":c.demo, "unit":unit, "extra":extra, "from_till":c.decision in ["sold","declined"],
			"carrying": c.decision in ["buy","sold"], "route": route, "t": c.t,
		})
	var row: Dictionary = state.data.seller
	if not row.is_empty() and row.t > 0.0:
		var offered := {"product":row.product,"kind":"used","condition":row.condition,"price":0,"variant":row.variant}
		var second := {}
		if row.variant and row.name == "Sam" and state.data.day == 2:
			var early: bool = row.variant.printing != 1
			second = {"product":row.product,"kind":"used","condition":"good" if early else "fair",
				"price":0,"variant":state.Provenance.variant(1 if early else 2,early,false)}
			if row.status == "completed":
				offered = second
				second = {}
		result.append({
			"id": "seller-%d" % state.data.day, "name": row.name, "appearance": 6 if row.name == "Sam" else 5, "product": row.product,
			"unit":offered, "extra":second,
			"fixture": 0, "slot": -1, "line": -1.0, "carrying": row.status != "completed" or (row.name == "Sam" and state.data.day == 2 and not row.variant.is_empty()),
			"route": "seller", "t": row.t, "trade_status":row.status,
		})
	return result

func _sold_copy(line: Dictionary) -> Dictionary:
	var copy := line.duplicate()
	copy.kind = "new" if line.condition == "new" else "used"
	return copy
