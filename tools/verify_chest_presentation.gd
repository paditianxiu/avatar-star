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


func screenshot(name: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png"))


func verify_drawers(dialog, chosen: String) -> void:
	check(dialog.drawer_nodes.size() == 3 and dialog.drawers.get_child_count() == 3, "three persistent drawers retain original gold/silver/copper rows")
	for i in range(dialog.DRAWER_IDS.size()):
		var id: String = dialog.DRAWER_IDS[i]
		var drawer: Control = dialog.drawer_nodes[id]
		check(is_equal_approx(drawer.position.y, 113.0 + i * 120), "drawer keeps original vertical row " + id)
		check(is_equal_approx(drawer.position.x, 397.0 if id == chosen else 262.0), "selected drawer retracts while other grades extend " + id)
	check(dialog.drawer_buttons[chosen].disabled, "retracted grade cannot be selected again behind machine")


func _verify() -> void:
	create_timer(45).timeout.connect(func() -> void:
		push_error("Chest presentation verification timed out")
		quit(1)
	)
	root.size = Vector2i(1600, 1200)
	var path := "res://artifacts/verify-chest-presentation.sqlite3"
	var store = Store.new()
	check(store.open(path, false), "presentation uses isolated database")
	for row in store.characters():
		store.delete_character(int(row.id))
	var id: int = store.create_character({"name": "宝箱动画", "class": "guardian", "body_type": 1})
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = path
	root.add_child(main)
	main._enter_lobby(main.player_store.characters()[0])
	await create_timer(0.4).timeout
	var lobby = main.lobby
	lobby._select_category(1)
	var item: Dictionary = main.player_store.supplies.inventory(id, 1, "baoxiang_jin")[0]
	lobby._open_chest(item)
	var dialog = lobby.chest_dialog
	check(dialog.switching and dialog.open_button.disabled, "opening machine animates drawer extension before enabling opening")
	await create_timer(0.4).timeout
	verify_drawers(dialog, "baoxiang_jin")
	await screenshot("flow-chest-gold-drawers")
	await click(dialog.drawer_buttons["baoxiang_yin"])
	check(dialog.chest_id == "baoxiang_yin" and dialog.switching, "actual silver button starts switch animation")
	await create_timer(0.08).timeout
	check(dialog.drawer_nodes.baoxiang_jin.position.x > 262 and dialog.drawer_nodes.baoxiang_jin.position.x < 397, "gold drawer visibly slides outward rather than teleporting")
	check(dialog.drawer_nodes.baoxiang_yin.position.x > 262 and dialog.drawer_nodes.baoxiang_yin.position.x < 397, "silver drawer visibly retracts in its fixed middle row")
	check(dialog.big_box.modulate.a > 0.3 and dialog.big_box.modulate.a < 1.0, "chest model fades in during the drawer movement")
	await create_timer(0.3).timeout
	verify_drawers(dialog, "baoxiang_yin")
	await screenshot("flow-chest-silver-drawers")
	await click(dialog.drawer_buttons["baoxiang_tong"])
	await create_timer(0.4).timeout
	verify_drawers(dialog, "baoxiang_tong")
	await screenshot("flow-chest-copper-drawers")
	dialog._switch_chest("baoxiang_jin")
	await create_timer(0.05).timeout
	dialog._switch_chest("baoxiang_yin")
	await create_timer(0.05).timeout
	dialog._switch_chest("baoxiang_jin")
	await create_timer(0.4).timeout
	verify_drawers(dialog, "baoxiang_jin")
	check(not dialog.switching and dialog.big_box.modulate.a == 1.0, "rapid switches finish at the final selected chest without stale animation")
	await click(dialog.open_button)
	while dialog.result_items.is_empty():
		await process_frame
	var started := Time.get_ticks_msec()
	check(dialog.result_banner.visible and dialog.result_timer.time_left > 4.5, "reward reveal starts a fresh five-second presentation")
	await create_timer(4.45).timeout
	check(dialog.result_banner.visible and dialog.result_items.size() == 1, "reward remains visible before its five seconds expire")
	await create_timer(0.7).timeout
	check(not dialog.result_banner.visible and dialog.result_items.is_empty(), "reward banner and icons disappear after five seconds")
	check(Time.get_ticks_msec() - started >= 5000 and dialog.status.text == "每次开启消耗1个宝箱和1把对应钥匙", "success text also clears without leaving a permanent reward hint")
	check(dialog.big_box.texture.resource_path.ends_with("skin_baoxiang_jin_close.png"), "machine returns to closed chest after reward presentation")
	check(dialog.progress_text.text == "1/150" and main.player_store.supplies.balance(id, "baoxiang_jin") == 998, "auto dismissal preserves settled reward, balance and progress")
	await screenshot("flow-chest-reward-dismissed")
	await click(dialog.open_button)
	while dialog.result_items.is_empty():
		await process_frame
	await create_timer(3.7).timeout
	await click(dialog.ten_button)
	while dialog.busy:
		await process_frame
	check(dialog.result_items.size() == 10, "next opening replaces old reward with ten new items")
	await create_timer(1.0).timeout
	check(dialog.result_banner.visible and dialog.result_items.size() == 10 and dialog.result_timer.time_left > 2.8, "old timeout cannot clear a newer reward banner")
	dialog.close()
	check(dialog.result_timer.is_stopped() and not dialog.result_banner.visible, "closing window cancels reward timeout and presentation")
	lobby._open_chest(item)
	await create_timer(0.4).timeout
	check(dialog.result_items.is_empty() and not dialog.result_banner.visible, "reopened machine does not revive old reward")
	dialog._switch_chest("baoxiang_tong")
	await create_timer(0.05).timeout
	dialog.close()
	lobby._open_chest(item)
	await create_timer(0.4).timeout
	verify_drawers(dialog, "baoxiang_jin")
	check(not dialog.switching and dialog.big_box.modulate.a == 1.0, "close during switch cancels old movement before reopening")
	main.queue_free()
	await process_frame
	await process_frame
	print("CHEST PRESENTATION CHECKS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
