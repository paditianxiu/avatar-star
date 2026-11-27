extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = Vector2i(1600, 1200)
	var scene = load("res://main.tscn").instantiate()
	scene.database_path_override = "res://artifacts/capture-shield.sqlite3"
	root.add_child(scene)
	scene._open_character_creation()
	await create_timer(0.7).timeout
	var preview = scene.character_creation.avatar_preview
	preview.equip_weapon("shield_47", false)
	preview.animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	preview.weapon_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var suffix := "before" if OS.get_cmdline_user_args().has("--before") else "fixed"
	# The original menu clip alternates side carry and front guard poses.
	for mode in ["hold", "equip"]:
		for sample in [0.0, 0.25, 0.5, 0.75]:
			preview.animation_player.play("shield_47_" + mode, 0.0)
			preview.weapon_animation_player.play(mode, 0.0)
			preview.animation_player.seek(sample, true)
			preview.weapon_animation_player.seek(sample, true)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			scene.character_creation.viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/shield-%s-%s-%.2f.png" % [suffix, mode, sample]))
	print("SHIELD CAPTURED ", suffix)
	scene.queue_free()
	await process_frame
	quit()
