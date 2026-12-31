extends Control
## Curb Circuit 02, the in-store kiosk. Distance is in road-space units.
## Shop owns persistence. Report improvements while results are still visible.
signal improved(ms: int)
signal finished(score: int)

const GOAL = 12
const BOOST_DURATION := 1.6
const INK = Color("141531")
const WHITE = Color("fff6d9")
const GOLD = Color("ffbc42")
const PAINT = [Color("eb4055"), Color("ffd65e"), Color("42d5ab"), Color("e5e7ff")]
enum Race { READY, RUNNING, CRASH, WIN }

var race := Race.READY
var score := 0
var elapsed := 0.0
var best_ms := 0
var record := false
var boosts := 0
var boost_left := 0.0
var distance := 0.0
var lane := 0.0
var target := 0
var traffic: Array[int] = []
var start := Button.new()
var leave := Button.new()
var left := Button.new()
var right := Button.new()
var horizon: float
var lane_width: float
var baseline: float
var curve: float
var font := FontVariation.new()


func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = .9
	_button(leave, "Exit demo", _exit)
	_button(left, "<" if OS.has_feature("web") else "←", _steer.bind(-1))
	_button(right, ">" if OS.has_feature("web") else "→", _steer.bind(1))
	_button(start, "Race", _run, true)
	for button in [left, right]:
		button.add_theme_font_size_override("font_size", 29)
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	left.tooltip_text = "Steer left  •  A"
	right.tooltip_text = "Steer right  •  D"
	resized.connect(_resize)
	_resize()
	_set_grid()


func _button(button: Button, title: String, action: Callable, primary := false):
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = GOLD if primary else Color("151932ed")
		box.border_color = WHITE if primary else Color("77a9dc")
		box.set_border_width_all(2)
		box.set_corner_radius_all(8)
		if state != "normal":
			box.bg_color = box.bg_color.lightened(.2 if state == "hover" else .4)
		button.add_theme_stylebox_override(state, box)
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color", INK if primary else WHITE)
	button.pressed.connect(action)
	add_child(button)


func _resize():
	horizon = clampf(size.y * .38, 134, size.y * .46)
	baseline = minf(size.y * .85, size.y - 81)
	lane_width = minf(size.x * .258, size.y * .39)
	leave.size = Vector2(112, 44)
	leave.position = Vector2(size.x - 124, 10)
	var width := clampf(size.x * .2, 54, 104)
	left.size = Vector2(width, 56)
	right.size = left.size
	left.position = Vector2(12, size.y - 68)
	right.position = Vector2(size.x - 12 - width, size.y - 68)
	start.size = Vector2(minf(174, size.x - width*2 - 44), 52)
	start.position = Vector2((size.x - start.size.x)/2, size.y - 66)
	queue_redraw()


func _set_grid():
	traffic = [0]
	for i in range(1, GOAL):
		traffic.append(randi_range(-1, 1))


func _run():
	if not is_processing():
		return
	if race == Race.RUNNING:
		if boosts and boost_left <= 0:
			boosts -= 1
			boost_left = BOOST_DURATION
			start.hide()
		return
	if race != Race.READY:
		_set_grid()
	distance = 0
	elapsed = 0
	score = 0
	target = 0
	lane = 0
	record = false
	boosts = 2
	boost_left = 0
	start.text = "Boost × %d" % boosts
	race = Race.RUNNING


func _steer(direction: int):
	if not is_processing():
		return
	if race == Race.READY:
		_run()
	if race == Race.RUNNING:
		target = clampi(target + direction, -1, 1)


func _exit():
	if not is_processing() or not is_visible_in_tree():
		return
	hide()
	finished.emit(score)


func _input(event: InputEvent):
	if not is_processing() or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_LEFT, KEY_A: _steer(-1)
		KEY_RIGHT, KEY_D: _steer(1)
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: _run()
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_exit()
			return
		_: return
	get_viewport().set_input_as_handled()


func _depth(index: int) -> float:
	return 22.0 + 19.0 * index - distance


