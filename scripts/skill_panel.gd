extends Control

signal saved
signal feedback(message: String)

const UI = preload("res://scripts/game_ui.gd")
const SkillSlot = preload("res://scripts/skill_slot.gd")
const BAR_WIDTHS := [0, 74, 146, 218, 290, 364]

var skills
var character: Dictionary = {}
var entries: Array = []
var draft: Dictionary = {}
var baseline: Dictionary = {}
var revision := 0
var total_points := 15
var rows: Array = []
var tabs: Array[Button] = []
var profession_root: Control
var dungeon_root: Control
var remaining_label: Label
var reset_button: Button
var finish_button: Button
var point_audio: AudioStreamPlayer
var menu_audio: AudioStreamPlayer
var dialog: Control
var dialog_title: Label
var dialog_text: Label
var dialog_buttons: Array[Button] = []
var dialog_actions: Array[Callable] = []
var subpage := 0
var reset_pending := false


func _ready() -> void:
	position = Vector2(561, 221)
	size = Vector2(592, 508)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.skin(self, "skill_type_select_background", Rect2(Vector2.ZERO, size))
	for i in range(2):
		var tab := UI.button(self, ["职业技能", "副本技能"][i], Rect2(i * 127, 0, 127, 31), _select_subpage.bind(i), "skill_type_select_button", 0, 17)
		tab.toggle_mode = true
		tab.add_theme_stylebox_override("pressed", UI.style("skill_type_select_button", "DownImage"))
		tab.add_theme_color_override("font_pressed_color", Color("#52362c"))
		tab.add_theme_color_override("font_hover_pressed_color", Color("#52362c"))
		tabs.append(tab)
	profession_root = Control.new()
	profession_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(profession_root)
	for i in range(5):
		var row := Control.new()
		row.position = Vector2(10, 37 + 84 * i)
		row.size = Vector2(568, 83)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		profession_root.add_child(row)
		UI.skin(row, "personalInfo_204", Rect2(Vector2.ZERO, row.size))
		var icon := SkillSlot.new()
		icon.position = Vector2(7, 2)
		icon.size = Vector2(70, 70)
		icon.flat = true
		icon.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		row.add_child(icon)
		var picture := UI.texture(icon, "res://assets/lobby/skills/cure_disabled.png", Rect2(0, 0, 70, 70))
		var title := UI.label(row, "", Rect2(110, 9, 375, 21), 16)
		UI.skin(row, "personalInfo_135", Rect2(111, 33, 364, 31))
		var pending_clip := Control.new()
		pending_clip.position = Vector2(111, 33)
		pending_clip.clip_contents = true
		pending_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pending_clip)
		UI.skin(pending_clip, "personalInfo_136", Rect2(0, 0, 364, 31))
		var saved_clip := Control.new()
		saved_clip.position = Vector2(111, 33)
		saved_clip.clip_contents = true
		saved_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(saved_clip)
		UI.skin(saved_clip, "personalInfo_137", Rect2(0, 0, 364, 31))
		var minus := UI.button(row, "", Rect2(495, 8, 32, 60), adjust.bind(i, -1), "personalInfo_133")
		var plus := UI.button(row, "", Rect2(527, 8, 32, 60), adjust.bind(i, 1), "personalInfo_134")
		minus.tooltip_text = "撤回本次增加的技能点；已保存的点数可通过重置返还"
		plus.tooltip_text = "分配1点技能点"
		rows.append({"root": row, "icon": icon, "picture": picture, "title": title, "pending": pending_clip, "saved": saved_clip, "minus": minus, "plus": plus})
	reset_button = UI.button(profession_root, "重置", Rect2(10, 459, 71, 43), _confirm_reset, "select_character_038", 0, 16)
	finish_button = UI.button(profession_root, "完成", Rect2(494, 459, 84, 43), commit, "select_character_038", 0, 16)
	UI.skin(profession_root, "personalInfo_088", Rect2(87, 463, 400, 38))
	UI.label(profession_root, "剩余技能点数", Rect2(101, 471, 160, 21), 16)
	remaining_label = UI.label(profession_root, "15", Rect2(257, 471, 100, 21), 16, Color("#fff100"))
	dungeon_root = Control.new()
	dungeon_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dungeon_root)
	_build_dungeon()
	point_audio = AudioStreamPlayer.new()
	point_audio.bus = "Sound Effect"
	point_audio.volume_db = -12
	add_child(point_audio)
	menu_audio = AudioStreamPlayer.new()
	menu_audio.stream = load("res://assets/audio/ui/menu3rd.wav")
	menu_audio.bus = "Sound Effect"
	menu_audio.volume_db = -12
	add_child(menu_audio)
	_build_dialog()
	_select_subpage(0)
	hide()


