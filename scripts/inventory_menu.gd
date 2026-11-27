extends Control

signal action_requested(action: String, item: Dictionary)

const UI = preload("res://scripts/game_ui.gd")
const ACTIONS := ["disassemble", "enhance", "preview", "lock"]
const CAPTIONS := ["分解", "强化", "预览", "加锁"]
var card: Control
var buttons: Array[Button] = []
var item: Dictionary = {}
var actions: Array = ACTIONS.duplicate()


func _ready() -> void:
	size = Vector2(1200, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	card = UI.skin(self, "item_menu", Rect2(0, 0, 148, 144))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	for i in range(ACTIONS.size()):
		var button := Button.new()
		button.position = Vector2(10, 16 + i * 26)
		button.size = Vector2(128, 26)
		button.text = CAPTIONS[i]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font", UI.font)
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_color_override("font_color", Color("#fff5df"))
		button.add_theme_color_override("font_hover_color", Color("#3e1a01"))
		button.add_theme_color_override("font_pressed_color", Color("#3e1a01"))
		var normal := StyleBoxEmpty.new()
		normal.content_margin_left = 14
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var hover := UI.style("item_menu", "ItemHoverImage")
		hover.content_margin_left = 14
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)
		button.pressed.connect(_choose_index.bind(i))
		card.add_child(button)
		buttons.append(button)
	hide()


func open(data: Dictionary, point: Vector2) -> void:
	item = data.duplicate(true)
	actions = ACTIONS.duplicate()
	var captions: Array = CAPTIONS.duplicate()
	if item.get("kind", "") == "chest":
		actions = ["disassemble", "split", "open_chest", "lock"]
		captions = ["分解", "拆分", "开宝箱", "加锁"]
	elif item.has("stack_id"):
		actions = ["disassemble", "split", "preview_item", "lock"]
		captions = ["分解", "拆分", "查看", "加锁"]
		if item.get("kind", "") == "gesture":
			captions[2] = "查看表情"
	for i in range(buttons.size()):
		buttons[i].text = captions[i]
	buttons[3].text = "解锁" if int(item.get("locked", 0)) != 0 else "加锁"
	card.position = point.clamp(Vector2(4, 4), size - card.size - Vector2(4, 4))
	show()


func _choose(action: String) -> void:
	var selected := item.duplicate(true)
	hide()
	action_requested.emit(action, selected)


func _choose_index(index: int) -> void:
	_choose(actions[index])


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if not Rect2(card.position, card.size).has_point(point) or event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			hide()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()
		get_viewport().set_input_as_handled()
