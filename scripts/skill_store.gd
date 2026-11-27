extends RefCounted

const LEGACY_SKILL_IDS := {"gunner": {"fire": "heavy"}}

var owner_store: WeakRef
var catalog: Dictionary = {}
var by_id: Dictionary = {}
var error_message := ""
var db:
	get:
		return owner_store.get_ref().db


func _q(sql: String, bindings: Array = []) -> bool:
	var ok: bool = owner_store.get_ref()._query(sql, bindings)
	if not ok:
		error_message = "技能保存失败，请重试"
	return ok


func initialize(owner) -> bool:
	owner_store = weakref(owner)
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/skills.json"))
	for entries in catalog.classes.values():
		for skill in entries:
			by_id[skill.id] = skill
	if not _q("BEGIN IMMEDIATE;"):
		return false
	for sql in [
		"CREATE TABLE IF NOT EXISTS skill_catalog(id TEXT PRIMARY KEY,class TEXT NOT NULL,active INTEGER NOT NULL CHECK(active IN(0,1)));",
		"CREATE TABLE IF NOT EXISTS skill_profiles(character_id INTEGER PRIMARY KEY REFERENCES characters(id) ON DELETE CASCADE,total_points INTEGER NOT NULL CHECK(total_points>=0),revision INTEGER NOT NULL DEFAULT 0);",
		"CREATE TABLE IF NOT EXISTS character_skills(character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,skill_id TEXT NOT NULL REFERENCES skill_catalog(id),level INTEGER NOT NULL CHECK(level BETWEEN 0 AND 5),PRIMARY KEY(character_id,skill_id));",
		"CREATE TABLE IF NOT EXISTS skill_shortcuts(character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,slot INTEGER NOT NULL CHECK(slot BETWEEN 4 AND 12),skill_id TEXT NOT NULL REFERENCES skill_catalog(id),PRIMARY KEY(character_id,slot),UNIQUE(character_id,skill_id));",
	]:
		if not _q(sql):
			return _rollback()
	for skill in by_id.values():
		if not _q("INSERT INTO skill_catalog(id,class,active) VALUES(?,?,?) ON CONFLICT(id) DO UPDATE SET class=excluded.class,active=excluded.active;", [skill.id, skill["class"], int(skill.active)]):
			return _rollback()
	if not _q("SELECT id FROM characters;"):
		return _rollback()
	var characters: Array = db.query_result.duplicate(true)
	for row in characters:
		if not seed_character(int(row.id)):
			return _rollback()
	if not _q("PRAGMA user_version;"):
		return _rollback()
	if int(db.query_result[0].user_version) < 5 and not _q("PRAGMA user_version=5;"):
		return _rollback()
	return _q("COMMIT;") or _rollback()


func seed_character(character_id: int) -> bool:
	if not _q("SELECT c.class,p.character_id FROM characters c LEFT JOIN skill_profiles p ON p.character_id=c.id WHERE c.id=?;", [character_id]) or db.query_result.is_empty():
		return false
	var job: String = db.query_result[0]["class"]
	var is_new: bool = db.query_result[0].character_id == null
	if is_new and not _q("INSERT INTO skill_profiles(character_id,total_points) VALUES(?,?);", [character_id, int(catalog.initial_points)]):
		return false
	if not _q("SELECT skill_id,level FROM character_skills WHERE character_id=?;", [character_id]):
		return false
	var levels := {}
	for row in db.query_result:
		levels[row.skill_id] = int(row.level)
	var changed := false
	var aliases: Dictionary = LEGACY_SKILL_IDS.get(job, {})
	for old_id in aliases:
		if not levels.has(old_id):
			continue
		var current_id: String = aliases[old_id]
		# Both identifiers refer to the same skill. Keep the higher allocation
		# if a partial upgrade already created the new row, without double charging.
		var level := maxi(int(levels[old_id]), int(levels.get(current_id, 0)))
		if not _q("INSERT INTO character_skills(character_id,skill_id,level) VALUES(?,?,?) ON CONFLICT(character_id,skill_id) DO UPDATE SET level=excluded.level;", [character_id, current_id, level]):
			return false
		if not _q("DELETE FROM character_skills WHERE character_id=? AND skill_id=?;", [character_id, old_id]):
			return false
		# The renamed gunner skill is passive; it never belongs in the active bar.
		if not _q("DELETE FROM skill_shortcuts WHERE character_id=? AND skill_id=?;", [character_id, old_id]):
			return false
		levels.erase(old_id)
		levels[current_id] = level
		changed = true
	var slot := 4
	for skill in list_class(job):
		if not levels.has(skill.id):
			if not _q("INSERT INTO character_skills(character_id,skill_id,level) VALUES(?,?,0);", [character_id, skill.id]):
				return false
			changed = true
		# Reserve the profession's active skill shortcuts, as in the lobby reference.
		# A shortcut is a configuration, independent of the number of points invested.
		if is_new and skill.active:
			if not _q("INSERT INTO skill_shortcuts(character_id,slot,skill_id) VALUES(?,?,?);", [character_id, slot, skill.id]):
				return false
			slot += 1
	if changed and not is_new:
		return _q("UPDATE skill_profiles SET revision=revision+1 WHERE character_id=?;", [character_id])
	return true


