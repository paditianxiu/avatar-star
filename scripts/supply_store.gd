extends RefCounted

# Item stacks and chest settlement share PlayerStore's SQLite connection.
# No refill on startup: a per-character/item marker survives a zero balance.
var owner_store: WeakRef
var catalog: Array = []
var by_id: Dictionary = {}
var chests: Dictionary = {}
var error_message := ""
var db:
	get:
		return owner_store.get_ref().db


func _q(sql: String, bindings: Array = []) -> bool:
	var ok: bool = owner_store.get_ref()._query(sql, bindings)
	if not ok:
		error_message = "保存失败，已取消本次操作"
	return ok


func initialize(owner) -> bool:
	owner_store = weakref(owner)
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/item_inventory.json"))
	chests = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/chests.json"))
	for item in catalog:
		by_id[item.id] = item
	if not _q("BEGIN IMMEDIATE;"):
		return false
	var schema := [
		"CREATE TABLE IF NOT EXISTS item_catalog(id TEXT PRIMARY KEY,name TEXT NOT NULL,kind TEXT NOT NULL,category INTEGER NOT NULL,icon TEXT NOT NULL,sort_order INTEGER NOT NULL,initial_quantity INTEGER NOT NULL);",
		"CREATE TABLE IF NOT EXISTS item_stacks(stack_id INTEGER PRIMARY KEY AUTOINCREMENT,character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,item_id TEXT NOT NULL REFERENCES item_catalog(id),quantity INTEGER NOT NULL CHECK(quantity>=0),locked INTEGER NOT NULL DEFAULT 0 CHECK(locked IN(0,1)));",
		"CREATE INDEX IF NOT EXISTS item_stacks_owner ON item_stacks(character_id,item_id);",
		"CREATE TABLE IF NOT EXISTS item_unlocks(character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,item_id TEXT NOT NULL REFERENCES item_catalog(id),PRIMARY KEY(character_id,item_id));",
		"CREATE TABLE IF NOT EXISTS weapon_amounts(character_id INTEGER NOT NULL,weapon_id TEXT NOT NULL,quantity INTEGER NOT NULL DEFAULT 1 CHECK(quantity>0),PRIMARY KEY(character_id,weapon_id),FOREIGN KEY(character_id,weapon_id) REFERENCES inventory(character_id,weapon_id) ON DELETE CASCADE);",
		"CREATE TABLE IF NOT EXISTS chest_progress(character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,chest_id TEXT NOT NULL REFERENCES item_catalog(id),opened INTEGER NOT NULL DEFAULT 0,claimed INTEGER NOT NULL DEFAULT 0,PRIMARY KEY(character_id,chest_id));",
		"CREATE TABLE IF NOT EXISTS chest_rewards(id INTEGER PRIMARY KEY AUTOINCREMENT,character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,chest_id TEXT NOT NULL,reward_id TEXT NOT NULL,kind TEXT NOT NULL,quantity INTEGER NOT NULL,source TEXT NOT NULL,created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);",
	]
	for sql in schema:
		if not _q(sql):
			return _rollback()
	for item in catalog:
		if not _q("INSERT INTO item_catalog(id,name,kind,category,icon,sort_order,initial_quantity) VALUES(?,?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET name=excluded.name,kind=excluded.kind,category=excluded.category,icon=excluded.icon,sort_order=excluded.sort_order;", [item.id, item.name, item.kind, item.category, item.icon, item.sort_order, item.initial_quantity]):
			return _rollback()
	if not seed_character() or not _q("PRAGMA user_version;"):
		return _rollback()
	if int(db.query_result[0].user_version) < 3 and not _q("PRAGMA user_version=3;"):
		return _rollback()
	if not _q("COMMIT;"):
		return _rollback()
	return true


func seed_character(character_id: int = 0) -> bool:
	var where := "" if character_id == 0 else " AND c.id=" + str(character_id)
	return _q("INSERT INTO item_stacks(character_id,item_id,quantity) SELECT c.id,i.id,i.initial_quantity FROM characters c CROSS JOIN item_catalog i WHERE NOT EXISTS(SELECT 1 FROM item_unlocks u WHERE u.character_id=c.id AND u.item_id=i.id)" + where + ";") and _q("INSERT OR IGNORE INTO item_unlocks SELECT c.id,i.id FROM characters c CROSS JOIN item_catalog i WHERE 1=1" + where + ";")


