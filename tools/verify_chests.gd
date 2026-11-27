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


func escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)
	await process_frame


func screenshot(name: String) -> void:
	if capture:
		await create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png"))


func _verify() -> void:
	create_timer(45).timeout.connect(func() -> void:
		push_error("Chest verification timed out")
		quit(1)
	)
	root.size = Vector2i(1600, 1200)
	var path := "res://artifacts/verify-chests.sqlite3"
	var store = Store.new()
	check(store.open(path, false), "isolated database opens with item migration")
	for row in store.characters():
		store.delete_character(int(row.id))
	var id: int = store.create_character({"name": "开箱验证", "class": "guardian", "body_type": 1})
	var other_id: int = store.create_character({"name": "独立箱子", "class": "assassin", "body_type": 2})
	var supplies = store.supplies
	check(supplies.catalog.size() == 637 and supplies.chests.size() == 10, "all 637 identified items and ten chest types exported")
	check(supplies.inventory(id, 1).size() > 600 and supplies.inventory(id, 2).size() == 14 and supplies.inventory(id, 3).size() == 1, "items, gestures and design cards are populated in separate categories")
	for item in supplies.catalog:
		if not ResourceLoader.exists(item.icon):
			check(false, "missing original item icon " + item.id)
	for chest in supplies.chests:
		for state in ["close", "open"]:
			check(ResourceLoader.exists("res://assets/lobby/skin_%s_%s.png" % [chest, state]), "original chest texture available " + chest + " " + state)
		for reward in supplies.chests[chest].pool:
			if supplies.reward_info(reward).is_empty():
				check(false, "unresolvable reward configuration " + str(reward))
	check(supplies.balance(id, "baoxiang_jin") == 999, "new character gets complete item inventory once")
	var stack: Dictionary = supplies.inventory(id, 1, "baoxiang_jin")[0]
	check(supplies.set_locked(id, int(stack.stack_id), true), "chest stack can be locked")
	check(supplies.open_chest(id, "baoxiang_jin", 1, int(stack.stack_id)).is_empty() and supplies.balance(id, "baoxiang_jin") == 999, "locked chest cannot be consumed")
	supplies.set_locked(id, int(stack.stack_id), false)
	check(supplies.split_stack(id, int(stack.stack_id), 7), "item stack splits atomically")
	check(supplies.inventory(id, 1, "baoxiang_jin").size() == 2 and supplies.balance(id, "baoxiang_jin") == 999, "split preserves total item quantity")
	check(not supplies.split_stack(other_id, int(stack.stack_id), 1), "cannot split another character's stack")
	var key_stack: Dictionary = supplies.inventory(id, 1, "yaoshi_jin")[0]
	supplies.set_locked(id, int(key_stack.stack_id), true)
	check(supplies.open_chest(id, "baoxiang_jin", 10).is_empty() and supplies.balance(id, "baoxiang_jin") == 999, "locked keys cannot be consumed and box balance stays intact")
	supplies.set_locked(id, int(key_stack.stack_id), false)
	store._query("UPDATE item_stacks SET quantity=3 WHERE character_id=? AND item_id='yaoshi_jin';", [id])
	check(supplies.open_chest(id, "baoxiang_jin", 10).is_empty() and supplies.balance(id, "baoxiang_jin") == 999 and int(supplies.state(id, "baoxiang_jin").opened) == 0, "insufficient ten-pull leaves all balances and progress unchanged")
	store._query("UPDATE item_stacks SET quantity=999 WHERE character_id=? AND item_id='yaoshi_jin';", [id])
	# Fail after both costs were deducted: the entire settlement must roll back.
	store._query("CREATE TEMP TRIGGER reject_test_reward BEFORE INSERT ON chest_rewards BEGIN SELECT RAISE(ABORT,'intentional rollback verification'); END;")
	check(supplies.open_chest(id, "baoxiang_jin", 1).is_empty() and supplies.balance(id, "baoxiang_jin") == 999 and supplies.balance(id, "yaoshi_jin") == 999, "reward write failure rolls back costs and granted weapons")
	store._query("DROP TRIGGER reject_test_reward;")
	check(store.inventory(id).all(func(item): return int(item.quantity) == 1), "failed reward leaves weapon copies unchanged")
	store._query("UPDATE player SET gold=0 WHERE id=1;")
	check(not supplies.buy_key(id, "baoxiang_jin") and supplies.balance(id, "yaoshi_jin") == 999, "key purchase with insufficient gold does not create keys")
	store._query("UPDATE player SET gold=100 WHERE id=1;")
	check(supplies.buy_key(id, "baoxiang_jin") and int(store.account().gold) == 0 and supplies.balance(id, "yaoshi_jin") == 1000, "key purchase deducts exact displayed gold price")
	store._query("UPDATE item_stacks SET quantity=999 WHERE character_id=? AND item_id='yaoshi_jin';", [id])
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = path
	root.add_child(main)
	main._enter_lobby(main.player_store.characters()[0])
	await create_timer(0.5).timeout
	var lobby = main.lobby
	supplies = main.player_store.supplies
	await click(lobby.category_buttons[1])
	check(lobby.category == 1 and lobby.items.size() > 600 and lobby.page_count > 24, "real item tab shows all item pages")
	var chest_index := -1
	for i in range(lobby.items.size()):
		if lobby.items[i].id == "baoxiang_jin":
			chest_index = i
			break
	check(chest_index >= 0 and chest_index < 24, "gold chest is accessible on first item page")
	await click(lobby.slot_buttons[chest_index], MOUSE_BUTTON_RIGHT)
	check(lobby.item_menu.visible and lobby.item_menu.buttons.map(func(button): return button.text) == ["分解", "拆分", "开宝箱", "加锁"], "real chest right click matches four reference actions")
	await screenshot("flow-chest-menu")
	await click(lobby.item_menu.buttons[2])
	var dialog = lobby.chest_dialog
	check(dialog.visible and dialog.chest_id == "baoxiang_jin" and dialog.progress_text.text == "0/150", "Open Chest action opens original machine and progress panel")
	await create_timer(0.4).timeout
	await screenshot("flow-chest-ready")
	var preview_weapon: String = lobby.stage.avatar.equipped_weapon
	await click(lobby.battle_button)
	check(lobby.section == "backpack" and dialog.visible, "modal blocks clicking the underlying Start Game button")
	await click(dialog.open_button)
	dialog._open_boxes(10)
	check(dialog.busy and supplies.balance(id, "baoxiang_jin") == 998, "animation guard blocks rapid duplicate opening")
	await create_timer(0.95).timeout
	check(dialog.result_items.size() == 1 and not dialog.busy and dialog.progress_text.text == "1/150", "single opening reveals one reward and advances progress")
	check(supplies.balance(id, "yaoshi_jin") == 998 and lobby.stage.avatar.equipped_weapon == preview_weapon, "single opening deducts key and preserves character preview")
	await screenshot("flow-chest-single")
	await click(dialog.ten_button)
	await create_timer(0.95).timeout
	check(dialog.result_items.size() == 10 and dialog.progress_text.text == "11/150", "ten opening displays ten actual rewards and 11/150 progress")
	check(supplies.balance(id, "baoxiang_jin") == 988 and supplies.balance(id, "yaoshi_jin") == 988, "single plus ten costs exactly eleven boxes and keys across stacks")
	var gained := 0
	for weapon in main.player_store.inventory(id):
		gained += int(weapon.quantity) - 1
	check(gained == 11, "all eleven weapon rewards are actually added as visible inventory quantities")
	check(not dialog.milestones[0].disabled and dialog.milestones[1].disabled, "first milestone is claimable after eleven openings")
	await screenshot("flow-chest-ten")
	await click(dialog.milestones[0])
	check(supplies.balance(id, "yaoshi_jin") == 990 and dialog.milestone_labels[0].text == "已领取", "milestone click grants keys and persists claimed status")
	check(supplies.claim(id, "baoxiang_jin", 0).is_empty() and supplies.balance(id, "yaoshi_jin") == 990, "milestone cannot be claimed twice")
	dialog.show_pool()
	check(dialog.preview.visible and dialog.preview_rows.size() == 484, "reward preview shows complete paginated reward pool")
	await click(dialog.preview_next)
	check(dialog.preview_page == 1, "reward preview pagination works")
	await escape()
	check(dialog.visible and not dialog.preview.visible and not main.settings_dialog.is_open(), "Escape closes reward panel before main chest window")
	dialog._switch_chest("baoxiang_yin")
	check(dialog.title.text == "白银宝箱" and dialog.progress_text.text == "0/150", "switching chest updates model, counts and independent progress")
	dialog._show_purchase()
	await escape()
	check(not dialog.purchase.visible and dialog.visible, "Escape closes purchase confirmation without spending gold")
	await escape()
	check(not dialog.visible and not main.settings_dialog.is_open(), "Escape closes chest modal without opening settings")
	await click(lobby.slot_buttons[0], MOUSE_BUTTON_RIGHT)
	await click(lobby.item_menu.buttons[1])
	check(lobby.split_dialog.visible, "item Split action opens quantity dialog")
	lobby.split_dialog.quantity.value = 12
	await click(lobby.split_dialog.confirm_button)
	check(not lobby.split_dialog.visible and supplies.inventory(id, 1, "wim_steel").size() == 2 and supplies.balance(id, "wim_steel") == 999, "real split confirmation creates a second stack without losing items")
	lobby.search.text = "碎片"
	lobby._refresh_items()
	check(lobby.items.size() > 300 and lobby.items.all(func(item): return "碎片" in str(item.name)), "all-item search filters Chinese names across every page")
	main.queue_free()
	await process_frame
	await process_frame
	store = Store.new()
	check(store.open(path, false), "chest database reopens")
	supplies = store.supplies
	check(supplies.balance(id, "baoxiang_jin") == 988 and supplies.balance(id, "yaoshi_jin") == 990, "consumed boxes and keys do not refill on restart")
	check(int(supplies.state(id, "baoxiang_jin").opened) == 11 and int(supplies.state(id, "baoxiang_jin").claimed) == 1, "progress and claimed rewards survive restart")
	check(supplies.balance(other_id, "baoxiang_jin") == 999 and int(supplies.state(other_id, "baoxiang_jin").opened) == 0, "inventory and progress are isolated per character")
	store.delete_character(id)
	for table in ["item_stacks", "item_unlocks", "weapon_amounts", "chest_progress", "chest_rewards"]:
		store._query("SELECT COUNT(*) AS total FROM " + table + " WHERE character_id=?;", [id])
		check(int(store.db.query_result[0].total) == 0, "character deletion cascades through " + table)
	store.close()
	print("CHEST CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
