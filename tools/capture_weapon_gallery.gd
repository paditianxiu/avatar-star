extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.size = Vector2i(1600, 1200)
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var creation = scene.character_creation
	for class_index in range(4):
		scene.selected_index = class_index
		scene._open_character_creation()
		await create_timer(0.65).timeout
		var preview = creation.avatar_preview
		for gender in [1, 2]:
			creation._select_body_type(gender)
			await create_timer(0.6).timeout
			for weapon in range(3):
				creation._select_weapon(weapon, false)
				await create_timer(0.35).timeout
				preview.animation_player.seek(0.6, true)
				if preview.weapon_animation_player:
					preview.weapon_animation_player.seek(0.6, true)
				await RenderingServer.frame_post_draw
				var path := "res://docs/screenshots/weapon-%s-%s.png" % [preview.equipped_weapon, "male" if gender == 1 else "female"]
				root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
				print("CAPTURE ", path)
				if class_index == 0 and gender == 1 and weapon == 0:
					creation._select_weapon(weapon, true)
					for time in [0.0, 0.18, 0.4, 0.6]:
						preview.animation_player.seek(time, true)
						if preview.weapon_animation_player:
							preview.weapon_animation_player.seek(time, true)
						await RenderingServer.frame_post_draw
						creation.viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/weapon-equip-%.2f.png" % time))
					preview._play_weapon_motion(false)
		preview.equip_weapon("", false)
		preview.animation_player.seek(0.0, true)
		await RenderingServer.frame_post_draw
		creation.viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/idle-%d-0.png" % class_index))
		preview.animation_player.seek(1.1, true)
		await RenderingServer.frame_post_draw
		creation.viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/idle-%d-1.png" % class_index))
	print("WEAPON GALLERY COMPLETE")
	scene.queue_free()
	await process_frame
	quit()
