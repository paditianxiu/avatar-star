extends SceneTree

func _initialize() -> void:
	var index := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-index="):
			index = int(arg.get_slice("=", 1))
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.4).timeout
	scene.character_creation.open(index)
	await create_timer(1.2).timeout
	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	image.save_png(ProjectSettings.globalize_path("res://artifacts/creation-class-%d.png" % index))
	quit()