func _build_dungeon() -> void:
	UI.label(dungeon_root, "副本技能", Rect2(24, 46, 530, 30), 20, Color("#694b30"))
	for i in range(skills.catalog.dungeon.size()):
		var skill: Dictionary = skills.catalog.dungeon[i]
		var row := Control.new()
		row.position = Vector2(14, 87 + i * 160)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dungeon_root.add_child(row)
		UI.skin(row, "personalInfo_pet_003", Rect2(0, 0, 560, 148))
		UI.texture(row, skill.disabled_icon, Rect2(13, 18, 70, 70))
		UI.label(row, skill.name + "（被动）", Rect2(99, 12, 440, 29), 18, Color("#ffde79"))
		var description := UI.label(row, "", Rect2(99, 45, 436, 83), 14)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.text = skill.description
		var locked := UI.button(row, "未获得", Rect2(12, 101, 76, 32), Callable(), "select_character_038", 0, 14)
		locked.disabled = true
	UI.label(dungeon_root, "精通满级后即可激活该副本技能。", Rect2(25, 416, 540, 27), 16, Color("#694b30"), HORIZONTAL_ALIGNMENT_CENTER)
	var hint := UI.label(dungeon_root, "冒险远征的获取与激活尚未开放", Rect2(25, 450, 540, 31), 15, Color("#8b6b45"), HORIZONTAL_ALIGNMENT_CENTER)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func open(data: Dictionary) -> void:
	character = data.duplicate(true)
	entries = skills.list_class(str(character["class"]))
	var state: Dictionary = skills.snapshot(int(character.id))
	if state.is_empty():
		feedback.emit("技能数据读取失败，请重新进入")
		return
	baseline = state.levels.duplicate()
	# A partially upgraded save must still have a complete editable draft.
	for skill in entries:
		baseline[skill.id] = clampi(int(baseline.get(skill.id, 0)), 0, int(skills.catalog.max_level))
	draft = baseline.duplicate()
	revision = int(state.revision)
	total_points = int(state.total_points)
	reset_pending = false
	dialog.hide()
	for i in range(entries.size()):
		var skill: Dictionary = entries[i]
		rows[i].icon.skill = skill
		rows[i].icon.character_id = int(character.id)
		rows[i].title.text = skill.name + ("（主动）" if skill.active else "（被动）")
	_select_subpage(0)
	_refresh()
	show()


func is_dirty() -> bool:
	return draft != baseline


func remaining() -> int:
	var points := total_points
	for value in draft.values():
		points -= int(value)
	return points


func _refresh() -> void:
	if entries.is_empty():
		return
	var points := remaining()
	remaining_label.text = str(points)
	for i in range(entries.size()):
		var skill: Dictionary = entries[i]
		var level := int(draft[skill.id])
		var original := 0 if reset_pending else int(baseline[skill.id])
		rows[i].minus.disabled = level <= original
		rows[i].plus.disabled = points <= 0 or level >= int(skills.catalog.max_level)
		rows[i].picture.texture = load(skill.icon if level > 0 else skill.disabled_icon)
		rows[i].pending.size = Vector2(BAR_WIDTHS[level], 31)
		rows[i].saved.size = Vector2(BAR_WIDTHS[mini(original, level)], 31)
		rows[i].icon.tooltip_text = "%s（%s）\n技能等级：%d / 5\n%s\n\n%s" % [skill.name, "主动" if skill.active else "被动", level, skill.description, "可拖动到下方第4至12格快捷栏" if skill.active else "被动技能，无需放入快捷栏"]
	reset_button.disabled = remaining() == total_points
	finish_button.disabled = not is_dirty()
	finish_button.tooltip_text = "保存本次技能分配" if is_dirty() else "当前技能已保存"