func _process(delta: float):
	if race != Race.RUNNING:
		return
	# Short substeps keep collision checks and lane changes consistent across devices.
	var dt := minf(delta, .15)
	while dt > 0 and race == Race.RUNNING:
		var step := minf(dt, 1.0/60.0)
		dt -= step
		elapsed += step
		distance += step * (12 + score * .9)
		if boost_left > 0:
			distance += minf(step, boost_left) * 7.0
			boost_left = maxf(0.0, boost_left - step)
			if boost_left == 0 and boosts:
				start.text = "Boost × %d" % boosts
				start.show()
		lane = move_toward(lane, target, step * 4.5)
		if absf(_depth(score)) < 1.2 and absf(lane - traffic[score]) < .64:
			race = Race.CRASH
		elif _depth(score) <= -1.2:
			score += 1
			if score == GOAL:
				race = Race.WIN
				var ms := roundi(elapsed * 1000)
				if not best_ms or ms < best_ms:
					best_ms = ms
					record = true
					improved.emit(ms)
	if race != Race.RUNNING:
		start.text = "Race again"
		start.show()
	queue_redraw()


# Lateral coordinates are in lanes. Perspective scale is 1 at our rear wheels.
func _center(z: float) -> float:
	var span := maxf(0, 1-z)
	return size.x*.5 + curve * (span*span)


func _road(x: float, scale_at_z: float) -> Vector2:
	return Vector2(_center(scale_at_z) + lane_width*x*scale_at_z, lerpf(horizon, baseline, scale_at_z))


# Preserve the full projection precision on both edges before packing.
func _strip(x: float, width: float, near_z: float, far_z: float, color: Color):
	var a := _center(near_z)
	var b := _center(far_z)
	var left := lane_width*x
	var right := lane_width*(x+width)
	var y := lerpf(horizon,baseline,near_z)
	var top := lerpf(horizon,baseline,far_z)
	draw_primitive([Vector2(a+left*near_z,y),Vector2(a+right*near_z,y),
		Vector2(b+right*far_z,top),Vector2(b+left*far_z,top)], [color], [])


# Submit the lane markings, lamp posts and glows as a single batch.
# Keep the original back-to-front order and perspective at each depth.
class Markings:
	var ring := PackedVector2Array()
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	# Only parity and the clipped ends select a template. Never cache
	# distance or viewport dimensions. Positions change on every draw.
	var cache := {}
	var build := true

	func _init():
		for i in 64:
			ring.append(Vector2.from_angle(i*TAU/64))

	func begin(layout: Vector3i):
		points.clear()
		build = not cache.has(layout)
		if build:
			colors = PackedColorArray()
			indices = PackedInt32Array()
		else:
			colors = cache[layout][0]
			indices = cache[layout][1]

	func draw(canvas: RID, layout: Vector3i):
		if build:
			cache[layout] = [colors,indices]
		RenderingServer.canvas_item_add_triangle_array(canvas, indices, points, colors, PackedVector2Array())

	func _fill(count: int, color: Color):
		var start := colors.size()
		for i in count:
			colors.append(color)
			if i>=2:
				indices.append(start)
				indices.append(start+i-1)
				indices.append(start+i)

	func line(a: Vector2, b: Vector2, width: float, color: Color):
		var half := (b-a).orthogonal().normalized() * (width*.5)
		points.append(a-half)
		points.append(a+half)
		points.append(b+half)
		points.append(b-half)
		if build: _fill(4,color)

	func strip(a: Vector2, b: Vector2, aw: float, bw: float, color: Color):
		points.append(a)
		points.append(a+Vector2(aw,0))
		points.append(b+Vector2(bw,0))
		points.append(b)
		if build: _fill(4,color)

	func glow(center: Vector2, radius: float):
		points.append_array(Transform2D(Vector2(radius,0),Vector2(0,radius),center) * ring)
		if build: _fill(64,Color("ff934631"))


var _markings := Markings.new()


