extends "res://first_person/test_commerce.gd"
## Simulated trading assumptions are deliberately independent of shop demand.
const F = preload("res://first_person/finance.gd")


func _initialize():
	store = Store.new()
	math_examples()
	lockup()
	loss_and_refund()
	retention()
	print("Finance ",checks," failures ",failures)
	quit(int(failures>0))


func math_examples():
	var copy := {"cost":1200 + 200, "price":2000}
	var output := F.inspect(copy)
	for term in ["$20.00","$14.00","$6.00","30.0%","42.9%","25 such sales"]:
		check(output.contains(term), "Actual sticker example " + term)
	check(F.choice(copy).contains("$7.60") and F.choice(copy).contains("−$0.40"),"Optional estimate distinguishes alternative")
	check(F.break_even(15001,600)==26 and F.break_even(0,600)==0, "Whole-unit break-even")
	check(F.break_even(15000,0)==-1 and F.break_even(15000,-100)==-1, "Loss cannot pay rent")
	check(F.percent(0,0)=="—" and F.percent(-500,2000)=="-25.0%", "Undefined and negative rates")
	check(F.compare(1400,2000,3000,1600,40,0)=={"today":600,"waiting":760,"edge":160},"Expected gross profit in cents")
	check(F.compare(1400,2000,3000,1600,40,200).edge==-40,"A $2 missed refill reverses preference")
	check(not F.compare(1400,2000,3000,1600,101,200),"Invalid percentage")
	# Case, immediate sticker, high outcome, fallback, assumed chance,
	# foregone profit, expected advantage of waiting (all amounts in cents).
	var examples := [
		["Unhurried collector",2000,3000,1600,40,0,160],
		["Cash needed to refill",2000,3000,1600,40,200,-40],
		["Last shelf space",2000,3100,1400,50,400,-150],
		["Scarce copy",2000,4000,1200,25,0,-100],
		["Spare pad promised",1800,2400,1500,50,500,-350]
	]
	for example in examples:
		var rng := RandomNumberGenerator.new()
		rng.seed = 174288
		var result := F.compare(1400,example[1],example[2],example[3],example[4],example[5])
		check(result.edge==example[6],"Independent expected edge "+example[0])
		var wins := 0
		var difference := 0
		for trial in 10000:
			var price: int = example[2] if rng.randi_range(0,99)<example[4] else example[3]
			var edge: int = price-example[1]-example[5]
			difference += edge
			wins += int(edge>0)
		print(example[0]," / 10000 waiting wins ",wins," mean edge cents ",difference/10000.0)
		check(wins>0 and wins<10000 and sign(difference)==sign(result.edge), "Both outcomes possible despite mean")


func lockup():
	friday()
	check(store.open() and store.close() and store.finalize(), "Close after buying a GX and pad")
	resume()
	var w = store.data.books.back()
	check(w.sales==2000 and w.cost==800 and F.gross(w)==1200, "Alex made gross profit")
	check(w.closing==1900 and w.purchases==7600, "Till tied up despite profit")
	check(w.detail.stock==11800 and F.opening_stock(w)==5000, "Actual cost bridge")
	check(w.detail.sold==1 and w.detail.units==7 and w.detail.dated==1 and w.detail.days==0,"Sold day and prepaid units")
	var output := F.summary(store,w)
	for term in ["12.5%","0.10×","Short $131.00","$12.00 gross"]:
		check(output.contains(term), "Weekly book "+term)
	var damaged = store.data.duplicate(true)
	damaged.books.back().detail.categories.Game.cost = 0
	check(not store._parse(JSON.stringify(damaged)),"Reject inconsistent category profit")
	var old = store.data.duplicate(true)
	old.books.back().erase("detail")
	old.service.erase("adjustments")
	var migrated = store._parse(JSON.stringify(old))
	check(migrated and migrated.books.back().detail.is_empty() and migrated.books.back().closing==1900,"No invented older metrics")
	print("Hardware lock-up ",output)


func loss_and_refund():
	store = Store.new()
	path = "user://loss-%d.json" % Time.get_ticks_usec()
	store.data.seed = 7
	check(store.receive() and store.pin("Blair"), "Record tomorrow's pickup")
	display("1",500,0)
	var options := F.choice(store.data.items["1"],store)
	check(options.contains("short of rent") and options.contains("Blair"),"Show rent and pickup alongside alternatives")
	check(store.open(),"Open below cost")
	Visitors.new(store).step(11)
	check(store.scan("day1-00") and store.sale("day1-00"), "Below cost sale")
	check(store.inspect_trade() and store.offer(800) and store.purchase_used(true), "Used stock on credit")
	check(store.close(), "Close Wednesday")
	Visitors.new(store).step(8)
	check(store.finalize(), "First close")
	resume()
	var w = store.data.books.back()
	check(w.issued==960 and w.outstanding==960 and w.closing==8000,"Credit purchase adds no cash")
	check(w.detail.loss==300 and F.gross(w)==-300 and w.detail.stock==5160 and w.detail.pickup=="Blair","Record gross loss and backed pickup")
	print("Credit plus clearance ",F.summary(store,w))
	check(store.advance() and Store.Service.refund(store,"1","day1-00"), "Reverse clearance")
	check(F.today_cost(store.data)==-800 and F.today_gross(store.data)==300,"Recover cost exactly once")
	resume()
	var old = store.data.duplicate(true)
	old.service.erase("adjustments")
	var migrated = store._parse(JSON.stringify(old))
	check(migrated and migrated.service.adjustments.Earlier.refunds==500,"Pre-upgrade refund retains financial amount")
	check(store.open() and store.close() and store.finalize(),"Second close")
	resume()
	w = store.data.books.back()
	check(w.closing==7500 and F.gross(w)==0 and w.detail.stock==5960 and F.opening_stock(w)==5000, "Returned cost and credit reconcile")
	check(w.detail.categories.Game.refunds==500 and w.detail.categories.Game.recovered==800, "Category reversals")


func retention():
	# Large synthetic cash reserve isolates report growth from bankruptcy.
	store = Store.new()
	store.data.seed = 7
	store.data.cash = 900000
	store.data.opening_cash = store.data.cash
	check(store.receive(),"Receive opening copies")
	var first := 0
	var started := Time.get_ticks_usec()
	for day in range(1,366):
		if not store.open() or not store.close() or not store.finalize():
			check(false,"Long-run close")
			return
		if day == 28:
			first = JSON.stringify(store.data.books).length()
		if day < 365:
			check(store.advance(),"No need to inspect reports")
	var elapsed := Time.get_ticks_usec()-started
	var size := JSON.stringify(store.data.books).length()
	print("365 quiet shifts in ",elapsed," us / books chars day 28 ",first," day 365 ",size)
	check(store.data.books.size()==4 and size < first+512,"Four bounded weeks")
	var w = store.data.books.back()
	check(w.detail.old==6 and w.detail.old_cost==5000 and w.detail.due==371, "Aging and upcoming rent")
	check(F.summary(store,w).contains("0.00×") and F.summary(store,w).contains("Time to sell —"),"No qualifying sales")
	path = "user://year-%d.json" % Time.get_ticks_usec()
	resume()
