extends RefCounted
## Use the running engine's own notices. Open one license at a time on small screens.


static func show(hud, which: String):
	var list = hud.list
	if which == "Privacy & licenses":
		hud.note(list,"Your shop stays on this device.",hud.WHITE,18)
		hud.note(list,"Replay Junction saves the till, stock, visitor history, store layout and settings locally. The shop has no account, advertising or cloud sync. The shop simulates its racing crowds.")
		if OS.has_feature("web"):
			hud.note(list,"Use the same site and browser profile to resume. Clearing this site’s data removes your progress and may also clear other data on this site.")
		else:
			hud.note(list,"Optional Toast Patrol and GX Team Rally connect two players on trusted Wi-Fi. The devices share network addresses, a temporary code, game inputs and scores without encryption. Only the host records the result. No voice or chat transmission.")
			hud.note(list,"The shop keeps recovery copies alongside its save. Deleting app data can erase all of them. Your operating system may keep separate backups.")
		hud.button(list,"Godot license","page","Godot license")
		hud.button(list,"Components and credits","page","Components")
		hud.note(list,"Third-party licenses",hud.WHITE,18)
		for id in Engine.get_license_info():
			hud.button(list,id,"page","License · " + id)
	elif which == "Godot license":
		hud.note(list,Engine.get_license_text(),hud.WHITE)
	elif which == "Components":
		if OS.has_feature("ios"):
			hud.note(list,"MoltenVK · The Brenwill Workshop Ltd. and contributors · Apache-2.0",hud.WHITE)
		for component in Engine.get_copyright_info():
			hud.note(list,component.name,hud.WHITE,17)
			for part in component.parts:
				hud.note(list,"© " + "\n© ".join(part.copyright) + "\n" + part.license)
	else:
		var id = which.trim_prefix("License · ")
		hud.note(list,Engine.get_license_info().get(id,""),hud.WHITE)
