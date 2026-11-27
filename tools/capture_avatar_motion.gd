extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.size = Vector2i(1600, 1200)
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene._open_character_creation()
	await create_timer(0.7).timeout
	var creation = scene.character_creation
	var preview = creation.avatar_preview
	var directory := ProjectSettings.globalize_path("res://artifacts/motion-frames")
	DirAccess.make_dir_recursive_absolute(directory)
	FileAccess.open(directory + "/.gdignore", FileAccess.WRITE).close()
	for mode in ["idle", "equip"]:
		preview.equip_weapon("" if mode == "idle" else "smg", false)
		preview.animation_player.stop()
		preview.animation_player.play("idle" if mode == "idle" else "smg_equip", 0.0)
		if mode == "equip":
			preview.weapon_animation_player.stop()
			preview.weapon_animation_player.play("equip", 0.0)
		var count := 60 if mode == "idle" else 108
		# Sample actual imported bone tracks at 24 FPS for the preview GIF.
		preview.animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if is_instance_valid(preview.weapon_animation_player):
			preview.weapon_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for frame in range(count):
			preview.animation_player.advance(1.0 / 24.0)
			if is_instance_valid(preview.weapon_animation_player):
				preview.weapon_animation_player.advance(1.0 / 24.0)
			await RenderingServer.frame_post_draw
			creation.viewport.get_texture().get_image().save_png(directory + "/%s-%03d.png" % [mode, frame])
		print("MOTION CAPTURED ", mode, " frames=", count)
	scene.queue_free()
	await process_frame
	quit()
