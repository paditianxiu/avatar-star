extends SceneTree

func _initialize() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await create_timer(2.4).timeout
	var creation = scene.character_creation
	for class_index in range(4):
		creation.open(class_index)
		await create_timer(0.2).timeout
		var preview = creation.avatar_preview
		for variant in range(4):
			preview.set_headwear(variant, true)
			preview.set_eyes(variant, true)
			preview.set_mouth(variant, true)
			preview.set_accessory(variant, true)
			await process_frame
		for weapon_index in range(3):
			creation._select_weapon(weapon_index, true)
			await create_timer(0.12).timeout
		print("VERIFY class=", class_index, " headwear=", preview.headwear_variant, " eyes=", preview.eye_variant, " mouth=", preview.mouth_variant, " accessory=", preview.accessory_variant, " weapon=", preview.equipped_weapon)
	quit()
