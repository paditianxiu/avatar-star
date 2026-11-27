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
	await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event)
		await process_frame


func _capture(name: String) -> void:
	if capture:
		await create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png"))


func _verify() -> void:
	create_timer(30).timeout.connect(func() -> void:
		push_error("Room flow timed out")
		quit(1))
	root.size = Vector2i(1600, 1200)
	var path := "res://artifacts/verify-room-flow.sqlite3"
	var store = Store.new()
	_check(store.open(path, false), "isolated SQLite opens")
	for character in store.characters():
		store.delete_character(int(character.id))
	_check(store.create_character({"name": "护卫兵", "class": "guardian", "body_type": 1}) > 0, "test character created")
	store.close()
	var scene = load("res://main.tscn").instantiate()
	scene.database_path_override = path
	root.add_child(scene)
	await create_timer(0.6).timeout
	scene._enter_lobby(scene.player_store.characters()[0])
	await create_timer(0.5).timeout
	var lobby = scene.lobby
	var browser = lobby.battle_browser
	var dialog = browser.room_dialog
	var room = browser.room_root
	var equipment_before: Array = scene.player_store.equipment(lobby.character.id).duplicate(true)
	var camera_before: float = lobby.stage.viewport.get_camera_3d().size
	await _click(lobby.battle_button)
	await _click(browser.practice_button)
	await _click(browser.create_button)
	_check(dialog.visible and browser.view == "practice", "Create opens modal over practice list")
	_check(dialog.room_name.text == "护卫兵的房间" and dialog.selected_mode == "team", "default room name uses current character and team mode")
	_check(dialog.CAPACITIES[dialog.capacity.selected] == 16 and dialog.selected_map == "level11", "default capacity and map match reference room")
	_check(dialog.map_buttons.size() == 6 and dialog.page_buttons.size() > 1, "map grid has six thumbnails and pagination")
	await _capture("flow-create-room")
	await _click(lobby.character_button)
	_check(dialog.visible and lobby.section == "battle", "modal blocks header clicks")
	await _click(dialog.room_name)
	await _key(KEY_ESCAPE)
	_check(not dialog.visible and browser.view == "practice", "Escape from name field cancels only the modal")
	await _click(browser.create_button)
	dialog.room_name.text = "   "
	await _click(dialog.confirm_button)
	_check(dialog.visible and not dialog.validation.text.is_empty(), "blank room name rejected inline")
	await _click(dialog.cancel_button)
	_check(not dialog.visible and not room.visible, "Cancel creates no room")
	await _click(browser.create_button)
	await _click(dialog.next_button)
	_check(dialog.map_page == 1 and dialog.map_buttons[0].name != "Map_random", "map Next changes available thumbnails")
	await _click(dialog.previous_button)
	_check(dialog.map_page == 0, "map Previous returns to first page")
	for i in range(6):
		await _click(dialog.mode_buttons[i])
		_check(dialog.selected_mode == dialog.MODES[i], "select mode " + dialog.MODE_NAMES[i])
		_check(dialog.mode_buttons.filter(func(button): return button.button_pressed).size() == 1, "one creation mode selected")
		_check(dialog.maps.size() > 1 and dialog.selected_map == "random", "mode switch resets to compatible random map")
		for info in dialog.catalog.modes[dialog.selected_mode]:
			_check(ResourceLoader.exists(info.preview) and not str(info.name).begins_with("level"), "real map preview and localized name exist for " + str(info.id))
	await _click(dialog.cancel_button)
	await _click(browser.create_button)
	await _click(dialog.confirm_button)
	_check(browser.view == "room" and room.visible and not dialog.visible and not browser.practice_root.visible, "Confirm enters room lobby")
	_check(room.options.name == "护卫兵的房间" and room.options.map.id == "level11", "room keeps chosen name and clock town map")
	_check(room.options.capacity == 16 and room.team == 0, "host starts in red team in sixteen player room")
	_check(room.player_label.text.contains("护卫兵") and room.host_icon.texture != null, "actual saved player appears with host icon")
	_check(room.red_count.texture.region.position.x == 48 and room.blue_count.texture.region.position.x == 0, "red and blue counts show 1 versus 0")
	_check(room.roster.get_child_count() == 16, "red and blue each have eight slots")
	_check(room.map_preview.texture.resource_path == room.options.map.preview, "room map preview uses selected source texture")
	await _capture("flow-room-lobby")
	await _click(room.chat_input)
	lobby.settings_requested.emit()
	await process_frame
	await _key(KEY_ESCAPE)
	await create_timer(0.2).timeout
	_check(browser.view == "room" and room.visible and not scene.settings_dialog.is_open(), "Escape closes global settings before leaving room")
	await _click(room.team_buttons[1])
	_check(room.team == 1 and room.red_count.texture.region.position.x == 0 and room.blue_count.texture.region.position.x == 48, "clicking blue slot moves host and updates counts")
	room.chat_input.text = "房间测试"
	await _click(room.send_button)
	_check(room.chat.get_parsed_text().contains("护卫兵：房间测试") and room.chat_input.text.is_empty(), "local chat accepts message and clears input")
	await _click(room.settings_button)
	_check(dialog.visible and dialog.title.text == "房间设置" and dialog.room_name.text == room.options.name, "Settings restores current room options")
	dialog.room_name.text = "不应保存"
	await _click(dialog.cancel_button)
	_check(room.options.name == "护卫兵的房间", "cancelled settings leave room unchanged")
	await _click(room.settings_button)
	dialog.room_name.text = "新的练习房间"
	dialog.password.text = "123456"
	await _click(dialog.capacity)
	_check(dialog.capacity.get_popup().visible, "player count dropdown opens")
	dialog.capacity.get_popup().hide()
	dialog.capacity.select(3)
	await _click(dialog.balance)
	await _click(dialog.mode_buttons[1])
	await _click(dialog.map_buttons[1])
	await _click(dialog.confirm_button)
	_check(room.options.name == "新的练习房间" and room.title.text == room.options.name, "settings update room title")
	_check(room.options.capacity == 8 and room.options.balance and room.options.password == "123456", "settings retain capacity balance and password")
	_check(room.options.mode == "point" and room.options.map.id == "level1" and room.details[2].text == "占点", "mode and map update room metadata and preview")
	_check(room.team == 1 and room.roster.get_children().filter(func(slot): return not slot.disabled).size() == 8, "settings preserve team and limit open slots")
	await _click(room.settings_button)
	await _click(dialog.room_name)
	await _key(KEY_ESCAPE)
	_check(browser.view == "room" and not dialog.visible, "Escape dismisses settings without leaving room")
	await _click(room.back_button)
	_check(browser.view == "practice" and browser.practice_root.visible and room.options.is_empty(), "Back leaves local room for list")
	await _click(browser.create_button)
	await _click(dialog.mode_buttons[5])
	await _key(KEY_ENTER)
	_check(browser.view == "room" and room.options.map.id == "level45" and room.options.mode == "bomb", "Enter confirms random map from selected mode only")
	await _click(room.chat_input)
	await _key(KEY_ESCAPE)
	_check(browser.view == "practice" and not room.visible, "Escape from room chat leaves for list")
	await _click(browser.create_button)
	await _click(dialog.confirm_button)
	await _click(lobby.character_button)
	_check(lobby.section == "backpack" and not browser.visible and not room.visible and not dialog.visible, "Character closes room UI cleanly")
	_check(scene.player_store.equipment(lobby.character.id) == equipment_before, "creating and editing rooms preserve saved equipment")
	_check(is_equal_approx(camera_before, lobby.stage.viewport.get_camera_3d().size), "room flow preserves avatar display size")
	_check(scene.music.playing, "lobby music continues throughout room flow")
	print("ROOM FLOW CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	scene.queue_free()
	await process_frame
	await create_timer(0.1).timeout
	quit(0 if failures == 0 else 1)
