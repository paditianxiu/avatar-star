extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	scene.character_creation.open(0)
	await create_timer(0.5).timeout
	var preview = scene.character_creation.avatar_preview
	for name in ["body_skin", "body_trousers", "body_shoes", "body_gloves"]:
		var node = preview.character_root.find_child(name, true, false)
		if node: node.visible = false
	var outer = preview.character_root.find_child("body_outerwear", true, false) as MeshInstance3D
	var base_mat = outer.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	var transforms = [
		["direct", Vector3(1,1,1), Vector3(0,0,0)],
		["flipu", Vector3(-1,1,1), Vector3(1,0,0)],
		["flipv", Vector3(1,-1,1), Vector3(0,1,0)],
		["flipuv", Vector3(-1,-1,1), Vector3(1,1,0)],
	]
	for item in transforms:
		var mat = base_mat.duplicate() as StandardMaterial3D
		mat.uv1_scale = item[1]
		mat.uv1_offset = item[2]
		outer.material_override = mat
		await create_timer(0.2).timeout
		var image = root.get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path("res://artifacts/uv-%s.png" % item[0]))
	quit()
