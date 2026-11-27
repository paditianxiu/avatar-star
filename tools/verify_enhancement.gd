extends SceneTree

const Store = preload("res://scripts/player_store.gd")
const Battle = preload("res://scripts/battle_session.gd")
const PATH := "res://artifacts/verify-enhancement.sqlite3"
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
		event.global_position = event.position
		root.push_input(event)
		await process_frame


func drag(source: Control, destination: Control) -> void:
	var origin := source.get_global_rect().get_center()
	var target := destination.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.position = origin
	press.global_position = origin
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press)
	await process_frame
	for point in [origin + Vector2(24, 0), target]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.relative = point - origin
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion)
		await process_frame
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = target
	release.global_position = target
	root.push_input(release)
	await process_frame


func screenshot(name: String) -> void:
	if capture:
		await create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/flow-enhancement-" + name + ".png"))


func weapon(store, id: int, key: String) -> Dictionary:
	var rows: Array = store.inventory(id).filter(func(row): return row.id == key)
	return {} if rows.is_empty() else rows[0]


func set_experience(store, id: int, key: String, total: int) -> void:
	var state: Dictionary = store.enhancement.level_state(total)
	store._query("INSERT INTO weapon_enhancements(character_id,weapon_id,level,experience,revision) VALUES(?,?,?,?,1) ON CONFLICT(character_id,weapon_id) DO UPDATE SET level=excluded.level,experience=excluded.experience,revision=revision+1;", [id, key, state.level, total])


