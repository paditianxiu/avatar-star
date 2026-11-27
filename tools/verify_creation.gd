extends SceneTree

var failures := 0
var completed_count := 0


func _initialize() -> void:
	call_deferred("_verify")


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL " + description)


func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event)
		await process_frame


func _verify() -> void:
	root.size = Vector2i(1600, 1200)
	var scene = load("res://main.tscn").instantiate()
	scene.database_path_override = "res://artifacts/verify-creation.sqlite3"
	root.add_child(scene)
	await create_timer(0.1).timeout
	var creation = scene.character_creation
	creation.completed.connect(func(_name: String) -> void: completed_count += 1)
	# Run with --database=res://artifacts/verify-creation.sqlite3.
	for old in scene.player_store.characters():
		scene.player_store.delete_character(int(old.id))
	for class_index in range(4):
		scene.selected_index = class_index
		scene._open_character_creation()
		await create_timer(0.8).timeout
		creation.name_edit.text = "测试角色"
		for gender in [1, 2]:
			if not creation.is_open():
				scene._open_character_creation()
				await create_timer(0.7).timeout
				creation.name_edit.text = "测试角色"
			await _click(creation.body_buttons[gender - 1])
			var preview = creation.avatar_preview
			_check(creation.body_type == gender, "gender button receives mouse input")
			_check(preview.profile["gender"] == ("male" if gender == 1 else "female"), "gender selects correct profile")
			_check(preview.character_root.find_child("ImportedAvatar", true, false) != null, "profile has imported geometry")
			_check(creation.name_edit.text == "测试角色", "gender retains entered name")
			for row in range(4):
				var key: String = creation.APPEARANCE_KEYS[row]
				var count: int = preview.get_variant_count(key)
				_check(creation.appearance_buttons[row * 2].disabled == (count <= 1), "left arrow enabled state")
				_check(creation.appearance_buttons[row * 2 + 1].disabled == (count <= 1), "right arrow enabled state")
				if count == 0:
					_check(creation.appearance_value_labels[row].text == "0", "unsupported face part shows zero")
					creation._cycle_appearance(row, 1)
					_check(creation.appearance[key] == 0, "unsupported part stays unchanged")
					continue
				if count > 1:
					await _click(creation.appearance_buttons[row * 2 + 1])
					_check(creation.appearance[key] == 1, "appearance arrow receives mouse input")
					creation._cycle_appearance(row, -1)
					creation._cycle_appearance(row, -1)
					_check(creation.appearance[key] == count - 1, "previous wraps to last option")
					creation._cycle_appearance(row, 1)
					_check(creation.appearance[key] == 0, "next wraps to first option")
				for variant in range(count):
					creation.appearance[key] = variant
					creation._apply_appearance(false)
					if key == "headwear":
						var prefix := "headwear_" if preview.character_key == "biochemist" else "hair_"
						var mesh = preview.character_root.find_child(prefix + str(variant), true, false)
						_check(mesh != null and mesh.visible and mesh.scale.x > 0, "selected headwear has visible geometry")
					elif key == "eyes":
						_check(preview.eye_material.albedo_texture.resource_path.ends_with(preview.profile["eyes"][variant] + "_eye.png"), "eye option changes texture")
					elif key == "mouth":
						_check(preview.mouth_material.albedo_texture.resource_path.ends_with(preview.profile["mouths"][variant] + "_mouth.png"), "mouth option changes texture")
					elif key == "accessory":
						var visible_parts := 0
						for part in preview.character_root.find_children("accessory_*", "MeshInstance3D", true, false):
							if part.visible:
								visible_parts += 1
								_check(int(str(part.name).get_slice("_", 1)) == variant, "only selected accessories visible")
						_check((visible_parts == 0) == (variant == count - 1), "accessory options include visible equipment and none")
			for weapon in range(3):
				creation._select_weapon(weapon, false)
				_check(preview.equipped_weapon == creation.weapon_paths[weapon], "weapon selection updates preview")
			creation._complete_creation()
			var records: Array = scene.player_store.characters()
			_check(records.size() == 1, "created character saved in SQLite")
			var saved: Dictionary = records[0] if not records.is_empty() else {}
			_check(int(saved.get("body_type", 0)) == gender, "saved gender")
			for key in creation.APPEARANCE_KEYS:
				_check(saved.get(key) == creation.appearance[key], "saved appearance " + key)
			if not saved.is_empty():
				scene.player_store.delete_character(int(saved.id))
			print("VERIFIED ", preview.profile["model"], " counts=", [preview.get_variant_count("headwear"), preview.get_variant_count("eyes"), preview.get_variant_count("mouth"), preview.get_variant_count("accessory")])
	_check(completed_count == 8, "all eight profiles completed")
	creation.name_edit.text = "短"
	creation._complete_creation()
	_check(completed_count == 8, "invalid name blocks completion")
	creation.close()
	await create_timer(0.3).timeout
	_check(not creation.visible and not creation.avatar_preview.active, "back closes and pauses preview")
	_check(creation.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "closed viewport stops rendering")
	creation.open(0)
	_check(creation.name_edit.text.is_empty() and creation.body_type == 1, "reopening resets creation state")
	print("CREATION CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	scene.queue_free()
	await process_frame
	await process_frame
	call_deferred("quit", 0 if failures == 0 else 1)
