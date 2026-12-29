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
	assert(mix.clip("scan").data!=mix.clip("receipt").data)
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
	if DisplayServer.get_name()!="headless":
		# Allow the output thread to retire stopped samples before quitting.
		await create_timer(.3).timeout
	print("Audio cache, room loop, mute and interruption passed")
	quit()
