extends SceneTree

const Store = preload("res://scripts/player_store.gd")
const FRESH_PATH := "res://artifacts/verify-currency-new.sqlite3"
const LEGACY_PATH := "res://artifacts/verify-currency-legacy.sqlite3"
var failures := 0


func _initialize() -> void:
	call_deferred("_verify")


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ", description)
	else:
		failures += 1
		push_error(description)


func _verify() -> void:
	create_timer(30).timeout.connect(func() -> void: quit(1))
	for path in [FRESH_PATH, LEGACY_PATH]:
		for suffix in ["", "-wal", "-shm"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	root.size = Vector2i(1600, 1200)
	var store = Store.new()
	check(store.open(FRESH_PATH, false), "new isolated account opens")
	var account: Dictionary = store.account()
	check(account.gold == 99999999 and account.gems == 99999999 and account.vouchers == 99999999, "all three currencies default to 99999999")
	var id: int = store.create_character({"name": "货币默认值", "class": "guardian", "body_type": 1})
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = FRESH_PATH
	main.settings_path_override = "res://artifacts/verify-currency-defaults.cfg"
	root.add_child(main)
	main._enter_lobby(main.player_store.characters()[0])
	await create_timer(0.7).timeout
	var lobby = main.lobby
	check(lobby.gold_label.text == "99999999" and lobby.gems_label.text == "99999999" and lobby.vouchers_label.text == "99999999", "lobby displays actual balances for all three currency icons")
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.save_png(ProjectSettings.globalize_path("res://docs/screenshots/flow-currency-defaults.png"))
		picture.get_region(Rect2i(200, 108, 280, 82)).save_png(ProjectSettings.globalize_path("res://docs/screenshots/flow-currency-defaults-header.png"))
	var result: Dictionary = main.player_store.enhancement.enhance(id, "smg_01", "smg_02")
	check(not result.is_empty() and main.player_store.account().gold == 99996999, "enhancement deducts its real price from the new starting balance")
	main.player_store._query("UPDATE player SET gems=123,vouchers=456 WHERE id=1;")
	lobby._on_supplies_changed()
	check(lobby.gold_label.text == "99996999" and lobby.gems_label.text == "123" and lobby.vouchers_label.text == "456", "currency labels refresh from persisted balances after spending")
	main.queue_free()
	await process_frame
	await process_frame
	check(store.open(FRESH_PATH, false), "account reopens after spending")
	account = store.account()
	check(account.gold == 99996999 and account.gems == 123 and account.vouchers == 456, "restarting preserves spending without refilling currencies")
	store.close()
	var legacy = ClassDB.instantiate("SQLite")
	legacy.path = LEGACY_PATH
	legacy.open_db()
	legacy.query("CREATE TABLE player(id INTEGER PRIMARY KEY,gold INTEGER NOT NULL DEFAULT 0,gems INTEGER NOT NULL DEFAULT 0,selected_character INTEGER);")
	legacy.query("INSERT INTO player(id,gold,gems) VALUES(1,12,34);")
	legacy.query("PRAGMA user_version=6;")
	legacy.close_db()
	check(store.open(LEGACY_PATH, false), "old account without vouchers migrates")
	account = store.account()
	check(account.gold == 99999999 and account.gems == 99999999 and account.vouchers == 99999999, "existing account receives all three starting balances once")
	store._query("UPDATE player SET gold=0,gems=1,vouchers=2 WHERE id=1;")
	store.close()
	check(store.open(LEGACY_PATH, false), "migrated account reopens")
	account = store.account()
	check(account.gold == 0 and account.gems == 1 and account.vouchers == 2, "legacy migration never overwrites later spending")
	store.close()
	print("CURRENCY DEFAULTS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
