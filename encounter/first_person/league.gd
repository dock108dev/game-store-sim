extends Node3D
## After-hours crowd and broadcast. No shop inventory or receipts live here.
const Interior = preload("res://first_person/interior.gd")
const Art = preload("res://first_person/fixtures.gd")
const AQUA := Color("5dfbea")
const CORAL := Color("ff493b")
# X/Z pairs. Keep the central aisle, register and rear rack approaches clear.
const FANS := [
	Vector2(2.99,.83), Vector2(1.97,.05), Vector2(3.14,-.83),
	Vector2(3.04,-2.61), Vector2(2.18,-3.85), Vector2(2.94,-4.31),
	Vector2(1.52,-1.58), Vector2(1.57,-3.03), Vector2(3.84,1.02), Vector2(3.58,-4.93),
]
const LOOKS := [2, 1, 5, 6, 3, 4, 0, 2, 6, 1]
var positions: Array[Vector3] = []
var _actors: Array[Fan] = []
var reduced_motion := false
# The booking owns the seven possible mesh sets. Poses remain independent.
var _guest_meshes := {}
var _feeds: Array[Broadcast] = []
var _heat := 0
var _rest := 0.0
var _time := 0.0
var _frame := 0.0
var _booked := 0
var _live := false
var _spectators := Node3D.new()
var _lighting: BookingLights
var build_us := {"actors":0, "feeds":0, "other":0}


# Use the actual racing game's course, vehicles and timing without routing
# the owner's keys or best time to the league displays.
class Broadcast extends "res://first_person/demo.gd":
	var driver := 0
	var rival: Broadcast

	func _ready():
		super._ready()
		set_process_input(false)
		set_process(false)
		for button in [start, leave, left, right]:
			button.hide()
		race = Race.RUNNING

	func _set_grid():
		traffic = [0, 1, -1, 0, 1, 0, -1, -1, 0, 1, 1, 0]

	func reset_lap():
		score = 0
		distance = 0
		elapsed = 0
		race = Race.RUNNING
		target = 0
		lane = 0

	func advance(dt: float, heat: int):
		if race != Race.RUNNING:
			return
		if _depth(score) < 15.0:
			target = (1 if driver else -1) if traffic[score] == 0 else 0
		if rival:
			# One driver brakes into the first turns, the other lifts off on
			# the home stretch. Both clocks and the traffic grid stay in sync.
			var late_charge := (driver + heat)%2 == 0
			var braking := elapsed < 6.0 if late_charge else elapsed > 7.0
			if braking:
				distance -= minf(distance,dt*(1.6 if late_charge else 2.6))
		super._process(dt)
		start.hide()

	func _car(point: Vector2, scale_at_z: float, paint: Color, player: bool):
		super._car(point,scale_at_z,Color("ef434a") if player and driver else paint,player)

	func _hud():
		var label := "P%d   •   %02d / %d" % [driver + 1, score, GOAL]
		if rival:
			var gap := rival.distance - distance
			if gap > 4.0 and rival.race == Race.RUNNING:
				var depth := 5.0/(5.0+gap)
				_car(_road(rival.lane,depth),depth,Color("2167ee") if driver else Color("ef434a"),false)
			if race == Race.WIN:
				label = "P%d   •   " % (driver+1)
				label += "2ND" if rival.race == Race.WIN and rival.elapsed < elapsed else "WINNER"
			elif absf(gap) > .3:
				label += "   LEAD" if gap < 0 else "   CHASE"
		elif race == Race.WIN:
			label = "FINISH!"
		draw_rect(Rect2(0,0,size.x,38), INK)
		draw_string(font,Vector2(14,27),label,HORIZONTAL_ALIGNMENT_LEFT,-1,23,GOLD)
		draw_string(font,Vector2(0,27),"%.2f s  "%elapsed,HORIZONTAL_ALIGNMENT_RIGHT,size.x,23,WHITE)
		draw_rect(Rect2(0,37,size.x*score/GOAL,4),GOLD)


