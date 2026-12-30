extends "res://first_person/test_service.gd"
## Compare the same public bids at an advertised used rack. These are
## development fixtures selected for actual Curb shoppers on day 31.

func _initialize():
	for route in ["sealed","open","pass","lost","reseller","lost_then_deal"]:
		run_trade(route)
	print("Seller memory ",checks," failures ",failures)
	quit(int(failures>0))


func first_visit(world: int):
	fresh()
	shop.data.seed = world
	shop.data.day = 28
	shop.data.rep = 10
	shop.data.cash = 45000
	shop.data.opening_cash = 45000
	check(shop.upgrade("rack") and shop.receive() and shop.open(),"Set up used shop")
	step(11)
	check(shop.inspect_trade() and shop.offer(shop.data.seller.asking) and shop.purchase_used(),"Acquire a display copy")
	next_day()
	display("7",4900,8)
	check(shop.open() and shop.data.extra_seller,"Advertised rack")
	step(11)
	check(shop.inspect_trade() and shop.data.seller.name=="Sam","Sam is catching a bus")
	# The first listed bid is 60% of the ask, available without knowing any floor.
	check(shop.offer(shop.bid_choices()[0]) and shop.purchase_used(),"Sam accepts a quick cash bid")
	step(7)
	check(shop.data.seller.name=="Morgan" and shop.inspect_trade(),"Morgan has another offer")


func follow_up(replace_from_supplier := false):
	next_day()
	if replace_from_supplier:
		check(shop.order("curb",1),"Put the saved cash toward alternate supply")
	check(shop.open() and shop.data.extra_seller,"Keep the rack advertised")
	step(11)
	check(shop.refuse(),"Pass on Sam")
	step(90) # Let the other shoppers leave before checking the parked quote.
	check(shop.data.seller.name=="Morgan" and not shop.open_trade_wrap() and shop.inspect_trade(),"Wait for inspection")


func run_trade(route: String):
	first_visit(41079 if route=="reseller" else 41016)
	var before = shop.data.cash
	var bid: int = shop.bid_choices().back() if route.begins_with("lost") else shop.data.seller.asking
	check(shop.offer(bid),"Bid on ordinary copy")
	if route.begins_with("lost"):
		check(shop.data.seller.status=="refused" and not shop.offer(1200) and not shop.purchase_used(),"Lowball loses Morgan")
		check(shop.data.cash==before and shop.data.history[Store.MORGAN_TRADE]=="lost","No debit")
	else:
		check(not shop.data.history.has(Store.MORGAN_TRADE),"Agreement alone earns nothing")
		resume()
		check(shop.purchase_used() and not shop.purchase_used(),"Pay once")
		check(shop.data.cash==before-bid and shop.data.history[Store.MORGAN_TRADE]=="trusted","Earn first look")
	resume()
	follow_up(route=="lost")
	resume()
	var row = shop.data.seller
	if route.begins_with("lost"):
		check(not row.variant.seal and not shop.open_trade_wrap(),"The spare went elsewhere")
		if route=="lost_then_deal":
			check(shop.offer(row.asking) and shop.purchase_used(),"Can trade another ordinary copy")
			follow_up()
			check(not shop.data.seller.variant.seal,"Cannot farm the spare")
			return
		check(shop.refuse(),"Pass on the ordinary copy")
	else:
		check(row.variant.seal and row.resale==2000 and row.asking==1800,"Inspect intact first print")
		var corrupted = shop.data.duplicate(true)
		corrupted.seller.variant.seal=false
		check(not shop._parse(JSON.stringify(corrupted)),"Reject changed wrap on a saved quote")
		if route in ["open","pass"]:
			check(shop.open_trade_wrap() and not shop.open_trade_wrap(),"Confirm a single irreversible test")
			check(row.resale==1600 and row.asking==1400 and not row.variant.seal,"Lower ask after breaking the seal")
			resume()
		if route=="pass":
			check(shop.refuse() and not shop.purchase_used(),"Walk away after test")
		else:
			check(shop.offer(shop.bid_choices()[0]) and shop.data.seller.status=="counter" and not shop.open_trade_wrap(),"Counter freezes variant")
			resume()
			var counter := 1120 if route=="open" else 1400
			check(shop.bid_choices()==[counter] and shop.offer(counter) and not shop.open_trade_wrap(),"Explicit counter")
			resume()
			var cash: int = shop.data.cash
			var credit := route=="open"
			check(shop.purchase_used(credit) and not shop.purchase_used(),"Settle once")
			check(shop.data.cash==cash-(0 if credit else 1400),"Cash settled exactly")
			check(shop.data.items["10"].cost==(1344 if credit else 1400),"Credit basis or paid cash")
			check(shop.data.items["10"].variant.seal==(not credit),"Preserve wrap")
			var stale = shop.data.duplicate(true)
			stale.seller.status = "accepted"
			check(not shop._parse(JSON.stringify(stale)), "A paid unit cannot return to the payment screen")
	resume()
	next_day()
	if route=="lost":
		check(shop.receive(),"Alternate delivery arrives")
		display("9",2200,0)
	elif route=="pass":
		display("1",1800,0)
	else:
		display("10",1100 if route=="reseller" else 2200,0)
	if route=="reseller":
		check(shop.pick("7") and shop.pick(""),"Clear used rack to skip the regulars")
	check(shop.open(),"Open on day 31")
	step(130)
	if route=="open":
		check(shop.data.queue.is_empty() and shop.data.customers.values().any(func(c):
			return c.name=="Vida" and c.reason=="incompatible"),"An opened copy loses Vida")
		check(shop.data.items["10"].cost==1344 and shop.data.service.balances.Morgan==1344,"Credit still owed")
	elif route=="pass":
		check(shop.data.items.has("1"),"Unknown print does not pass for a factory sealed original")
		check(not shop.order("orbit",1),"Cannot order during service")
		next_day()
		check(shop.order("orbit",1),"Release cash for alternative supply")
	else:
		if shop.data.queue.is_empty():
			check(false,"Expected a buyer for exact unit")
			return
		var unit := "9" if route=="lost" else "10"
		var basis: int = shop.data.items[unit].cost
		var buyer=shop.data.queue.front()
		var c=shop.data.customers[buyer]
		check(c.name==("Gus" if route=="reseller" else "Vida") and c.basket==[unit],"Right shopper and copy")
		check(shop.scan(buyer),"Scan")
		resume()
		check(shop.sale(buyer) and not shop.sale(buyer),"No duplicate sale")
		check(shop.data.margin==(-300 if route=="reseller" else 2200-basis),"Bargain for Gus or collector sale")
		next_day()
		check(shop.open(),"Continue serving")
	resume()
	print(route," day ",shop.data.day," cash ",shop.data.cash)
