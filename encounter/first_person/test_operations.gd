extends "res://first_person/test_league.gd"

func run_month(retail: bool, nights: bool):
	prepare(99, 2, 250000)
	var opening = shop.data.cash
	var setup = shop.data.spent
	var totals := {"sales":0, "cost":0, "tickets":0, "fees":0, "rent":0, "guests":0}
	var expected = opening
	for n in 28:
		var d = shop.data
		if nights:
			check(shop.assign_demo() and shop.schedule_event("cup"), "Book with two sets")
			totals.fees += 6000
		var gear = d.demo.duplicate()
		if retail:
			# Stock one copy of each release from the public launch calendar.
			for game in shop.catalog:
				var title = shop.catalog[game]
				if title.type != "Game" or title.release != d.day:
					continue
				var cost = shop.wholesale(game)
				var cash = d.cash
				check(shop.order(game, 1) and shop.receive(), "Receive on launch day")
				var unit = str(d.next_id - 1)
				check(d.cash == cash - cost and d.items[unit].cost == cost, "Launch invoice")
				check(shop.pick(unit) and shop.price(title.reference) and shop.stock(), "Label release")
		check(shop.open(), "Open")
		if retail:
			var visitors = Visitors.new(shop)
			for tick in 130:
				visitors.step(1)
				if d.queue and d.customers[d.queue.front()].settled:
					var buyer = d.queue.front()
					for line in d.customers[buyer].basket:
						check(shop.scan(buyer), "Scan")
					check(shop.sale(buyer), "Charge")
				if d.customers.values().all(func(c): return c.state == "gone"): break
		check(shop.close(), "Stop arrivals")
		Visitors.new(shop).step(8)
		if nights:
			resume()
			d = shop.data
			check(shop.finish_event() and not shop.finish_event(), "Pay exactly once")
			check(d.attendance == d.booked and d.event_income == d.attendance * 700, "Field and ticket count")
		check(shop.finalize(), "Report")
		for key in gear:
			check(d.items[key].location == "backroom", "Recovered same gear")
		check(d.rent == (15000 if d.day == 7 else 18500 if d.day % 7 == 0 else 0), "First full expanded week")
		totals.rent += d.rent
		totals.cost += d.spent - setup - (6000 if nights else 0)
		totals.tickets += d.event_income
		totals.guests += d.attendance
		totals.sales += d.revenue
		expected += setup + d.revenue + d.event_income - d.spent - d.rent
		setup = 0
		if not (d.cash == expected and shop.advance()):
			check(false, "Ledger reconciles on day " + str(d.day))
			break
	print("retail=",retail," nights=",nights," cents ",totals," change=",expected-opening)
	return totals


func ordinary_delivery():
	path = "user://delivery-%d.json" % Time.get_ticks_usec()
	shop = Store.new()
	var d = shop.data
	d.day = 68
	d.seed = 21005
	d.cash = 2100
	d.opening_cash = d.cash
	var before = d.duplicate(true)
	check(not shop.supply_status("rally") and shop.wholesale("rally") == 1000, "Read the supplier sheet")
	check(not shop.order("rally", 3) and d == before, "Reject unaffordable stock without spending")
	check(shop.order("rally", 1) and shop.receive() and not shop.pick("7"), "No same-day shortcut")
	check(d.items["7"].location == "transit" and d.items["7"].available_day == 69
		and d.cash == 1100 and d.spent == 1000, "Pay once for tomorrow's stock")
	resume()
	check(shop.open() and shop.close() and shop.finalize() and shop.advance(), "Delivery morning")
	var reason = shop.supply_status("rally")
	check("70" in reason and shop.wholesale("rally") == 1000, "Sold out until tomorrow despite a quote")
	check(shop.receive() and shop.pick("7") and shop.price(2150) and shop.stock(), "Paid copy still arrives")
	resume()
	d = shop.data
	before = d.duplicate(true)
	check(shop.supply_status("rally") == reason and not shop.order("rally", 1)
		and shop.error == reason and d == before, "Reload and pricing cannot bypass a shortage")
	check(d.items["7"].price == 2150 and d.items["7"].cost == 1000 and d.cash == 1100,
		"Preserve custom sticker and invoice")
	check(shop.open() and shop.close() and shop.finalize() and shop.advance(), "Restock day")
	check(not shop.supply_status("rally") and shop.wholesale("rally") == 1100
		and shop.order("rally", 1) and d.cash == 0 and d.items["8"].location == "transit",
		"Spend exact available cash at the new quote once supply returns")
	check(d.items["8"].cost == 1100 and d.items["7"].cost == 1000, "Keep both invoice prices")
	resume()


func _initialize():
	ordinary_delivery()
	var idle = run_month(false,true)
	var both = run_month(true,true)
	var solo = run_month(true,false)
	check(idle.tickets < idle.fees and both.tickets > both.fees and solo.sales > 0, "Different turnout, retail remains optional")
	for hired in [true,false]:
		prepare(30,1)
		var cash = shop.data.cash
		if hired:
			check(shop.hire_clerk() and not shop.hire_clerk(), "One wage")
			resume()
			check(shop.data.cash == cash - 1200 and not shop.hire_clerk(), "No wage replay")
		check(shop.pick("1") and shop.price(1900) and shop.pick("") and shop.open(), "Keep sticker")
		Visitors.new(shop).step(7)
		resume()
		check(shop.data.restocked == (2 if hired else 0), "Real shelf work")
		check(shop.data.items["1"].price == 1900 and not shop.data.queue.is_empty() == hired, "Alex only queues with stock")
	print("Operations ", checks," failures ",failures)
	quit(int(failures>0))
