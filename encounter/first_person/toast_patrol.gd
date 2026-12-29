extends Control
## Co-located play. Each device shows only the other player's half of the order.
signal completed(score: int)
signal finished

const Link = preload("res://first_person/toast_link.gd")
const INK := Color("14223b")
const MILK := Color("fff3d8")
const GOLD := Color("ffd149")
const MINT := Color("72f4ba")
var options := ["", "Berry", "Honey", "Mint"]
const PAINT := [MILK, Color("ff8299"), GOLD, MINT]

var hosting := false
var rally := false
var link: Link
var addresses: Array[String] = []
var address: LineEdit
var pin: LineEdit
var setup := HBoxContainer.new()
var choices := HBoxContainer.new()
var start := Button.new()
var headline := Label.new()
var prompt := Label.new()
var result := Label.new()
var _next_pick := 0
var _turn := -1


func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	link = Link.new(rally)
	if rally:
		options = ["","Left","Center","Right"]
	link.changed.connect(_refresh)
	link.completed.connect(completed.emit)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = 344
	stack.add_theme_constant_override("separation",8)
	center.add_child(stack)
	var top := HBoxContainer.new()
	stack.add_child(top)
	var title := Label.new()
	_label(top,title,21,GOLD)
	title.text = "GX  /  TEAM RALLY" if rally else "TOAST  /  PATROL"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(top,Button.new(),"Exit",_exit,MILK)
	_label(stack,headline,17,MINT)
	_label(stack,prompt,18,MILK)
	prompt.custom_minimum_size.y = 60
	_label(stack,result,15,MILK)
	stack.add_child(setup)
	if hosting:
		for ip in IP.get_local_addresses():
			if ip != "127.0.0.1" and Link.local_address(ip):
				addresses.append(ip)
		addresses.append("127.0.0.1")
		_button(setup,Button.new(),"",_cycle_address,MILK)
	else:
		address = LineEdit.new()
		pin = LineEdit.new()
		for field in [address,pin]:
			field.max_length = 15 if field == address else 6
			field.placeholder_text = "Host IPv4" if field == address else "Code"
			field.custom_minimum_size = Vector2(170 if field == address else 110,46)
			field.size_flags_horizontal = SIZE_EXPAND_FILL
			field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT if field == address else LineEdit.KEYBOARD_TYPE_NUMBER
			setup.add_child(field)
		pin.text_submitted.connect(func(_value): _start())
	_button(stack,start,"Host on this network" if hosting else "Join game",_start,GOLD)
	stack.add_child(choices)
	for index in range(1,4):
		_button(choices,Button.new(),options[index],_pick.bind(index),PAINT[index])
	_refresh()


func _label(parent: Control, label: Label, pts: int, tint: Color):
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


func _button(parent: Control, button: Button, title: String, action: Callable, tint: Color):
	button.text = title
	button.custom_minimum_size = Vector2(70,48)
	if parent == choices or parent == setup:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
	for key in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.bg_color = tint.darkened(.18) if key == "pressed" else tint
		button.add_theme_stylebox_override(key,style)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,INK)
	button.pressed.connect(action)
	parent.add_child(button)


func _cycle_address():
	addresses.append(addresses.pop_front())
	_refresh()


func _start():
	if hosting:
		link.host(addresses.front())
	else:
		link.join(address.text.strip_edges(),pin.text.strip_edges())
	_refresh()


func _pick(topping: int):
	if is_processing() and Time.get_ticks_msec() >= _next_pick:
		link.choose(topping)