func inventory(character_id: int, category: int = 1, search: String = "") -> Array:
	var sql := "SELECT c.*,s.stack_id,s.quantity,s.locked FROM item_stacks s JOIN item_catalog c ON c.id=s.item_id WHERE s.character_id=? AND c.category=? AND s.quantity>0"
	var args: Array = [character_id, category]
	if not search.is_empty():
		var escaped := search.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
		sql += " AND (c.name LIKE ? ESCAPE '\\' OR c.id LIKE ? ESCAPE '\\')"
		args.append("%" + escaped + "%")
		args.append("%" + escaped + "%")
	return db.query_result if _q(sql + " ORDER BY c.sort_order,s.stack_id;", args) else []


func set_locked(character_id: int, stack_id: int, locked: bool) -> bool:
	if not _q("SELECT stack_id FROM item_stacks WHERE character_id=? AND stack_id=? AND quantity>0;", [character_id, stack_id]) or db.query_result.is_empty():
		error_message = "背包中没有这件道具"
		return false
	return _q("UPDATE item_stacks SET locked=? WHERE character_id=? AND stack_id=?;", [int(locked), character_id, stack_id])


func split_stack(character_id: int, stack_id: int, quantity: int) -> bool:
	if not _q("BEGIN IMMEDIATE;"):
		return false
	if not _q("SELECT * FROM item_stacks WHERE character_id=? AND stack_id=?;", [character_id, stack_id]):
		return _rollback()
	if db.query_result.is_empty():
		return _rollback("道具不存在")
	var item: Dictionary = db.query_result[0]
	if int(item.locked) != 0 or quantity < 1 or quantity >= int(item.quantity):
		return _rollback("已加锁或拆分数量无效")
	if not _q("UPDATE item_stacks SET quantity=quantity-? WHERE stack_id=?;", [quantity, stack_id]) or not _q("INSERT INTO item_stacks(character_id,item_id,quantity) VALUES(?,?,?);", [character_id, item.item_id, quantity]) or not _q("COMMIT;"):
		return _rollback()
	return true


func balance(character_id: int, item_id: String, unlocked_only: bool = false) -> int:
	var clause := " AND locked=0" if unlocked_only else ""
	return int(db.query_result[0].total) if _q("SELECT COALESCE(SUM(quantity),0) AS total FROM item_stacks WHERE character_id=? AND item_id=?" + clause + ";", [character_id, item_id]) else 0


func state(character_id: int, chest_id: String) -> Dictionary:
	if not chests.has(chest_id):
		return {}
	var info: Dictionary = chests[chest_id]
	var result := {"boxes": balance(character_id, chest_id), "keys": balance(character_id, info.key_id), "available_boxes": balance(character_id, chest_id, true), "available_keys": balance(character_id, info.key_id, true), "opened": 0, "claimed": 0}
	if _q("SELECT * FROM chest_progress WHERE character_id=? AND chest_id=?;", [character_id, chest_id]) and not db.query_result.is_empty():
		result.opened = int(db.query_result[0].opened)
		result.claimed = int(db.query_result[0].claimed)
	return result


func reward_info(entry: Dictionary) -> Dictionary:
	var data: Dictionary = {}
	if entry.kind == "weapon":
		for weapon in owner_store.get_ref().weapon_catalog:
			if weapon.id == entry.id:
				data = weapon.duplicate(true)
				break
	else:
		data = by_id.get(entry.id, {}).duplicate(true)
	if not data.is_empty():
		data.merge(entry, true)
	return data


func open_chest(character_id: int, chest_id: String, count: int, selected_stack: int = 0) -> Array:
	error_message = ""
	if not chests.has(chest_id) or count not in [1, 10]:
		error_message = "无效的开箱请求"
		return []
	if not _q("BEGIN IMMEDIATE;"):
		return []
	if selected_stack != 0:
		if not _q("SELECT locked FROM item_stacks WHERE character_id=? AND stack_id=? AND item_id=?;", [character_id, selected_stack, chest_id]):
			_rollback()
			return []
		if db.query_result.is_empty() or int(db.query_result[0].locked) != 0:
			_rollback("该宝箱已加锁或不存在")
			return []
	var info: Dictionary = chests[chest_id]
	if balance(character_id, chest_id, true) < count or balance(character_id, info.key_id, true) < count:
		_rollback("宝箱或钥匙不足，已加锁的物品不能消耗")
		return []
	if not _consume(character_id, chest_id, count, selected_stack) or not _consume(character_id, info.key_id, count):
		_rollback()
		return []
	var total_weight := 0
	for reward in info.pool:
		total_weight += int(reward.weight)
	var results: Array = []
	for _i in range(count):
		var roll := randi_range(1, total_weight)
		for reward in info.pool:
			roll -= int(reward.weight)
			if roll <= 0:
				if not _grant(character_id, chest_id, reward, "open"):
					_rollback()
					return []
				results.append(reward_info(reward))
				break
	if not _q("INSERT INTO chest_progress(character_id,chest_id,opened) VALUES(?,?,?) ON CONFLICT(character_id,chest_id) DO UPDATE SET opened=opened+excluded.opened;", [character_id, chest_id, count]) or not _q("COMMIT;"):
		_rollback()
		return []
	return results


