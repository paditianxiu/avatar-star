extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.3).timeout
	scene.character_creation.open(0)
	await create_timer(0.6).timeout
	var preview = scene.character_creation.avatar_preview
	for name in ["body_skin", "body_trousers", "body_shoes", "body_gloves"]:
		var node = preview.character_root.find_child(name, true, false)
		if node: node.visible = false
	var image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	image.save_png(ProjectSettings.globalize_path("res://artifacts/model-outerwear-only.png"))
	quit()
