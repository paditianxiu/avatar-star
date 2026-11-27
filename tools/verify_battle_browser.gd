extends SceneTree

const Store = preload("res://scripts/player_store.gd")
var failures := 0
var capture := false


func _initialize() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	call_deferred("_verify")


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)


func _click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event)
		await process_frame


func _escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)
	await process_frame


func _capture(name: String) -> void:
	if capture:
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png"))


func _verify() -> void:
	root.size = Vector2i(1600, 1200)
	var path := "res://artifacts/verify-battle-browser.sqlite3"
	var store = Store.new()
	_check(store.open(path, false), "isolated SQLite opens")
	for character in store.characters():
		store.delete_character(int(character.id))
	_check(store.create_character({"name": "护卫兵", "class": "guardian", "body_type": 1}) > 0, "test character created")
	store.close()
	var scene = load("res://main.tscn").instantiate()
	scene.database_path_override = path
	root.add_child(scene)
	await create_timer(0.7).timeout
	scene._enter_lobby(scene.player_store.characters()[0])
	await create_timer(0.6).timeout
	var lobby = scene.lobby
	var browser = lobby.battle_browser
	var character_id: int = lobby.character.id
	var equipment_before: Array = scene.player_store.equipment(character_id).duplicate(true)
	var camera_width: float = lobby.stage.viewport.get_camera_3d().size
	_check(lobby.backpack_root.visible and not browser.visible, "Enter Game still opens backpack")
	await _click(lobby.battle_button)
	_check(browser.visible and browser.view == "map" and browser.map_root.visible, "Start Game opens fortress map")
	_check(not lobby.backpack_root.visible and not lobby.stage.avatar.active, "map hides and pauses backpack preview")
	_check(lobby.portrait_stage.avatar.active, "map retains animated character portrait")
	_check(scene.music_page == "map" and scene.music.stream.resource_path.ends_with("mu_fortress.wav"), "fortress page has its own music")
	_check(scene.page_audio.stream.resource_path.ends_with("ui-bu_fortresstone_se1.wav"), "fortress page has original entrance cue")
	await _capture("flow-fortress-map")
	await _click(browser.practice_caption)
	_check(browser.view == "practice" and browser.practice_root.visible and not browser.map_root.visible, "practice island opens room browser")
	_check(scene.music_page == "practice" and scene.music.stream.resource_path.ends_with("mu_fortress_full.wav"), "practice page changes music")
	await create_timer(0.2).timeout
	var music_position: float = scene.music.get_playback_position()
	_check(browser.mode_buttons.size() == 7 and browser.mode_buttons[0].button_pressed, "all seven modes present and All selected")
	_check(browser.filtered_rooms.is_empty() and browser.room_list.get_child_count() == 8, "empty room list matches original eight rows")
	await _capture("flow-practice-rooms")
	for i in range(7):
		await _click(browser.mode_buttons[i])
		_check(browser.selected_mode == browser.MODE_KEYS[i] and browser.mode_buttons[i].button_pressed, "mode click selects " + browser.MODE_NAMES[i])
		_check(browser.mode_buttons.filter(func(button): return button.button_pressed).size() == 1, "only one mode selected")
	# Test filtering on supplied room records without adding fake production rooms.
	_check(scene.music.get_playback_position() > music_position, "filter buttons do not restart page music")
	browser.rooms = [{"name": "团战测试", "mode": "team"}, {"name": "夺旗测试", "mode": "flag"}]
	await _click(browser.mode_buttons[1])
	_check(browser.filtered_rooms.size() == 1 and browser.filtered_rooms[0].name == "团战测试", "mode filter uses actual room records")
	browser.rooms = []
	await _click(browser.back_button)
	_check(browser.view == "map" and browser.map_root.visible, "Back returns to fortress map")
	_check(scene.music_page == "map", "Back restores fortress music")
	await _click(browser.practice_button)
	_check(browser.selected_mode.is_empty(), "reopening practice resets filter")
	await _escape()
	_check(browser.view == "map", "Escape leaves practice for map")
	await _escape()
	_check(not browser.visible and lobby.backpack_root.visible and lobby.stage.avatar.active, "Escape leaves map for backpack")
	await _click(lobby.battle_button)
	await _click(lobby.character_button)
	_check(lobby.section == "backpack" and not browser.visible, "Character menu returns to backpack")
	_check(scene.player_store.equipment(character_id) == equipment_before, "page navigation preserves saved equipment")
	_check(is_equal_approx(camera_width, lobby.stage.viewport.get_camera_3d().size), "page navigation preserves character display size")
	_check(scene.music.playing and scene.music.stream.resource_path.ends_with("lobby.wav"), "backpack music restored after navigation")
	await _click(lobby.battle_button)
	scene._show_character_selection()
	_check(not lobby.visible and not browser.visible, "character selection closes battle browser")
	_check(scene.music_page == "selection" and scene.music.stream.resource_path.ends_with("lobby_2.wav"), "character selection restores its own music")
	scene._enter_lobby(scene.player_store.characters()[0])
	_check(lobby.backpack_root.visible and not browser.visible, "reentering lobby opens backpack cleanly")
	print("BATTLE BROWSER CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
