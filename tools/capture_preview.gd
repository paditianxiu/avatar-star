extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(3.6).timeout
	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	image.save_png(ProjectSettings.globalize_path("res://artifacts/creation-after.png"))
	quit()
