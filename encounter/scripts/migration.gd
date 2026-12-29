extends SceneTree
## Copied into two disposable model projects by check_migration.py.
const Store = preload("res://first_person/store.gd")
const Visitors = preload("res://first_person/visitors.gd")
const CASES = ["prep", "open", "closing", "report", "upgraded", "console"]
var shop
var folder: String
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label + " " + shop.error)


func path(name: String) -> String:
	return folder.path_join(name + ".json")


func create_v1() -> void:
	shop = Store.new()
	check(shop.receive() and shop.pick("1") and shop.price(1900), "Carried label")
	check(shop.save_to(path("prep")), "Prep")
	check(shop.price(2000) and shop.stock(), "First game")
	for id in ["2", "3"]:
		var cents: int = shop.catalog[shop.data.items[id].product].reference
		check(shop.pick(id) and shop.price(cents) and shop.stock(), "Stock " + id)
	check(shop.open(), "Open")
	var visitors = Visitors.new(shop)
	visitors.step(25)
	check(shop.data.queue.size() == 3 and shop.save_to(path("open")), "Three queued")
	check(shop.sale("day1-00") and shop.offer(800) and shop.purchase_used(), "Payment and trade")
	check(shop.close() and shop.save_to(path("closing")), "Closing with two buyers")
	for buyer in ["day1-01", "day1-02"]:
		visitors.step(1)
		check(shop.sale(buyer), "Serve " + buyer)
	visitors.step(4)
	check(shop.finalize() and shop.save_to(path("report")), "Report")
	check(shop.advance() and shop.upgrade("rack") and shop.save_to(path("upgraded")), "Upgrade")
	check(shop.open() and shop.close() and shop.finalize() and shop.advance(), "Friday")
	check(shop.order("gx", 1) and shop.receive(), "Legacy GX")
	for id in ["4", "5", "6", "8", "7"]:
		var item: Dictionary = shop.data.items[id]
		check(shop.pick(id) and shop.price(shop.resale(item.product, item.condition))
			and shop.stock(), "Legacy slot " + id)
	check(shop.open(), "Open Friday")
	Visitors.new(shop).step(7)
	check(shop.data.items["8"].slot == 3 and shop.data.queue == ["day3-00"]
		and shop.save_to(path("console")), "Queued single-slot GX at edge")


func convert_save(name: String) -> void:
	shop = Store.new()
	var file := path(name)
	var before := FileAccess.get_file_as_string(file)
	if not shop.load_from(file):
		check(false, "Load v1 " + name)
		return
	check(FileAccess.get_file_as_string(file) == before, "Read without replacing")
	if shop.data.version != 2 or not shop.save_to(file):
		check(false, "Write v2 " + name)
		return
	shop = Store.new()
	if not shop.load_from(file):
		check(false, "Reopen " + name)
		return
	var d: Dictionary = shop.data
	match name:
		"prep":
			check(d.carried == "1" and d.items["1"].price == 1900 and shop.stock(), "Place held $19")
		"open":
			check(d.queue == ["day1-00","day1-01","day1-02"] and d.cash == 7500,
				"Retain queue and opening balance")
			check(shop.scan("day1-00") and shop.sale("day1-00") and not shop.sale("day1-00")
				and d.cash == 9500 and d.receipts.size() == 1, "Pay once")
		"closing":
			check(d.cash == 8700 and d.queue == ["day1-01","day1-02"] and d.seller.unit == "7"
				and not shop.purchase_used(), "Keep trade and payment")
			for buyer in ["day1-01", "day1-02"]:
				Visitors.new(shop).step(1)
				check(shop.scan(buyer) and shop.sale(buyer), "Continue closing " + buyer)
			Visitors.new(shop).step(4)
			check(shop.finalize() and d.cash == 12700 and d.margin == 3500, "Settle mixed ledger")
		"report":
			check(d.legacy_sales == 3 and d.legacy_margin == 3500 and d.cash == 12700,
				"Legacy totals without synthetic receipts")
			check(not shop.finalize() and shop.advance() and shop.pick("7"), "Trade available tomorrow")
		"upgraded":
			check(shop.capacity() == 16 and d.cash == 7200 and not shop.upgrade("rack"), "One rack")
		"console":
			check(d.items["8"].slot % 4 < 3 and d.customers["day3-00"].basket == ["8"],
				"Repack GX without dropping reservation")
			check(shop.scan("day3-00") and shop.sale("day3-00") and d.cash == 11400,
				"Honor legacy single-box sale")
	check(shop.save_to(file), "Save after action " + name)


func reject(name: String) -> void:
	shop = Store.new()
	var current: Dictionary = shop.data.duplicate(true)
	var file := path(name)
	check(not shop.load_from(file) and shop.data == current and not shop.save_to(file),
		"Reject " + name)
	if name in ["future", "oversized"]:
		check(not shop.recover(file), "Protect " + name + " even with a valid backup")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		quit(1)
		return
	folder = args[1]
	match args[0]:
		"create":
			create_v1()
		"convert":
			for name in CASES:
				convert_save(name)
			for name in args.slice(2):
				reject(name)
			shop = Store.new()
			check(shop.load_from(path("blocked")) and not shop.save_to(path("blocked")),
				"Abort if v1 backup cannot be written")
			check(shop.load_from(path("conflict")) and not shop.save_to(path("conflict")),
				"Never rotate away a different shop's v1 backup")
		"rollback":
			for name in CASES:
				shop = Store.new()
				check(shop.load_from(path(name) + ".v1") and shop.data.version == 1,
					"Reopen original in original engine " + name)
	if failures == 0:
		print("PASS " + args[0])
	quit(int(failures > 0))
