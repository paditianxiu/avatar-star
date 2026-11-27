extends SceneTree

const Battle = preload("res://scripts/battle_session.gd")
var failures := 0
var battle: Node3D
var stage_history: Array[int] = []
var capture := false


func _initialize() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	call_deferred("_verify")


func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
	else:
		print("PASS ", message)


func button(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = root.size * 0.5
	root.push_input(event)
	await physics_frame
	await process_frame


func save_frame(name: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png"))


func select(slot: int) -> void:
	battle.select_weapon(slot)
	await create_timer(battle.player.avatar.combat_action_time + 0.12).timeout
	check(not battle.player.avatar.is_switching(), "weapon draw completes before control check")


func _verify() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("This input verification requires a window to capture the mouse; run without --headless")
		quit(1)
		return
	create_timer(55).timeout.connect(func(): push_error("Battle controls test timeout"); quit(1))
	root.size = Vector2i(1600, 1200)
	var inventory: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/weapon_inventory.json"))
	var equipment := []
	for id in ["smg_01", "knives_01", "shield_01"]:
		equipment.append(inventory.filter(func(item): return item.id == id)[0])
	battle = Battle.new()
	root.add_child(battle)
	battle.start({"class": "guardian", "body_type": 1, "headwear": 0, "eyes": 0, "mouth": 0, "accessory": 0}, {"map": {"id": "level11"}}, equipment)
	await battle.loaded
	battle.set_paused(false)
	battle.melee_stage_started.connect(func(stage: int, _weapon: String): stage_history.append(stage))
	var player = battle.player
	player.use_movement_override = true
	player.movement_override = Vector2.ZERO
	check(battle.find_children("PracticeTarget", "", true, false).is_empty(), "normal map creates no practice targets")
	var source: Dictionary = player.avatar.combat_catalog.smg_01.sources
	check(str(source.idle).ends_with("stdweaponidle.anim") and str(source.aim_idle).ends_with("stdidle.anim"), "relaxed idle uses original weapon fidget, aiming keeps ready stance")
	await create_timer(0.35).timeout
	var wrist: int = player.avatar.skeleton.find_bone("wrist_r")
	var first: Transform3D = player.avatar.skeleton.get_bone_global_pose(wrist)
	var maximum_motion := 0.0
	var first_position: float = player.avatar.animation_player.current_animation_position
	await save_frame("flow-battle-idle-before")
	for index in range(10):
		await create_timer(0.25).timeout
		var current: Transform3D = player.avatar.skeleton.get_bone_global_pose(wrist)
		maximum_motion = maxf(maximum_motion, first.origin.distance_to(current.origin))
	check(maximum_motion > 0.08, "live relaxed idle visibly moves wrist by more than 8 cm")
	check(player.avatar.animation_player.current_animation_position > first_position + 1.5, "live idle progresses without being restarted by physics")
	await save_frame("flow-battle-idle-after")
	# Last bullet must reload after firing even when the trigger is released.
	battle.ammo[0] = 1
	battle.cooldown = 0
	await button(true)
	await button(false)
	await create_timer(0.2).timeout
	check(battle.ammo[0] == 0 and battle.reload_time > 0, "last bullet automatically starts reload with trigger released")
	check(player.avatar.animation_player.current_animation == "combat/reload", "automatic reload plays original character animation")
	check(battle.hud.reload_visible and battle.hud.reload_label.visible, "crosshair displays animated reload indicator")
	var fraction: float = battle.hud.reload_fraction
	var spin: float = battle.hud.reload_angle
	var remaining: float = battle.reload_time
	battle.reload_weapon()
	check(is_equal_approx(battle.reload_time, remaining), "repeated R does not restart reload")
	var shots: int = battle.shots_fired
	battle.attack()
	check(battle.shots_fired == shots and battle.ammo[0] == 0, "reload blocks firing and negative ammunition")
	await create_timer(0.3).timeout
	check(battle.hud.reload_fraction > fraction and not is_equal_approx(spin, battle.hud.reload_angle), "reload crosshair rotates and fills with real progress")
	await save_frame("flow-battle-auto-reload")
	battle.set_paused(true)
	remaining = battle.reload_time
	spin = battle.hud.reload_angle
	await create_timer(0.2).timeout
	check(is_equal_approx(remaining, battle.reload_time) and is_equal_approx(spin, battle.hud.reload_angle), "pause freezes reload timer and crosshair animation")
	battle.set_paused(false)
	await create_timer(battle.reload_time + 0.15).timeout
	check(battle.ammo[0] == 35 and not battle.hud.reload_visible and not battle.hud.reload_label.visible, "reload completion fills magazine and restores normal crosshair")
	# An empty saved slot also reloads after its draw animation.
	await select(1)
	battle.ammo[0] = 0
	await select(0)
	await create_timer(0.08).timeout
	check(battle.reload_time > 0, "selecting an empty weapon automatically reloads after draw")
	remaining = battle.reload_time
	await select(1)
	check(battle.reload_time == 0 and not battle.hud.reload_visible, "melee slot hides other weapon reload crosshair")
	check(battle.reload_times[0] < remaining, "switching away keeps previous weapon reload progressing")
	await create_timer(battle.reload_times[0] + 0.1).timeout
	check(battle.ammo[0] == 35 and battle.ammo[1] == 1, "background reload refills only its own weapon")
	# Holding left mouse must advance real, distinct original melee clips.
	for slot in [1, 2]:
		if battle.active_slot != slot:
			await select(slot)
		stage_history.clear()
		var ammo_before: int = battle.ammo[slot]
		await button(true)
		var full_cycle := 0.0
		for stage in range(1, 4):
			full_cycle += player.avatar.clip_duration("melee_%d" % stage)
		await create_timer(full_cycle + 0.12).timeout
		check(stage_history.size() >= 4 and stage_history.slice(0, 4) == [1, 2, 3, 1], str(equipment[slot].id) + " held mouse cycles three distinct stages")
		await save_frame("flow-battle-combo-" + str(equipment[slot].family))
		await button(false)
		var count := stage_history.size()
		await create_timer(player.avatar.combat_action_time + 0.15).timeout
		check(stage_history.size() == count and player.avatar.animation_player.current_animation == "combat/idle", "release finishes one strike and returns to animated idle")
		check(battle.ammo[slot] == ammo_before and battle.reload_time == 0, "melee stages consume no ammunition and never reload")
		await button(true)
		check(battle.melee_stage == 1, "new press restarts melee at stage one")
		await button(false)
		# Cancel just before the delayed strike: no stale hit can run on next gun.
		await select(0)
		check(not battle.melee_hit_pending and battle.melee_stage == 0, "weapon change cancels pending melee hit and combo")
		await select(slot)
		await button(true)
		battle.set_paused(true)
		await button(false)
		count = stage_history.size()
		remaining = battle.melee_hit_time
		await create_timer(0.15).timeout
		check(stage_history.size() == count and is_equal_approx(remaining, battle.melee_hit_time), "pause freezes melee impact and stops held combo")
		battle.set_paused(false)
		await create_timer(player.avatar.combat_action_time + 0.12).timeout
		check(stage_history.size() == count and not player.attack_held, "resume requires a fresh press instead of continuing an old hold")
	# Switching from the evaluated final strike previously exposed stale tracks.
	for slot in [1, 2, 1, 0, 2, 0]:
		battle.select_weapon(slot)
		await process_frame
	check(player.avatar.equipped_weapon == "smg_01", "rapid switching safely replaces animation and prop tracks")
	battle.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	print("BATTLE CONTROLS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
