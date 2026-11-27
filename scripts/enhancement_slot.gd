extends Button

signal weapon_dropped(weapon_id: String)
var weapon_id := ""
var character_id := 0
var accepts_weapon: Callable


func _get_drag_data(_at_position: Vector2):
	if weapon_id.is_empty() or disabled:
		return null
	var preview := TextureRect.new()
	for child in get_children():
		if child is TextureRect:
			preview.texture = child.texture
			break
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.size = Vector2(80, 80)
	preview.modulate.a = 0.8
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_drag_preview(preview)
	return {"type": "enhancement_weapon", "character_id": character_id, "weapon_id": weapon_id}


func _can_drop_data(_at_position: Vector2, data) -> bool:
	return not disabled and data is Dictionary and data.get("type", "") == "enhancement_weapon" and int(data.get("character_id", 0)) == character_id and accepts_weapon.is_valid() and accepts_weapon.call(str(data.get("weapon_id", "")))


func _drop_data(_at_position: Vector2, data) -> void:
	weapon_dropped.emit(str(data.weapon_id))
