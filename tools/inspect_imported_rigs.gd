extends SceneTree

func _initialize() -> void:
	for path in ["res://assets/models/guardian/guardian.gltf", "res://assets/models/animations/avatar_motion.gltf", "res://assets/models/weapons/smg/smg.gltf"]:
		var scene = load(path).instantiate()
		root.add_child(scene)
		print("SCENE ", path)
		for node in scene.find_children("*", "Skeleton3D", true, false):
			print("RIG ", scene.get_path_to(node), " bones=", node.get_bone_count())
			for bone in ["head", "wrist_r", "handweapon_r"]:
				var index = node.find_bone(bone)
				if index >= 0:
					print(bone, " ", node.get_bone_global_rest(index))
		for player in scene.find_children("*", "AnimationPlayer", true, false):
			print("PLAYER ", scene.get_path_to(player), " root=", player.root_node, " clips=", player.get_animation_list())
			var clip = player.get_animation(player.get_animation_list()[0])
			for i in range(mini(6, clip.get_track_count())):
				print("TRACK ", clip.track_get_path(i))
		scene.free()
	quit()