class Fan extends "res://first_person/shopper.gd":
	# Both drivers already have their hands on the controls at admission.
	# The controller target is fixed in torso space. Only their wrists move.
	func drive(dt: float):
		_time += dt
		var motion := 0.0 if reduced_motion else 1.0
		_sway(motion,0.0)
		_head.rotation.x += .18
		for i in 2:
			var upright := (_arms[i].basis*_forearms[i].basis).inverse()
			_grips[i].basis = _controller_tap(upright,i,motion)

	func watch(dt: float, cheer: float):
		_time += dt
		var breath := _sway(0.0 if reduced_motion else 1.0,0.0)
		_head.rotation.x -= .24 + .07*cheer
		# Reset to the same relaxed arm angles as pose() before the fist pump.
		_arms[0].rotation.x = .11 - 1.9*cheer
		_forearms[0].rotation.x = -.31-.03*breath-.86*cheer
		_forearms[1].rotation.x = -.31-.03*breath


func build(attendance: int, two_booths: bool, final_round: bool):
	_booked = attendance
	_spectators.hide()
	add_child(_spectators)
	var start := Time.get_ticks_usec()
	var art := Art.new(self)
	var booths := [Interior.DEMO]
	var broadcasts: Array[ViewportTexture] = []
	if two_booths:
		booths.append(Interior.SECOND_BOOTH)
	for i in booths.size():
		var origin: Vector3 = booths[i]
		var feed_start := Time.get_ticks_usec()
		var texture := _race(i)
		build_us.feeds += Time.get_ticks_usec() - feed_start
		_screen(texture, origin + Vector3(-.317,1.42,0), Vector2(.8,.56))
		broadcasts.append(texture)
		var light := OmniLight3D.new()
		light.position = origin + Vector3(-.63,1.64,.24)
		light.light_color = AQUA if i==0 else CORAL
		light.light_energy = .52
		light.omni_range = 1.95
		_spectators.add_child(light)
	_marquee(art,broadcasts,final_round)
	if two_booths:
		_feeds[0].rival = _feeds[1]
		_feeds[1].rival = _feeds[0]
	var spill := OmniLight3D.new()
	spill.light_color = Color("899cfe")
	spill.position = Vector3(3.56,2.34,-1.72)
	spill.light_energy = 1.35
	spill.omni_range = 3.9
	_spectators.add_child(spill)
	art.finish()
	build_us.other = Time.get_ticks_usec() - start - build_us.feeds


# A race uses the shop materials both with and without the shop's shadow
# pass. Let the Web renderer specialize one at a time during booking. Keep
# the active camera, overheads, both CRTs and the input path untouched.
class BookingLights extends SubViewport:
	var surfaces: Array[Material]
	var sample := MeshInstance3D.new()
	var frames := 0
	var screen := OmniLight3D.new()

	func _init(polish: ShaderMaterial):
		size = Vector2i(8,8)
		own_world_3d = true
		gui_disable_input = true
		render_target_update_mode = UPDATE_DISABLED
		var camera := Camera3D.new()
		camera.position.z = 2
		add_child(camera)
		add_child(DirectionalLight3D.new())
		screen.position.z = 1
		add_child(screen)
		sample.mesh = QuadMesh.new()
		add_child(sample)
		surfaces = [Art.sheet(null),Fan.surface_material(),polish]
		if Interior._resin: surfaces.append(Interior._resin)
		# The final two samples lack the booth light. Otherwise the first
		# cup draw still compiles the unlit sign and distant surface variants.
		surfaces.append(Art.sheet(null))
		surfaces.append(null)

	func _process(_delta):
		# Keep scheduling local to the booking. A cancelled reservation
		# must not leave suspended callbacks holding the room materials.
		if surfaces.is_empty():
			queue_free()
			return
		frames += 1
		if frames >= 8 and frames % 4 == 0:
			if surfaces.size() == 2: screen.visible = false
			sample.material_override = surfaces.pop_front()
			if not sample.material_override:
				sample.hide()
				var label := Label3D.new()
				label.text = "A"
				add_child(label)
			render_target_update_mode = UPDATE_ONCE


func prepare_lighting(polish: ShaderMaterial):
	_lighting = BookingLights.new(polish)
	add_child(_lighting)


# Build one guest per frame while the paid booking is pending. The boards
# show the starting grid, but visitors and their lights stay off the floor.
func _seat_next():
	var index := _actors.size()
	if index < _feeds.size():
		var origin := Interior.DEMO if index == 0 else Interior.SECOND_BOOTH
		_spawn(4 if index == 0 else 0, origin - Vector3.RIGHT*.96, origin, true)
	else:
		var i := index - _feeds.size()
		var spot: Vector2 = FANS[i]
		_spawn(LOOKS[i], Vector3(spot.x,0,spot.y), Vector3(4.04,0,-1.72))


