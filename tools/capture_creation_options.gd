extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.8).timeout
	for class_index in [0, 1, 2]:
		scene.selected_index = class_index
		scene._open_character_creation()
		await create_timer(0.8).timeout
		for variant in range(4):
			scene.character_creation.appearance["headwear"] = variant
			scene.character_creation._apply_appearance(false)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://artifacts/%s-headwear-%d.png" % [scene.CLASSES[class_index]["key"], variant]))
	scene.queue_free()
	await process_frame
	quit()
