extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.6).timeout
	var preview = scene.character_creation.avatar_preview
	print("ROOT ", preview.character_root)
	for node in preview.character_root.find_children("*", "Node3D", true, false):
		var aabb_text := ""
		if node is MeshInstance3D:
			aabb_text = str((node as MeshInstance3D).get_aabb())
		print("NODE ", node.name, " | ", node.get_class(), " | ", aabb_text)
	quit()
