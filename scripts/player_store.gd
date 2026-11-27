extends RefCounted

const DEFAULT_PATH := "user://players.sqlite3"
const INVENTORY_PATH := "res://assets/lobby/weapon_inventory.json"
const DEFAULT_CURRENCY := 99999999
const STARTERS := {
	"guardian": ["smg_01", "shotgun_01", "bow_01"],
	"assassin": ["pistol_01", "sniperrifle_01", "knives_01"],
	"gunner": ["grenade_01", "rpg_01", "machinegun_01"],
	"biochemist": ["grenadelauncher_01", "sprayer_01", "crossbow_01"],
}

var db
var path := DEFAULT_PATH
var error_message := ""
var weapon_catalog: Array = []
var ready := false
var supplies = preload("res://scripts/supply_store.gd").new()
var skills = preload("res://scripts/skill_store.gd").new()
var enhancement = preload("res://scripts/enhancement_store.gd").new()


func open(database_path: String = DEFAULT_PATH, migrate_legacy: bool = true) -> bool:
	path = database_path
	weapon_catalog = JSON.parse_string(FileAccess.get_file_as_string(INVENTORY_PATH))
	if not ClassDB.class_exists("SQLite"):
		error_message = "SQLite 插件未能加载"
		return false
	db = ClassDB.instantiate("SQLite")
	db.path = path
	db.foreign_keys = true
	db.verbosity_level = 0
	if not db.open_db():
		error_message = db.error_message
		return false
	var schema := [
		"PRAGMA journal_mode=WAL;",
		"PRAGMA busy_timeout=3000;",
		"CREATE TABLE IF NOT EXISTS player (id INTEGER PRIMARY KEY CHECK(id=1), gold INTEGER NOT NULL DEFAULT %d, gems INTEGER NOT NULL DEFAULT %d, vouchers INTEGER NOT NULL DEFAULT %d, selected_character INTEGER);" % [DEFAULT_CURRENCY, DEFAULT_CURRENCY, DEFAULT_CURRENCY],
		"INSERT OR IGNORE INTO player(id,gold,gems) VALUES(1,%d,%d);" % [DEFAULT_CURRENCY, DEFAULT_CURRENCY],
		"CREATE TABLE IF NOT EXISTS characters (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE COLLATE NOCASE, class TEXT NOT NULL, body_type INTEGER NOT NULL CHECK(body_type IN(1,2)), headwear INTEGER NOT NULL DEFAULT 0, eyes INTEGER NOT NULL DEFAULT 0, mouth INTEGER NOT NULL DEFAULT 0, accessory INTEGER NOT NULL DEFAULT 0, level INTEGER NOT NULL DEFAULT 1, experience INTEGER NOT NULL DEFAULT 0, preview_weapon TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);",
		"CREATE TABLE IF NOT EXISTS weapon_catalog (id TEXT PRIMARY KEY, family TEXT NOT NULL, name TEXT NOT NULL, icon TEXT NOT NULL);",
		"CREATE TABLE IF NOT EXISTS inventory (character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE, weapon_id TEXT NOT NULL REFERENCES weapon_catalog(id), PRIMARY KEY(character_id,weapon_id));",
		"CREATE TABLE IF NOT EXISTS weapon_unlocks(character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,weapon_id TEXT NOT NULL REFERENCES weapon_catalog(id),PRIMARY KEY(character_id,weapon_id));",
		"CREATE TABLE IF NOT EXISTS inventory_state (character_id INTEGER NOT NULL, weapon_id TEXT NOT NULL, locked INTEGER NOT NULL DEFAULT 0 CHECK(locked IN(0,1)), PRIMARY KEY(character_id,weapon_id), FOREIGN KEY(character_id,weapon_id) REFERENCES inventory(character_id,weapon_id) ON DELETE CASCADE);",
		"CREATE TABLE IF NOT EXISTS equipment (character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE, slot INTEGER NOT NULL CHECK(slot BETWEEN 1 AND 3), weapon_id TEXT NOT NULL, PRIMARY KEY(character_id,slot), FOREIGN KEY(character_id,weapon_id) REFERENCES inventory(character_id,weapon_id));",
	]
	for sql in schema:
		if not _query(sql):
			return false
	if not _query("BEGIN IMMEDIATE;"):
		return false
	for weapon in weapon_catalog:
		if not _query("INSERT INTO weapon_catalog(id,family,name,icon) VALUES(?,?,?,?) ON CONFLICT(id) DO UPDATE SET family=excluded.family,name=excluded.name,icon=excluded.icon;", [weapon.id, weapon.family, weapon.name, weapon.icon]):
			_query("ROLLBACK;")
			return false
	if not _query("INSERT OR IGNORE INTO inventory SELECT c.id,w.id FROM characters c CROSS JOIN weapon_catalog w WHERE NOT EXISTS(SELECT 1 FROM weapon_unlocks u WHERE u.character_id=c.id AND u.weapon_id=w.id);") or not _query("INSERT OR IGNORE INTO weapon_unlocks SELECT c.id,w.id FROM characters c CROSS JOIN weapon_catalog w;") or not _query("COMMIT;"):
		_query("ROLLBACK;")
		return false
	ready = true
	if not supplies.initialize(self):
		ready = false
		error_message = supplies.error_message
		return false
	if not skills.initialize(self):
		ready = false
		error_message = skills.error_message
		return false
	if not enhancement.initialize(self):
		ready = false
		error_message = enhancement.error_message
		return false
	if not _initialize_currencies():
		ready = false
		return false
	if migrate_legacy:
		_migrate_legacy_character()
	return true


