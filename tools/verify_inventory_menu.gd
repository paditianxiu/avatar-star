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
	await click_at(control.get_global_rect().get_center(), button)


func click_at(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event)
		await process_frame


func capture_page(name: String) -> void:
	if capture:
		await create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png"))


func _verify() -> void:
	root.size = Vector2i(1600, 1200)
	var path := "res://artifacts/verify-inventory-menu.sqlite3"
	var store = Store.new()
	check(store.open(path, false), "isolated inventory database opens")
	for row in store.characters():
		store.delete_character(int(row.id))
	var id: int = store.create_character({"name": "背包测试", "class": "guardian", "body_type": 1})
	var other_id: int = store.create_character({"name": "独立背包", "class": "guardian", "body_type": 2})
	# Simulate a save produced before lock state was added.
	store._query("DROP TABLE inventory_state;")
	store._query("PRAGMA user_version=1;")
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = path
	root.add_child(main)
	main._enter_lobby(main.player_store.characters()[0])
	await create_timer(0.5).timeout
	var lobby = main.lobby
	check(lobby.category == 0 and lobby.category_buttons.size() == 4, "backpack has four category tabs and defaults to equipment")
	check(lobby.items.size() == 484 and lobby.slot_buttons.size() == 24, "legacy save keeps complete weapon inventory")
	check(lobby.category_buttons[0].button_pressed, "equipment tab is selected")
	var chosen: Dictionary = lobby.items[8].duplicate(true)
	var preview_before: String = lobby.stage.avatar.equipped_weapon
	var equipment_before: Array = main.player_store.equipment(id).duplicate(true)
	await click(lobby.slot_buttons[8], MOUSE_BUTTON_RIGHT)
	check(lobby.item_menu.visible and lobby.item_menu.item.id == chosen.id, "real right click opens menu for clicked item")
	check(lobby.item_menu.buttons.map(func(button): return button.text) == ["分解", "强化", "预览", "加锁"], "menu has four reference actions in order")
	check(lobby.stage.avatar.equipped_weapon == preview_before, "opening menu preserves current preview")
	check(main.player_store.equipment(id) == equipment_before, "opening menu preserves saved equipment")
	var click_point: Vector2 = lobby.item_menu.get_global_transform_with_canvas().affine_inverse() * lobby.slot_buttons[8].get_global_rect().get_center()
	check(lobby.item_menu.card.position.distance_to(click_point) < 1, "menu appears at actual clicked slot")
	await capture_page("flow-inventory-menu")
	# The former blank Skills tab is now an active navigation target.
	await click_at(Vector2(450, 200))
	check(not lobby.item_menu.visible, "clicking outside closes menu")
	await click(lobby.slot_buttons[8], MOUSE_BUTTON_RIGHT)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame
	check(not lobby.item_menu.visible and not main.settings_dialog.is_open(), "Escape closes menu before opening settings")
	await click(lobby.slot_buttons[8], MOUSE_BUTTON_RIGHT)
	await click(lobby.item_menu.buttons[2])
	check(not lobby.item_menu.visible and lobby.stage.avatar.equipped_weapon == chosen.id, "Preview action loads original weapon model")
	check(lobby.stage.avatar.weapon_audio.playing, "Preview action retains weapon swap sound")
	await click(lobby.slot_buttons[8], MOUSE_BUTTON_RIGHT)
	await click(lobby.item_menu.buttons[3])
	var owned: Array = main.player_store.inventory(id)
	check(int(owned.filter(func(item): return item.id == chosen.id)[0].locked) == 1, "Lock action saves to SQLite")
	check(int(main.player_store.inventory(other_id).filter(func(item): return item.id == chosen.id)[0].locked) == 0, "lock state belongs to one character")
	await capture_page("flow-inventory-locked")
	await click(lobby.slot_buttons[8], MOUSE_BUTTON_RIGHT)
	check(lobby.item_menu.buttons[3].text == "解锁", "locked item offers Unlock")
	await click(lobby.item_menu.buttons[0])
	check(lobby.item_description.text == "该物品已加锁" and main.player_store.inventory(id).size() == 484, "locked item cannot be disassembled")
	await click(lobby.slot_buttons[8], MOUSE_BUTTON_RIGHT)
	await click(lobby.item_menu.buttons[1])
	check(lobby.section == "enhancement" and lobby.enhancement_panel.target_id == chosen.id, "Enhance action opens machine with selected weapon")
	await click(lobby.character_button)
	lobby.selected_item = chosen
	lobby.active_slot = 2
	lobby._equip_selected()
	check(main.player_store.equipment(id).any(func(item): return item.id == chosen.id and int(item.slot) == 2), "locked weapon can still be equipped")
	for index in range(1, 4):
		await click(lobby.category_buttons[index])
		check(lobby.category == index and not lobby.items.is_empty() and lobby.slot_buttons.size() == mini(24, lobby.items.size()), "category shows original items: " + lobby.CATEGORIES[index])
		check(not lobby.empty_items_label.visible and lobby.selected_item.is_empty() and lobby.page == 0, "category change clears old selection and page")
		check(not lobby.filter.visible and not lobby.equip_button.visible and not lobby.item_menu.visible, "non-equipment category hides weapon controls")
		check(lobby.category_buttons.filter(func(button): return button.button_pressed).size() == 1, "exactly one category remains selected")
		if index == 1:
			await capture_page("flow-inventory-items")
	await click(lobby.category_buttons[0])
	check(lobby.items.size() == 484 and lobby.filter.visible and lobby.equip_button.visible, "Equipment restores weapons and weapon controls")
	await click(lobby.slot_buttons[0], MOUSE_BUTTON_RIGHT)
	lobby._go_to_page(1)
	check(not lobby.item_menu.visible and lobby.page == 1, "page change closes context menu")
	await click(lobby.slot_buttons[0], MOUSE_BUTTON_RIGHT)
	await click(lobby.category_buttons[1])
	check(lobby.category == 1 and not lobby.item_menu.visible, "category tab works while context menu is open")
	await click(lobby.category_buttons[0])
	lobby.item_menu.open(chosen, Vector2(1198, 898))
	check(lobby.item_menu.card.position.x + lobby.item_menu.card.size.x <= 1196 and lobby.item_menu.card.position.y + lobby.item_menu.card.size.y <= 896, "context menu stays inside screen edges")
	lobby._show_map()
	check(not lobby.item_menu.visible and not lobby.backpack_root.visible, "leaving backpack dismisses menu")
	main.queue_free()
	await process_frame
	await process_frame
	store = Store.new()
	check(store.open(path, false), "inventory database reopens")
	check(int(store.inventory(id).filter(func(item): return item.id == chosen.id)[0].locked) == 1, "lock state survives restart")
	check(not store.set_item_locked(id, "does_not_exist", true), "cannot lock an unowned item")
	check(store.set_item_locked(id, chosen.id, false) and int(store.inventory(id).filter(func(item): return item.id == chosen.id)[0].locked) == 0, "Unlock persists")
	store.set_item_locked(id, chosen.id, true)
	store.delete_character(id)
	store._query("SELECT COUNT(*) AS total FROM inventory_state WHERE character_id=?;", [id])
	check(int(store.db.query_result[0].total) == 0, "deleting character clears inventory lock state")
	store.close()
	print("INVENTORY MENU CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
