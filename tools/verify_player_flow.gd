extends SceneTree

const Store = preload("res://scripts/player_store.gd")
const GameAudio = preload("res://scripts/game_audio.gd")
var failures := 0
var capture := false


func _initialize() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	call_deferred("_verify")


func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error("FAIL " + description)


func _check_page_audio(scene: Control, page: String) -> void:
	_check(scene.music_page == page and scene.music.stream.resource_path == "res://assets/audio/music/%s.wav" % GameAudio.MUSIC[page], page + " has its own music")
	_check(scene.music.playing and scene.music.bus == "Music" and scene.music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, page + " loops on Music bus")
	_check(scene.page_audio.stream.resource_path == "res://assets/audio/ui/%s.wav" % GameAudio.PAGE_CUES[page] and scene.page_audio.bus == "Sound Effect", page + " has its own page cue")


func _capture(name: String) -> void:
	if capture:
		await create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png"))


func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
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
	var database_path := "res://artifacts/verify-player-flow.sqlite3"
	var cleanup = Store.new()
	_check(cleanup.open(database_path, false), "SQLite extension opens a database")
	for row in cleanup.characters():
		cleanup.delete_character(int(row.id))
	cleanup.close()
	var packed = load("res://main.tscn")
	var scene = packed.instantiate()
	scene.database_path_override = database_path
	root.add_child(scene)
	await create_timer(1.2).timeout
	_check(scene.player_store.path == database_path, "isolated test database selected")
	_check(scene.screen == "class", "empty account starts at class selection")
	_check_page_audio(scene, "class")
	_check(not scene.back_button.visible, "no Back button on class selection")
	_check(scene.music.playing and scene.music.bus == "Music", "original background music is playing")
	_check(scene.music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "music loops")
	await _capture("flow-empty-account")
	await _click(scene.start_button)
	await create_timer(0.7).timeout
	var creation = scene.character_creation
	_check(scene.screen == "creation" and creation.visible, "start opens character creation")
	_check_page_audio(scene, "creation")
	creation._select_body_type(2)
	creation._cycle_appearance(0, 1)
	creation.name_edit.text = "星光护卫兵"
	var appearance: Dictionary = creation.appearance.duplicate()
	await _click(creation.complete_button)
	await create_timer(0.4).timeout
	_check(scene.screen == "selection", "creation transitions to character selection")
	_check_page_audio(scene, "selection")
	_check(not creation.visible and not creation.avatar_preview.active, "completed creation stops rendering")
	var selection = scene.character_selection
	_check(selection.cards.size() == 1, "created role has a selectable card")
	var character: Dictionary = selection.selected.duplicate()
	var character_id := int(character.id)
	_check(character.body_type == 2 and character.name == "星光护卫兵", "SQLite retains name and gender")
	for key in appearance:
		_check(character[key] == appearance[key], "SQLite retains appearance " + key)
	_check(selection.stage.avatar.profile.gender == "female", "selection loads saved avatar profile")
	var count: int = scene.player_store.weapon_catalog.size()
	_check(count == 484, "all 484 playable weapon models and icons exported")
	_check(scene.player_store.inventory(character_id).size() == count, "new character owns the full weapon catalog")
	await _capture("flow-character-selection")
	await _click(selection.enter_button)
	await create_timer(0.7).timeout
	var lobby = scene.lobby
	_check(scene.screen == "lobby" and lobby.visible, "Enter Game opens backpack lobby")
	_check(lobby.items.size() == count and lobby.slot_buttons.size() == 24, "inventory is paginated with 24 slots")
	_check(scene.music.stream.resource_path.ends_with("lobby.wav"), "lobby uses original lobby music")
	_check_page_audio(scene, "backpack")
	await _capture("flow-backpack-lobby")
	lobby.filter.select(5)
	lobby._refresh_items()
	_check(lobby.items.size() > 20, "weapon family filter lists every sniper")
	lobby.search.text = "21"
	lobby._refresh_items()
	_check(lobby.items.size() == 1 and lobby.items[0].id == "sniperrifle_21", "search finds special weapon variant")
	await _click(lobby.slot_buttons[0])
	_check(lobby.stage.avatar.equipped_weapon == "sniperrifle_21", "inventory click previews original weapon variant")
	_check(lobby.stage.avatar.weapon_audio.stream.resource_path.ends_with("sniper_swap_mono.wav") and lobby.stage.avatar.weapon_audio.bus == "Sound Effect", "backpack weapon click plays original sniper swap sound")
	_check(lobby.stage.avatar.weapon_root != null, "special weapon has real mesh")
	lobby.active_slot = 2
	lobby.slot_picker.select(1)
	await _click(lobby.equip_button)
	_check(scene.player_store.equipment(character_id).any(func(row: Dictionary): return int(row.slot) == 2 and row.id == "sniperrifle_21"), "equipment is persisted to SQLite")
	var width: float = lobby.stage.viewport.get_camera_3d().size
	for key in ["sprayer_21", "rpg_27", "sniperrifle_09", "shield_01", "knives_sh01", "stick_sh01"]:
		lobby.stage.avatar.equip_weapon(key, true)
		_check(lobby.stage.avatar.weapon_root != null, "special variant has model " + key)
		var motion: String = lobby.stage.avatar._weapon_motion_key()
		_check(lobby.stage.avatar.animation_player.current_animation == motion + "_equip", "special variant uses source motion " + key)
		var duration: float = lobby.stage.avatar.animation_player.current_animation_length
		lobby.stage.avatar.animation_player.advance(duration + 0.1)
		await process_frame
		_check(lobby.stage.avatar.animation_player.current_animation == motion + "_hold", "variant equip transitions to held idle " + key)
		_check(is_equal_approx(width, lobby.stage.viewport.get_camera_3d().size), "weapon preview maintains scale")
	lobby.filter.select(0)
	lobby.search.text = ""
	lobby._refresh_items()
	lobby._go_to_page(lobby.page_count - 1)
	_check(lobby.slot_buttons.size() == count % 24, "last inventory page contains remaining weapons")
	scene.queue_free()
	await process_frame
	await process_frame
	scene = packed.instantiate()
	scene.database_path_override = database_path
	root.add_child(scene)
	await create_timer(0.3).timeout
	_check(scene.screen == "selection", "restart with a saved role goes to character selection")
	_check(scene.character_selection.selected.id == character_id, "selected character survives restart")
	await _click(scene.character_selection.enter_button)
	_check(scene.lobby.stage.avatar.equipped_weapon == "sniperrifle_21", "equipped weapon survives restart")
	var data := {"name": "测试'角色", "class": "assassin", "body_type": 1}
	var other_id: int = scene.player_store.create_character(data)
	_check(other_id > 0, "bound SQL supports quotes in player names")
	_check(scene.player_store.inventory(other_id).size() == count, "second role has separate full inventory")
	_check(scene.player_store.create_character(data) == 0, "duplicate name rejected")
	_check(not scene.player_store.equip(other_id, "does_not_exist", 1), "unowned weapon cannot be equipped")
	for i in range(3):
		data.name = "测试角色%d" % i
		_check(scene.player_store.create_character(data) > 0, "five character slots available")
	data.name = "超过角色数量"
	_check(scene.player_store.create_character(data) == 0, "character slot limit enforced")
	scene._show_character_selection(other_id)
	_check(scene.character_selection.cards.size() == 5 and scene.character_selection.create_button.disabled, "five role cards displayed and creation disabled at limit")
	await _click(scene.character_selection.cards[0])
	_check(scene.character_selection.selected.id == character_id, "role card mouse selection updates character")
	scene.character_selection._select(scene.player_store.characters()[1])
	await _click(scene.character_selection.delete_button)
	_check(is_instance_valid(scene.character_selection.delete_overlay), "delete opens confirmation")
	scene.character_selection._cancel_delete()
	_check(scene.player_store.characters().size() == 5, "cancel deletion preserves role")
	await _click(scene.character_selection.delete_button)
	for control in scene.character_selection.delete_overlay.get_children():
		if control is Button and control.text == "删除角色":
			await _click(control)
			break
	_check(scene.player_store.characters().size() == 4, "confirm deletion removes role")
	_check(scene.player_store.inventory(other_id).is_empty() and scene.player_store.equipment(other_id).is_empty(), "deletion cascades inventory and equipment")
	for row in scene.player_store.characters():
		scene.player_store.delete_character(int(row.id))
	scene._show_character_selection()
	_check(scene.screen == "class", "deleting the last role returns to class selection")
	_check_page_audio(scene, "class")
	print("PLAYER FLOW CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures, " weapons=", count)
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
