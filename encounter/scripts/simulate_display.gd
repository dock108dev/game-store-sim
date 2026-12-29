extends SceneTree
## Source-only manual device lab. Sizes are arbitrary logical pixels.
const SCENE = preload("res://first_person/shop.tscn")
# width, height, left/top/right/bottom obstruction, central seam, touch UI
const PRESETS = [
	["Compact phone",375,667,Vector4(0,20,0,0),0,true],
	["Large phone",430,932,Vector4(0,56,0,34),0,true],
	["Outer",390,844,Vector4(0,42,0,24),0,true],
	["Inner",1024,760,Vector4(12,24,12,20),24,true],
	["Tabletop",820,900,Vector4(8,20,8,20),28,true],
	["Narrow",320,568,Vector4.ZERO,0,true],
	["Expanded",1180,820,Vector4.ZERO,0,true],
	["Tablet",1024,768,Vector4(0,24,0,20),0,true],
	["Desktop",1280,720,Vector4.ZERO,0,false],
	["Web",960,540,Vector4.ZERO,0,false],
]
var shop
var mode := 2
var turned := false


func _initialize():
	call_deferred("start")


func start():
	shop = SCENE.instantiate()
	shop.save_path = "user://display-lab.json"
	root.add_child(shop)
	root.window_input.connect(keys)
	apply()


func keys(e: InputEvent):
	if not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode in range(KEY_F1,KEY_F10+1):
		mode = e.keycode-KEY_F1
		turned = false
	elif e.keycode == KEY_F11:
		turned = not turned
	elif e.keycode == KEY_F12:
		shop._notification(Node.NOTIFICATION_APPLICATION_RESUMED if shop.paused else Node.NOTIFICATION_APPLICATION_PAUSED)
		return
	else:
		return
	apply()


func apply():
	var p = PRESETS[mode]
	root.title = "Replay Junction  /  %s simulation  /  F1–10 size   F11 rotate   F12 pause"%p[0]
	configure(shop,root,p,turned)


static func configure(scene, window: Window, p: Array, rotate := false):
	var cut: Vector4 = p[3]
	scene.simulated_insets = Vector4(cut.w,cut.x,cut.y,cut.z) if rotate else cut
	scene.hud.fold_gap = p[4]
	scene.touch = p[5]
	window.size = Vector2i(p[2],p[1]) if rotate else Vector2i(p[1],p[2])
	scene.cancel_drag()
	scene.resize()
