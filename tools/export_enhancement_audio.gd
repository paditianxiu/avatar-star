extends SceneTree


func _initialize() -> void:
	for name in ["upgrade", "upgraded"]:
		var source := "C:/Game/Remake-Game/game-source/AvatarStar_cache/audio/wav/ui/%s.wav" % name
		var stream := AudioStreamWAV.load_from_file(source)
		if stream == null or ResourceSaver.save(stream, "res://assets/audio/ui/enhancement_%s.res" % name) != OK:
			push_error("Could not export enhancement sound " + name)
			quit(1)
			return
	print("ENHANCEMENT AUDIO EXPORTED")
	quit()
