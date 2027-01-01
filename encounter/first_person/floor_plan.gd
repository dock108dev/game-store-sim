extends RefCounted
## Persistent slot addresses are always bay * 8 + row * 4 + column.
## Reserve address ranges for future displays so no purchase renumbers stock.
const BAYS := [Vector3(0,0,-1.65),Vector3(2.7,0,-1.65),Vector3(-1.55,0,-4.9),Vector3(1.55,0,-4.9),
	Vector3(-3.86,0,-1.87),Vector3(-2.22,0,-2.98),Vector3(-.85,0,-2.98)]
const EXTRAS := {"hooks":4,"cabinet":5,"bin":6}
const OFFERS := {
	"hooks":{"name":"Accessory rail","rep":10,"cost":3000,"description":"Six accessory hooks on the left wall. No weekly fee."},
	"cabinet":{"name":"Console cabinet","rep":20,"cost":8000,"description":"Four double-width console berths at the rear. No weekly fee."},
	"printer":{"name":"Label printer","rep":22,"cost":3800,"description":"Batch-price new games from the floor plan. Used stickers stay put. No weekly fee."},
	"bin":{"name":"Bargain bin","rep":35,"cost":4500,"description":"Eight game pockets by the cabinet. $12 cap. No weekly fee."}
}


static func fixtures(owned: Array) -> Array:
	var result := range(4 if "expand" in owned else 2 if "rack" in owned else 1)
	for key in EXTRAS:
		if key in owned:
			result.append(EXTRAS[key])
	return result


static func transform(index: int, plan: Dictionary) -> Transform3D:
	var p: Array = plan.get(str(index),[0,0,1 if index==4 else 0])
	var basis = Basis(Vector3.UP, int(p[2])*PI/2)
	var origin: Vector3 = BAYS[index]
	return Transform3D(basis,origin - basis*origin + Vector3(p[0],0,p[1])*.4)


static func body(index: int, plan: Dictionary) -> AABB:
	return transform(index,plan)*AABB(BAYS[index]-Vector3(.38,0,.213),Vector3(.76,1.59,.52))


static func accepts(slot: int, product: Dictionary, price: int) -> bool:
	match slot/8:
		4: return product.type=="Accessory" and slot%4<3
		5: return product.type=="Console" and slot%2==0
		6: return product.type=="Game" and price<=1200
	return true


static func valid(plan: Dictionary, owned: Array) -> bool:
	return problem(plan,owned).is_empty()


static func problem(plan: Dictionary, owned: Array) -> String:
	if not plan and not ("hooks" in owned or "cabinet" in owned or "bin" in owned):
		return ""
	var ids := fixtures(owned)
	for key in plan:
		var p = plan[key]
		if key not in ["0","1","2","3"] or int(key) not in ids or not p is Array or p.size()!=3:
			return "Choose an owned rack."
		for i in 3:
			if not (p[i] is float or p[i] is int) or p[i] != int(p[i]):
				return "Use a marked floor position."
			p[i] = int(p[i])
		# Marked pads keep the entire queue, receiving area, and exit clear.
		if absi(p[0])>2 or absi(p[1])>1 or p[2]<0 or p[2]>3:
			return "Keep the entrance and receiving aisle clear."
	for id in ids:
		var bounds := body(id,plan)
		var center := bounds.get_center()
		if id<4 and absf(center.x)>3.1: return "Move away from the wall."
		var front := transform(id,plan).basis.z
		var eye := center + front*1.1
		if absf(eye.x)>4.05 or eye.z<(-6.2 if "expand" in owned else -3.1): return "Leave space to reach the front."
		if eye.x>3.14 and eye.z>-.82: return "Keep receiving clear."
		# Keep the demo entrance and both race queue lanes free.
		if bounds.grow(.29).has_point(Vector3(2.44,1,0)): return "Keep the demo entrance clear."
		if bounds.grow(.29).has_point(Vector3(2.44,1,-3.45)): return "Keep the rear aisle clear."
		if bounds.grow(.29).has_point(Vector3(.83,1,-.55)): return "Keep the customer route clear."
		if id<4 and bounds.grow(.24).has_point(Vector3(1.52,1,-1.58)): return "Keep the customer route clear."
		if eye.x>3.14 and absf(eye.z+3.45)<.82: return "Keep the booth approach clear."
		if eye.x< -1.74 and eye.z> -1.12: return "Keep checkout clear."
		for other in ids:
			if other == id: continue
			var obstacle := body(other,plan)
			if bounds.grow(.28).intersects(obstacle) or obstacle.grow(.32).intersects_segment(center,eye)!=null:
				return "Displays overlap or block a browsing route."
	return ""