func claim(character_id: int, chest_id: String, milestone: int) -> Array:
	error_message = ""
	if not chests.has(chest_id) or milestone < 0 or milestone >= chests[chest_id].milestones.size():
		return []
	if not _q("BEGIN IMMEDIATE;"):
		return []
	var progress := state(character_id, chest_id)
	var info: Dictionary = chests[chest_id].milestones[milestone]
	var bit := 1 << milestone
	if int(progress.opened) < int(info.threshold) or (int(progress.claimed) & bit) != 0:
		_rollback("尚未达到开启次数，或奖励已经领取")
		return []
	var results: Array = []
	for reward in info.rewards:
		if not _grant(character_id, chest_id, reward, "milestone_" + str(milestone)):
			_rollback()
			return []
		results.append(reward_info(reward))
	if not _q("UPDATE chest_progress SET claimed=claimed|? WHERE character_id=? AND chest_id=?;", [bit, character_id, chest_id]) or not _q("COMMIT;"):
		_rollback()
		return []
	return results


func buy_key(character_id: int, chest_id: String) -> bool:
	if not chests.has(chest_id) or not _q("BEGIN IMMEDIATE;"):
		return false
	var info: Dictionary = chests[chest_id]
	if not _q("SELECT gold FROM player WHERE id=1;"):
		return _rollback()
	if int(db.query_result[0].gold) < int(info.key_price):
		return _rollback("金币不足")
	if not _q("UPDATE player SET gold=gold-? WHERE id=1;", [info.key_price]) or not _grant(character_id, chest_id, {"id": info.key_id, "kind": "item", "quantity": 1}, "gold_purchase") or not _q("COMMIT;"):
		return _rollback()
	return true


func _consume(character_id: int, item_id: String, amount: int, preferred: int = 0) -> bool:
	if not _q("SELECT stack_id,quantity FROM item_stacks WHERE character_id=? AND item_id=? AND locked=0 AND quantity>0 ORDER BY CASE WHEN stack_id=? THEN 0 ELSE 1 END,stack_id;", [character_id, item_id, preferred]):
		return false
	var stacks: Array = db.query_result.duplicate(true)
	for stack in stacks:
		var take := mini(amount, int(stack.quantity))
		if not _q("UPDATE item_stacks SET quantity=quantity-? WHERE stack_id=?;", [take, stack.stack_id]):
			return false
		amount -= take
		if amount == 0:
			return true
	return false


func _grant(character_id: int, chest_id: String, reward: Dictionary, source: String) -> bool:
	var amount := int(reward.quantity)
	if amount <= 0 or reward_info(reward).is_empty():
		error_message = "奖励配置无效"
		return false
	if reward.kind == "weapon":
		if not _q("SELECT COALESCE((SELECT quantity FROM weapon_amounts WHERE character_id=? AND weapon_id=?),1) AS quantity FROM inventory WHERE character_id=? AND weapon_id=?;", [character_id, reward.id, character_id, reward.id]):
			return false
		var previous := 0 if db.query_result.is_empty() else int(db.query_result[0].quantity)
		if not _q("INSERT OR IGNORE INTO inventory(character_id,weapon_id) VALUES(?,?);", [character_id, reward.id]) or not _q("INSERT OR IGNORE INTO weapon_unlocks(character_id,weapon_id) VALUES(?,?);", [character_id, reward.id]) or not _q("INSERT INTO weapon_amounts(character_id,weapon_id,quantity) VALUES(?,?,?) ON CONFLICT(character_id,weapon_id) DO UPDATE SET quantity=excluded.quantity;", [character_id, reward.id, previous + amount]):
			return false
	else:
		if not _q("SELECT stack_id FROM item_stacks WHERE character_id=? AND item_id=? AND locked=0 ORDER BY stack_id LIMIT 1;", [character_id, reward.id]):
			return false
		if db.query_result.is_empty():
			if not _q("INSERT INTO item_stacks(character_id,item_id,quantity) VALUES(?,?,?);", [character_id, reward.id, amount]):
				return false
		elif not _q("UPDATE item_stacks SET quantity=quantity+? WHERE stack_id=?;", [amount, db.query_result[0].stack_id]):
			return false
	return _q("INSERT INTO chest_rewards(character_id,chest_id,reward_id,kind,quantity,source) VALUES(?,?,?,?,?,?);", [character_id, chest_id, reward.id, reward.kind, amount, source])


func _rollback(message: String = "") -> bool:
	if not message.is_empty():
		error_message = message
	_q("ROLLBACK;")
	return false