func _initialize_currencies() -> bool:
	if not _query("BEGIN IMMEDIATE;"):
		return false
	var success := _query("PRAGMA table_info(player);")
	if success and not db.query_result.any(func(column): return column.name == "vouchers"):
		success = _query("ALTER TABLE player ADD COLUMN vouchers INTEGER NOT NULL DEFAULT %d;" % DEFAULT_CURRENCY)
	success = success and _query("CREATE TABLE IF NOT EXISTS migrations (id TEXT PRIMARY KEY);") and _query("SELECT id FROM migrations WHERE id='currency_defaults_99999999';")
	if success and db.query_result.is_empty():
		# Top up old accounts once; reopening must preserve subsequent spending.
		success = _query("UPDATE player SET gold=MAX(gold,?),gems=MAX(gems,?),vouchers=MAX(vouchers,?) WHERE id=1;", [DEFAULT_CURRENCY, DEFAULT_CURRENCY, DEFAULT_CURRENCY]) and _query("INSERT INTO migrations(id) VALUES('currency_defaults_99999999');")
	success = success and _query("PRAGMA user_version;")
	if success and int(db.query_result[0].user_version) < 7:
		success = _query("PRAGMA user_version=7;")
	if not success or not _query("COMMIT;"):
		_query("ROLLBACK;")
		return false
	return true


func _query(sql: String, bindings: Array = []) -> bool:
	if db == null:
		return false
	if not db.query_with_bindings(sql, bindings):
		error_message = db.error_message
		push_error("Player database: " + error_message)
		return false
	return true


func characters() -> Array:
	if not ready or not _query("SELECT * FROM characters ORDER BY id;"):
		return []
	return db.query_result


func selected_character_id() -> int:
	if _query("SELECT selected_character FROM player WHERE id=1;") and not db.query_result.is_empty():
		var value = db.query_result[0].selected_character
		return int(value) if value != null else 0
	return 0


func select_character(id: int) -> bool:
	return _query("UPDATE player SET selected_character=? WHERE id=1 AND EXISTS(SELECT 1 FROM characters WHERE id=?);", [id, id])


func create_character(data: Dictionary) -> int:
	if not ready:
		error_message = "数据库尚未打开"
		return 0
	if characters().size() >= 5:
		error_message = "最多可创建5个角色"
		return 0
	var role_name := str(data.get("name", "")).strip_edges()
	if role_name.length() < 3 or role_name.length() > 14 or not STARTERS.has(data.get("class", "")):
		error_message = "请检查角色名称和职业"
		return 0
	_query("SELECT id FROM characters WHERE name=?;", [role_name])
	if not db.query_result.is_empty():
		error_message = "角色名称已存在"
		return 0
	if not _query("BEGIN IMMEDIATE;"):
		return 0
	if not _query("INSERT INTO characters(name,class,body_type,headwear,eyes,mouth,accessory) VALUES(?,?,?,?,?,?,?);", [role_name, data["class"], data.get("body_type", 1), data.get("headwear", 0), data.get("eyes", 0), data.get("mouth", 0), data.get("accessory", 0)]):
		_query("ROLLBACK;")
		return 0
	var id := int(db.last_insert_rowid)
	var success := _query("INSERT INTO inventory SELECT ?,id FROM weapon_catalog;", [id])
	success = success and _query("INSERT INTO weapon_unlocks SELECT ?,id FROM weapon_catalog;", [id])
	success = success and supplies.seed_character(id)
	success = success and skills.seed_character(id)
	for slot in range(3):
		success = success and _query("INSERT INTO equipment(character_id,slot,weapon_id) VALUES(?,?,?);", [id, slot + 1, STARTERS[data["class"]][slot]])
	success = success and select_character(id)
	if not success or not _query("COMMIT;"):
		_query("ROLLBACK;")
		return 0
	error_message = ""
	return id


func delete_character(id: int) -> bool:
	if not _query("BEGIN IMMEDIATE;"):
		return false
	# Clear the account pointer before deleting the row and its owned equipment.
	if not _query("UPDATE player SET selected_character=NULL WHERE selected_character=?;", [id]) or not _query("DELETE FROM characters WHERE id=?;", [id]):
		_query("ROLLBACK;")
		return false
	return _query("COMMIT;")


