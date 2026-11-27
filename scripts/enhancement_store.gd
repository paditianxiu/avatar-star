extends RefCounted

const MAX_LEVEL := 20
var owner_store: WeakRef
var config: Dictionary = {}
var error_message := ""
var db:
	get:
		return owner_store.get_ref().db


func _q(sql: String, bindings: Array = []) -> bool:
	var ok: bool = owner_store.get_ref()._query(sql, bindings)
	if not ok:
		error_message = "强化保存失败，本次消耗已取消"
	return ok


func initialize(owner) -> bool:
	owner_store = weakref(owner)
	config = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/enhancement.json"))
	if config.get("max_level", 0) != MAX_LEVEL or config.experience_per_level.size() != MAX_LEVEL:
		error_message = "强化等级配置无效"
		return false
	if not _q("BEGIN IMMEDIATE;"):
		return false
	if not _q("CREATE TABLE IF NOT EXISTS weapon_enhancements(character_id INTEGER NOT NULL,weapon_id TEXT NOT NULL,level INTEGER NOT NULL DEFAULT 0 CHECK(level BETWEEN 0 AND 20),experience INTEGER NOT NULL DEFAULT 0 CHECK(experience>=0),revision INTEGER NOT NULL DEFAULT 0,PRIMARY KEY(character_id,weapon_id),FOREIGN KEY(character_id,weapon_id) REFERENCES inventory(character_id,weapon_id) ON DELETE CASCADE);"):
		return _rollback()
	if not _q("PRAGMA user_version;"):
		return _rollback()
	if int(db.query_result[0].user_version) < 6 and not _q("PRAGMA user_version=6;"):
		return _rollback()
	return _q("COMMIT;") or _rollback()


func level_state(total: int) -> Dictionary:
	total = clampi(total, 0, experience_cap())
	var remaining := total
	var level := 0
	while level < MAX_LEVEL and remaining >= int(config.experience_per_level[level]):
		remaining -= int(config.experience_per_level[level])
		level += 1
	return {"level": level, "experience": remaining, "total_experience": total,
		"required": 0 if level == MAX_LEVEL else int(config.experience_per_level[level]),
		"damage_bonus": level * int(config.damage_percent_per_level)}


func experience_cap() -> int:
	var total := 0
	for amount in config.experience_per_level:
		total += int(amount)
	return total


func _weapon(character_id: int, weapon_id: String) -> Dictionary:
	if not _q("SELECT i.weapon_id AS id,COALESCE(a.quantity,1) AS quantity,COALESCE(s.locked,0) AS locked,COALESCE(h.experience,0) AS total_experience,COALESCE(h.revision,0) AS revision,EXISTS(SELECT 1 FROM equipment e WHERE e.character_id=i.character_id AND e.weapon_id=i.weapon_id) AS equipped FROM inventory i LEFT JOIN weapon_amounts a ON a.character_id=i.character_id AND a.weapon_id=i.weapon_id LEFT JOIN inventory_state s ON s.character_id=i.character_id AND s.weapon_id=i.weapon_id LEFT JOIN weapon_enhancements h ON h.character_id=i.character_id AND h.weapon_id=i.weapon_id WHERE i.character_id=? AND i.weapon_id=?;", [character_id, weapon_id]) or db.query_result.is_empty():
		return {}
	return db.query_result[0].duplicate(true)


func state(character_id: int, weapon_id: String) -> Dictionary:
	var weapon := _weapon(character_id, weapon_id)
	if weapon.is_empty():
		return {}
	var result := level_state(int(weapon.total_experience))
	result.revision = int(weapon.revision)
	return result


func material_weapons(character_id: int, target_id: String) -> Array:
	var result: Array = []
	var equipped: Array = owner_store.get_ref().equipment(character_id).map(func(row): return row.id)
	for entry in owner_store.get_ref().inventory(character_id):
		if int(entry.locked) != 0:
			continue
		var item: Dictionary = entry.duplicate(true)
		var preserve_primary: bool = item.id == target_id or item.id in equipped
		item.quantity = int(item.quantity) - int(preserve_primary)
		if int(item.quantity) < 1:
			continue
		# Extra copies are unenhanced; the primary copy retains its equipment and level.
		if preserve_primary:
			item.enhance_level = 0
			item.enhance_experience = 0
		result.append(item)
	return result


