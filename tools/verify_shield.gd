extends SceneTree

const Preview = preload("res://scripts/avatar_preview.gd")
# Godot optimizes the independently imported tracks. Allow less than a
# centimetre at fast equip turns; a doubled hand transform misses by metres.
const POSITION_TOLERANCE := 0.01
var failures := 0
var samples := 0
var largest_position_error := 0.0


func _initialize() -> void:
	call_deferred("_verify")


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)


func _check_grips(preview, weapon_skeleton: Skeleton3D, description: String) -> void:
	for side in ["L", "R"]:
		var hand: Transform3D = preview.skeleton.global_transform * preview.skeleton.get_bone_global_pose(preview.skeleton.find_bone("handweapon_" + side.to_lower()))
		var grip: Transform3D = weapon_skeleton.global_transform * weapon_skeleton.get_bone_global_pose(weapon_skeleton.find_bone("prop_" + side))
		var error := hand.origin.distance_to(grip.origin)
		largest_position_error = maxf(largest_position_error, error)
		_check(error < POSITION_TOLERANCE, description + " " + side + " hand position error=%.6f times=%.4f/%.4f" % [error, preview.animation_player.current_animation_position, preview.weapon_animation_player.current_animation_position])
		_check(hand.basis.x.distance_to(grip.basis.x) < 0.008 and hand.basis.y.distance_to(grip.basis.y) < 0.008, description + " " + side + " hand orientation")
		samples += 1


func _verify() -> void:
	var preview = Preview.new()
	root.add_child(preview)
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/weapons/catalog.json"))
	var count := 0
	for character in ["guardian", "assassin", "gunner", "biochemist"]:
		for gender in [1, 2]:
			preview.configure(character, gender)
			preview.model_tween.kill()
			preview.visual_root.scale = Vector3.ONE
			preview.visual_root.rotation = Vector3.ZERO
			preview.animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			for key in catalog:
				if catalog[key].get("family") != "shield":
					continue
				preview.equip_weapon(key, false)
				_check(preview.weapon_attachment.bone_name == "root", key + " avoids applying right-hand pose twice")
				var weapon_skeleton: Skeleton3D = preview.weapon_root.find_child("Skeleton3D", true, false)
				_check(weapon_skeleton != null, key + " source weapon rig exists")
				_check(preview.weapon_root.find_children("OriginalWeapon_rvl_*", "MeshInstance3D", true, false).size() > 0, key + " has shield mesh")
				_check(preview.weapon_root.find_children("OriginalWeapon_rvr_*", "MeshInstance3D", true, false).size() > 0, key + " has right-hand weapon mesh")
				preview.weapon_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				for mode in ["hold", "equip"]:
					var clip: String = preview._weapon_motion_key() + "_" + mode
					preview.animation_player.play(clip, 0.0)
					preview.weapon_animation_player.play(mode, 0.0)
					var duration: float = preview.animation_player.get_animation(clip).length
					_check(absf(duration - preview.weapon_animation_player.get_animation(mode).length) < 0.002, key + " " + mode + " matching animation duration")
					for fraction in [0.0, 0.17, 0.39, 0.71, 0.97]:
						preview.animation_player.seek(duration * fraction, true)
						preview.weapon_animation_player.seek(duration * fraction, true)
						await process_frame
						_check_grips(preview, weapon_skeleton, "%s %s/%d %s %.2f" % [key, character, gender, mode, fraction])
				_check(preview.visual_root.scale.is_equal_approx(Vector3.ONE), key + " preserves character scale")
				preview.equip_weapon(key, true)
				preview.animation_player.advance(preview.animation_player.current_animation_length + 0.01)
				await process_frame
				_check(preview.animation_player.current_animation.ends_with("_hold") and preview.weapon_animation_player.current_animation == "hold", key + " equip finishes into paired hold")
				count += 1
			print("SHIELDS VERIFIED ", character, " gender=", gender)
	# Exercise the real engine clock, not only seeked animation samples.
	preview.configure("guardian", 1)
	preview.model_tween.kill()
	preview.visual_root.scale = Vector3.ONE
	preview.visual_root.rotation = Vector3.ZERO
	preview.equip_weapon("smg", false)
	await process_frame
	preview.equip_weapon("shield_47", true)
	var live_rig: Skeleton3D = preview.weapon_root.find_child("Skeleton3D", true, false)
	for frame in range(150):
		await process_frame
		_check_grips(preview, live_rig, "live equip/hold frame %d" % frame)
	preview.set_active(false)
	_check(not preview.animation_player.active and not preview.weapon_animation_player.active, "hidden preview pauses both shield rigs")
	preview.set_active(true)
	preview.set_body_type(2, false)
	_check(preview.equipped_weapon == "shield_47" and preview.weapon_attachment.bone_name == "root", "gender rebuild retains paired shield attachment")
	_check(preview.skeleton.find_children("WeaponAttachment", "BoneAttachment3D", true, false).size() == 1, "gender rebuild leaves one attachment")
	preview.equip_weapon("pistol", false)
	_check(preview.weapon_attachment.bone_name == "handweapon_r", "single-hand weapons retain original socket")
	preview.equip_weapon("", false)
	_check(preview.skeleton.find_children("WeaponAttachment", "BoneAttachment3D", true, false).is_empty(), "unequip removes shield rig")
	print("SHIELD CHECKS ", "PASSED" if failures == 0 else "FAILED", " variants=36 character_combinations=", count, " grip_samples=", samples, " max_position_error=", largest_position_error, " failures=", failures)
	preview.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