func _draw():
	if traffic.is_empty():
		return
	curve = sin(distance*.032 + .4) * minf(size.x, size.y) * .23
	_city()
	var near := (size.y - horizon)/(baseline - horizon)
	draw_rect(Rect2(0, horizon, size.x, size.y-horizon), Color("151732"))
	for i in range(32):
		var a := (i+.01)*near/32
		var b := (i+1.01)*near/32
		var road := Color("955775").lerp(Color("282746"), minf(1, a*2))
		_strip(-1.8, 3.6, b, a, road)
		for side in [-1, 1]:
			_strip(side*1.64-.025, .05, b, a, GOLD)
			_strip(side*1.79-.075, .15, b, a, Color("884778"))
			# Rail above the road, dipping with the same perspective as the asphalt.
			var edge := _road(side*1.87, b)
			var end := _road(side*1.87, a)
			var bar := Vector2.UP*lane_width*.31
			draw_primitive([edge, end, end + bar*a, edge + bar*b], [Color("46234a")], [])
			draw_line(edge+bar*b, end+bar*a, Color("fc6767"), maxf(1, lane_width*.027*a))
	# Continuous road markings move toward the player.
	var offset := fmod(distance, 4.0)
	var parity := floori(distance/4)%2
	# At each end of the road, a clipped dash can still be visible after
	# its lamp has passed. Bound the row counts across viewport changes.
	var clip := 5/near - 5 + offset
	var last_post := clampi(floori(clip/4.0),-2,32)
	var stop := clampi(floori((clip-1.95)/4.0),-2,32)
	var layout := Vector3i(parity,last_post,stop)
	if stop < 32: _markings.begin(layout)
	for j in range(32, stop, -1):
		var z := j*4.0 - offset
		var far := 5.0/(5 + z + 1.95)
		var close := 5.0/maxf(5/near, 5 + z)
		for side in [-1, 1]:
			_markings.strip(_road(side*.50-.025, close), _road(side*.50-.025, far),
				lane_width*.05*close, lane_width*.05*far, Color("dcccea"))
			_markings.strip(_road(side*1.79-.075, close), _road(side*1.79-.075, far),
				lane_width*.15*close, lane_width*.15*far, Color("ff7670"))
			if (j + parity)%2 == 0 and j>last_post:
				var post := _road(side*1.87, close)
				var height := lane_width * close * 1.62
				var cap := post - Vector2(0, height)
				var lamp := cap + Vector2(-side*height*.21, 0)
				_markings.line(post, cap, maxf(1, height*.026), Color("513763"))
				_markings.line(cap, lamp, maxf(1, height*.026), Color("513763"))
				_markings.glow(lamp, height*.095)
				_markings.line(lamp, lamp+Vector2(side*height*.13, 0), maxf(1, height*.031), WHITE)
	if stop < 32: _markings.draw(get_canvas_item(), layout)
	for i in range(GOAL-1, -1, -1):
		var z := _depth(i)
		if z > 70 or z < -3.35:
			continue
		var p := 5.0/(5 + z)
		_car(_road(traffic[i], p), p, PAINT[i%4], false)
	_car(_road(lane, 1), 1, Color("2167ee"), true)
	_hud()


func _city():
	var colors := [Color("272057"), Color("8e4076"), Color("ff725b"), Color("ffd279")]
	for band in 60:
		var u := band/20.0
		var c: Color = colors[int(u)].lerp(colors[int(u)+1], fmod(u, 1))
		draw_rect(Rect2(0, band*horizon/60, size.x, horizon/60+1), c)
	var sun := Vector2(size.x*.65 - curve*.11, horizon*.64)
	var r := minf(horizon*.26, size.x*.16)
	draw_circle(sun, r*1.23, Color("ffc55c36"))
	draw_circle(sun, r, Color("ffe397"))
	for i in 4:
		draw_rect(Rect2(sun.x-r, sun.y+i*r*.17, r*2, 1+i), Color("ff9655"))
	for layer in 2:
		var width := horizon*(.078 if layer == 0 else .115)
		for j in range(-3, ceili(size.x/width)+4):
			var x := width*j - curve*(.08+.09*layer)
			var n := absi(j*31+layer*127)
			var height := horizon*(.07 + (n*n%29)*.008 + absf(x/size.x-.58)*.34)
			var roof := horizon - height + layer*12
			var wall := Color("754271") if layer == 0 else Color("30274e")
			draw_rect(Rect2(x, roof, width+1, height), wall)
			if layer == 1:
				draw_rect(Rect2(x, roof, width*.17, height), wall.darkened(.25))
				if n%4 == 0:
					draw_line(Vector2(x+width*.5, roof), Vector2(x+width*.5, roof-width*.65), wall, 2)
					draw_circle(Vector2(x+width*.5, roof-width*.65), 1.8, Color("fea1ab"))
				for row in int((height-12)/8):
					if (n+row)%3:
						draw_rect(Rect2(x+width*.25, roof+row*8+3, width*.5, 2), GOLD if n%3 else Color("ed6498"))


# Both broadcasts and the playable kiosk share the six paint schemes.
# Build each silhouette, trim and 64-sided light stack in original blend order
# once. Steering, scale, player spoiler and boost remain live.
static var _cars := {}


