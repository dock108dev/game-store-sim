extends RefCounted
## The five shared games retain their illustrated-game IDs and prices.
const Week = preload("res://week_content.gd")
# Decode old shop keys here. The district also reads the original catalogue
# identity from a seed. Changing that input redraws unrelated walk-in demand.
const PREVIOUS_IDS := {"toast":"comet", "link":"stand"}


static func seed_id(product: String) -> String:
	var previous = PREVIOUS_IDS.find_key(product)
	return product if previous == null else previous


# ID, title, form, system, January launch, wholesale and suggested cents
const RANGE = [
	["fury", "Fury Strike", "Game", "GX", 2, 1400, 2900],
	["gx", "GX Console", "Console", "GX", 3, 6800, 11000],
	["street", "Street Five", "Game", "GX", 7, 1800, 3200],
	["glass", "Glasswing", "Game", "GX", 8, 2400, 4400],
	["skate", "Kickflip FM", "Game", "GX", 9, 1600, 3000],
	["bug", "Bug Parade", "Game", "GX", 10, 900, 2100],
	["nova", "Nova Delta", "Game", "GX", 12, 2600, 4600],
	["reef", "Danger Reef", "Game", "GX", 14, 2000, 3800],
	["pad", "GX Twin Pad", "Accessory", "GX", 2, 800, 1800],
	["card", "GX Save 8", "Accessory", "GX", 2, 400, 1000],
	["av", "GX AV Lead", "Accessory", "GX", 3, 200, 700],
	["power", "GX Power Brick", "Accessory", "GX", 4, 600, 1500],
	["tap", "GX Four Tap", "Accessory", "GX", 7, 700, 1600],
	["stick", "GX Arcade Stick", "Accessory", "GX", 11, 2100, 3900],
	["wheel", "GX Road Wheel", "Accessory", "GX", 18, 2700, 4900],
	["zip", "Zip Pocket", "Console", "Zip", 10, 4300, 7500],
	["kite", "Kite Mail", "Game", "Zip", 10, 1100, 2300],
	["worm", "Wormhole Express", "Game", "Zip", 11, 1400, 2700],
	["pearl", "Pearl Coast", "Game", "Zip", 13, 1800, 3200],
	["camp", "Night Camp", "Game", "Zip", 16, 1200, 2400],
	["turbo", "Turbo Finch", "Game", "Zip", 20, 1300, 2500],
	["comet", "Comet Kitchen", "Game", "Zip", 24, 1000, 2000],
	["case", "Zip Carry Case", "Accessory", "Zip", 10, 300, 900],
	["stand", "Zip Stand", "Accessory", "Zip", 11, 300, 900],
	["light", "Zip Clip Light", "Accessory", "Zip", 13, 400, 1200],
	["cells", "AA Pair", "Accessory", "Zip", 10, 100, 300],
	["arc", "Arc Disc", "Console", "Arc", 15, 5700, 9500],
	["ring", "Ring Kings", "Game", "Arc", 15, 1700, 3100],
	["grid", "Gridline GP", "Game", "Arc", 15, 1500, 2900],
	["pet", "Cloud Kennel", "Game", "Arc", 17, 900, 1900],
	["ash", "Ash & Iron", "Game", "Arc", 19, 2100, 3900],
	["lake", "Lake City Hoops", "Game", "Arc", 22, 1800, 3300],
	["vector", "Vector Station", "Game", "Arc", 27, 2400, 4300],
	["apad", "Arc Pad", "Accessory", "Arc", 15, 700, 1600],
	["acard", "Arc Save 4", "Accessory", "Arc", 15, 300, 900],
	["remote", "Arc Movie Remote", "Accessory", "Arc", 21, 500, 1400],
	["aav", "Arc AV Cable", "Accessory", "Arc", 16, 200, 700],
	["guide", "Tidebound Field Guide", "Print", "GX", 4, 400, 1100],
	["guide2", "Signal Harbor Hint Book", "Print", "GX", 5, 300, 800],
	["guide3", "Danger Reef Dive Log", "Print", "GX", 14, 400, 1000],
	["zine", "Joystick Monthly", "Print", "All", 8, 200, 500],
	["cloth", "Disc Care Kit", "Care", "GX + Arc", 6, 200, 600],
	["wallet", "12 Disc Wallet", "Care", "GX + Arc", 9, 300, 900],
]


static func products() -> Dictionary:
	var result = Week.CATALOG.duplicate(true)
	for row in RANGE:
		result[row[0]] = {"name":row[1], "type":row[2], "platform":row[3],
			"release":row[4], "cost":row[5], "reference":row[6]}
	for id in result:
		var p: Dictionary = result[id]
		p.type = p.get("type", "Game")
		p.platform = p.get("platform", "GX")
		p.model = {"gx":"GX-1","pad":"GX-P","zip":"ZP-1","arc":"AD-1","apad":"AD-P",
			"av":"GX-V","aav":"AD-V","card":"GX-M8","acard":"AD-M4","stand":"ZP-S"}.get(id, "")
		p.active = true # All January lines have a customer path. Store enforces dates.
		p.width = 2 if id in ["gx","arc"] else 1
		p.contents = ["pad","power","av"] if id == "gx" else ["apad","power supply","aav"] if id == "arc" else ["cells"] if id == "zip" else []
		p.trade = p.type in ["Game","Console","Accessory"] and id != "cells"
		p.art = p.get("art", "zip-case" if id == "case" else id)
		p.accessories = []
		for key in result:
			var part: Dictionary = result[key]
			if part.get("type") == "Accessory" and part.platform == p.platform:
				p.accessories.append(key)
	return result