func inventory(id: int, family: String = "", search: String = "") -> Array:
	var sql := "SELECT w.*,COALESCE(s.locked,0) AS locked,COALESCE(h.level,0) AS enhance_level,COALESCE(h.experience,0) AS enhance_experience,COALESCE((SELECT a.quantity FROM weapon_amounts a WHERE a.character_id=i.character_id AND a.weapon_id=w.id),1) AS quantity FROM inventory i JOIN weapon_catalog w ON w.id=i.weapon_id LEFT JOIN inventory_state s ON s.character_id=i.character_id AND s.weapon_id=i.weapon_id LEFT JOIN weapon_enhancements h ON h.character_id=i.character_id AND h.weapon_id=i.weapon_id WHERE i.character_id=?"
	var bindings: Array = [id]
	if not family.is_empty():
		sql += " AND w.family=?"
		bindings.append(family)
	if not search.is_empty():
		sql += " AND (w.name LIKE ? ESCAPE '\\' OR w.id LIKE ? ESCAPE '\\')"
		var escaped := search.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
		bindings.append("%" + escaped + "%")
		bindings.append("%" + escaped + "%")
	sql += " ORDER BY COALESCE((SELECT e.slot FROM equipment e WHERE e.character_id=i.character_id AND e.weapon_id=w.id),4), CASE WHEN w.id LIKE '%_01' THEN 0 ELSE 1 END, w.family,w.id;"
	return db.query_result if _query(sql, bindings) else []


func equipment(id: int) -> Array:
	return db.query_result if _query("SELECT e.slot,w.*,COALESCE(s.locked,0) AS locked,COALESCE(h.level,0) AS enhance_level FROM equipment e JOIN weapon_catalog w ON w.id=e.weapon_id LEFT JOIN inventory_state s ON s.character_id=e.character_id AND s.weapon_id=e.weapon_id LEFT JOIN weapon_enhancements h ON h.character_id=e.character_id AND h.weapon_id=e.weapon_id WHERE e.character_id=? ORDER BY e.slot;", [id]) else []


func set_item_locked(id: int, weapon_id: String, locked: bool) -> bool:
	if not ready or not _query("SELECT weapon_id FROM inventory WHERE character_id=? AND weapon_id=?;", [id, weapon_id]) or db.query_result.is_empty():
		error_message = "背包中没有这件武器"
		return false
	return _query("INSERT INTO inventory_state(character_id,weapon_id,locked) VALUES(?,?,?) ON CONFLICT(character_id,weapon_id) DO UPDATE SET locked=excluded.locked;", [id, weapon_id, int(locked)])


func equip(id: int, weapon_id: String, slot: int) -> bool:
	if slot < 1 or slot > 3:
		return false
	if not _query("SELECT weapon_id FROM inventory WHERE character_id=? AND weapon_id=?;", [id, weapon_id]) or db.query_result.is_empty():
		error_message = "背包中没有这件武器"
		return false
	if not _query("BEGIN IMMEDIATE;"):
		return false
	# A weapon can occupy one quick slot; equipping it again moves it.
	var success := _query("DELETE FROM equipment WHERE character_id=? AND weapon_id=?;", [id, weapon_id])
	success = success and _query("INSERT INTO equipment(character_id,slot,weapon_id) VALUES(?,?,?) ON CONFLICT(character_id,slot) DO UPDATE SET weapon_id=excluded.weapon_id;", [id, slot, weapon_id])
	success = success and _query("UPDATE characters SET preview_weapon=? WHERE id=?;", [weapon_id, id])
	if not success or not _query("COMMIT;"):
		_query("ROLLBACK;")
		return false
	return true


func account() -> Dictionary:
	if _query("SELECT * FROM player WHERE id=1;") and not db.query_result.is_empty():
		return db.query_result[0]
	return {"gold": 0, "gems": 0, "vouchers": 0}


func _migrate_legacy_character() -> void:
	# Remember migration even after the player deletes every character.
	_query("CREATE TABLE IF NOT EXISTS migrations (id TEXT PRIMARY KEY);")
	_query("SELECT id FROM migrations WHERE id='legacy_character';")
	if not db.query_result.is_empty():
		return
	var legacy := ConfigFile.new()
	if characters().is_empty() and legacy.load("user://avatarstar_created_character.cfg") == OK:
		var data := {}
		for key in ["name", "class", "body_type", "headwear", "eyes", "mouth", "accessory"]:
			data[key] = legacy.get_value("character", key, 0)
		if create_character(data) == 0:
			return
	_query("INSERT OR IGNORE INTO migrations(id) VALUES('legacy_character');")


func close() -> void:
	if db != null:
		db.close_db()
		db = null
	ready = false
