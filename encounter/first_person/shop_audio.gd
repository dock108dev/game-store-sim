extends Node
## Original procedural sound effects. No recordings, music, microphone or external assets.
## One loop, one mechanical cue and one footstep voice, independent of game RNG.
const RATE := 12000
const LENGTH := {"room":2.0, "step":.116, "scan":.126, "receipt":.38, "door":.61,
	"receive":.38, "pick":.12, "stock":.17, "trade":.18, "offer":.24,
	"purchase":.29, "refuse":.21}
var room := AudioStreamPlayer.new()
var cue := AudioStreamPlayer.new()
var feet := AudioStreamPlayer.new()
var clips := {}
var enabled := false
var stride := 0.0

func _ready():
	for voice in [room,cue,feet]:
		add_child(voice)

func update(quiet: bool, suspended: bool, walking: bool, delta: float):
	var audible := not quiet and not suspended and DisplayServer.get_name()!="headless"
	# The driver can exist even if the host refuses to start it. Avoid queuing
	# sounds into a stale mixer. Check again after an output change or resume.
	if AudioServer.get_driver_name()=="Dummy":
		audible = false
	if OS.has_feature("macos") and AudioServer.get_time_since_last_mix()>.5:
		audible = false
	_set_playback(audible,walking,delta)

func _set_playback(audible: bool, walking: bool, delta: float):
	if audible != enabled:
		enabled = audible
		if enabled:
			room.stream = clip("room")
			room.play()
		else:
			for voice in [room,cue,feet]:
				voice.stop()
	if not enabled or not walking:
		stride = 0
		return
	stride -= delta
	if stride<=0:
		stride = .37
		feet.stream = clip("step")
		feet.play()

func play(id: String):
	# Visitors step immediately after a register action. A simultaneous
	# arrival must not cut off the scan, agreement or payment sound.
	if id=="door" and cue.playing:
		return
	if enabled and id in LENGTH:
		cue.stream = clip(id)
		cue.play()

func clip(id: String) -> AudioStreamWAV:
	if id in clips:
		return clips[id]
	var count := roundi(LENGTH[id]*RATE)
	var samples := PackedByteArray()
	samples.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 175
	var air := 0.0
	for i in count:
		var t := i/float(RATE)
		var x := i/float(count)
		var noise := rng.randf_range(-1,1)
		air = lerpf(air,noise,.13)
		var sound := 0.0
		match id:
			"room":
				# Fluorescent ballast, ventilation and a distant wash of mall noise.
				sound = .011*sin(TAU*120*t)+air*.09*(.82+.18*cos(TAU*x))
			"step":
				sound = .083*sin(TAU*(121-54*x)*t)+air*.22
			"scan":
				sound = .21*sin(TAU*1210*t)
			"receipt":
				sound = .19*noise*maxf(0,sin(TAU*23*t))+.13*sin(TAU*295*t)
			"door":
				sound = .18*sin(TAU*739*t)+.09*sin(TAU*1661*t)
			"receive":
				sound = (air*.48+noise*.09)*(.8+.2*sin(TAU*9*t))
			"pick","stock":
				var tone := 430 if id=="pick" else 285
				sound = (.19*sin(TAU*(tone-136*x)*t)+noise*.15)*pow(cos(TAU*8*t),6)
			"trade","offer","purchase","refuse":
				var pitch: float = {"trade":264,"offer":490,"purchase":850,"refuse":177}[id]
				sound = .16*sin(TAU*pitch*t)+air*.24
		var envelope := minf(1,t*480)*pow(1-x,2)
		if id=="room":
			envelope = minf(1,minf(x,1-x)*200)
		samples.encode_s16(i*2,int(clampf(sound*envelope,-.45,.45)*32766))
	var result := AudioStreamWAV.new()
	result.mix_rate = RATE
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.data = samples
	if id=="room":
		result.loop_mode = AudioStreamWAV.LOOP_FORWARD
		result.loop_end = count
	clips[id] = result
	return result
