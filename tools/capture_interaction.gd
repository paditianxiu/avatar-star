extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.8).timeout
	var creation = scene.character_creation
	creation._cycle_appearance(0, 1)
	await create_timer(0.12).timeout
	creation._cycle_appearance(1, 1)
	await create_timer(0.12).timeout
	creation._cycle_appearance(2, 1)
	await create_timer(0.12).timeout
	creation._cycle_appearance(3, 1)
	await create_timer(0.35).timeout
	creation._select_weapon(0, true)
	await create_timer(0.24).timeout
	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	image.save_png(ProjectSettings.globalize_path("res://artifacts/creation-interaction.png"))
	quit()
