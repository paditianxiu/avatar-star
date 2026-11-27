extends SceneTree

const Store = preload("res://scripts/player_store.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_verify")


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ", description)
	else:
		failures += 1
		push_error(description)


func click(control: Control) -> void:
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
	create_timer(40).timeout.connect(func() -> void:
		push_error("Skill migration verification timed out")
		quit(1)
	)
	root.size = Vector2i(1600, 1200)
	if OS.get_cmdline_user_args().has("--saved-copy"):
		await verify_saved_copy()
	else:
		await verify_legacy_variants()
	print("SKILL MIGRATION CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)


func verify_legacy_variants() -> void:
	var path := "res://artifacts/verify-skill-migration.sqlite3"
	var store = Store.new()
	check(store.open(path, false), "isolated migration database opens")
	for row in store.characters():
		store.delete_character(int(row.id))
	var legacy: int = store.create_character({"name": "重装旧编号", "class": "gunner", "body_type": 1})
	var partial: int = store.create_character({"name": "重装重复编号", "class": "gunner", "body_type": 2})
	var missing: int = store.create_character({"name": "重装缺失技能", "class": "gunner", "body_type": 1})
	var guardian: int = store.create_character({"name": "护卫保留加点", "class": "guardian", "body_type": 2})
	store._query("INSERT OR IGNORE INTO skill_catalog(id,class,active) VALUES('fire','gunner',0);")
	store._query("UPDATE character_skills SET level=3,skill_id='fire' WHERE character_id=? AND skill_id='heavy';", [legacy])
	store._query("UPDATE character_skills SET level=2 WHERE character_id=? AND skill_id='shield';", [legacy])
	store._query("UPDATE skill_profiles SET total_points=17,revision=11 WHERE character_id=?;", [legacy])
	store.skills.assign_shortcut(legacy, "gallop", 12)
	store.skills.remove_shortcut(legacy, 4)
	var shortcuts: Array = store.skills.shortcuts(legacy).duplicate(true)
	var equipment: Array = store.equipment(legacy).duplicate(true)
	store._query("UPDATE character_skills SET level=2 WHERE character_id=? AND skill_id='heavy';", [partial])
	store._query("INSERT INTO character_skills(character_id,skill_id,level) VALUES(?,'fire',4);", [partial])
	store._query("DELETE FROM character_skills WHERE character_id=? AND skill_id='heavy';", [missing])
	store._query("UPDATE character_skills SET level=4 WHERE character_id=? AND skill_id='shield';", [missing])
	var guardian_state: Dictionary = store.skills.snapshot(guardian)
	guardian_state.levels.cure = 2
	store.skills.save(guardian, guardian_state.levels, int(guardian_state.revision))
	guardian_state = store.skills.snapshot(guardian)
	store._query("PRAGMA user_version=4;")
	# Force a failure halfway through repair, then verify that no saved points
	# or profile versions were partially changed by the failed startup.
	store._query("CREATE TRIGGER reject_skill_migration BEFORE INSERT ON character_skills WHEN NEW.character_id=" + str(partial) + " AND NEW.skill_id='heavy' BEGIN SELECT RAISE(ABORT,'intentional skill migration rollback verification'); END;")
	store.close()
	check(not store.open(path, false), "failed repair rejects migration")
	store._query("SELECT skill_id,level FROM character_skills WHERE character_id=? AND skill_id IN('fire','heavy');", [legacy])
	check(store.db.query_result.size() == 1 and store.db.query_result[0].skill_id == "fire" and int(store.db.query_result[0].level) == 3, "failed migration rolls back earlier skill renaming")
	store._query("SELECT revision FROM skill_profiles WHERE character_id=?;", [legacy])
	check(int(store.db.query_result[0].revision) == 11, "failed migration preserves original profile version")
	store._query("DROP TRIGGER reject_skill_migration;")
	store.close()
	check(store.open(path, false), "v4 save upgrades after failure is resolved")
	var state: Dictionary = store.skills.snapshot(legacy)
	check(state.levels.has("heavy") and not state.levels.has("fire") and int(state.levels.heavy) == 3, "legacy fire allocation moves to heavy")
	check(state.total_points == 17 and state.remaining == 12 and state.levels.shield == 2 and state.revision == 12, "migration preserves point budget and other allocation")
	check(store.skills.shortcuts(legacy) == shortcuts, "migration preserves custom and removed active shortcuts")
	check(store.equipment(legacy) == equipment, "migration preserves equipped weapons")
	var partial_state: Dictionary = store.skills.snapshot(partial)
	check(partial_state.levels.heavy == 4 and partial_state.levels.size() == 5 and partial_state.remaining == 11, "partially upgraded identifiers merge without double charging")
	var missing_state: Dictionary = store.skills.snapshot(missing)
	check(missing_state.levels.heavy == 0 and missing_state.levels.shield == 4 and missing_state.remaining == 11, "missing skill repaired at zero without resetting other allocation")
	check(store.skills.snapshot(guardian) == guardian_state, "other profession skill state remains unchanged")
	store._query("PRAGMA user_version;")
	check(int(store.db.query_result[0].user_version) == 7, "database upgrades through skills, enhancement and currency migrations")
	store.close()
	check(store.open(path, false) and store.skills.snapshot(legacy) == state and store.skills.snapshot(partial) == partial_state, "repeated startup does not repeat migration or refund points")
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = path
	root.add_child(main)
	for character in main.player_store.characters():
		main._enter_lobby(character)
		await click(main.lobby.personal_tabs[1])
		var panel = main.lobby.skill_panel
		check(panel.visible and panel.entries.size() == 5 and panel.baseline == main.player_store.skills.snapshot(int(character.id)).levels, "actual Skills click opens migrated character " + str(character.id))
	main.queue_free()
	await process_frame


func verify_saved_copy() -> void:
	var path := "res://artifacts/verify-gunner-saved-copy.sqlite3"
	if not FileAccess.file_exists(path):
		check(false, "read-only backup of existing save must be prepared first")
		return
	var raw = ClassDB.instantiate("SQLite")
	raw.path = path
	raw.verbosity_level = 0
	check(raw.open_db(), "existing save copy opens")
	raw.query("SELECT c.*,p.total_points,p.revision FROM characters c JOIN skill_profiles p ON p.character_id=c.id WHERE c.class='gunner';")
	var characters: Array = raw.query_result.duplicate(true)
	check(not characters.is_empty(), "save copy contains reported gunner character")
	var expected := {}
	for character in characters:
		raw.query_with_bindings("SELECT skill_id,level FROM character_skills WHERE character_id=?;", [int(character.id)])
		var levels := {}
		for row in raw.query_result:
			levels[row.skill_id] = int(row.level)
		levels.heavy = maxi(int(levels.get("heavy", 0)), int(levels.get("fire", 0)))
		levels.erase("fire")
		expected[int(character.id)] = levels
	raw.close_db()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = path
	root.add_child(main)
	for character in characters:
		main._enter_lobby(character)
		await click(main.lobby.personal_tabs[1])
		var panel = main.lobby.skill_panel
		check(panel.visible and panel.draft == expected[int(character.id)], "reported gunner save opens Skills with preserved allocations")
		check(panel.rows[3].title.text.begins_with("狂暴火力") and panel.rows[3].picture.texture != null, "renamed heavy skill renders original icon and title")
		if panel.remaining() > 0 and int(panel.draft.heavy) < 5:
			var before := int(panel.draft.heavy)
			await click(panel.rows[3].plus)
			await click(panel.finish_button)
			check(main.player_store.skills.snapshot(int(character.id)).levels.heavy == before + 1, "migrated save can allocate and persist heavy skill")
	main.queue_free()
	await process_frame
