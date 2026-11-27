extends SceneTree

const Battle = preload("res://scripts/battle_session.gd")
var failures := 0
var battle: Node3D


func _initialize() -> void:
	call_deferred("_verify")


func check(value: bool, message: String) -> void:
	if value:
		print("PASS ", message)
	else:
		failures += 1
		push_error(message)


func select(slot: int) -> void:
	battle.select_weapon(slot)
	while battle.player.avatar.is_switching():
		await physics_frame
	await physics_frame
	await process_frame


func _verify() -> void:
	create_timer(55).timeout.connect(func(): push_error("Background reload timeout"); quit(1))
	var inventory: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/weapon_inventory.json"))
	var equipment := []
	for id in ["machinegun_01", "pistol_01", "shield_01"]:
		equipment.append(inventory.filter(func(item): return item.id == id)[0])
	battle = Battle.new()
	root.add_child(battle)
	battle.start({"class": "guardian", "body_type": 1, "name": "换弹验证", "headwear": 0, "eyes": 0, "mouth": 0, "accessory": 0}, {"map": {"id": "level11"}, "settings_path": "res://artifacts/verify-battle-reload.cfg"}, equipment)
	await battle.loaded
	battle.set_paused(false)
	var player = battle.player
	player.use_movement_override = true
	player.movement_override = Vector2.ZERO
	battle.ammo[0] = 17
	battle.ammo[1] = 7
	battle.reload_weapon()
	var original_duration: float = battle.reload_duration
	var original_audio: AudioStreamPlayer = battle.reload_audio
	var original_stream: AudioStream = original_audio.stream
	await create_timer(0.2).timeout
	var remaining: float = battle.reload_time
	await select(1)
	check(battle.reload_times[0] > 0 and battle.reload_times[0] < remaining, "switching away keeps original reload clock running")
	check(battle.ammo[0] == 17 and battle.ammo[1] == 7, "switching never transfers ammunition between weapons")
	check(battle.reload_time == 0 and not battle.hud.reload_visible, "loaded second gun does not inherit first reload or crosshair")
	var shots: int = battle.shots_fired
	battle.cooldown = 0
	battle.attack()
	check(battle.shots_fired == shots + 1 and battle.ammo[1] == 6, "second weapon fires normally while first reloads in background")
	battle.reload_weapon()
	check(battle.reload_times[0] > 0 and battle.reload_times[1] > 0, "two guns can reload independently at once")
	check(battle.reload_audio != original_audio and original_audio.stream == original_stream, "second reload uses separate sound without restarting first")
	await select(0)
	check(battle.reload_time > 0 and battle.reload_duration == original_duration and battle.reload_time < remaining, "switching back preserves original duration and elapsed progress")
	check(player.avatar.animation_player.current_animation == "combat/reload", "returning after draw resumes unfinished reload animation")
	var elapsed: float = battle.reload_duration - battle.reload_time
	check(absf(player.avatar.animation_player.current_animation_position - elapsed) < 0.1, "reload animation seeks to actual elapsed time instead of restarting")
	check(battle.hud.reload_visible and absf(battle.hud.reload_fraction - elapsed / original_duration) < 0.05, "crosshair shows returning weapon real reload progress")
	remaining = battle.reload_time
	battle.reload_weapon()
	check(battle.reload_time == remaining, "pressing R after switching back does not reset reload")
	shots = battle.shots_fired
	battle.attack()
	check(battle.shots_fired == shots and battle.ammo[0] == 17, "unfinished returning weapon still blocks firing")
	var audible_reload_players: Array[AudioStreamPlayer] = battle.reload_players.filter(func(audio): return audio.playing)
	battle.set_paused(true)
	var times_before: Array[float] = battle.reload_times.duplicate()
	await create_timer(0.2).timeout
	check(battle.reload_times == times_before, "pause freezes every background reload clock")
	check(audible_reload_players.all(func(audio): return audio.stream_paused), "pause freezes every playing background reload sound")
	battle.set_paused(false)
	await create_timer(battle.reload_times[1] + 0.08).timeout
	check(battle.ammo[1] == 12 and battle.ammo[0] == 17 and battle.reload_times[0] > 0, "shorter background reload fills only its own magazine")
	await create_timer(battle.reload_times[0] + 0.1).timeout
	check(battle.ammo[0] == 80 and battle.ammo[1] == 12 and not battle.hud.reload_visible, "both reloads finish at independent deadlines")
	await select(1)
	battle.ammo[1] = 4
	battle.reload_weapon()
	await create_timer(1.4).timeout
	await select(0)
	check(battle.ammo[1] == 12, "background reload can finish during another weapon draw")
	await select(1)
	check(battle.reload_time == 0 and player.avatar.animation_player.current_animation == "combat/idle", "returning to completed reload does not replay animation")
	await select(0)
	battle.ammo[0] = 1
	battle.cooldown = 0
	battle.attack()
	await create_timer(0.15).timeout
	check(battle.ammo[0] == 0 and battle.reload_time > 0, "last bullet still automatically reloads")
	await select(2)
	check(battle.reload_time == 0 and not battle.hud.reload_visible and battle.reload_times[0] > 0, "shield remains usable while automatic gun reload continues")
	battle.cooldown = 0
	battle.attack()
	check(battle.melee_stage == 1 and battle.ammo[2] == 1, "melee strike is not blocked by another slot reload")
	await create_timer(battle.reload_times[0] + 0.1).timeout
	check(battle.ammo[0] == 80 and battle.ammo[2] == 1, "automatic reload completes in background without changing shield")
	await select(0)
	battle.ammo[0] = 10
	battle.reload_weapon()
	await select(1)
	battle.ammo[1] = 5
	battle.reload_weapon()
	check(battle.reload_times[0] > 0 and battle.reload_times[1] > 0, "both reloads active before leaving map")
	battle._leave()
	check(battle.reload_times.all(func(time): return time == 0.0) and battle.reload_players.all(func(audio): return not audio.playing), "leaving clears all background reloads and sounds")
	battle.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	print("BATTLE BACKGROUND RELOAD ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
