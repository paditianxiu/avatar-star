extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.3).timeout
	scene.character_creation.open(0)
	await create_timer(0.6).timeout
	var preview = scene.character_creation.avatar_preview
	for name in ["body_skin", "body_trousers", "body_shoes", "body_gloves", "head_skin", "hair", "headwear_0"]:
		var node = preview.character_root.find_child(name, true, false)
		if node: node.visible = false
	var outer = preview.character_root.find_child("body_outerwear", true, false) as MeshInstance3D
	var mat = outer.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.albedo_color = Color.WHITE
	outer.material_override = mat
	var image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	image.save_png(ProjectSettings.globalize_path("res://artifacts/model-outerwear-opaque.png"))
	quit()
