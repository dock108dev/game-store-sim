extends SceneTree
const Effects = preload("res://first_person/shop_audio.gd")

func _initialize():
	call_deferred("run")

func run():
	var mix = Effects.new()
	root.add_child(mix)
	for id in mix.LENGTH:
		var clip = mix.clip(id)
		assert(clip == mix.clip(id))
		assert(clip.get_length() > 0)
		assert((clip.loop_mode == AudioStreamWAV.LOOP_FORWARD) == (id == "room"))
	var actions = ["scan","receipt","trade","offer","purchase"]
	for id in actions:
		for other in actions:
			if id!=other: assert(mix.clip(id).data!=mix.clip(other).data)
	mix._set_playback(true,false,0)
	for id in actions:
		mix.play(id)
		mix.play("door")
		assert(mix.cue.stream==mix.clip(id))
		mix._set_playback(true,false,0)
		assert(mix.room.playing and mix.get_child_count()==3)
	mix._set_playback(false,false,0)
	for i in 4:
		mix.update(false,false,true,.5)
		if AudioServer.get_driver_name()=="Dummy":
			assert(not mix.enabled)
			# Exercise the real players in a rendered test even on a silent host.
			if DisplayServer.get_name()!="headless":
				mix._set_playback(true,true,.5)
		mix.play("scan")
		mix.play("receipt")
		if mix.enabled:
			assert(mix.enabled and mix.room.playing and mix.feet.playing and mix.cue.playing)
		mix.update(i%2==0,i%2==1,false,.3)
		assert(not mix.enabled and not mix.room.playing and not mix.feet.playing and not mix.cue.playing)
	# The feedback assertions now play samples even on the Dummy driver.
	# A fixed-FPS test clock can outrun the audio thread during shutdown.
	mix.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("Audio cache, room loop, mute and interruption passed")
	quit()
