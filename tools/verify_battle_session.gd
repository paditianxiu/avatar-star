extends SceneTree

const Store = preload("res://scripts/player_store.gd")
const GameAudio = preload("res://scripts/game_audio.gd")
var failures := 0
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


func click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event)
		await process_frame


func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)
		await process_frame


func check_hud(hud: Control) -> void:
	var left: Rect2 = hud.health_panel.get_child(0).get_global_rect()
	var right: Rect2 = hud.ammo_panel.get_child(0).get_global_rect()
	check(is_equal_approx(left.position.y, right.position.y), "health and ammo frames have same baseline")
	check(absf(left.position.x - (root.size.x - right.end.x)) < 0.5, "health and ammo have symmetric screen margins")
	check(is_equal_approx(hud.root_ui.scale.x, hud.root_ui.scale.y), "HUD scales uniformly without oval circles")
	check(is_equal_approx(hud.health_label.global_position.y, hud.ammo_label.global_position.y), "health and ammo numbers share baseline")
	check(hud.health_label.get_global_rect().end.y < left.end.y - 12 * hud.root_ui.scale.y and hud.ammo_label.get_global_rect().end.y < right.end.y - 12 * hud.root_ui.scale.y, "health and ammo numbers fit inside lower frames")
	var heart: Rect2 = hud.health_panel.get_child(1).get_global_rect()
	var ammo: Rect2 = hud.ammo_panel.get_child(1).get_global_rect()
	check(is_equal_approx(heart.size.x, heart.size.y) and is_equal_approx(ammo.size.x, ammo.size.y), "both resource balls remain circular")
	check(is_equal_approx(heart.get_center().y, ammo.get_center().y) and is_equal_approx(heart.get_center().x, root.size.x - ammo.get_center().x), "resource ball centers are mirrored")


func damage_receiver(battle: Node3D) -> StaticBody3D:
	# Invisible damage fixture exists only in this verification process.
	var receiver := StaticBody3D.new()
	receiver.name = "TestDamageReceiver"
	receiver.collision_layer = 4
	receiver.collision_mask = 0
	receiver.set_meta("health", 10000)
	receiver.add_to_group("battle_damageable")
	var collider := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.4
	collider.shape = shape
	receiver.add_child(collider)
	battle.add_child(receiver)
	var forward := Vector3(-sin(battle.player.yaw), 0, -cos(battle.player.yaw))
	var side := Vector3(-forward.z, 0, forward.x)
	receiver.global_position = battle.spawn_point + forward * 4 - side * 1.6 + Vector3.UP
	return receiver


