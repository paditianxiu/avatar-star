extends SceneTree

const Store = preload("res://scripts/player_store.gd")
const SETTINGS_PATH := "res://artifacts/verify-battle-pause.cfg"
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
	create_timer(75).timeout.connect(func(): push_error("Pause menu timeout"); quit(1))
	root.size = Vector2i(1600, 1200)
	var preferences := ConfigFile.new()
	preferences.set_value("audio", "music_volume", 30.0)
	preferences.set_value("untouched", "sentinel", "keep")
	preferences.save(SETTINGS_PATH)
	var store = Store.new()
	var database_path := "res://artifacts/verify-battle-pause.sqlite3"
	check(store.open(database_path, false), "isolated player database opens")
	for character in store.characters():
		store.delete_character(int(character.id))
	store.create_character({"name": "菜单测试", "class": "guardian", "body_type": 1})
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = database_path
	root.add_child(main)
	await create_timer(0.7).timeout
	main.settings_dialog.settings_path = SETTINGS_PATH
	main._enter_lobby(main.player_store.characters()[0])
	var equipment_before: Array = main.player_store.equipment(int(main.lobby.character.id)).duplicate(true)
	main._enter_battle({"map": {"id": "level11"}, "settings_path": SETTINGS_PATH})
	var battle = main.battle_session
	await battle.loaded
	battle.set_paused(false)
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	var menu = battle.hud.pause_panel
	var expected := ["视频", "声音", "按键设置", "踢人和举报", "显示设置", "返回大厅", "返回游戏"]
	check(battle.paused and menu.visible and not battle.player.enabled, "Escape opens settings and freezes player")
	check(menu.main_buttons.keys() == expected and menu.page_label.text == "设置", "seven menu entries match reference order")
	check(menu.panel.size == Vector2(251, 392), "panel matches reference proportions")
	check(menu.panel.get_global_rect().get_center().distance_to(Vector2(root.size) * 0.5) < 1, "4:3 menu is centered")
	var previous_bottom := 0.0
	for caption in expected:
		var button: Button = menu.main_buttons[caption]
		check(button.text.strip_edges() == button.text and button.alignment == HORIZONTAL_ALIGNMENT_CENTER, caption + " centers text without padding spaces")
		check(button.position.y > previous_bottom and button.size == Vector2(190, 31), caption + " has reference size and no overlap")
		previous_bottom = button.position.y + button.size.y
	check(menu.main_buttons["显示设置"].position.y - menu.main_buttons["踢人和举报"].position.y == 82, "menu preserves reference middle gap")
	await save_frame("flow-battle-escape-menu")
	var elapsed_before: float = battle.elapsed
	var shots_before: int = battle.shots_fired
	await click(menu.main_buttons["视频"])
	await create_timer(0.25).timeout
	check(menu.page_name == "graphic" and menu.resolution_button != null, "video entry opens working resolution settings")
	await click(menu.resolution_button)
	check(menu.dropdown != null, "video resolution list opens through mouse input")
	await key(KEY_ESCAPE)
	await create_timer(0.25).timeout
	check(menu.page_name == "main" and battle.paused, "Escape from subpage returns to menu while staying paused")
	await click(menu.main_buttons["声音"])
	await create_timer(0.25).timeout
	await save_frame("flow-battle-escape-audio")
	menu.slider_nodes[0].value = 12
	await click(page_button(menu, "取消"))
	await create_timer(0.25).timeout
	check(menu.page_name == "main" and menu.audio_state.music_volume == 30, "cancel discards unsaved audio adjustment")
	await click(menu.main_buttons["声音"])
	await create_timer(0.25).timeout
	menu.slider_nodes[0].value = 22
	await click(page_button(menu, "确认"))
	await create_timer(0.25).timeout
	preferences.load(SETTINGS_PATH)
	check(preferences.get_value("audio", "music_volume") == 22, "confirmed audio saves to isolated preferences")
	await click(menu.main_buttons["按键设置"])
	await create_timer(0.25).timeout
	await save_frame("flow-battle-escape-controls")
	await click(menu.binding_buttons.jump)
	await key(KEY_J)
	check(menu.control_draft.jump == KEY_J and menu.binding_buttons.jump.text == "J", "key page captures physical replacement key")
	await click(menu.binding_buttons.forward)
	await key(KEY_S)
	check(menu.control_draft.forward == KEY_S and menu.control_draft.back == KEY_W, "duplicate binding swaps previous keys")
	await click(menu.binding_buttons.reload)
	await key(KEY_ESCAPE)
	check(menu.page_name == "controls" and battle.paused and menu.pending_binding.is_empty(), "Escape cancels key capture without resuming battle")
	await click(page_button(menu, "取消"))
	await create_timer(0.25).timeout
	check(battle.player.key_bindings.jump == KEY_SPACE and battle.player.key_bindings.forward == KEY_W, "cancel keeps original player bindings")
	await click(menu.main_buttons["按键设置"])
	await create_timer(0.25).timeout
	await click(menu.binding_buttons.jump)
	await key(KEY_J)
	await click(page_button(menu, "确认"))
	await create_timer(0.25).timeout
	check(battle.player.key_bindings.jump == KEY_J and battle.hud.help_label.text.contains("J 跳跃"), "confirmed key binding updates player and HUD hints")
	await click(menu.main_buttons["显示设置"])
	await create_timer(0.25).timeout
	await save_frame("flow-battle-escape-display")
	for child in menu.content.get_children():
		if child is TextureButton:
			await click(child)
	await click(page_button(menu, "确认"))
	await create_timer(0.25).timeout
	check(not battle.hud.map_panel.visible and not battle.hud.show_crosshair and not battle.hud.help_label.visible, "display toggles affect actual HUD")
	preferences.load(SETTINGS_PATH)
	check(preferences.get_value("battle_controls", "keys").jump == KEY_J and preferences.get_value("audio", "music_volume") == 22 and preferences.get_value("untouched", "sentinel") == "keep", "saving controls and display preserves audio and unrelated settings")
	menu._load_battle_preferences()
	check(battle.player.key_bindings.jump == KEY_J and not battle.hud.map_panel.visible, "saved battle preferences restore correctly")
	await click(menu.main_buttons["踢人和举报"])
	await create_timer(0.25).timeout
	check(menu.page_name == "players" and battle.paused, "player page opens while keeping match paused")
	await click(page_button(menu, "返回"))
	await create_timer(0.25).timeout
	check(is_equal_approx(battle.elapsed, elapsed_before) and battle.shots_fired == shots_before, "submenu clicks never advance simulation or fire weapons")
	root.size = Vector2i(1920, 1080)
	await process_frame
	await process_frame
	check(menu.scrim.get_global_rect().size.is_equal_approx(Vector2(root.size)), "wide screen shade covers full viewport")
	var menu_scale: Vector2 = menu.get_global_transform().get_scale()
	check(menu.panel.get_global_rect().get_center().distance_to(Vector2(root.size) * 0.5) < 1 and is_equal_approx(menu_scale.x, menu_scale.y), "wide screen menu remains centered with uniform scale")
	await save_frame("flow-battle-escape-menu-wide")
	await click(menu.main_buttons["返回游戏"])
	check(not battle.paused and not menu.visible and battle.player.enabled, "return game closes menu and restores control")
	var jump_event := InputEventKey.new()
	jump_event.pressed = true
	jump_event.physical_keycode = KEY_J
	battle.player._input(jump_event)
	check(battle.player.jump_queued, "rebound jump key reaches actual player input")
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	await click(menu.panel.get_child(1))
	check(not battle.paused and not menu.visible, "title close button resumes through actual mouse click")
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	await key(KEY_ESCAPE)
	check(not battle.paused and not menu.visible, "second Escape immediately resumes game")
	await key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	await click(menu.main_buttons["返回大厅"])
	await process_frame
	check(main.battle_session == null and main.screen == "lobby" and main.lobby.backpack_root.visible and not main.lobby.battle_browser.visible, "return lobby exits map and opens backpack lobby")
	check(main.music_page == "backpack" and main.player_store.equipment(int(main.lobby.character.id)) == equipment_before, "return lobby restores music and keeps saved equipment")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "return lobby releases mouse")
	main.settings_dialog.open()
	check(main.settings_dialog.audio_state.music_volume == 22, "lobby settings reload audio confirmed inside match")
	main.settings_dialog._save_settings()
	preferences.load(SETTINGS_PATH)
	check(preferences.get_value("battle_controls", "keys").jump == KEY_J and not preferences.get_value("battle_display", "minimap"), "lobby settings save preserves battle controls and display")
	print("BATTLE PAUSE ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	main.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	quit(0 if failures == 0 else 1)
