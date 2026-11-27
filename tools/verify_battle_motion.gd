extends SceneTree

const Avatar = preload("res://scripts/battle_avatar.gd")
var failures := 0
var combinations := 0


func _initialize() -> void:
	call_deferred("_verify")


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)


func pose(skeleton: Skeleton3D) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for bone in ["head", "wrist_r", "wrist_l", "spine"]:
		var index := skeleton.find_bone(bone)
		if index >= 0:
			result.append(skeleton.get_bone_global_pose(index))
	return result


func advance(avatar: Node3D, delta: float) -> void:
	avatar.animation_player.advance(delta)
	if avatar.weapon_animation_player:
		avatar.weapon_animation_player.advance(delta)


func check_grips(avatar: Node3D, label: String) -> void:
	if avatar.weapon_attachment.bone_name != "root":
		return
	var prop := avatar.weapon_root.find_child("Skeleton3D", true, false) as Skeleton3D
	var root_inverse: Transform3D = avatar.skeleton.get_bone_global_pose(avatar.skeleton.find_bone("root")).affine_inverse()
	for side in ["l", "r"]:
		var hand: Transform3D = root_inverse * avatar.skeleton.get_bone_global_pose(avatar.skeleton.find_bone("handweapon_" + side))
		var grip := prop.get_bone_global_pose(prop.find_bone("prop_" + side.to_upper()))
		check(hand.origin.distance_to(grip.origin) < 0.005, label + " paired " + side + " grip follows animated hand")
		check(hand.basis.get_rotation_quaternion().angle_to(grip.basis.get_rotation_quaternion()) < 0.015, label + " paired " + side + " grip rotation follows hand")


func _verify() -> void:
	create_timer(55).timeout.connect(func(): push_error("Battle motion test timeout"); quit(1))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/weapons/catalog.json"))
	var representatives := {}
	for weapon in catalog:
		representatives[catalog[weapon].animation_set] = weapon
	for profession in ["guardian", "assassin", "gunner", "biochemist"]:
		for gender in [1, 2]:
			var avatar := Avatar.new()
			root.add_child(avatar)
			avatar.prepare({"class": profession, "body_type": gender, "headwear": 0, "eyes": 0, "mouth": 0, "accessory": 0})
			avatar.animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			for animation_set in representatives:
				var label := "%s/%s/%s" % [profession, gender, animation_set]
				var weapon: String = representatives[animation_set]
				avatar.set_weapon(weapon)
				if avatar.weapon_animation_player:
					avatar.weapon_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				check(avatar.animation_player.has_animation("combat/switch"), label + " has original switch clip")
				check(avatar.animation_player.get_animation("combat/idle").loop_mode == Animation.LOOP_LINEAR, label + " combat idle loops")
				advance(avatar, 0.2)
				var before := pose(avatar.skeleton)
				advance(avatar, 0.37)
				check(before != pose(avatar.skeleton), label + " idle animates actual bones")
				check_grips(avatar, label + " idle")
				advance(avatar, avatar.animation_player.current_animation_length + 0.2)
				check(avatar.animation_player.is_playing(), label + " idle remains active after loop")
				avatar.set_weapon(weapon, true)
				if avatar.weapon_animation_player:
					avatar.weapon_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				var duration: float = avatar.combat_action_time
				check(duration > 0.15 and avatar.is_switching(), label + " starts a timed draw")
				check(avatar.animation_player.get_animation("combat/switch").loop_mode == Animation.LOOP_NONE, label + " draw is one-shot")
				advance(avatar, duration * 0.2)
				before = pose(avatar.skeleton)
				advance(avatar, duration * 0.35)
				check(before != pose(avatar.skeleton), label + " draw moves actual bones")
				check_grips(avatar, label + " draw")
				avatar.locomotion("forward", duration * 0.5)
				check(avatar.is_switching(), label + " movement cannot interrupt draw")
				advance(avatar, duration)
				avatar.locomotion("forward", duration)
				check(not avatar.is_switching() and avatar.animation_player.current_animation == "combat/forward", label + " draw returns to current movement")
				avatar.locomotion("idle", 0.1)
				check(avatar.animation_player.current_animation == "combat/idle", label + " stop returns to idle")
				check(avatar.visual_root.scale.is_equal_approx(Vector3.ONE), label + " retains original model size")
				if str(animation_set).begins_with("knives") or str(animation_set).begins_with("shield") or str(animation_set).begins_with("stick"):
					var phase_poses := []
					for stage in range(1, 4):
						var clip := "melee_%d" % stage
						check(avatar.animation_player.has_animation("combat/" + clip), label + " has melee stage " + str(stage))
						var phase_length: float = avatar.clip_duration(clip)
						avatar.action(clip, phase_length)
						check(avatar.animation_player.get_animation("combat/" + clip).loop_mode == Animation.LOOP_NONE, label + " melee stage is one-shot")
						advance(avatar, phase_length * 0.3)
						phase_poses.append(pose(avatar.skeleton))
						check_grips(avatar, label + " stage " + str(stage))
					check(phase_poses[0] != phase_poses[1] and phase_poses[1] != phase_poses[2], label + " three phases have distinct actual poses")
				combinations += 1
				# Replacing a weapon during its draw cancels the old action.
			avatar.set_weapon("smg_01", true)
			avatar.set_weapon("shield_01", true)
			avatar.locomotion("idle", 0.02)
			check(avatar.equipped_weapon == "shield_01" and avatar.is_switching(), "rapid switch keeps newest weapon and action")
			var time_before: float = avatar.combat_action_time
			avatar.set_active(false)
			await process_frame
			check(is_equal_approx(avatar.combat_action_time, time_before) and not avatar.animation_player.active, "pause freezes draw and skeleton together")
			avatar.set_active(true)
			advance(avatar, 0.1)
			check(avatar.animation_player.active and avatar.is_switching(), "resume preserves active draw")
			avatar.free()
			print("MOTION VERIFIED ", profession, "/", gender, " sets=", representatives.size())
	print("BATTLE MOTION ", "PASSED" if failures == 0 else "FAILED", " failures=", failures, " combinations=", combinations)
	quit(0 if failures == 0 else 1)
