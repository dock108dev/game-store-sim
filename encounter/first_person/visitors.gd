extends RefCounted
## Route progress lives on the buyer/seller in Store.data so a resume can
## continue a walk without repeating a reservation, miss or trade.
const LINE_LIMIT = 3
const LINE_STEP = 0.45
# Seconds per leg on each of Crowd's four rack routes.
const ENTRY = [2.65, 3.65, 5.2, 4.55]
const TO_COUNTER = [1.05, 1.9, 2.05, 2.75]
const FROM_RACK = [2.8, 4.0, 4.6, 5.3]
var state


func _init(store):
	state = store


func step(delta: float) -> void:
	if state.data.phase not in ["open", "closing"]:
		return
	while delta > 0.0:
		var dt := minf(delta, 0.05)
		delta -= dt
		state.data.clock += dt
		for id in state.data.customers:
			_buyer(id, state.data.customers[id], dt)
		_seller(state.data.seller, dt)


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
				c.fixture = _rack_for(c.product)
		"arriving":
			c.t = minf(1.0, c.t + dt / ENTRY[c.fixture])
			if c.t == 1.0:
				c.t = 0.0
				c.state = "browsing"
		"browsing":
			c.t = minf(1.0, c.t + dt / 1.35)
			if c.t == 1.0:
				_choose(id, c)
		"queued":
			if c.t < 1.0:
				c.t = minf(1.0, c.t + dt / TO_COUNTER[c.fixture])
			elif not c.settled:
				var target: int = state.data.queue.find(id)
				c.line = move_toward(c.line, target, dt / LINE_STEP)
				c.settled = c.line == target
		"leaving":
			var duration: float = 2.5 if c.decision == "sold" else FROM_RACK[c.fixture]
			c.t = minf(1.0, c.t + dt / duration)
			if c.t == 1.0:
				c.state = "gone"


func _available(c: Dictionary, product: String) -> bool:
	return c.location == "shelf" and c.product == product


func _rack_for(product: String) -> int:
	# Choose a rack by condition-adjusted value. With no matches the visitor
	# still checks New Arrivals before leaving.
	var rack := 0
	var best := INF
	for item in state.data.items.values():
		if _available(item, product):
			var relative: float = item.price / float(state.resale(product, item.condition))
			if relative < best:
				rack = floori(item.slot / 8.0)
				best = relative
	return rack


func _choose(id: String, c: Dictionary) -> void:
	c.t = 0.0
	c.decision = "unavailable"
	for key in state.data.items:
		var item: Dictionary = state.data.items[key]
		if not _available(item, c.product) or floori(item.slot / 8.0) != c.fixture:
			continue
		c.decision = "decline"
		if item.price * 100 > c.budget_percent * state.resale(c.product, item.condition):
			continue
		if c.item == "" or item.price < c.offer:
			c.item = key
			c.offer = item.price
	if c.item == "":
		state.data.missed += 1
		c.state = "leaving"
		return
	state.data.items[c.item].location = "customer"
	c.decision = "buy"
	c.state = "queued"
	state.data.queue.append(id)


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
		result.append({
			"id": id, "appearance": c.appearance, "product": c.product,
			"fixture": c.fixture, "slot": state.data.queue.find(id), "line": c.line,
			"carrying": c.decision in ["buy", "sold"], "route": route, "t": c.t,
		})
	var row: Dictionary = state.data.seller
	if not row.is_empty() and row.t > 0.0:
		result.append({
			"id": "seller-%d" % state.data.day, "appearance": 6, "product": row.product,
			"fixture": 0, "slot": -1, "line": -1.0, "carrying": row.status != "completed",
			"route": "seller", "t": row.t,
		})
	return result
