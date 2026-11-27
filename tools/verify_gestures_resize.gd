extends SceneTree

const Store = preload("res://scripts/player_store.gd")
const SETTINGS_PATH := "res://artifacts/verify-gestures-resize.cfg"
var failures := 0
var capture := false


func _initialize() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	call_deferred("_verify")


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ", description)
	else:
		failures += 1
		push_error(description)


func click(control: Control, mouse_button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var point := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = mouse_button
		event.pressed = pressed
		event.position = point
		event.global_position = point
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


func check_layout(main: Control, description: String) -> void:
	var page_rect: Rect2 = main.page_root.get_global_rect()
	var available := Rect2(Vector2.ZERO, Vector2(root.size))
	check(available.grow(1).encloses(page_rect) and page_rect.get_center().distance_to(available.get_center()) < 1, description + " fits complete page inside window")
	var page_scale: Vector2 = main.page_root.get_global_transform().get_scale()
	check(is_equal_approx(page_scale.x, page_scale.y), description + " preserves proportions")
	var settings = main.settings_dialog
	if settings.visible:
		check(settings.scrim.get_global_rect().size.is_equal_approx(Vector2(root.size)) and settings.panel.get_global_rect().get_center().distance_to(available.get_center()) < 1, description + " centers menu and covers full window")


func change_resolution(main: Control, index: int) -> void:
	main._on_settings_pressed()
	var menu = main.settings_dialog
	await create_timer(0.3).timeout
	await click(menu.main_buttons["视频"])
	await create_timer(0.25).timeout
	await click(menu.resolution_button)
	var choice: Button
	for child in menu.dropdown.get_children():
		if child is Button and child.text == menu._resolution_text(menu.RESOLUTIONS[index]):
			choice = child
	await click(choice)
	await click(page_button(menu, "确认"))
	await create_timer(0.35).timeout
	check(root.size == menu.RESOLUTIONS[index], "confirmed resolution changes actual Window size to " + str(root.size))
	if DisplayServer.get_name() != "headless":
		check(DisplayServer.window_get_size() == menu.RESOLUTIONS[index], "native OS window matches chosen resolution")
	check_layout(main, "resolution " + str(root.size))
	await click(menu.main_buttons["返回游戏"])
	await create_timer(0.2).timeout


func bone_poses(avatar: Node3D) -> Array:
	var poses: Array = []
	for index in range(avatar.skeleton.get_bone_count()):
		poses.append(avatar.skeleton.get_bone_global_pose(index))
	return poses


func check_motion(avatar: Node3D, id: String, description: String) -> void:
	check(avatar.active_gesture == id and avatar.animation_player.current_animation == "gestures/" + id, description + " selects matching original clip")
	var clip: Animation = avatar.animation_player.get_animation("gestures/" + id)
	check(clip.loop_mode == Animation.LOOP_NONE and clip.get_track_count() == 136, description + " uses complete original bone tracks")
	var previous := bone_poses(avatar)
	avatar.animation_player.advance(minf(0.8, clip.length * 0.4))
	var next := bone_poses(avatar)
	var moved := false
	var valid := true
	for index in range(previous.size()):
		moved = moved or not previous[index].is_equal_approx(next[index])
		valid = valid and next[index].origin.is_finite() and next[index].origin.length() < 10
	check(moved and valid, description + " actually animates bones with finite positions")
	avatar.animation_player.advance(clip.length + 0.1)
	await process_frame
	check(avatar.active_gesture.is_empty() and avatar.animation_player.current_animation == avatar._weapon_motion_key() + "_hold" and avatar.weapon_root.visible, description + " restores original weapon and idle on finish")


func _verify() -> void:
	root.title = "AvatarStar gesture and resize verification"
	create_timer(110).timeout.connect(func(): push_error("Gesture and resize timeout"); quit(1))
	root.size = Vector2i(1024, 768)
	var preferences := ConfigFile.new()
	preferences.set_value("audio", "music_volume", 23.0)
	preferences.set_value("battle_controls", "sensitivity", 0.003)
	preferences.set_value("untouched", "sentinel", "keep")
	preferences.save(SETTINGS_PATH)
	var database_path := "res://artifacts/verify-gestures-resize.sqlite3"
	var store = Store.new()
	check(store.open(database_path, false), "isolated player database opens")
	for character in store.characters():
		store.delete_character(int(character.id))
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = database_path
	main.settings_path_override = SETTINGS_PATH
	root.add_child(main)
	await create_timer(1.7).timeout
	check(main.screen == "class", "empty test account starts on class selection")
	check_layout(main, "1024x768 class selection")
	main._on_class_clicked(2)
	await create_timer(0.5).timeout
	await click(main.start_button)
	await create_timer(0.6).timeout
	check(main.screen == "creation", "scaled class button receives click")
	check_layout(main, "1024x768 character creation")
	main.character_creation._select_body_type(2)
	main.character_creation.name_edit.text = "表情测试"
	await click(main.character_creation.complete_button)
	await create_timer(0.4).timeout
	check(main.screen == "selection", "scaled creation button saves and enters character selection")
	check_layout(main, "1024x768 character selection")
	await click(main.character_selection.enter_button)
	await create_timer(0.5).timeout
	check(main.screen == "lobby", "scaled Enter Game button reaches lobby")
	check_layout(main, "1024x768 lobby")
	var lobby = main.lobby
	var character_id: int = lobby.character.id
	var equipment_before: Array = main.player_store.equipment(character_id).duplicate(true)
	await change_resolution(main, 4)
	await click(lobby.category_buttons[2])
	check(lobby.items.size() == 14, "all fourteen expression items are available")
	var avatar = lobby.stage.avatar
	avatar.equip_weapon(str(equipment_before[0].id), false)
	var weapon_before: String = avatar.equipped_weapon
	var camera_size: float = lobby.stage.viewport.get_camera_3d().size
	var gestures: Array = lobby.items.duplicate(true)
	var beck_index: int = gestures.find(gestures.filter(func(item): return item.id == "gesture_beck")[0])
	await click(lobby.slot_buttons[beck_index], MOUSE_BUTTON_RIGHT)
	check(lobby.item_menu.visible and lobby.item_menu.buttons[2].text == "查看表情", "expression context menu offers View Expression")
	await save_frame("flow-gesture-context-menu")
	await click(lobby.item_menu.buttons[2])
	check(avatar.active_gesture == "gesture_beck" and not avatar.weapon_root.visible and avatar.equipped_weapon == weapon_before, "View Expression plays original wave and hides weapon temporarily")
	avatar.animation_player.advance(0.8)
	await save_frame("flow-gesture-wave")
	var position_before_repeat: float = avatar.animation_player.current_animation_position
	await click(lobby.slot_buttons[beck_index])
	check(avatar.active_gesture == "gesture_beck" and avatar.animation_player.current_animation_position < position_before_repeat, "clicking same expression restarts its animation")
	for index in range(gestures.size()):
		await click(lobby.slot_buttons[index])
		await check_motion(avatar, gestures[index].id, gestures[index].name)
	check(is_equal_approx(lobby.stage.viewport.get_camera_3d().size, camera_size) and avatar.visual_root.scale.is_equal_approx(Vector3.ONE), "expression playback preserves camera and character scale")
	avatar.play_gesture("gesture_mj")
	avatar.animation_player.advance(2.4)
	await save_frame("flow-gesture-dance")
	avatar.play_gesture("gesture_salute")
	check(avatar.active_gesture == "gesture_salute", "new expression interrupts previous expression")
	await click(lobby.category_buttons[0])
	check(avatar.active_gesture.is_empty() and avatar.weapon_root.visible, "leaving expression tab restores weapon")
	avatar.play_gesture("gesture_beck")
	avatar.equip_weapon("smg_01", true)
	check(avatar.active_gesture.is_empty() and avatar.weapon_root.visible and avatar.animation_player.current_animation.ends_with("_equip"), "weapon preview safely interrupts expression")
	avatar.equip_weapon("", false)
	avatar.play_gesture("gesture_salute")
	avatar.animation_player.advance(3.0)
	await process_frame
	check(avatar.active_gesture.is_empty() and avatar.animation_player.current_animation == "idle" and avatar.weapon_root == null, "unarmed expression returns to unarmed idle")
	for class_key in ["guardian", "assassin", "gunner", "biochemist"]:
		for gender in [1, 2]:
			avatar.configure(class_key, gender)
			avatar.equip_weapon("smg_01", false)
			for gesture in gestures:
				check(avatar.play_gesture(gesture.id), class_key + str(gender) + " plays " + gesture.id)
				var previous := bone_poses(avatar)
				avatar.animation_player.advance(0.8)
				check(previous != bone_poses(avatar), class_key + str(gender) + " bones move for " + gesture.id)
			avatar.stop_gesture()
	lobby.stage.show_character(lobby.character, weapon_before)
	await create_timer(0.55).timeout
	await change_resolution(main, 0)
	await save_frame("flow-lobby-resolution-1024")
	await change_resolution(main, 6)
	await save_frame("flow-lobby-resolution-wide")
	await change_resolution(main, 1)
	preferences.load(SETTINGS_PATH)
	check(preferences.get_value("video", "resolution_index") == 1 and preferences.get_value("audio", "music_volume") == 23 and preferences.get_value("battle_controls", "sensitivity") == 0.003 and preferences.get_value("untouched", "sentinel") == "keep", "resolution save preserves audio, controls and other preferences")
	var menu = main.settings_dialog
	main._on_settings_pressed()
	await create_timer(0.3).timeout
	await click(menu.main_buttons["视频"])
	await create_timer(0.25).timeout
	menu._select_resolution(0)
	await click(page_button(menu, "取消"))
	await create_timer(0.25).timeout
	check(root.size == Vector2i(1280, 800), "cancelled resolution change leaves native window unchanged")
	menu.dismiss()
	root.size = Vector2i(1400, 980)
	await process_frame
	await process_frame
	check_layout(main, "manually resized window")
	main._enter_battle({"map": {"id": "level11"}, "settings_path": SETTINGS_PATH})
	var battle = main.battle_session
	await battle.loaded
	battle.set_paused(true)
	var pause_menu = battle.hud.pause_panel
	pause_menu.open()
	await create_timer(0.3).timeout
	await click(pause_menu.main_buttons["视频"])
	await create_timer(0.25).timeout
	pause_menu._select_resolution(0)
	await click(page_button(pause_menu, "确认"))
	await create_timer(0.35).timeout
	check(root.size == Vector2i(1024, 768) and pause_menu.panel.get_global_rect().get_center().distance_to(Vector2(root.size) * 0.5) < 1, "in-game video settings resize actual window and keep pause menu centered")
	check(battle.hud.root_ui.get_global_rect().size.is_equal_approx(Vector2(root.size)), "battle HUD fits resized game window")
	main._return_to_lobby()
	await process_frame
	check_layout(main, "lobby after resized battle")
	check(main.player_store.equipment(character_id) == equipment_before, "expression preview and resizing preserve saved equipment")
	main.settings_dialog.resolution_index = 1
	main.settings_dialog._save_settings()
	root.size = Vector2i(1600, 1200)
	current_scene = main
	main._restore_window_size()
	await process_frame
	await process_frame
	check(root.size == Vector2i(1280, 800), "startup restores saved physical window resolution")
	main.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	print("GESTURES AND RESIZE ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
