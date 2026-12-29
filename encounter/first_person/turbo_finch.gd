extends Control
## Zip Pocket cartridge. The shop owns the board and any rematch.
signal completed(score: int)
signal finished

const RINGS := 12
const CENTER := 0.62
const WINDOW := 0.108
const INK := Color("192144")
const PAPER := Color("fff3db")
const GOLD := Color("ffc84a")
const MINT := Color("63efcc")
const CORAL := Color("ff8769")

var best := 0
var rival := 6
var score := 0
var gate := 0
var running := false
var progress := 0.0
var hits: Array[bool] = []
var _flight := 0.0
var _message := ""
var _font := FontVariation.new()
var launch := Button.new()
var leave := Button.new()


func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 0.9
	_button(launch, "Take flight", _boost, GOLD)
	launch.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_button(leave, "Exit", _exit, PAPER)
	resized.connect(_layout)
	_layout()


func _button(button: Button, title: String, action: Callable, color: Color):
	add_child(button)
	button.text = title
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(10)
		box.bg_color = color if state == "normal" else color.lightened(.25)
		button.add_theme_stylebox_override(state, box)
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color", INK)
	button.pressed.connect(action)


func _layout():
	leave.size = Vector2(80, 46)
	leave.position = Vector2(size.x - 92, 10)
	launch.size = Vector2(minf(326, size.x - 32), 56)
	launch.position = Vector2((size.x - launch.size.x) / 2, size.y - 70)
	queue_redraw()


func _exit():
	if is_processing() and is_visible_in_tree():
		hide()
		finished.emit()


func _input(event: InputEvent):
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE: _exit()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: _boost()
		_: return
	get_viewport().set_input_as_handled()


func _boost():
	if not is_processing() or not is_visible_in_tree():
		return
	if not running:
		running = true
		hits.clear()
		score = 0
		progress = 0.0
		_message = ""
		launch.text = "Boost"
	elif hits.size() == gate and progress > .15:
		# A gate takes one attempt. Ignore the tail of the previous tap.
		var hit := absf(progress - CENTER) <= WINDOW
		_message = "+1" if hit else "Early"
		hits.append(hit)
		score += int(hit)
	queue_redraw()


func _process(delta: float):
	_flight += delta
	if running:
		# Gradual acceleration with two slower breathers. Keep timing
		# independent of viewport width and avoid jumping a gate on resume.
		var duration := 1.85 - .054 * gate + (.22 if gate in [4, 8] else 0.0)
		progress += minf(delta, .07) / duration
		if progress > CENTER + WINDOW and hits.size() == gate:
			hits.append(false)
			_message = "Miss"
		if progress >= 1.0:
			progress = 0.0
			gate += 1
			_message = ""
			if gate == RINGS:
				gate = 0
				running = false
				best = maxi(best, score)
				launch.text = "Fly again"
				completed.emit(score)
	queue_redraw()


func _center(y: float, caption: String, pts: int, color: Color):
	draw_string(_font, Vector2(0, y), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, pts, color)


