extends SceneTree

const Store = preload("res://scripts/player_store.gd")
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


func click(control: Control, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var point := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event)
		await process_frame


func drag(source: Control, target: Control) -> bool:
	var start := source.get_global_rect().get_center()
	var end := target.get_global_rect().get_center()
	var previous := start
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start
	press.global_position = start
	root.push_input(press)
	await process_frame
	for i in range(1, 7):
		var motion := InputEventMouseMotion.new()
		motion.position = start.lerp(end, i / 6.0)
		motion.global_position = motion.position
		motion.relative = motion.position - previous
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		previous = motion.position
		root.push_input(motion)
		await process_frame
	var dragging := root.gui_is_dragging()
	press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = end
	press.global_position = end
	root.push_input(press)
	await process_frame
	return dragging


func screenshot(name: String) -> void:
	if capture:
		await create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png"))


func _verify() -> void:
	create_timer(55).timeout.connect(func() -> void:
		push_error("Skills verification timed out")
		quit(1)
	)
	root.size = Vector2i(1600, 1200)
	var path := "res://artifacts/verify-skills.sqlite3"
	var store = Store.new()
	check(store.open(path, false), "isolated skill database opens")
	for row in store.characters():
		store.delete_character(int(row.id))
	var ids := {}
	for job in ["gunner", "assassin", "guardian", "biochemist"]:
		var id: int = store.create_character({"name": "技能_" + job, "class": job, "body_type": 1})
		ids[job] = id
		check(id > 0, "creates " + job)
		var state: Dictionary = store.skills.snapshot(id)
		check(state.remaining == 15 and state.levels.size() == 5, "new character has five skills and fifteen points " + job)
		var definitions: Array = store.skills.list_class(job)
		for skill in definitions:
			check(ResourceLoader.exists(skill.icon) and ResourceLoader.exists(skill.disabled_icon) and not skill.description.is_empty(), "original grey/color artwork and Chinese description " + skill.id)
		var expected_active: int = definitions.filter(func(skill): return skill.active).size()
		check(store.skills.shortcuts(id).size() == expected_active, "all profession active skills preset in shortcuts " + job)
	# Simulate a v3 save with characters/inventory, before skills existed.
	for table in ["skill_shortcuts", "character_skills", "skill_profiles", "skill_catalog"]:
		store._query("DROP TABLE " + table + ";")
	store._query("PRAGMA user_version=3;")
	store.close()
	check(store.open(path, false), "existing v3 account migrates without losing characters")
	check(store.characters().size() == 4 and store.equipment(int(ids.gunner)).size() == 3 and store.skills.snapshot(int(ids.gunner)).remaining == 15, "migration seeds skills and keeps existing weapon equipment")
	var id: int = ids.gunner
	var initial: Dictionary = store.skills.snapshot(id)
	var invalid: Dictionary = initial.levels.duplicate()
	for key in invalid:
		invalid[key] = 5
	check(not store.skills.save(id, invalid, int(initial.revision)), "rejects point budget overrun")
	invalid = initial.levels.duplicate()
	invalid.shield = 6
	check(not store.skills.save(id, invalid, int(initial.revision)), "rejects level above five")
	invalid.shield = -1
	check(not store.skills.save(id, invalid, int(initial.revision)), "rejects negative level")
	invalid.shield = 1.5
	check(not store.skills.save(id, invalid, int(initial.revision)), "rejects fractional level")
	invalid.erase("shield")
	invalid.cure = 1
	check(not store.skills.save(id, invalid, int(initial.revision)), "rejects foreign profession skill")
	check(store.skills.snapshot(id) == initial, "invalid writes leave complete skill state unchanged")
	var valid: Dictionary = initial.levels.duplicate()
	valid.shield = 2
	store._query("CREATE TEMP TRIGGER reject_skill_test BEFORE UPDATE ON character_skills WHEN NEW.skill_id='gallop' BEGIN SELECT RAISE(ABORT,'intentional skill rollback verification'); END;")
	check(not store.skills.save(id, valid, int(initial.revision)), "database write failure rejects entire allocation")
	check(store.skills.snapshot(id) == initial, "mid-allocation failure rolls back earlier level updates and revision")
	store._query("DROP TRIGGER reject_skill_test;")
	check(store.skills.save(id, valid, int(initial.revision)), "valid allocation commits")
	check(not store.skills.save(id, initial.levels, int(initial.revision)), "stale revision cannot overwrite newer allocation")
	check(store.skills.save(id, initial.levels, int(store.skills.snapshot(id).revision)), "can save reset after reload")
	check(not store.skills.assign_shortcut(id, "tenacity", 6), "passive skills cannot enter active bar")
	check(not store.skills.assign_shortcut(id, "cure", 6), "foreign profession cannot enter active bar")
	check(not store.skills.assign_shortcut(id, "shield", 3), "skill shortcut cannot replace weapon slots")
	check(not store.skills.assign_shortcut(id, "shield", 13), "rejects shortcut out of range")
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = path
	root.add_child(main)
	await process_frame
	store = main.player_store
	var lobby = main.lobby
	for data in store.characters():
		main._enter_lobby(data)
		# Character selection has its own 0.48 s entrance tween. Compare the
		# settled proportions so that animation progress is not a false resize.
		await create_timer(0.55).timeout
		var camera_size: float = lobby.stage.viewport.get_camera_3d().size
		var original_scale: Vector3 = lobby.stage.avatar.visual_root.scale
		await click(lobby.personal_tabs[1])
		var panel = lobby.skill_panel
		check(lobby.personal_page == 1 and panel.visible and not lobby.inventory_root.visible, "actual Skills tab opens for " + data["class"])
		check(lobby.equipment_markers.all(func(marker): return not marker.visible), "skills hide backpack equipment markers")
		check(is_equal_approx(lobby.stage.viewport.get_camera_3d().size, camera_size) and lobby.stage.avatar.visual_root.scale == original_scale, "skills preserve original character proportions")
		check(panel.entries.size() == 5 and panel.remaining() == 15 and panel.finish_button.disabled, "five rows and saved fifteen-point baseline")
		check(panel.rows[0].title.text.begins_with(panel.entries[0].name), "profession skill names match catalog")
		await screenshot("flow-skills-" + data["class"])
		await click(panel.rows[0].plus)
		check(panel.remaining() == 14 and panel.draft[panel.entries[0].id] == 1 and panel.rows[0].pending.size.x == 74, "plus updates point count and original level bar")
		check(panel.point_audio.stream.resource_path.ends_with("ability_point_lv1.wav") and panel.point_audio.bus == "Sound Effect", "plus plays original level sound")
		await click(panel.rows[0].minus)
		check(panel.remaining() == 15 and panel.rows[0].minus.disabled, "minus refunds pending point and stops at zero")
		for row in range(3):
			for point in range(5):
				await click(panel.rows[row].plus)
		check(panel.remaining() == 0 and panel.rows.all(func(row): return row.plus.disabled), "budget exhaustion disables every plus")
		check(panel.rows[0].pending.size.x == 364, "MAX fills original bar completely")
		panel.adjust(0, 1)
		check(panel.draft[panel.entries[0].id] == 5, "level stays bounded even for direct extra adjustment")
		await screenshot("flow-skills-allocated-" + data["class"])
		await click(panel.finish_button)
		check(store.skills.snapshot(int(data.id)).remaining == 0 and not panel.is_dirty(), "Complete persists all allocated points")
		check(panel.rows[0].minus.disabled, "saved ranks require reset to refund")
		await click(panel.reset_button)
		check(panel.dialog.visible, "reset asks in-game confirmation")
		await click(panel.dialog_buttons[1])
		check(not panel.dialog.visible and panel.remaining() == 0, "cancel reset preserves allocation")
		await click(panel.reset_button)
		await click(panel.dialog_buttons[0])
		check(panel.remaining() == 15 and panel.is_dirty() and store.skills.snapshot(int(data.id)).remaining == 0, "reset returns fifteen draft points without writing early")
		await click(lobby.personal_tabs[0])
		check(panel.dialog.visible and lobby.personal_page == 1, "navigation protects uncommitted allocation")
		await click(panel.dialog_buttons[2])
		check(lobby.personal_page == 1 and panel.is_dirty(), "continue editing retains draft")
		await click(lobby.personal_tabs[0])
		await click(panel.dialog_buttons[1])
		check(lobby.personal_page == 0 and lobby.inventory_root.visible, "discard pending allocation returns to backpack")
		await click(lobby.personal_tabs[1])
		check(panel.remaining() == 0 and not panel.is_dirty(), "reopening restores last completed allocation")
		await click(panel.reset_button)
		await click(panel.dialog_buttons[0])
		await click(panel.finish_button)
		check(store.skills.snapshot(int(data.id)).remaining == 15, "completed reset persists refund")
	# Verify actual drag/drop, right click, subpage switching and leaving with save.
	var data: Dictionary = store.characters().filter(func(row): return row["class"] == "guardian")[0]
	main._enter_lobby(data)
	await process_frame
	await click(lobby.personal_tabs[1])
	var panel = lobby.skill_panel
	var weapons_before: Array = store.equipment(int(data.id)).duplicate(true)
	var was_dragging: bool = await drag(panel.rows[0].icon, lobby.skill_quickslots[12])
	check(was_dragging and store.skills.shortcuts(int(data.id)).any(func(skill): return skill.slot == 12 and skill.id == "cure"), "real mouse drag assigns skill to slot twelve")
	await drag(lobby.skill_quickslots[12], lobby.skill_quickslots[5])
	check(lobby.skill_quickslots[5].skill.id == "cure" and lobby.skill_quickslots[12].skill.id == "shock", "dragging occupied shortcuts swaps them")
	var shortcuts_before: Array = store.skills.shortcuts(int(data.id)).duplicate(true)
	was_dragging = await drag(panel.rows[2].icon, lobby.skill_quickslots[10])
	check(not was_dragging and store.skills.shortcuts(int(data.id)) == shortcuts_before, "passive skill mouse drag is rejected")
	await click(lobby.skill_quickslots[12], MOUSE_BUTTON_RIGHT)
	check(lobby.skill_quickslots[12].skill.is_empty(), "right click removes and persists skill shortcut")
	check(store.equipment(int(data.id)) == weapons_before, "skill operations preserve all three equipped weapons")
	await click(panel.rows[0].plus)
	await click(panel.tabs[1])
	check(panel.subpage == 1 and panel.dungeon_root.visible and panel.draft.cure == 1, "dungeon tab preserves pending profession points")
	var descriptions: Array = panel.dungeon_root.find_children("*", "Label", true, false)
	check(descriptions.all(func(label): return label.size.x <= 540), "dungeon descriptions wrap within the panel")
	await screenshot("flow-skills-dungeon")
	await click(panel.tabs[0])
	check(panel.profession_root.visible and panel.draft.cure == 1, "profession tab restores pending allocation")
	await click(lobby.battle_button)
	check(panel.dialog.visible and lobby.section == "backpack", "Start Game also protects pending skills")
	await screenshot("flow-skills-save-prompt")
	await click(panel.dialog_buttons[0])
	check(lobby.section == "battle" and store.skills.snapshot(int(data.id)).levels.cure == 1, "save and continue commits before opening map")
	lobby._show_backpack()
	await click(lobby.personal_tabs[1])
	await screenshot("flow-skills-saved")
	var tooltip: Control = panel.rows[0].icon._make_custom_tooltip(panel.rows[0].icon.tooltip_text)
	root.add_child(tooltip)
	await process_frame
	check(tooltip.size.x <= 410 and tooltip.size.y > 50, "skill descriptions use a bounded readable tooltip")
	tooltip.queue_free()
	var expected_state: Dictionary = store.skills.snapshot(int(data.id))
	var expected_slots: Array = store.skills.shortcuts(int(data.id))
	main.queue_free()
	await process_frame
	await process_frame
	var reopened = Store.new()
	check(reopened.open(path, false), "skills database reopens")
	check(reopened.skills.snapshot(int(data.id)) == expected_state, "levels and remaining points survive restart without refill")
	check(reopened.skills.shortcuts(int(data.id)) == expected_slots, "custom shortcut positions and removed slots survive restart")
	check(reopened.skills.snapshot(int(ids.gunner)).remaining == 15, "another character keeps independent points")
	reopened._query("PRAGMA user_version;")
	check(int(reopened.db.query_result[0].user_version) == 7, "database retains currency migration version")
	reopened.delete_character(int(data.id))
	reopened._query("SELECT (SELECT COUNT(*) FROM skill_profiles WHERE character_id=?) + (SELECT COUNT(*) FROM character_skills WHERE character_id=?) + (SELECT COUNT(*) FROM skill_shortcuts WHERE character_id=?) AS total;", [int(data.id), int(data.id), int(data.id)])
	check(int(reopened.db.query_result[0].total) == 0, "character deletion cascades all skill state")
	reopened.close()
	print("SKILL CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