func _verify() -> void:
	create_timer(80).timeout.connect(func(): push_error("Battle test timeout"); quit(1))
	root.size = Vector2i(1600,1200)
	var path := "res://artifacts/verify-battle.sqlite3"
	var store = Store.new()
	check(store.open(path, false), "isolated database opens")
	for data in store.characters():
		store.delete_character(int(data.id))
	store.create_character({"name": "地图测试", "class": "guardian", "body_type": 1})
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = path
	root.add_child(main)
	await create_timer(0.8).timeout
	main._enter_lobby(main.player_store.characters()[0])
	var saved_equipment: Array = main.player_store.equipment(int(main.lobby.character.id)).duplicate(true)
	await click(main.lobby.battle_button)
	var browser = main.lobby.battle_browser
	await click(browser.practice_button)
	await click(browser.create_button)
	await click(browser.room_dialog.confirm_button)
	check(main.music_page == "room" and main.music.stream.resource_path.ends_with("theme_room.wav"), "room has dedicated music")
	await create_timer(0.2).timeout
	var room_music_position: float = main.music.get_playback_position()
	browser._confirm_room(browser.room_root.options)
	check(main.music.get_playback_position() >= room_music_position, "editing room settings does not restart music")
	check(not browser.room_root.start_button.disabled, "default clock town start is enabled")
	await click(browser.room_root.start_button)
	var battle = main.battle_session
	check(is_instance_valid(battle.loading_screen) and not battle.running, "room Start shows original loading transition")
	var loading = battle.loading_screen
	check(loading.artwork.texture.resource_path.ends_with("loading/team.png"), "loading uses supplied original team artwork")
	var runner_frame: Rect2 = loading.runner_atlas.region
	await create_timer(0.25).timeout
	check(loading.runner_atlas.region != runner_frame, "original 12-frame runner animates during map load")
	check(loading.animation_frames > 3 and loading.progress > 0.0, "loading animation receives frames while map and collision load")
	check(not battle.running and (not is_instance_valid(battle.player) or not battle.player.enabled), "player input waits for map collision and loading fade")
	check(is_equal_approx(loading.canvas.scale.x, loading.canvas.scale.y), "loading artwork keeps original aspect ratio")
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/flow-battle-loading.png"))
	if not battle.running:
		await battle.loaded
	await create_timer(0.8).timeout
	# Desktop focus may move during automated capture; explicitly resume this test.
	battle.set_paused(false)
	check(main.screen == "battle" and battle.map_data.id == "level11", "room Start enters chosen original map")
	check(main.music_page == "battle" and main.music.stream.resource_path.ends_with("theme_battle.wav"), "battle starts dedicated music")
	check(battle.ambience_audio.playing and battle.ambience_audio.bus == "Ambience" and battle.ambience_audio.stream.resource_path.ends_with("ambience_day.wav"), "map plays original ambience on separate bus")
	check_hud(battle.hud)
	check(not main.ui_root.visible and not main.background.visible, "lobby and background hidden during battle")
	check(battle.collision_count > 50, "original map meshes have collision bodies")
	var player = battle.player
	print("SPAWN ", battle.spawn_point, " floor ", player.is_on_floor())
	check(battle.find_children("PracticeTarget", "", true, false).is_empty(), "map has no practice targets")
	check(player.is_on_floor(), "player stands on original map ground")
	check(player.avatar.visual_root.scale.is_equal_approx(Vector3.ONE), "original character scale retained")
	check(player.avatar.animation_player.current_animation == "combat/idle", "original combat idle plays")
	var wrist: int = player.avatar.skeleton.find_bone("wrist_r")
	var idle_pose: Transform3D = player.avatar.skeleton.get_bone_global_pose(wrist)
	await create_timer(0.35).timeout
	check(not idle_pose.is_equal_approx(player.avatar.skeleton.get_bone_global_pose(wrist)), "live idle changes character arm bones")
	var position_before: Vector3 = player.position
	player.use_movement_override = true
	player.movement_override = Vector2(0,-1)
	await create_timer(0.65).timeout
	check(player.position.distance_to(position_before) > 0.6, "WASD movement crosses actual map")
	check(player.avatar.animation_player.current_animation == "combat/forward", "moving uses original run animation")
	player.movement_override = Vector2.ZERO
	player.position = battle.spawn_point
	await create_timer(0.3).timeout
	var jump_base: float = player.position.y
	await key(KEY_SPACE)
	await create_timer(0.2).timeout
	check(player.position.y > jump_base + 0.5, "Space jumps with gravity")
	await create_timer(1.1).timeout
	check(player.is_on_floor(), "jump lands on collision ground")
	# Probe a real nearby wall, then push the capsule into it.
	var wall_found := false
	for i in range(32):
		var direction := Vector3(cos(i * TAU / 32),0,sin(i * TAU / 32))
		var origin: Vector3 = battle.spawn_point + Vector3.UP * 0.6
		var wall: Dictionary = battle.ray(origin, origin + direction * 10, 1)
		if wall.is_empty() or absf(wall.normal.y) > 0.2 or wall.position.distance_to(origin) < 1.0:
			continue
		player.position = wall.position - direction * 0.65 - Vector3.UP * 0.6
		player.yaw = atan2(-direction.x, -direction.z)
		player._update_look()
		player.movement_override = Vector2(0,-1)
		var before: Vector3 = player.position
		await create_timer(0.7).timeout
		check((player.position - before).dot(direction) < 0.7, "wall collision prevents passing through buildings")
		wall_found = true
		break
	check(wall_found, "test found an actual map wall")
	player.movement_override = Vector2.ZERO
	player.position = battle.spawn_point
	player.yaw = atan2(battle.spawn_point.x, battle.spawn_point.z)
	player._update_look()
	await create_timer(0.3).timeout
	var receiver := damage_receiver(battle)
	await physics_frame
	await physics_frame
	if is_instance_valid(receiver):
		player.camera.look_at(receiver.global_position)
		var ammo_before: int = battle.ammo[0]
		battle.cooldown = 0
		battle.attack()
		check(battle.ammo[0] == ammo_before - 1, "attack consumes ammunition")
		check(battle.hits == 1, "weapon ray damages test receiver")
		check(player.avatar.animation_player.current_animation == "combat/shoot", "attack plays original shoot animation")
		await key(KEY_R)
		check(battle.reload_time > 0, "R starts reload")
		check(battle.reload_audio.playing and battle.reload_audio.stream.resource_path == GameAudio.weapon_sound(saved_equipment[0].id, "reload"), "reload plays weapon-specific original sound")
		await create_timer(battle.reload_duration + 0.1).timeout
		check(battle.ammo[0] == 35, "reload restores magazine")
	await key(KEY_2)
	check(battle.active_slot == 1 and player.avatar.equipped_weapon == saved_equipment[1].id, "number key switches actual saved weapon")
	check(player.avatar.weapon_audio.playing and player.avatar.weapon_audio.stream.resource_path == GameAudio.weapon_sound(saved_equipment[1].id), "number key plays weapon-specific swap sound")
	check(player.avatar.is_switching() and player.avatar.animation_player.current_animation == "combat/switch", "number key plays original one-shot draw animation")
	var switch_pose: Transform3D = player.avatar.skeleton.get_bone_global_pose(wrist)
	var ammo_at_switch: int = battle.ammo[1]
	battle.cooldown = 0
	battle.attack()
	battle.reload_weapon()
	check(battle.ammo[1] == ammo_at_switch and battle.reload_time <= 0 and player.avatar.is_switching(), "attack and reload cannot interrupt weapon draw")
	player.movement_override = Vector2(0, -1)
	var switch_position: Vector3 = player.position
	await create_timer(0.18).timeout
	check(player.avatar.is_switching() and not switch_pose.is_equal_approx(player.avatar.skeleton.get_bone_global_pose(wrist)), "weapon draw keeps animating while moving")
	check(player.position.distance_to(switch_position) > 0.3, "movement remains available during weapon draw")
	await create_timer(player.avatar.combat_action_time + 0.12).timeout
	check(player.avatar.animation_player.current_animation == "combat/forward", "weapon draw returns to current movement")
	player.movement_override = Vector2.ZERO
	await create_timer(0.1).timeout
	check(player.avatar.animation_player.current_animation == "combat/idle", "stopping after draw returns to looping idle")
	player.avatar.weapon_audio.stop()
	battle.select_weapon(1)
	check(not player.avatar.weapon_audio.playing, "selecting current weapon does not replay sound")
	await key(KEY_1)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel)
	await process_frame
	check(battle.active_slot == 1 and player.avatar.weapon_audio.playing, "mouse wheel plays weapon switch sound")
	await key(KEY_1)
	var yaw_before: float = player.yaw
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(80,20)
	root.push_input(motion)
	await process_frame
	check(not is_equal_approx(player.yaw, yaw_before), "mouse rotates third-person camera")
	var inventory: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/weapon_inventory.json"))
	var third_weapon: Dictionary = battle.equipment[2]
	var third_ammo: int = battle.ammo[2]
	battle.equipment[2] = inventory.filter(func(item): return item.id == "rpg_01")[0]
	battle.ammo[2] = 1
	battle.select_weapon(2)
	await create_timer(player.avatar.combat_action_time + 0.1).timeout
	if is_instance_valid(receiver):
		player.camera.look_at(receiver.global_position)
		battle.cooldown = 0
		battle.attack()
		check(battle.projectiles.size() == 1, "rocket attack launches a physical projectile")
		await create_timer(0.6).timeout
		check(battle.projectiles.is_empty(), "rocket collides with target or map and explodes")
		battle.select_weapon(0)
		battle.equipment[2] = inventory.filter(func(item): return item.id == "knives_01")[0]
		battle.ammo[2] = 1
		battle.select_weapon(2)
		await create_timer(player.avatar.combat_action_time + 0.1).timeout
		var target_position: Vector3 = receiver.global_position
		player.position = Vector3(target_position.x, battle.spawn_point.y, target_position.z) + (Vector3(battle.spawn_point.x, 0, battle.spawn_point.z) - Vector3(target_position.x, 0, target_position.z)).normalized() * 1.1
		await create_timer(0.1).timeout
		player.camera.look_at(target_position)
		var before_hits: int = battle.hits
		battle.cooldown = 0
		battle.attack()
		await create_timer(battle.melee_hit_time + 0.1).timeout
		check(battle.hits > before_hits and battle.ammo[2] == 1, "close melee damages target without ammunition")
	receiver.queue_free()
	battle.select_weapon(0)
	await create_timer(player.avatar.combat_action_time + 0.1).timeout
	battle.equipment[2] = third_weapon
	battle.ammo[2] = third_ammo
	player.position = battle.spawn_point
	if capture:
		player.camera.rotation = Vector3.ZERO
		player.yaw = atan2(battle.spawn_point.x, battle.spawn_point.z)
		player._update_look()
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/flow-battle-clock-town.png"))
	root.size = Vector2i(1920,1080)
	await process_frame
	await process_frame
	check_hud(battle.hud)
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/flow-battle-clock-town-wide.png"))
	root.size = Vector2i(1600,1200)
	await process_frame
	battle.ammo[0] -= 1
	battle.reload_weapon()
	await key(KEY_ESCAPE)
	check(battle.paused and battle.hud.pause_panel.visible and not player.enabled, "Escape pauses with visible menu")
	check(battle.ambience_audio.stream_paused and battle.reload_audio.stream_paused, "pause stops ambience and reload sounds")
	battle.select_weapon(1)
	check(battle.active_slot == 0 and not player.avatar.weapon_audio.playing, "pause blocks weapon switch sound")
	var elapsed_before: float = battle.elapsed
	await create_timer(0.15).timeout
	check(is_equal_approx(battle.elapsed, elapsed_before), "pause stops simulation")
	await key(KEY_ESCAPE)
	check(not battle.paused and player.enabled, "Escape resumes game")
	battle.set_paused(true)
	battle._leave()
	await process_frame
	check(main.screen == "lobby" and browser.view == "room" and browser.room_root.visible, "return restores same room")
	check(main.music_page == "room" and main.music.stream.resource_path.ends_with("theme_room.wav"), "leaving battle restores room music")
	check(main.ui_root.visible and main.lobby.portrait_stage.avatar.active, "return restores lobby rendering")
	check(main.player_store.equipment(int(main.lobby.character.id)) == saved_equipment, "battle preserves saved equipment")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "return releases mouse")
	print("BATTLE CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	main.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	quit(0 if failures == 0 else 1)
