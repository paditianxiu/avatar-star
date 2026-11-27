extends Control

signal split_requested(item: Dictionary, quantity: int)
const UI = preload("res://scripts/game_ui.gd")
var item: Dictionary = {}
var quantity: SpinBox
var caption: Label
var confirm_button: Button


func _ready() -> void:
	size = Vector2(1200, 900)
	z_index = 70
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	UI.skin(self, "openBox_002", Rect2(380, 315, 440, 230))
	UI.label(self, "拆分道具", Rect2(400, 332, 400, 32), 22, UI.DIALOG_TITLE_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	caption = UI.label(self, "", Rect2(400, 375, 400, 28), 18, UI.DIALOG_TEXT_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	quantity = SpinBox.new()
	quantity.position = Vector2(510, 413)
	quantity.size = Vector2(180, 36)
	quantity.min_value = 1
	quantity.step = 1
	quantity.add_theme_font_override("font", UI.font)
	quantity.add_theme_font_size_override("font_size", 17)
	add_child(quantity)
	confirm_button = UI.button(self, "确认", Rect2(445, 473, 130, 40), _confirm, "select_box_btn")
	UI.button(self, "取消", Rect2(625, 473, 130, 40), hide, "personalInfo_200")
	hide()


func open(data: Dictionary) -> void:
	item = data.duplicate(true)
	caption.text = "%s ×%d" % [item.name, int(item.quantity)]
	quantity.max_value = int(item.quantity) - 1
	quantity.value = maxi(1, int(item.quantity) / 2)
	show()
	quantity.get_line_edit().grab_focus()
	quantity.get_line_edit().select_all()


func _confirm() -> void:
	quantity.apply()
	hide()
	split_requested.emit(item, int(quantity.value))
