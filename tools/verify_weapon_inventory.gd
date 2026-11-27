extends SceneTree

const Preview = preload("res://scripts/avatar_preview.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_verify")


func _check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)


func _verify() -> void:
	var preview = Preview.new()
	root.add_child(preview)
	preview.configure("guardian", 1)
	var inventory: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/weapon_inventory.json"))
	var count := 0
	for item in inventory:
		preview.equip_weapon(str(item.id), true)
		_check(ResourceLoader.exists(item.icon), "missing original icon " + item.id)
		_check(preview.weapon_root != null, "missing original model " + item.id)
		if preview.weapon_root == null:
			continue
		var meshes = preview.weapon_root.find_children("OriginalWeapon_*", "MeshInstance3D", true, false)
		_check(not meshes.is_empty(), "empty mesh " + item.id)
		for mesh in meshes:
			_check(mesh.mesh is ArrayMesh and mesh.skin != null, "unskinned original weapon " + item.id)
			_check(mesh.mesh.get_aabb().size.length() > 0.001, "zero-size weapon geometry " + item.id)
			var material = mesh.mesh.surface_get_material(0)
			_check(material is StandardMaterial3D and material.albedo_texture != null, "missing source texture " + item.id)
		var motion: String = preview._weapon_motion_key()
		_check(preview.animation_player.has_animation(motion + "_hold"), "missing held motion " + item.id)
		_check(preview.animation_player.has_animation(motion + "_equip"), "missing equip motion " + item.id)
		var duration: float = preview.animation_player.current_animation_length
		preview.animation_player.advance(duration + 0.1)
		await process_frame
		_check(preview.animation_player.current_animation == motion + "_hold", "equip did not transition to idle " + item.id)
		count += 1
		if count % 100 == 0:
			print("WEAPONS VERIFIED ", count)
	print("WEAPON INVENTORY CHECKS ", "PASSED" if failures == 0 else "FAILED", " count=", count, " failures=", failures)
	preview.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
