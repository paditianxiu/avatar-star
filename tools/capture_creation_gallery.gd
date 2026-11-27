extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var creation = scene.character_creation
	for class_index in range(4):
		scene.selected_index = class_index
		scene._open_character_creation()
		for gender in [1, 2]:
			creation._select_body_type(gender)
			await create_timer(0.85).timeout
			await RenderingServer.frame_post_draw
			var path := "res://docs/screenshots/creation-%s-%s.png" % [scene.CLASSES[class_index]["key"], "male" if gender == 1 else "female"]
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
			print("CAPTURE ", path)
	scene.queue_free()
	await process_frame
	call_deferred("quit")
