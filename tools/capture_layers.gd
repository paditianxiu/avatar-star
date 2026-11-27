extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	scene.character_creation.open(0)
	await create_timer(0.5).timeout
	var preview = scene.character_creation.avatar_preview
	var layers = ["body_trousers", "body_shoes", "body_outerwear", "body_gloves"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	for layer_name in layers:
		for mode in ["direct", "flipv"]:
			for name in ["body_skin", "body_trousers", "body_shoes", "body_outerwear", "body_gloves", "head_skin", "hair", "headwear_0"]:
				var node = preview.character_root.find_child(name, true, false)
				if node: node.visible = false
			var layer = preview.character_root.find_child(layer_name, true, false) as MeshInstance3D
			layer.visible = true
			var mat = layer.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
			if mode == "flipv":
				mat.uv1_scale = Vector3(1,-1,1)
				mat.uv1_offset = Vector3(0,1,0)
			layer.material_override = mat
			await create_timer(0.2).timeout
			var image = root.get_texture().get_image()
			image.save_png(ProjectSettings.globalize_path("res://artifacts/%s-%s.png" % [layer_name, mode]))
	quit()
