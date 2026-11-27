extends Control

signal create_requested
signal enter_requested(character: Dictionary)
signal empty
signal settings_requested

const UI = preload("res://scripts/game_ui.gd")
const Stage = preload("res://scripts/avatar_stage.gd")

var store
var classes: Array = []
var rows: Array = []
var selected: Dictionary = {}
var cards: Array[Button] = []
var card_content: Control
var details: Control
var stage
var enter_button: Button
var create_button: Button
var delete_button: Button
var delete_overlay: Control
var status: Label
var background: TextureRect


func _ready() -> void:
	size = Vector2(1200, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	background = UI.texture(self, "res://assets/backgrounds/guardian.png", Rect2(0, 0, 1200, 900))
	stage = Stage.new()
	add_child(stage)
	stage.setup(Rect2(120, 10, 960, 900))
	details = Control.new()
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(details)
	card_content = Control.new()
	card_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_content)
	enter_button = UI.button(self, "进入游戏", Rect2(473, 804, 255, 66), _enter)
	create_button = UI.button(self, "创建", Rect2(935, 698, 114, 50), func() -> void: create_requested.emit(), "select_character_038")
	delete_button = UI.button(self, "删除", Rect2(1055, 698, 114, 50), _ask_delete, "select_character_038")
	UI.texture(create_button, "res://assets/lobby/skin_button_icon_plus.png", Rect2(5, 9, 28, 28))
	UI.texture(delete_button, "res://assets/lobby/skin_button_icon_minus.png", Rect2(5, 9, 28, 28))
	var settings := UI.button(self, "设置", Rect2(1052, 817, 124, 56), func() -> void: settings_requested.emit())
	UI.texture(settings, "res://assets/controls/icon_settings.png", Rect2(4, 4, 40, 48))
	UI.label(self, "AvatarStar", Rect2(62, 825, 260, 24), 15)
	status = UI.label(self, "", Rect2(750, 760, 420, 28), 15, Color("#ffcd7e"), HORIZONTAL_ALIGNMENT_RIGHT)
	visible = false


func open(preferred_id: int = 0) -> void:
	rows = store.characters()
	if rows.is_empty():
		empty.emit()
		return
	visible = true
	status.text = ""
	var id := preferred_id if preferred_id > 0 else int(store.selected_character_id())
	selected = rows[0]
	for row in rows:
		if int(row.id) == id:
			selected = row
	_rebuild_cards()
	_select(selected)
	create_button.disabled = rows.size() >= 5


func close() -> void:
	visible = false
	stage.set_active(false)
	if is_instance_valid(delete_overlay):
		delete_overlay.queue_free()


func _class_data(key: String) -> Dictionary:
	for data in classes:
		if data.key == key:
			return data
	return classes[0]


func _rebuild_cards() -> void:
	for child in card_content.get_children():
		child.hide()
		child.queue_free()
	cards.clear()
	for index in range(5):
		var rect := Rect2(928, 235 + 93 * index, 248, 82)
		if index >= rows.size():
			var slot := UI.skin(card_content, "select_character_024", rect)
			slot.modulate = Color(0.55, 0.65, 0.63, 0.75)
			continue
		var row: Dictionary = rows[index]
		var data := _class_data(row["class"])
		var card := UI.button(card_content, "", rect, _select.bind(row), "select_character_024")
		card.add_theme_stylebox_override("normal", UI.style("select_character_024", "DownImage" if int(selected.id) == int(row.id) else "BackgroundImage"))
		UI.texture(card, data.badge, Rect2(24, 9, 31, 31))
		UI.label(card, data.cn, Rect2(62, 12, 100, 26), 16, Color("#614530"))
		UI.label(card, "LV. %d" % row.level, Rect2(163, 12, 71, 26), 14, Color("#6a5037"))
		UI.label(card, row.name, Rect2(23, 43, 202, 24), 16, Color("#fff4df"), HORIZONTAL_ALIGNMENT_CENTER)
		cards.append(card)


func _select(character: Dictionary) -> void:
	selected = character
	store.select_character(int(character.id))
	_rebuild_cards()
	stage.show_character(character)
	for child in details.get_children():
		child.hide()
		child.queue_free()
	var data := _class_data(character["class"])
	background.texture = load(data.bg)
	UI.skin(details, "select_character_039", Rect2(0, 240, 350, 50))
	UI.texture(details, data.badge, Rect2(35, 252, 30, 30))
	UI.label(details, character.name, Rect2(78, 250, 180, 30), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(details, str(character.level), Rect2(272, 248, 50, 34), 28, Color("#ffe340"), HORIZONTAL_ALIGNMENT_CENTER)
	UI.skin(details, "select_character_039", Rect2(0, 292, 350, 269))
	UI.label(details, "战斗力", Rect2(88, 330, 125, 35), 18)
	UI.label(details, "0", Rect2(240, 324, 50, 45), 34, Color("#ffe340"))
	var stat_names := ["生命值", "耐力值", "活力值", "恢复力", "护甲值", "破甲值"]
	var icons := [0, 5, 1, 2, 3, 4]
	for i in range(6):
		UI.skin(details, "personalInfo_229", Rect2(66, 383 + i * 26, 20, 17), icons[i])
		UI.label(details, stat_names[i], Rect2(90, 376 + i * 26, 140, 30), 17)
		UI.label(details, "2300" if i == 0 else "0", Rect2(235, 376 + i * 26, 50, 30), 16, Color("#deedf0"), HORIZONTAL_ALIGNMENT_RIGHT)
	UI.skin(details, "select_character_039", Rect2(0, 563, 350, 50))
	UI.label(details, "创想币余额", Rect2(80, 570, 150, 30), 17)
	UI.label(details, str(store.account().gems), Rect2(230, 570, 85, 30), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)


func _enter() -> void:
	if not selected.is_empty():
		enter_requested.emit(selected)


func _ask_delete() -> void:
	if selected.is_empty() or is_instance_valid(delete_overlay):
		return
	delete_overlay = Control.new()
	delete_overlay.size = size
	delete_overlay.z_index = 20
	add_child(delete_overlay)
	var scrim := ColorRect.new()
	scrim.size = size
	scrim.color = Color(0, 0.025, 0.04, 0.7)
	delete_overlay.add_child(scrim)
	UI.patch(delete_overlay, "res://assets/settings/panel_outer.png", Rect2(380, 300, 440, 230), [35, 35, 35, 35])
	UI.label(delete_overlay, "删除角色", Rect2(410, 302, 380, 30), 20, Color("#fff5df"), HORIZONTAL_ALIGNMENT_CENTER)
	var message := UI.label(delete_overlay, "确定删除“%s”？\n该角色的背包和装备也将删除。" % selected.name, Rect2(410, 350, 380, 75), 18, UI.DIALOG_TEXT_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	message.add_theme_constant_override("line_spacing", 4)
	UI.button(delete_overlay, "取消", Rect2(420, 446, 150, 55), _cancel_delete)
	UI.button(delete_overlay, "删除角色", Rect2(630, 446, 150, 55), _confirm_delete)


func _cancel_delete() -> void:
	delete_overlay.hide()
	delete_overlay.queue_free()
	delete_overlay = null


func _confirm_delete() -> void:
	var id := int(selected.id)
	_cancel_delete()
	if not store.delete_character(id):
		status.text = "删除失败，请重试"
		return
	open()


func handle_key(key: InputEventKey) -> void:
	if is_instance_valid(delete_overlay):
		if key.keycode == KEY_ESCAPE:
			_cancel_delete()
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		_enter()