func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_string(_font, Vector2(16, 29), "TURBO FINCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, GOLD)
	draw_string(_font, Vector2(16, 51), "You  %d    •    Best  %d    •    Kit  %d" % [score, best, rival],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	var sky := Rect2(0, 68, size.x, size.y - 214)
	_sky(sky)
	var bird := Vector2(size.x * (1.0 - CENTER), sky.get_center().y)
	var scale_px := clampf(minf(sky.size.y / 58.0, size.x / 103.0), 2, 6)
	var radius := scale_px * 11
	var ring := bird + Vector2.RIGHT * size.x * .28
	if running:
		# Keep the scoring window in the hoop even on a wide display.
		var offset := (CENTER - progress) / WINDOW
		if offset > 1:
			ring.x = remap(progress, 0, CENTER - WINDOW, size.x + radius, bird.x + radius)
		elif offset < -1:
			ring.x = remap(progress, CENTER + WINDOW, 1, bird.x - radius, -radius)
		else:
			ring.x = bird.x + radius * offset
	var ready := running and gate == hits.size() and absf(progress - CENTER) <= WINDOW
	var paint := MINT if ready else GOLD
	draw_arc(ring, radius, 0, TAU, 40, INK, 10, true)
	draw_arc(ring, radius, 0, TAU, 40, paint, 6, true)
	_finch(bird, scale_px)
	if _message or ready:
		var cue := _message if _message else "NOW"
		var pos := bird + Vector2(-40, -radius - 29)
		draw_rect(Rect2(pos, Vector2(80, 25)), INK)
		draw_string(_font, pos + Vector2(0, 19), cue, HORIZONTAL_ALIGNMENT_CENTER, 80, 17,
				MINT if cue in ["NOW", "+1"] else CORAL)
	var step := minf(28, (size.x - 40) / RINGS)
	for i in RINGS:
		var tint := Color("535d87")
		if i < hits.size():
			tint = MINT if hits[i] else CORAL
		elif i == gate:
			tint = GOLD
		var p := Vector2(size.x / 2 + step * (i - 6), size.y - 131)
		draw_rect(Rect2(p, Vector2(step - 5, 9)), tint)
	var prompt := "Tap Boost as Finch enters each ring."
	if not running and hits:
		var result := "Kit wins" if score < rival else ("Tie with Kit" if score == rival else "You beat Kit!")
		prompt = "%d / %d   •   %s" % [score, RINGS, result]
	_center(size.y - 93, prompt, 17, PAPER)


func _sky(area: Rect2):
	for i in 12:
		var section := Rect2(0, area.position.y + area.size.y * i / 12, size.x, ceilf(area.size.y / 12) + 1)
		draw_rect(section, Color("5b81cf").lerp(Color("ffc090"), i / 11.0))
	draw_circle(Vector2(size.x * .81, 68 + area.size.y * .32), minf(area.size.y * .2, 53), GOLD)
	for i in 8:
		var x := fposmod(i * 151.0 - _flight * 22, size.x + 125) - 65
		var y := 68 + area.size.y * (.12 + .25 * (i % 3))
		draw_rect(Rect2(x, y, 65, 6), Color("ffe4db88"))
		draw_rect(Rect2(x + 8, y - 5, 26, 5), Color("ffe4db88"))
	for i in range(ceili(size.x / 40.0) + 1):
		var index := i + floori(_flight)
		var x := i * 40.0 - fposmod(_flight * 40, 40)
		var height := area.size.y * (.05 + (index * 17 % 7) * .025)
		var y := area.end.y - height
		draw_rect(Rect2(x, y, 40, height), Color("414a87"))
		for j in 3:
			draw_rect(Rect2(x + 4 + 10 * j, y + 5, 5, 3), GOLD)


func _finch(at: Vector2, px: float):
	draw_set_transform(at, 0, Vector2.ONE * px)
	var flap := roundf(2.5 * sin(_flight * 15))
	if _message == "+1":
		for i in 3:
			var length := 13 + 4 * sin(34 * _flight + i)
			draw_rect(Rect2(-11 - length, i * 2 - 1, length, 1), MINT if i == 1 else PAPER)
	draw_rect(Rect2(-11, -1, 7, 4), INK)
	draw_rect(Rect2(-6, -4, 12, 9), INK)
	draw_rect(Rect2(-2, -6, 9, 9), INK)
	draw_rect(Rect2(-5, -3, 10, 7), GOLD)
	draw_rect(Rect2(-1, -5, 7, 6), GOLD)
	draw_rect(Rect2(-2, 1, 7, 3), PAPER)
	draw_rect(Rect2(3, -4, 2, 3), INK)
	draw_rect(Rect2(6, -1, 4, 2), CORAL)
	draw_rect(Rect2(-8, flap - 3, 8, 5), INK)
	draw_rect(Rect2(-7, flap - 2, 6, 3), CORAL)
	draw_set_transform(Vector2.ZERO)
