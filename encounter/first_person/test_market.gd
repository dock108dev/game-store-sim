extends SceneTree
## Run with --headless --path encounter --script res://first_person/test_market.gd
const Market = preload("res://first_person/market.gd")
var failed := false


func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)


func tomorrow(d: Dictionary) -> void:
	Market.advance(d)
	d.day += 1


func _initialize() -> void:
	var d := {"market":{}, "day":1, "seed":7}
	var start := Market.public_quote(d, "curb")
	check(start.wholesale == 800 and d.market.is_empty(), "Quotes do not mutate old saves")
	Market.sold(d, "curb")
	tomorrow(d)
	var ad := Market.public_quote(d, "curb")
	check(ad.rival == 1400 and ad.specialist == 1600, "Day two promotion")
	Market.sold(d, "curb")
	Market.refund(d, "curb", 1)
	check(d.market.curb.fulfilled == {"2":1}, "Return cancels only its original sale")
	tomorrow(d)
	var sold_out := Market.public_quote(d, "curb")
	check(sold_out.mainstream == 0 and sold_out.rival == 1600, "Another shop still has used stock")
	check(Market.takes_rival(d, "curb", 1600), "Used specialist takes the sale")
	check(not Market.takes_rival(d, "curb", 1600) and Market.public_quote(d, "curb").rival == 0, "No phantom stock")
	for i in 7:
		tomorrow(d)
	check(d.market.curb.fulfilled.is_empty(), "Fulfillment expires after the return window")
	print("Market ", "FAIL" if failed else "PASS")
	quit(int(failed))
