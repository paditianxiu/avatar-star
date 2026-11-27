extends SceneTree

const Store = preload("res://scripts/player_store.gd")
const SETTINGS_PATH := "res://artifacts/verify-lobby-settings.cfg"
var failures := 0
var capture := false


func _initialize() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	call_deferred("_verify")


func check(value: bool, message: String) -> void:
	if value:
		print("PASS ", message)
	else:
		failures += 1
		push_error(message)


func click(control: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.pressed = pressed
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


func page_button(menu: Control, caption: String) -> Button:
	for child in menu.content.get_children():
		if child is Button and child.text == caption:
			return child
	return null


func save_frame(file_name: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + file_name + ".png"))


func _verify() -> void:
	create_timer(85).timeout.connect(func(): push_error("Lobby settings timeout"); quit(1))
	root.size = Vector2i(1600, 1200)
	var preferences := ConfigFile.new()
	preferences.set_value("audio", "music_volume", 30.0)
	preferences.set_value("battle_display", "crosshair", false)
	preferences.set_value("untouched", "sentinel", "keep")
	preferences.save(SETTINGS_PATH)
	var store = Store.new()
	var database_path := "res://artifacts/verify-lobby-settings.sqlite3"
	check(store.open(database_path, false), "isolated player database opens")
	for character in store.characters():
		store.delete_character(int(character.id))
	store.create_character({"name": "生化专家", "class": "biochemist", "body_type": 1})
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = database_path
	root.add_child(main)
	await create_timer(0.7).timeout
	var menu = main.settings_dialog
	menu.settings_path = SETTINGS_PATH
	main._on_settings_pressed()
	await create_timer(0.3).timeout
	check(not menu.lobby_menu and menu.main_buttons.keys() == ["影像调整", "音效调整", "退出游戏", "返回游戏"], "character selection keeps its existing menu")
	menu.dismiss()
	main._enter_lobby(main.player_store.characters()[0])
	var character_id: int = main.lobby.character.id
	var equipment_before: Array = main.player_store.equipment(character_id).duplicate(true)
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	var expected := ["视频", "声音", "按键设置", "返回角色选择", "退出游戏", "返回游戏"]
	check(menu.visible and menu.lobby_menu and menu.main_buttons.keys() == expected, "lobby Escape opens six reference entries in order")
	check(menu.panel.size == Vector2(251, 425) and menu.panel.get_global_rect().get_center().distance_to(Vector2(root.size) * 0.5) < 1, "reference panel is centered at 4:3")
	var previous_bottom := 0.0
	for caption in expected:
		var button: Button = menu.main_buttons[caption]
		check(button.text == button.text.strip_edges() and button.alignment == HORIZONTAL_ALIGNMENT_CENTER and button.size == Vector2(190, 31), caption + " centers unpadded text in reference button size")
		check(button.position.y > previous_bottom, caption + " does not overlap previous button")
		previous_bottom = button.position.y + button.size.y
	check(menu.main_buttons["退出游戏"].position.y - menu.main_buttons["返回角色选择"].position.y == 82 and menu.main_buttons["返回游戏"].position.y - menu.main_buttons["退出游戏"].position.y == 77, "reference gaps separate the last three actions")
	var normal: StyleBoxTexture = menu.main_buttons["视频"].get_theme_stylebox("normal")
	check(normal.texture.resource_path == "res://assets/lobby/skin_common_button_normal.png", "menu uses original brown button texture")
	await save_frame("flow-lobby-escape-menu")
	if OS.get_cmdline_user_args().has("--exit-check"):
		print("LOBBY EXIT BUTTON DISPATCHED")
		create_timer(1).timeout.connect(func(): push_error("Exit button did not quit the test process"); quit(1))
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = menu.main_buttons["退出游戏"].get_global_rect().get_center()
			event.pressed = pressed
			root.push_input(event)
		main.free()
		return
	await click(menu.main_buttons["视频"])
	await create_timer(0.25).timeout
	check(menu.page_name == "graphic" and menu.page_label.text == "视频", "video opens its resolution page")
	await click(menu.resolution_button)
	check(menu.dropdown != null, "video resolution dropdown responds to click")
	await key(KEY_ESCAPE)
	await create_timer(0.25).timeout
	check(menu.page_name == "main" and menu.visible and main.screen == "lobby", "subpage Escape returns to main menu")
	await click(menu.main_buttons["声音"])
	await create_timer(0.25).timeout
	menu.slider_nodes[0].value = 12
	await key(KEY_ESCAPE)
	await create_timer(0.25).timeout
	check(menu.audio_state.music_volume == 30 and menu.page_name == "main", "Escape discards unconfirmed audio changes")
	await click(menu.main_buttons["声音"])
	await create_timer(0.25).timeout
	menu.slider_nodes[0].value = 24
	await click(page_button(menu, "确认"))
	await create_timer(0.25).timeout
	preferences.load(SETTINGS_PATH)
	check(preferences.get_value("audio", "music_volume") == 24, "confirmed audio persists")
	await click(menu.main_buttons["按键设置"])
	await create_timer(0.25).timeout
	await save_frame("flow-lobby-escape-controls")
	await click(menu.binding_buttons.jump)
	await key(KEY_J)
	check(menu.control_draft.jump == KEY_J, "lobby key editor captures replacement physical key")
	await click(menu.binding_buttons.forward)
	await key(KEY_S)
	check(menu.control_draft.forward == KEY_S and menu.control_draft.back == KEY_W, "duplicate key swaps bindings")
	await click(menu.binding_buttons.reload)
	await key(KEY_ESCAPE)
	check(menu.page_name == "controls" and menu.pending_binding.is_empty(), "Escape cancels capture without closing key editor")
	await click(page_button(menu, "取消"))
	await create_timer(0.25).timeout
	await click(menu.main_buttons["按键设置"])
	await create_timer(0.25).timeout
	check(menu.control_draft.jump == KEY_SPACE and menu.control_draft.forward == KEY_W, "cancel discards key edits")
	await click(menu.binding_buttons.jump)
	await key(KEY_J)
	for child in menu.content.get_children():
		if child is HSlider:
			child.value = 0.0035
		elif child is TextureButton:
			await click(child)
	await click(page_button(menu, "确认"))
	await create_timer(0.25).timeout
	preferences.load(SETTINGS_PATH)
	check(preferences.get_value("battle_controls", "keys").jump == KEY_J and is_equal_approx(preferences.get_value("battle_controls", "sensitivity"), 0.0035) and preferences.get_value("battle_controls", "invert_y"), "confirmed keys and mouse settings persist")
	check(preferences.get_value("audio", "music_volume") == 24 and not preferences.get_value("battle_display", "crosshair") and preferences.get_value("untouched", "sentinel") == "keep", "key save preserves audio, display and unrelated settings")
	await click(menu.main_buttons["按键设置"])
	await create_timer(0.25).timeout
	check(menu.control_draft.jump == KEY_J and menu.mouse_draft.invert_y, "reopened key page reloads confirmed settings")
	await click(page_button(menu, "恢复默认"))
	check(menu.control_draft.jump == KEY_SPACE and not menu.mouse_draft.invert_y, "defaults restore key and mouse draft")
	await click(page_button(menu, "取消"))
	await create_timer(0.25).timeout
	root.size = Vector2i(1920, 1080)
	await process_frame
	await process_frame
	check(menu.scrim.get_global_rect().size.is_equal_approx(Vector2(root.size)), "wide screen shade covers full window")
	var menu_scale: Vector2 = menu.get_global_transform().get_scale()
	check(menu.panel.get_global_rect().get_center().distance_to(Vector2(root.size) * 0.5) < 1 and is_equal_approx(menu_scale.x, menu_scale.y), "wide screen panel stays centered with uniform scale")
	await save_frame("flow-lobby-escape-menu-wide")
	await click(menu.main_buttons["返回游戏"])
	await create_timer(0.25).timeout
	check(not menu.visible and main.screen == "lobby", "return game closes menu and keeps lobby")
	root.size = Vector2i(1600, 1200)
	await process_frame
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	await click(menu.panel.get_child(1))
	await create_timer(0.25).timeout
	check(not menu.visible, "title close icon receives actual mouse click")
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	await key(KEY_ESCAPE)
	await create_timer(0.25).timeout
	check(not menu.visible and main.screen == "lobby", "second Escape closes lobby menu")
	main._enter_battle({"map": {"id": "level11"}, "settings_path": SETTINGS_PATH})
	var battle = main.battle_session
	await battle.loaded
	check(battle.player.key_bindings.jump == KEY_J and is_equal_approx(battle.player.mouse_sensitivity, 0.0035) and battle.player.invert_y, "entering map applies key and mouse settings saved in lobby")
	check(battle.hud.help_label.text.contains("J 跳跃"), "battle HUD shows saved lobby key")
	main._return_to_lobby()
	await process_frame
	main.lobby._select_personal_tab(1)
	await process_frame
	var skills = main.lobby.skill_panel
	await click(skills.rows[0].plus)
	check(skills.is_dirty(), "skill page contains an unsaved allocation")
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	await click(menu.main_buttons["返回角色选择"])
	await process_frame
	check(not menu.visible and skills.dialog.visible and main.screen == "lobby", "return selection shows existing unsaved skill confirmation")
	await click(skills.dialog_buttons[2])
	check(main.screen == "lobby" and skills.is_dirty(), "continue allocating keeps unsaved skills in lobby")
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	await click(menu.main_buttons["返回角色选择"])
	await click(skills.dialog_buttons[0])
	await process_frame
	check(main.screen == "selection" and main.character_selection.visible and not main.lobby.visible and not menu.visible, "save and continue returns to character selection")
	check(main.music_page == "selection" and main.player_store.equipment(character_id) == equipment_before and main.player_store.skills.snapshot(character_id).remaining == 14, "return selection restores music and preserves equipment and saved skills")
	main._on_settings_pressed()
	check(not menu.lobby_menu and not menu.main_buttons.has("返回角色选择"), "selection menu does not expose lobby-only action")
	menu.dismiss()
	main._enter_lobby(main.player_store.characters()[0])
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	await click(menu.main_buttons["返回角色选择"])
	check(main.screen == "selection" and not menu.visible, "clean lobby returns directly to character selection")
	print("LOBBY SETTINGS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	main.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	quit(0 if failures == 0 else 1)