static func _build_car(paint: Color) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var fill := func(polygon: PackedVector2Array, color: Color):
		var first := points.size()
		points.append_array(polygon)
		for i in polygon.size():
			colors.append(color)
		for index in Geometry2D.triangulate_polygon(polygon):
			indices.append(first+index)
	var box := func(x: float, y: float, width: float, height: float, color: Color):
		fill.call(PackedVector2Array([Vector2(x,y),Vector2(x+width,y),
			Vector2(x+width,y+height),Vector2(x,y+height)]), color)
	box.call(-61,-9,122,10,Color("101121ba"))
	for side in [-1,1]:
		box.call(47*side-10,-29,20,29,INK)
	fill.call(PackedVector2Array([Vector2(-57,-12), Vector2(-58,-39), Vector2(-41,-43),
		Vector2(-30,-62), Vector2(30,-62), Vector2(41,-43), Vector2(58,-39), Vector2(57,-12)]), paint)
	fill.call(PackedVector2Array([Vector2(-37,-43), Vector2(-28,-59),
		Vector2(28,-59), Vector2(37,-43)]), Color("212448"))
	box.call(-26,-58.5,52,3,Color("c080ae"))
	box.call(-56,-38,112,18,INK)
	box.call(-54,-17,108,8,paint.darkened(.35))
	box.call(-15,-30,30,13,WHITE)
	box.call(-11,-27,22,6,INK)
	var disc := func(center: Vector2, radius: float, color: Color):
		var first := points.size()
		for i in 64:
			points.append(center + Vector2.from_angle(i*TAU/64)*radius)
			colors.append(color)
			if i>=2:
				indices.append(first)
				indices.append(first+i-1)
				indices.append(first+i)
	for side in [-1,1]:
		for j in [29, 44]:
			var lamp := Vector2(j*side,-30)
			disc.call(lamp, 10, Color("ff216c41"))
			disc.call(lamp, 6, Color("fd3156"))
			disc.call(lamp, 3, Color("ffce88"))
		disc.call(Vector2(side*38,-10), 5, Color("c3d4e2"))
		disc.call(Vector2(side*38,-10), 3, INK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _car(point: Vector2, p: float, paint: Color, player: bool):
	var s := lane_width*.006*p
	var tilt := (lane-target)*.052 if player else 0.0
	draw_set_transform(point, tilt, Vector2.ONE*s)
	if not _cars.has(paint):
		_cars[paint] = _build_car(paint)
	draw_mesh(_cars[paint], null)
	if player:
		for side in [-1,1]:
			if race == Race.RUNNING and boost_left > 0:
				var jet := Vector2(side*38,-8)
				draw_line(jet, jet + Vector2.DOWN*(30 + 6*sin(elapsed*40)), Color("50cfff"), 9)
				draw_line(jet, jet + Vector2.DOWN*22, WHITE, 4)
			draw_rect(Rect2(side*43-3,-48,6,10), INK)
			draw_line(Vector2(11*side,-15), Vector2(35*side,-15), Color("529fff"), 2)
		draw_rect(Rect2(-62,-52,124,6), INK)
		draw_rect(Rect2(-62,-53,124,2), Color("61baff"))
	draw_set_transform(Vector2.ZERO)


func _hud():
	draw_rect(Rect2(0,0,size.x,64), Color("141531ed"))
	draw_string(font, Vector2(14,25), "CURB CIRCUIT 02", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, GOLD)
	var progress := "%d / %d  •  %.2f s" % [score, GOAL, elapsed]
	if race == Race.READY:
		progress = "Best  %.2f s"%(best_ms*.001) if best_ms else "Pass %d cars" % GOAL
	draw_string(font, Vector2(14,48), progress, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, WHITE)
	var count := float(score)/GOAL
	draw_rect(Rect2(0,60,size.x*count,4), GOLD)
	if race == Race.READY:
		var help := "Dodge traffic • Space to boost" if size.x > 600 else "Dodge traffic • Two boosts"
		draw_string(font, Vector2(0,92), help, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, WHITE)
	if race == Race.RUNNING and boost_left > 0:
		var width := size.x * .35 * boost_left / BOOST_DURATION
		draw_rect(Rect2((size.x-width)*.5, size.y-44, width, 6), Color("50cfff"))
	if race == Race.CRASH or race == Race.WIN:
		var message := "Crash! Try again"
		if race == Race.WIN:
			message = ("New best" if record else "Best") + "  %.2f s" % (best_ms*.001)
		draw_rect(Rect2(0, horizon-10, size.x, 46), INK)
		draw_string(font, Vector2(0,horizon+21), message, HORIZONTAL_ALIGNMENT_CENTER, size.x,24,WHITE)
