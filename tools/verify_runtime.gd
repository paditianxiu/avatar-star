extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.4).timeout
	var creation = scene.character_creation
	for class_index in range(4):
		creation.open(class_index)
		await create_timer(0.35).timeout
		var preview = creation.avatar_preview
		var head = preview.skeleton.find_bone("head")
		var first_pose = preview.skeleton.get_bone_global_pose(head)
		await create_timer(0.25).timeout
		var second_pose = preview.skeleton.get_bone_global_pose(head)
		preview.set_headwear(1, true)
		preview.set_eyes(1, true)
		preview.set_mouth(1, true)
		preview.set_accessory(1, true)
		await create_timer(0.25).timeout
		creation._select_weapon(0, true)
		await create_timer(0.2).timeout
		print("CHECK class=", class_index, " eye=", preview.eye_left != null, " weapon=", preview.equipped_weapon, " idle_moves_bones=", not first_pose.is_equal_approx(second_pose), " nodes=", preview.character_root.get_child_count())
	quit()