func quote(character_id: int, target_id: String, material_id: String, booster: bool = false, converter: bool = false) -> Dictionary:
	var result := {"valid": false, "reason": "请从左侧选择需要强化的武器", "gold": int(config.gold_cost), "costs": config.materials.duplicate(true)}
	var target := _weapon(character_id, target_id)
	if target.is_empty():
		return result
	var before := level_state(int(target.total_experience))
	result.before = before
	result.revision = int(target.revision)
	if int(target.locked) != 0:
		result.reason = "目标武器已加锁，请先在背包解锁"
		return result
	if int(before.level) >= MAX_LEVEL:
		result.reason = "已强化到最高20级"
		return result
	result.reason = "请从右侧选择一件材料武器"
	var material := _weapon(character_id, material_id)
	if material.is_empty():
		return result
	var preserve_primary: bool = target_id == material_id or int(material.equipped) != 0
	if int(material.locked) != 0 or int(material.quantity) <= int(preserve_primary):
		result.reason = "材料武器已加锁，或没有可消耗的备用武器"
		return result
	var gain := int(config.base_experience)
	if target_id == material_id:
		gain *= int(config.same_weapon_multiplier)
	if booster:
		gain *= int(config.booster_multiplier)
		result.costs[config.booster_id] = int(config.booster_quantity)
	if converter:
		result.costs[config.converter_id] = int(config.converter_quantity)
	var inherited := 0 if preserve_primary else int(material.total_experience)
	gain += inherited if converter else floori(inherited * float(config.inherit_ratio))
	result.gain = gain
	result.after = level_state(int(target.total_experience) + gain)
	result.material_revision = int(material.revision)
	result.preserve_primary = preserve_primary
	result.reason = ""
	if int(owner_store.get_ref().account().gold) < int(result.gold):
		result.reason = "金币不足：强化需要%d金币" % int(result.gold)
	for item_id in result.costs:
		if owner_store.get_ref().supplies.balance(character_id, item_id, true) < int(result.costs[item_id]):
			result.reason = "%s不足或已加锁" % str(owner_store.get_ref().supplies.by_id[item_id].name)
			break
	result.valid = str(result.reason).is_empty()
	return result


func enhance(character_id: int, target_id: String, material_id: String, booster: bool = false, converter: bool = false, expected_revision: int = -1, expected_material_revision: int = -1) -> Dictionary:
	error_message = ""
	if not _q("BEGIN IMMEDIATE;"):
		return {}
	var plan := quote(character_id, target_id, material_id, booster, converter)
	if not plan.valid:
		_rollback(str(plan.reason))
		return {}
	if (expected_revision >= 0 and expected_revision != int(plan.revision)) or (expected_material_revision >= 0 and expected_material_revision != int(plan.material_revision)):
		_rollback("武器状态已改变，请重新选择后强化")
		return {}
	if not _q("UPDATE player SET gold=gold-? WHERE id=1;", [plan.gold]):
		_rollback()
		return {}
	for item_id in plan.costs:
		if not owner_store.get_ref().supplies._consume(character_id, item_id, int(plan.costs[item_id])):
			_rollback("材料发生变化，本次强化已取消")
			return {}
	var material := _weapon(character_id, material_id)
	var remaining := int(material.quantity) - 1
	var success := true
	if remaining == 0:
		success = _q("DELETE FROM inventory WHERE character_id=? AND weapon_id=?;", [character_id, material_id])
	else:
		success = _q("INSERT INTO weapon_amounts(character_id,weapon_id,quantity) VALUES(?,?,?) ON CONFLICT(character_id,weapon_id) DO UPDATE SET quantity=excluded.quantity;", [character_id, material_id, remaining])
		if not plan.preserve_primary:
			success = success and _q("UPDATE weapon_enhancements SET level=0,experience=0,revision=revision+1 WHERE character_id=? AND weapon_id=?;", [character_id, material_id])
	success = success and _q("INSERT INTO weapon_enhancements(character_id,weapon_id,level,experience,revision) VALUES(?,?,?,?,1) ON CONFLICT(character_id,weapon_id) DO UPDATE SET level=excluded.level,experience=excluded.experience,revision=revision+1;", [character_id, target_id, int(plan.after.level), int(plan.after.total_experience)])
	if not success or not _q("COMMIT;"):
		_rollback()
		return {}
	return plan


func buy_auxiliary(character_id: int, item_id: String) -> bool:
	error_message = ""
	if not config.purchases.has(item_id) or not _q("BEGIN IMMEDIATE;"):
		return false
	var info: Dictionary = config.purchases[item_id]
	if not _q("SELECT id FROM characters WHERE id=?;", [character_id]) or db.query_result.is_empty():
		return _rollback("角色不存在")
	if int(owner_store.get_ref().account().gold) < int(info.gold):
		return _rollback("金币不足")
	if not _q("UPDATE player SET gold=gold-? WHERE id=1;", [info.gold]) or not owner_store.get_ref().supplies._grant(character_id, "enhancement", {"kind": "item", "id": item_id, "quantity": int(info.quantity)}, "gold_purchase") or not _q("COMMIT;"):
		return _rollback()
	return true


func _rollback(message: String = "") -> bool:
	if not message.is_empty():
		error_message = message
	_q("ROLLBACK;")
	return false