func _verify() -> void:
	create_timer(60).timeout.connect(func() -> void:
		push_error("Enhancement verification timed out")
		quit(1)
	)
	root.size = Vector2i(1600, 1200)
	var store = Store.new()
	check(store.open(PATH, false), "isolated database migrates for enhancement")
	for row in store.characters():
		store.delete_character(int(row.id))
	var id: int = store.create_character({"name": "强化测试", "class": "guardian", "body_type": 1})
	var other: int = store.create_character({"name": "独立强化", "class": "assassin", "body_type": 2})
	var enhancement = store.enhancement
	store._query("UPDATE player SET gold=0 WHERE id=1;")
	check(enhancement.enhance(id, "smg_01", "smg_02").is_empty() and weapon(store, id, "smg_02").quantity == 1, "insufficient gold preserves material weapon")
	store._query("UPDATE player SET gold=10000000 WHERE id=1;")
	var result: Dictionary = enhancement.enhance(id, "smg_01", "smg_02", false, false, 0, 0)
	check(not result.is_empty() and result.after.level == 2 and enhancement.state(id, "smg_01").level == 2, "experience advances weapon levels using configured thresholds")
	check(int(store.account().gold) == 9997000 and store.supplies.balance(id, "wim_steel") == 996 and store.supplies.balance(id, "wim_composite") == 996, "one enhancement spends exactly 3000 gold and three of both materials")
	check(weapon(store, id, "smg_02").is_empty() and store.equipment(id)[0].enhance_level == 2, "material is consumed and equipped target receives enhancement level")
	check(enhancement.state(other, "smg_01").level == 0 and not weapon(store, other, "smg_02").is_empty(), "enhancement and material consumption belong to one character")
	check(enhancement.enhance(id, "smg_01", "smg_01").is_empty(), "cannot consume the only copy of target weapon")
	check(enhancement.enhance(id, "smg_01", "shotgun_01").is_empty(), "cannot consume the only equipped material weapon")
	store.set_item_locked(id, "smg_03", true)
	check(enhancement.enhance(id, "smg_01", "smg_03").is_empty(), "locked material cannot be consumed")
	store.set_item_locked(id, "smg_01", true)
	check(enhancement.enhance(id, "smg_01", "smg_04").is_empty(), "locked target must be explicitly unlocked")
	store.set_item_locked(id, "smg_01", false)
	store._query("INSERT INTO weapon_amounts(character_id,weapon_id,quantity) VALUES(?,?,2);", [id, "smg_01"])
	var before: int = enhancement.state(id, "smg_01").total_experience
	result = enhancement.enhance(id, "smg_01", "smg_01", true)
	check(result.gain == 480 and enhancement.state(id, "smg_01").total_experience == before + 480 and weapon(store, id, "smg_01").quantity == 1, "same-name bonus and booster stack while preserving primary weapon")
	check(store.supplies.balance(id, "intensify_luck") == 997, "enabled booster consumes exactly two original blue-bottle items")
	store._query("UPDATE item_stacks SET locked=1 WHERE character_id=? AND item_id='wim_composite';", [id])
	check(enhancement.enhance(id, "smg_01", "smg_04").is_empty(), "locked material stacks are excluded from enhancement costs")
	store._query("UPDATE item_stacks SET locked=0 WHERE character_id=? AND item_id='wim_composite';", [id])
	set_experience(store, id, "bow_02", 10000)
	var plain: Dictionary = enhancement.quote(id, "pistol_02", "bow_02")
	var conversion: Dictionary = enhancement.quote(id, "pistol_02", "bow_02", false, true)
	check(plain.gain == 2620 and conversion.gain == 10120, "converter inherits all enhanced material experience versus default quarter")
	result = enhancement.enhance(id, "pistol_02", "bow_02", false, true)
	check(result.gain == 10120 and store.supplies.balance(id, "intensify_translation") == 998 and weapon(store, id, "bow_02").is_empty(), "conversion settles inherited experience and consumes only selected aid")
	var stale: Dictionary = enhancement.quote(id, "smg_01", "smg_05")
	var concurrent = Store.new()
	check(concurrent.open(PATH, false), "second SQLite connection opens the same isolated account")
	concurrent.enhancement.enhance(id, "smg_01", "smg_06")
	concurrent.close()
	var gold: int = store.account().gold
	check(enhancement.enhance(id, "smg_01", "smg_05", false, false, stale.revision, stale.material_revision).is_empty() and int(store.account().gold) == gold and not weapon(store, id, "smg_05").is_empty(), "stale preview from another connection cannot charge again")
	before = enhancement.state(id, "smg_01").total_experience
	var steel: int = store.supplies.balance(id, "wim_steel")
	store._query("CREATE TEMP TRIGGER reject_enhancement BEFORE UPDATE ON weapon_enhancements BEGIN SELECT RAISE(ABORT,'intentional enhancement rollback'); END;")
	check(enhancement.enhance(id, "smg_01", "smg_05").is_empty(), "simulated persistence error rejects enhancement")
	store._query("DROP TRIGGER reject_enhancement;")
	check(int(store.account().gold) == gold and store.supplies.balance(id, "wim_steel") == steel and enhancement.state(id, "smg_01").total_experience == before and not weapon(store, id, "smg_05").is_empty(), "failed final write rolls back money, materials, weapon and experience together")
	set_experience(store, id, "smg_01", enhancement.experience_cap() - 1)
	result = enhancement.enhance(id, "smg_01", "smg_05")
	gold = store.account().gold
	check(result.after.level == 20 and result.after.total_experience == enhancement.experience_cap(), "experience is clamped at exactly level twenty")
	check(enhancement.enhance(id, "smg_01", "smg_07").is_empty() and int(store.account().gold) == gold and not weapon(store, id, "smg_07").is_empty(), "level twenty cannot spend resources on another enhancement")
	var battle := Battle.new()
	battle.equipment = store.equipment(id)
	check(battle.weapon_damage() == 48, "level twenty doubles actual equipped SMG damage")
	battle.free()
	gold = store.account().gold
	check(enhancement.buy_auxiliary(id, "intensify_luck") and int(store.account().gold) == gold - 1000 and store.supplies.balance(id, "intensify_luck") == 999, "buying aid grants exact displayed amount and charges exact gold")
	store.close()
	check(store.open(PATH, false), "database reopens after upgrades")
	enhancement = store.enhancement
	check(enhancement.state(id, "smg_01").level == 20 and weapon(store, id, "smg_02").is_empty() and weapon(store, id, "bow_02").is_empty(), "enhanced levels survive restart and consumed weapons do not refill")
	check(store.supplies._grant(id, "baoxiang_jin", {"kind": "weapon", "id": "smg_02", "quantity": 1}, "test_reward") and weapon(store, id, "smg_02").quantity == 1, "chest can grant a previously consumed weapon back as exactly one plain copy")
	check(store.supplies.balance(id, "wim_steel") < 999 and enhancement.state(other, "smg_01").level == 0, "restart preserves costs and character isolation")
	store._query("UPDATE player SET gold=100000 WHERE id=1;")
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = PATH
	main.settings_path_override = "res://artifacts/verify-enhancement.cfg"
	root.add_child(main)
	main._enter_lobby(main.player_store.characters().filter(func(row): return int(row.id) == other)[0])
	await create_timer(0.5).timeout
	var lobby = main.lobby
	await click(lobby.enhancement_button)
	var panel = lobby.enhancement_panel
	check(lobby.section == "enhancement" and panel.visible and not lobby.backpack_root.visible, "top navigation opens original enhancement machine")
	check(panel.weapon_buttons.size() == 12 and panel.material_buttons.size() == 12, "both weapon inventories are paginated in reference twelve-slot layout")
	await screenshot("empty")
	await click(lobby.character_button)
	await click(lobby.slot_buttons[0], MOUSE_BUTTON_RIGHT)
	var selected: String = lobby.selected_item.id
	await click(lobby.item_menu.buttons[1])
	check(panel.visible and panel.target_id == selected and not lobby.item_menu.visible, "right-click Enhance opens machine with selected weapon")
	await drag(panel.material_buttons[0], panel.material_slot)
	check(not panel.material_id.is_empty() and panel.plan.valid and not panel.enhance_button.disabled, "real drag selects consumable material and enables enhancement")
	await click(panel.booster)
	check(panel.plan.costs.has("intensify_luck"), "real aid checkbox updates costs and projected experience")
	await screenshot("ready")
	gold = main.player_store.account().gold
	await click(panel.enhance_button)
	check(panel.busy and main.player_store.account().gold == gold - 3000, "actual Enhance click persists one settlement before animation")
	panel._enhance()
	check(main.player_store.account().gold == gold - 3000, "animation guard prevents rapid duplicate charge")
	await create_timer(1.15).timeout
	check(not panel.busy and panel.result.visible and main.player_store.enhancement.state(other, selected).level > 0, "machine animation reveals success and saved level")
	await screenshot("success")
	panel._show_purchase("intensify_luck")
	await screenshot("purchase")
	await click(panel.purchase_confirm)
	check(not panel.purchase.visible, "purchase confirmation closes after granting aid")
	set_experience(main.player_store, other, selected, main.player_store.enhancement.experience_cap())
	panel._select_target(selected)
	check(panel.enhance_button.disabled and panel.experience_text.text.contains("满级"), "max-level screen disables enhancement and explains cap")
	await screenshot("max-level")
	root.size = Vector2i(1024, 768)
	await screenshot("small-window")
	check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(main.page_root.get_global_rect()), "enhancement page fits small game window")
	await click(lobby.character_button)
	check(lobby.backpack_root.visible and not panel.visible, "Character navigation restores backpack")
	await click(lobby.enhancement_button)
	await click(lobby.battle_button)
	check(lobby.section == "battle" and not panel.visible and lobby.battle_browser.visible, "Start Game leaves enhancement for map browser")
	main.queue_free()
	await process_frame
	await process_frame
	store = Store.new()
	store.open(PATH, false)
	store.delete_character(id)
	store._query("SELECT (SELECT COUNT(*) FROM weapon_enhancements WHERE character_id=?) + (SELECT COUNT(*) FROM weapon_unlocks WHERE character_id=?) AS total;", [id, id])
	check(int(store.db.query_result[0].total) == 0, "deleting character cleans enhancement and unlock records")
	store.close()
	print("ENHANCEMENT CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