func list_class(job: String) -> Array:
	return catalog.classes.get(job, [])


func snapshot(character_id: int) -> Dictionary:
	if not _q("SELECT total_points,revision FROM skill_profiles WHERE character_id=?;", [character_id]) or db.query_result.is_empty():
		return {}
	var result: Dictionary = db.query_result[0].duplicate()
	result.levels = {}
	result.remaining = int(result.total_points)
	if not _q("SELECT skill_id,level FROM character_skills WHERE character_id=?;", [character_id]):
		return {}
	for row in db.query_result:
		result.levels[row.skill_id] = int(row.level)
		result.remaining -= int(row.level)
	return result


func save(character_id: int, levels: Dictionary, expected_revision: int) -> bool:
	error_message = ""
	if not _q("BEGIN IMMEDIATE;"):
		return false
	if not _q("SELECT c.class,p.total_points,p.revision FROM characters c JOIN skill_profiles p ON p.character_id=c.id WHERE c.id=?;", [character_id]) or db.query_result.is_empty():
		return _rollback("角色不存在")
	var profile: Dictionary = db.query_result[0]
	if int(profile.revision) != expected_revision:
		return _rollback("技能已发生变化，请重新打开技能页")
	var entries := list_class(profile["class"])
	if levels.size() != entries.size():
		return _rollback("技能配置不完整")
	var spent := 0
	for skill in entries:
		var value = levels.get(skill.id)
		if typeof(value) != TYPE_INT or int(value) < 0 or int(value) > int(catalog.max_level):
			return _rollback("技能等级或职业不正确")
		spent += int(value)
	if spent > int(profile.total_points):
		return _rollback("技能点不足")
	for skill in entries:
		if not _q("UPDATE character_skills SET level=? WHERE character_id=? AND skill_id=?;", [levels[skill.id], character_id, skill.id]):
			return _rollback()
	if not _q("UPDATE skill_profiles SET revision=revision+1 WHERE character_id=?;", [character_id]) or not _q("COMMIT;"):
		return _rollback()
	return true


func shortcuts(character_id: int) -> Array:
	if not _q("SELECT slot,skill_id FROM skill_shortcuts WHERE character_id=? ORDER BY slot;", [character_id]):
		return []
	var result: Array = []
	for row in db.query_result:
		if by_id.has(row.skill_id):
			var skill: Dictionary = by_id[row.skill_id].duplicate(true)
			skill.slot = int(row.slot)
			result.append(skill)
	return result


func can_assign(character_id: int, skill_id: String, slot: int) -> bool:
	if slot < 4 or slot > 12 or not by_id.has(skill_id) or not by_id[skill_id].active:
		return false
	return _q("SELECT id FROM characters WHERE id=? AND class=?;", [character_id, by_id[skill_id]["class"]]) and not db.query_result.is_empty()


func assign_shortcut(character_id: int, skill_id: String, slot: int) -> bool:
	if not can_assign(character_id, skill_id, slot):
		error_message = "只能将本职业的主动技能放入第4至12格"
		return false
	if not _q("BEGIN IMMEDIATE;"):
		return false
	if not _q("SELECT slot,skill_id FROM skill_shortcuts WHERE character_id=? AND (slot=? OR skill_id=?);", [character_id, slot, skill_id]):
		return _rollback()
	var previous_slot := 0
	var displaced := ""
	for row in db.query_result:
		if row.skill_id == skill_id:
			previous_slot = int(row.slot)
		elif int(row.slot) == slot:
			displaced = str(row.skill_id)
	if not _q("DELETE FROM skill_shortcuts WHERE character_id=? AND (slot=? OR skill_id=?);", [character_id, slot, skill_id]):
		return _rollback()
	if not displaced.is_empty() and previous_slot > 0:
		if not _q("INSERT INTO skill_shortcuts(character_id,slot,skill_id) VALUES(?,?,?);", [character_id, previous_slot, displaced]):
			return _rollback()
	if not _q("INSERT INTO skill_shortcuts(character_id,slot,skill_id) VALUES(?,?,?);", [character_id, slot, skill_id]) or not _q("COMMIT;"):
		return _rollback()
	return true


func remove_shortcut(character_id: int, slot: int) -> bool:
	return slot >= 4 and slot <= 12 and _q("DELETE FROM skill_shortcuts WHERE character_id=? AND slot=?;", [character_id, slot])


func _rollback(message: String = "") -> bool:
	if not message.is_empty():
		error_message = message
	_q("ROLLBACK;")
	return false
