extends Button

const UI = preload("res://scripts/game_ui.gd")

signal skill_dropped(skill_id: String, slot: int)
signal skill_removed(slot: int)

var skill: Dictionary = {}
var character_id := 0
var slot := 0
var accept_skill: Callable


func _get_drag_data(_at_position: Vector2):
	if skill.is_empty() or not skill.get("active", false):
		return null
	var preview := TextureRect.new()
	preview.texture = load(skill.icon)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2(64, 64)
	preview.modulate.a = 0.85
	set_drag_preview(preview)
	return {"type": "avatar_skill", "character_id": character_id, "skill_id": skill.id}


func _can_drop_data(_at_position: Vector2, data) -> bool:
	return slot >= 4 and data is Dictionary and data.get("type") == "avatar_skill" and int(data.get("character_id", 0)) == character_id and accept_skill.is_valid() and accept_skill.call(str(data.get("skill_id", "")), slot)


func _drop_data(_at_position: Vector2, data) -> void:
	skill_dropped.emit(str(data.skill_id), slot)


func _gui_input(event: InputEvent) -> void:
	if slot >= 4 and not skill.is_empty() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		skill_removed.emit(slot)
		accept_event()


func _make_custom_tooltip(for_text: String) -> Object:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#312319")
	style.border_color = Color("#dfb87d")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	var label := UI.label(panel, "", Rect2(), 15)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 370
	label.text = for_text
	return panel
