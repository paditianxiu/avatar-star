extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_verify")

func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL " + description)

func _verify() -> void:
	root.size = Vector2i(1600, 1200)
	var scene = load("res://main.tscn").instantiate()
	scene.database_path_override = "res://artifacts/verify-motion.sqlite3"
	root.add_child(scene)
	await process_frame
	var creation = scene.character_creation
	for class_index in range(4):
		scene.selected_index = class_index
		scene._open_character_creation()
		for gender in [1, 2]:
			creation._select_body_type(gender)
			var preview = creation.avatar_preview
			preview.equip_weapon("", false)
			var camera: Camera3D = creation.viewport.get_camera_3d()
			var camera_width: float = camera.size
			var screen_scale: float = creation.viewport_container.size.x / camera_width
			_check(is_equal_approx(screen_scale, creation.PREVIEW_PIXELS_PER_UNIT), "preview preserves original character display size")
			_check(preview.skeleton.get_bone_count() == 68, "original avatar skeleton imported")
			var body = preview.character_root.find_child("body_surface", true, false)
			_check(body.skin != null, "body uses skin weights")
			_check(preview.animation_player.current_animation == "idle", "unarmed idle selected")
			_check(preview.animation_player.get_animation("idle").loop_mode == Animation.LOOP_LINEAR, "idle loops")
			var wrist: int = preview.skeleton.find_bone("wrist_r")
			var head: int = preview.skeleton.find_bone("head")
			preview.animation_player.stop()
			preview.animation_player.play("idle", 0.0)
			preview.animation_player.advance(0.0)
			var rest: Transform3D = preview.skeleton.get_bone_global_pose(wrist)
			preview.animation_player.advance(1.1)
			_check(not rest.is_equal_approx(preview.skeleton.get_bone_global_pose(wrist)), "idle moves arm bones")
			var attachment = preview.skeleton.find_child("FaceAttachment", false, false)
			_check(attachment.bone_name == "head", "face follows animated head")
			for weapon_index in range(3):
				creation._select_weapon(weapon_index, false)
				var name: String = preview.equipped_weapon
				_check(is_equal_approx(camera.size, camera_width), "weapon selection preserves camera scale")
				_check(preview.weapon_root.get_meta("source_scene").ends_with(name + ".gltf"), "weapon uses original imported scene")
				_check(preview.weapon_attachment.bone_name == "handweapon_r", "weapon follows original hand socket")
				var parts = preview.weapon_root.find_children("OriginalWeapon_*", "MeshInstance3D", true, false)
				_check(parts.size() > 0, "original weapon has mesh surfaces")
				for part in parts:
					_check(part.mesh is ArrayMesh and part.skin != null, "original skinned weapon mesh replaces primitive")
					var material = part.mesh.surface_get_material(0)
					_check(material is StandardMaterial3D and material.albedo_texture != null, "weapon has source texture")
				_check(preview.animation_player.current_animation == name + "_hold", "weapon chooses matching hold animation")
				preview.animation_player.advance(0.25)
				var held: Transform3D = preview.skeleton.get_bone_global_pose(wrist)
				_check(not rest.is_equal_approx(held), "holding changes arm pose")
				preview.animation_player.advance(1.2)
				_check(not held.is_equal_approx(preview.skeleton.get_bone_global_pose(wrist)), "hold animation moves bones")
				creation._select_weapon(weapon_index, true)
				_check(preview.animation_player.current_animation == name + "_equip", "click plays original equip animation")
				# Finish the one-shot through the mixer, exercising the real signal.
				var duration: float = preview.animation_player.current_animation_length
				preview.animation_player.advance(duration + 0.1)
				await process_frame
				_check(is_equal_approx(camera.size, camera_width), "equip animation preserves camera scale")
				_check(preview.animation_player.current_animation == name + "_hold", "equip transitions to held idle")
				if is_instance_valid(preview.weapon_animation_player):
					_check(preview.weapon_animation_player.current_animation == "hold", "weapon and character enter held idle together")
				var socket: int = preview.skeleton.find_bone("handweapon_r")
				_check(preview.weapon_attachment.transform.is_equal_approx(preview.skeleton.get_bone_global_pose(socket)), "weapon stays on animated hand socket")
				_check(preview.animation_player.get_animation(name + "_hold").loop_mode == Animation.LOOP_LINEAR, "weapon hold loops")
				_check(preview.skeleton.get_bone_global_pose(head).origin.is_finite(), "animated skeleton remains finite")
			var retained: String = preview.equipped_weapon
			preview.set_body_type(3 - gender, false)
			_check(preview.equipped_weapon == retained and is_instance_valid(preview.weapon_root), "gender rebuild retains weapon")
			_check(preview.animation_player.current_animation == retained + "_hold", "gender rebuild retains held idle")
			preview.set_body_type(gender, false)
			print("MOTION VERIFIED ", preview.profile["model"])
	creation.close()
	_check(not creation.avatar_preview.animation_player.active and not creation.avatar_preview.weapon_animation_player.active, "close pauses both animation players")
	creation.open(0)
	_check(creation.avatar_preview.animation_player.active, "reopen resumes animation")
	print("AVATAR MOTION CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