func adjust(index: int, delta: int) -> void:
	if index < 0 or index >= entries.size() or dialog.visible:
		return
	var id: String = entries[index].id
	var floor_level := 0 if reset_pending else int(baseline[id])
	var level := int(draft[id])
	if delta == 1 and remaining() > 0 and level < int(skills.catalog.max_level):
		draft[id] = level + 1
	elif delta == -1 and level > floor_level:
		draft[id] = level - 1
	else:
		return
	point_audio.stream = load("res://assets/audio/ui/ability_point_lv%d.wav" % clampi(int(draft[id]), 1, 5))
	point_audio.play()
	_refresh()
	feedback.emit("技能分配已修改，点击“完成”保存")


func commit() -> bool:
	if not is_dirty():
		return true
	if not skills.save(int(character.id), draft, revision):
		feedback.emit(skills.error_message)
		return false
	var state: Dictionary = skills.snapshot(int(character.id))
	baseline = state.levels.duplicate()
	draft = baseline.duplicate()
	revision = int(state.revision)
	reset_pending = false
	_refresh()
	menu_audio.play()
	feedback.emit("技能分配已保存")
	saved.emit()
	return true


func _confirm_reset() -> void:
	_ask("重置技能", "返还全部技能点，可重新分配。\n点击“完成”后保存，当前重置免费。", ["重置", "取消"], [_reset_draft, _dismiss_dialog])


func _reset_draft() -> void:
	dialog.hide()
	for id in draft:
		draft[id] = 0
	reset_pending = true
	_refresh()
	feedback.emit("已返还技能点，点击“完成”保存重置结果")


func request_leave(action: Callable) -> void:
	if not is_dirty():
		action.call()
		return
	_ask("保存技能分配", "本次技能分配尚未保存。", ["保存并继续", "放弃修改", "继续加点"], [func() -> void:
		if commit():
			dialog.hide()
			action.call()
	, func() -> void:
		draft = baseline.duplicate()
		reset_pending = false
		_refresh()
		dialog.hide()
		action.call()
	, _dismiss_dialog])


func _select_subpage(index: int) -> void:
	subpage = index
	profession_root.visible = index == 0
	dungeon_root.visible = index == 1
	for i in range(tabs.size()):
		tabs[i].set_pressed_no_signal(i == index)
	if menu_audio:
		menu_audio.play()


func _build_dialog() -> void:
	# A top-level modal covers the whole lobby, including its navigation buttons.
	dialog = Control.new()
	dialog.position = -position
	dialog.size = Vector2(1200, 900)
	dialog.z_index = 90
	add_child(dialog)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.size = dialog.size
	dialog.add_child(shade)
	UI.skin(dialog, "personalInfo_098", Rect2(350, 311, 500, 245))
	dialog_title = UI.label(dialog, "", Rect2(380, 327, 440, 35), 22, UI.DIALOG_TITLE_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	dialog_text = UI.label(dialog, "", Rect2(380, 376, 440, 83), 18, UI.DIALOG_TEXT_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	dialog_text.add_theme_constant_override("line_spacing", 4)
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in range(3):
		dialog_buttons.append(UI.button(dialog, "", Rect2(), _dialog_action.bind(i), "select_character_038", 0, 16))
	dialog.hide()


func _ask(title: String, text: String, labels: Array, actions: Array[Callable]) -> void:
	dialog_title.text = title
	dialog_text.text = text
	dialog_actions = actions
	for i in range(dialog_buttons.size()):
		dialog_buttons[i].visible = i < labels.size()
		if i < labels.size():
			dialog_buttons[i].text = labels[i]
			dialog_buttons[i].position = Vector2(600 - labels.size() * 73 + i * 146, 484)
			dialog_buttons[i].size = Vector2(136, 43)
	dialog.show()


func _dialog_action(index: int) -> void:
	if index < dialog_actions.size():
		dialog_actions[index].call()


func _dismiss_dialog() -> void:
	dialog.hide()


func handle_key(key: InputEventKey) -> bool:
	if dialog.visible:
		if key.keycode == KEY_ESCAPE:
			dialog.hide()
		return true
	return false