func admit():
	if is_instance_valid(_lighting):
		_lighting.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_lighting.set_process(false)
		_lighting.queue_free()
	# Cold resumption or closing immediately after booking can bypass prep.
	while _actors.size() < _booked:
		_seat_next()
	_live = true
	_spectators.show()
	set_process(true)


func _spawn(look: int, spot: Vector3, target: Vector3, playing := false):
	var start := Time.get_ticks_usec()
	var actor := Fan.new(look,"",_guest_meshes.get_or_add(look,[]))
	actor.reduced_motion = reduced_motion
	_spectators.add_child(actor)
	actor.position = spot
	actor.rotation.y = atan2(target.x-spot.x,target.z-spot.z)
	actor.pose(.26,false,false,false,false,playing)
	Art.shadow(actor,Vector3.ZERO,Vector2(.95,.66),.73)
	positions.append(spot)
	_actors.append(actor)
	build_us.actors += Time.get_ticks_usec() - start


func _race(driver: int) -> ViewportTexture:
	var crt := SubViewport.new()
	crt.size = Vector2i(512,360)
	crt.disable_3d = true
	crt.gui_disable_input = true
	crt.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(crt)
	var game := Broadcast.new()
	game.driver = driver
	crt.add_child(game)
	_feeds.append(game)
	return crt.get_texture()


func _screen(texture: Texture2D, point: Vector3, size: Vector2):
	var screen := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = size
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_texture = texture
	face.material = surface
	screen.mesh = face
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.rotation.y = -PI/2
	screen.position = point
	add_child(screen)


# The two booth monitors cannot both fit in the portrait opening view.
# Mirror their existing textures above the crowd, without another render pass.
func _marquee(art, feeds: Array[ViewportTexture], final_round: bool):
	var two_booths := feeds.size() == 2
	var title := "CURB CIRCUIT   /   TIME TRIALS"
	if two_booths:
		title = "GX   /   CUP FINAL" if final_round else "GX   /   LEAGUE NIGHT"
	var accent := Art.YELLOW if final_round else AQUA
	var center := Vector3(4.36,0,-1.72)
	var size := Vector2(1.36,.956) if two_booths else Vector2(1.78,1.25)
	var width := 3.13 if two_booths else 2.07
	var screen_y := 2.52 if two_booths else 2.064
	var title_y := screen_y + size.y*.5 + .231
	art.at(center,-PI/2)
	for side in [-1,1]:
		art.box(Vector3(side*.68,3.22,0),Vector3(.036,.48,.036),Art.METAL)
	art.box(Vector3(0,screen_y+.206,0),Vector3(width,size.y+.52,.13),Art.INK)
	art.box(Vector3(0,title_y,.07),Vector3(width-.04,.36,.03),accent)
	art.sign_text(Vector3(0,title_y,.09),title,.109,Art.INK,true)
	for i in feeds.size():
		var offset := (i-.5)*1.4 if two_booths else 0.0
		_screen(feeds[i],center+Vector3(-.07,screen_y,offset),size)
	var pitch := (size.y+.05)/20
	for side in [-1,1]:
		for step in 20:
			art.box(Vector3(side*(width*.5-.08),screen_y+pitch*(step-9.5),.071),
					Vector3(.064,pitch-.001,.01),Art.WHITE if step%2 else Art.INK)
		art.box(Vector3(side*(width*.5-.045),screen_y,.071),Vector3(.018,size.y+.04,.01),accent)


func _process(delta: float):
	if not _live:
		if _actors.size() < _booked:
			_seat_next()
		else:
			set_process(false)
		return
	_time += delta
	_frame += delta
	# Limit the offscreen CRTs to 15 Hz even on 120 Hz devices.
	if _frame >= 1.0/15:
		var finished := true
		for game in _feeds:
			game.advance(minf(_frame,.15),_heat)
			game.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
			finished = finished and game.race != Broadcast.Race.RUNNING
		if finished:
			_rest += _frame
			if _rest >= 1.5:
				_rest = 0
				_heat += 1
				for game in _feeds:
					game.reset_lap()
		_frame = 0
	for i in _actors.size():
		_actors[i].reduced_motion = reduced_motion
		if i < _feeds.size():
			_actors[i].drive(delta)
		else:
			var wave := maxf(0,sin(_time*2.28-i*.66))
			_actors[i].watch(delta,0.0 if reduced_motion else wave*wave*wave)