func _refresh():
	var done := link.served == Link.ORDERS
	setup.visible = not done and not link.peer and not link.server.is_listening()
	start.visible = setup.visible
	choices.visible = link.playing and not done
	headline.text = "TEAM   %d / %d   •   %s  %d" % [link.points,Link.ORDERS,"Gates" if rally else "Served",link.served]
	if done:
		prompt.text = "Finish line!\n%d clean gates" % link.points if rally else "Breakfast served!\n%d perfect pairs" % link.points
		result.text = "Return to the shop to see the result." if hosting else "The host keeps the shop result."
	elif link.playing:
		if _turn != link.served:
			_turn = link.served
			_next_pick = Time.get_ticks_msec() + 450
		prompt.text = "Tell your partner to tap  %s\nTap the %s they tell you." % [options[link.hint].to_upper(),"lane" if rally else "flavor"]
		result.text = "Both cars through for a point" if rally else "Both halves right for a point"
		if link.served:
			result.text = "Perfect pair!  +1" if link.last_hit else "Wrong topping  •  No point"
			if rally:
				result.text = "Clean gate!  +1" if link.last_hit else "Wrong lane  •  No point"
		if link.selected:
			result.text = "%s  •  Waiting for partner" % options[link.selected]
	elif hosting and link.server.is_listening():
		prompt.text = "%s   /   %s\nShare with your guest." % [addresses.front(),link.code]
		result.text = link.message if link.message else "Waiting for your partner to join…"
	else:
		headline.text = ("GX LINK   /   " if rally else "ZIP LINK   /   ") + ("HOST" if hosting else "GUEST")
		prompt.text = "Use trusted Wi-Fi. Both devices\nneed local network access."
		if hosting:
			var ip: String = addresses.front()
			setup.get_child(0).text = ("Local test only" if ip == "127.0.0.1" else ip) + "  /  Change"
			if addresses.size() == 1:
				setup.get_child(0).text = "This device only  •  No Wi-Fi address"
				setup.get_child(0).disabled = true
		result.text = link.message if link.message else ("Select your Wi-Fi address." if hosting else "Enter the host’s address and code.")
	queue_redraw()


func _process(_delta):
	link.poll()
	var blocked := link.selected != 0 or Time.get_ticks_msec() < _next_pick
	if blocked and link.playing and not link.selected:
		queue_redraw()
	for button in choices.get_children():
		button.disabled = blocked


func _exit():
	if is_processing():
		set_process(false)
		finished.emit()


func _exit_tree():
	link.changed.disconnect(_refresh)
	link.close()


func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	for y in range(0,int(size.y),8):
		draw_line(Vector2(0,y),Vector2(size.x,y),Color("ffffff07"))
	# Two little toasts on the Zip screen, topped with the flavor to call out.
	var top := size.y/2 - 204
	if top < 44:
		return
	for side in [-1,1]:
		var p := Vector2(size.x/2 + side*35,top)
		var marker := link.hint if side < 0 else link.selected
		if not link.playing:
			marker = 0
		if link.served == Link.ORDERS:
			marker = 2
		var phase := clampf((_next_pick - Time.get_ticks_msec()) / 450.0,0,1)
		p.y -= sin(phase*PI)*minf(22,top - 44)
		if rally:
			draw_rect(Rect2(p - Vector2(30,43),Vector2(60,65)),Color("394968"))
			for x in [-27,26]:
				for y in range(-43,22,13):
					draw_rect(Rect2(p + Vector2(x,y),Vector2(2,8)),MILK)
			p.x += (marker-2)*11 if marker else 0
			for wheel in [-1,1]:
				for axle in [-1,1]:
					draw_rect(Rect2(p + Vector2(wheel*11-3,axle*13-14),Vector2(6,10)),INK)
			draw_rect(Rect2(p - Vector2(10,30),Vector2(20,43)),PAINT[marker])
			draw_rect(Rect2(p - Vector2(8,19),Vector2(16,10)),INK)
			draw_rect(Rect2(p - Vector2(8,2),Vector2(16,6)),INK)
			continue
		for layer in 3:
			var color: Color = [Color("da823e"),MILK,PAINT[marker]][layer]
			draw_rect(Rect2(p - Vector2(25,20),Vector2(50,42)).grow(-5*layer),color)
			draw_circle(p - Vector2(0,18),25-layer*5,color)
		for x in [-8,8]:
			draw_rect(Rect2(p + Vector2(x-2,-9),Vector2(4,7)),INK)
		draw_rect(Rect2(p + Vector2(-4,1),Vector2(8,3)),INK)
