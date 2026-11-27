extends Control

signal inventory_changed
const UI = preload("res://scripts/game_ui.gd")
const Slot = preload("res://scripts/enhancement_slot.gd")
const PAGE_SIZE := 12
const MACHINE_ORIGIN := Vector2(61, 257)
var store
var character_id := 0
var target_id := ""
var material_id := ""
var weapons: Array = []
var materials: Array = []
var weapon_page := 0
var material_page := 0
var weapon_buttons: Array[Button] = []
var material_buttons: Array[Button] = []
var weapon_grid: Control
var material_grid: Control
var paging: Array[Control] = []
var machine: Control
var target_slot: Button
var material_slot: Button
var target_content: Control
var material_content: Control
var experience_text: Label
var projected_level: Label
var current_bar: NinePatchRect
var projected_bar: NinePatchRect
var cost_label: Label
var status: Label
var enhance_button: Button
var booster: CheckBox
var converter: CheckBox
var material_counts: Dictionary = {}
var level_groups: Array[Control] = []
var level_lights: Array[Control] = []
var left_door: Control
var right_door: Control
var result: Control
var result_caption: Label
var animation: Tween
var busy := false
var plan: Dictionary = {}
var purchase: Control
var purchase_text: Label
var purchase_confirm: Button
var purchase_item := ""
var click_audio: AudioStreamPlayer
var enhance_audio: AudioStreamPlayer
var success_audio: AudioStreamPlayer


func _ready() -> void:
	size = Vector2(1200, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(5):
		var tab := UI.button(self, ["宝石合成", "造型卡", "武器", "制造", "精通"][i], Rect2(57 + i * 210, 163, 206, 42), Callable(), "personalInfo_097", 0, 17)
		tab.disabled = i != 2
		tab.toggle_mode = true
		tab.set_pressed_no_signal(i == 2)
		tab.add_theme_color_override("font_pressed_color", UI.DIALOG_TEXT_COLOR)
		tab.add_theme_color_override("font_hover_pressed_color", UI.DIALOG_TEXT_COLOR)
		tab.add_theme_stylebox_override("disabled", UI.style("personalInfo_097", "BackgroundImage"))
		if i != 2:
			tab.tooltip_text = "此分类尚未开放"
	UI.skin(self, "personalInfo_098", Rect2(36, 205, 1128, 645))
	var tab := UI.button(self, "武器强化", Rect2(73, 224, 169, 33), Callable(), "skill_type_select_button", 0, 17)
	tab.add_theme_stylebox_override("normal", UI.style("skill_type_select_button", "DownImage"))
	tab.add_theme_color_override("font_color", UI.DIALOG_TEXT_COLOR)
	var modify := UI.button(self, "武器改造", Rect2(242, 224, 169, 33), Callable(), "skill_type_select_button", 0, 17)
	modify.disabled = true
	modify.add_theme_stylebox_override("disabled", UI.style("skill_type_select_button", "BackgroundImage"))
	modify.tooltip_text = "武器改造尚未开放"
	machine = UI.skin(self, "personalInfo_243", Rect2(MACHINE_ORIGIN, Vector2(1083, 581)))
	projected_bar = UI.skin(machine, "personalInfo_244", Rect2(40, 16, 0, 22), 1)
	current_bar = UI.skin(machine, "personalInfo_244", Rect2(40, 16, 0, 22), 2)
	var experience_title := UI.label(machine, "强化经验", Rect2(45, 13, 170, 28), 16)
	experience_text = UI.label(machine, "", Rect2(230, 13, 600, 28), 16, UI.DIALOG_TITLE_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	projected_level = UI.label(machine, "", Rect2(864, 13, 175, 28), 16, UI.DIALOG_TITLE_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
	for label in [experience_title, experience_text, projected_level]:
		label.add_theme_color_override("font_color", Color("#fff5df"))
		label.add_theme_color_override("font_outline_color", Color("#241b14"))
		label.add_theme_constant_override("outline_size", 3)
	UI.label(machine, "武器", Rect2(48, 85, 232, 24), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(machine, "材料武器", Rect2(804, 85, 232, 24), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	UI.skin(machine, "personalInfo_218", Rect2(645, 50, 69, 100))
	UI.skin(machine, "personalInfo_219", Rect2(372, 176, 42, 42))
	UI.skin(machine, "personalInfo_220", Rect2(483, 50, 66, 24))
	target_slot = _slot(machine, Rect2(476, 124, 80, 80), "", _clear_target)
	target_slot.accepts_weapon = func(id: String) -> bool: return weapons.any(func(item): return item.id == id and int(item.locked) == 0)
	target_slot.weapon_dropped.connect(_select_target)
	target_content = Control.new()
	target_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_slot.add_child(target_content)
	material_slot = _slot(machine, Rect2(666, 152, 80, 80), "", _clear_material)
	material_slot.accepts_weapon = func(id: String) -> bool: return materials.any(func(item): return item.id == id)
	material_slot.weapon_dropped.connect(_select_material)
	material_content = Control.new()
	material_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	material_slot.add_child(material_content)
	left_door = UI.skin(machine, "personalInfo_223", Rect2(378, 85, 88, 161))
	right_door = UI.skin(machine, "personalInfo_223", Rect2(570, 85, 87, 161), 1)
	_build_levels()
	for i in range(4):
		var item_id: String = ["wim_steel", "wim_composite", store.enhancement.config.booster_id, store.enhancement.config.converter_id][i]
		var origin := Vector2(319 + (i % 2) * 224, 326 + (i / 2) * 80)
		var card := UI.skin(machine, "personalInfo_215", Rect2(origin, Vector2(220, 76)))
		UI.skin(card, "personalInfo_quality", Rect2(1, 1, 70, 70), 4)
		UI.texture(card, store.supplies.by_id[item_id].icon, Rect2(3, 3, 66, 66))
		var count := UI.label(card, "", Rect2(1, 53, 69, 20), 13, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		count.add_theme_color_override("font_outline_color", Color("#23190f"))
		count.add_theme_constant_override("outline_size", 3)
		material_counts[item_id] = count
		if i < 2:
			UI.label(card, store.supplies.by_id[item_id].name, Rect2(82, 8, 134, 28), 16)
		else:
			var check := CheckBox.new()
			check.text = "使用" if i == 2 else "使用转换剂"
			check.position = Vector2(77, 0)
			check.size = Vector2(141, 35)
			check.add_theme_font_override("font", UI.font)
			check.add_theme_font_size_override("font_size", 15)
			check.add_theme_color_override("font_color", Color("#fff5df"))
			check.add_theme_color_override("font_hover_color", Color.WHITE)
			check.add_theme_color_override("font_pressed_color", Color("#fff5df"))
			var check_skin: Dictionary = UI.skins.room_checkbox[0]
			check.add_theme_icon_override("checked", load(check_skin.OnImage.path))
			check.add_theme_icon_override("unchecked", load(check_skin.OffImage.path))
			check.add_theme_icon_override("checked_disabled", load(check_skin.OnDisabledImage.path))
			check.add_theme_icon_override("unchecked_disabled", load(check_skin.OffDisabledImage.path))
			check.toggled.connect(func(_pressed: bool) -> void: _refresh_plan())
			card.add_child(check)
			UI.button(card, "购买", Rect2(83, 40, 78, 30), _show_purchase.bind(item_id), "personalInfo_200", 0, 15)
			if i == 2:
				booster = check
				check.tooltip_text = "消耗2份强化增幅剂，本次基础强化经验翻倍"
			else:
				converter = check
				check.tooltip_text = "消耗1份强化转移工具，继承材料武器全部强化经验；不使用时继承25%"
	UI.label(machine, "强化费用", Rect2(319, 514, 80, 30), 16)
	UI.skin(machine, "personalInfo_215", Rect2(396, 514, 105, 30))
	cost_label = UI.label(machine, "", Rect2(396, 514, 98, 30), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.label(machine, "G", Rect2(506, 514, 28, 30), 22, Color("#ffe261"))
	enhance_button = UI.button(machine, "", Rect2(603, 496, 163, 63), _enhance, "personalInfo_186")
	enhance_button.tooltip_text = "消耗材料武器和所示材料，获得强化经验；最高20级，每级伤害提升5%"
	weapon_grid = Control.new()
	machine.add_child(weapon_grid)
	material_grid = Control.new()
	machine.add_child(material_grid)
	for i in range(2):
		var pages := Control.new()
		machine.add_child(pages)
		paging.append(pages)
	status = UI.label(self, "", Rect2(65, 839, 1070, 24), 14, Color("#ffe1a1"), HORIZONTAL_ALIGNMENT_CENTER)
	_build_result()
	_build_purchase()
	click_audio = _audio("res://assets/audio/ui/weapon_put.wav", -13)
	enhance_audio = _audio("res://assets/audio/ui/enhancement_upgrade.res", -10)
	success_audio = _audio("res://assets/audio/ui/enhancement_upgraded.res", -10)
	hide()


func _audio(path: String, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.bus = "Sound Effect"
	player.volume_db = volume
	add_child(player)
	return player


func _build_levels() -> void:
	for group in range(4):
		var node := Control.new()
		machine.add_child(node)
		UI.skin(node, "personalInfo_239", Rect2(0, 0, 171, 60))
		for i in range(5):
			level_lights.append(UI.skin(node, "personalInfo_221", Rect2(6 + i * 34, 28, 23, 15)))
		UI.skin(node, "personalInfo_240", Rect2(0, 0, 171, 60), group)
		level_groups.append(node)


func _build_result() -> void:
	result = Control.new()
	result.position = MACHINE_ORIGIN + Vector2(365, 40)
	result.size = Vector2(289, 296)
	result.pivot_offset = result.size * 0.5
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.z_index = 4
	add_child(result)
	UI.skin(result, "personalInfo_209", Rect2(0, 0, 289, 296), 4)
	UI.skin(result, "personalInfo_209", Rect2(0, 0, 289, 296), 5)
	result_caption = UI.label(result, "", Rect2(0, 257, 289, 35), 17, Color("#fff6c9"), HORIZONTAL_ALIGNMENT_CENTER)
	result_caption.add_theme_color_override("font_outline_color", Color("#422213"))
	result_caption.add_theme_constant_override("outline_size", 5)
	result.hide()


func _build_purchase() -> void:
	purchase = Control.new()
	purchase.size = size
	purchase.z_index = 10
	purchase.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(purchase)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.size = size
	purchase.add_child(shade)
	UI.skin(purchase, "openBox_002", Rect2(370, 310, 460, 230))
	UI.label(purchase, "购买强化辅助材料", Rect2(395, 327, 410, 35), 22, UI.DIALOG_TITLE_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	purchase_text = UI.label(purchase, "", Rect2(395, 373, 410, 85), 18, UI.DIALOG_TEXT_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	purchase_text.add_theme_constant_override("line_spacing", 4)
	purchase_confirm = UI.button(purchase, "确认购买", Rect2(440, 472, 140, 40), _buy_auxiliary, "select_box_btn")
	UI.button(purchase, "取消", Rect2(620, 472, 140, 40), purchase.hide, "personalInfo_200")
	purchase.hide()


func open(id: int, selected_weapon: String = "") -> void:
	close()
	character_id = id
	target_id = selected_weapon
	material_id = ""
	weapon_page = 0
	material_page = 0
	booster.set_pressed_no_signal(false)
	converter.set_pressed_no_signal(false)
	show()
	_refresh()
	if not target_id.is_empty():
		for i in range(weapons.size()):
			if weapons[i].id == target_id:
				weapon_page = i / PAGE_SIZE
		_draw_lists()


func close() -> void:
	if animation:
		animation.kill()
	busy = false
	if is_instance_valid(result):
		result.hide()
		purchase.hide()
		left_door.position.x = 378
		right_door.position.x = 570
		enhance_audio.stop()
	hide()


func _refresh() -> void:
	weapons = store.inventory(character_id)
	materials = store.enhancement.material_weapons(character_id, target_id)
	if not weapons.any(func(item): return item.id == target_id):
		target_id = ""
	if not materials.any(func(item): return item.id == material_id):
		material_id = ""
	_draw_lists()
	_refresh_plan()


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _slot(parent: Node, rect: Rect2, id: String, action: Callable) -> Button:
	var button := Slot.new()
	button.position = rect.position
	button.size = rect.size
	button.weapon_id = id
	button.character_id = character_id
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _draw_lists() -> void:
	weapon_buttons.clear()
	material_buttons.clear()
	for side in range(2):
		var rows: Array = weapons if side == 0 else materials
		var page_count := maxi(1, ceili(rows.size() / float(PAGE_SIZE)))
		var page := clampi(weapon_page if side == 0 else material_page, 0, page_count - 1)
		if side == 0:
			weapon_page = page
		else:
			material_page = page
		var grid := weapon_grid if side == 0 else material_grid
		_clear_children(grid)
		for i in range(PAGE_SIZE):
			var index := page * PAGE_SIZE + i
			if index >= rows.size():
				continue
			var item: Dictionary = rows[index]
			var action := _select_target.bind(str(item.id)) if side == 0 else _select_material.bind(str(item.id))
			var button := _slot(grid, Rect2(34 + side * 768 + (i % 3) * 87, 139 + (i / 3) * 83, 80, 80), item.id, action)
			UI.skin(button, "personalInfo_quality", Rect2(0, 0, 80, 80), 4)
			UI.texture(button, item.icon, Rect2(3, 3, 74, 74))
			UI.enhancement_badge(button, int(item.enhance_level), Vector2(80, 80))
			button.tooltip_text = "%s\n强化 +%d · 伤害 +%d%%\n%s" % [item.name, int(item.enhance_level), int(item.enhance_level) * 5, "点击或拖入中间作为目标" if side == 0 else "点击或拖入右侧圆槽；强化会消耗1件"]
			button.disabled = busy or (side == 0 and int(item.locked) != 0)
			if int(item.locked) != 0:
				UI.skin(button, "personalInfo_231", Rect2(0, 0, 80, 80))
			if (side == 0 and item.id == target_id) or (side == 1 and item.id == material_id):
				button.modulate = Color(0.55, 0.6, 0.65)
			if int(item.quantity) > 1:
				var count := UI.label(button, "×%d" % int(item.quantity), Rect2(3, 58, 73, 20), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
				count.add_theme_color_override("font_outline_color", Color.BLACK)
				count.add_theme_constant_override("outline_size", 3)
			(weapon_buttons if side == 0 else material_buttons).append(button)
		_clear_children(paging[side])
		var x := 26 + side * 770
		UI.button(paging[side], "", Rect2(x, 496, 32, 36), _change_page.bind(side, -1), "personalInfo_101").disabled = busy or page == 0
		UI.label(paging[side], "%d / %d" % [page + 1, page_count], Rect2(x + 40, 496, 150, 36), 16, Color("#ffdc63"), HORIZONTAL_ALIGNMENT_CENTER)
		UI.button(paging[side], "", Rect2(x + 230, 496, 32, 36), _change_page.bind(side, 1), "personalInfo_102").disabled = busy or page == page_count - 1
		if rows.is_empty():
			UI.label(grid, "没有可用武器" if side == 0 else "没有可消耗的材料武器", Rect2(40 + side * 768, 276, 245, 70), 15, Color("#ead5ae"), HORIZONTAL_ALIGNMENT_CENTER)


func _refresh_plan() -> void:
	plan = store.enhancement.quote(character_id, target_id, material_id, booster.button_pressed, converter.button_pressed)
	enhance_button.disabled = busy or not plan.valid
	booster.disabled = busy
	converter.disabled = busy
	status.text = str(plan.reason) if not plan.valid else "强化获得 %d 经验 → +%d · 同名武器经验翻倍 · 每级伤害提升5%%" % [int(plan.gain), int(plan.after.level)]
	cost_label.text = str(int(plan.gold))
	for item_id in material_counts:
		var need: int = int(plan.costs.get(item_id, store.enhancement.config.booster_quantity if item_id == store.enhancement.config.booster_id else store.enhancement.config.converter_quantity))
		var owned: int = store.supplies.balance(character_id, item_id, true)
		material_counts[item_id].text = "%d/%d" % [owned, need]
		material_counts[item_id].add_theme_color_override("font_color", Color("#fff5df") if owned >= need else Color("#ff9a84"))
	var before: Dictionary = plan.get("before", {"level": 0, "experience": 0, "required": 40})
	var after: Dictionary = plan.get("after", before)
	var maximum := int(before.level) == 20
	experience_text.text = "已满级 · 伤害提升100%" if maximum else "%d / %d" % [int(before.experience), int(before.required)]
	projected_level.text = "MAX 20" if maximum else "LV%d → LV%d" % [int(before.level), int(after.level)]
	var fraction := 1.0 if maximum else float(before.experience) / maxi(1, int(before.required))
	var projected := 1.0 if int(after.level) > int(before.level) or maximum else float(after.experience) / maxi(1, int(before.required))
	current_bar.size.x = 1000 * fraction
	current_bar.visible = fraction > 0
	projected_bar.size.x = 1000 * projected
	projected_bar.visible = projected > 0
	var group_start := 2 if int(before.level) >= 10 else 0
	for i in range(4):
		level_groups[i].visible = i in [group_start, group_start + 1]
		level_groups[i].position = Vector2(333 if i == group_start else 582, 266)
	for i in range(20):
		level_lights[i].visible = i < int(before.level)
	_refresh_slot(target_slot, target_content, weapons, target_id, false)
	_refresh_slot(material_slot, material_content, materials, material_id, true)


func _refresh_slot(button: Button, content: Control, rows: Array, id: String, is_material: bool) -> void:
	_clear_children(content)
	button.weapon_id = id
	button.character_id = character_id
	button.disabled = busy
	for item in rows:
		if item.id == id:
			UI.texture(content, item.icon, Rect2(0, 0, 80, 80))
			UI.enhancement_badge(content, int(item.enhance_level), Vector2(80, 80))
			button.tooltip_text = "%s · +%d\n点击移除选择" % [item.name, int(item.enhance_level)]
			return
	button.tooltip_text = "点击或拖入材料武器" if is_material else "点击或拖入待强化武器"
	UI.label(content, "材料" if is_material else "武器", Rect2(0, 0, 80, 80), 16, Color("#b5a58b"), HORIZONTAL_ALIGNMENT_CENTER)


func _select_target(id: String) -> void:
	if busy:
		return
	target_id = id
	material_id = ""
	material_page = 0
	result.hide()
	_refresh()
	click_audio.play()


func _select_material(id: String) -> void:
	if busy:
		return
	material_id = id
	result.hide()
	_draw_lists()
	_refresh_plan()
	click_audio.play()


func _clear_target() -> void:
	_select_target("")


func _clear_material() -> void:
	_select_material("")


func _change_page(side: int, direction: int) -> void:
	if busy:
		return
	if side == 0:
		weapon_page += direction
	else:
		material_page += direction
	_draw_lists()
	click_audio.play()


func _enhance() -> void:
	if busy or not plan.valid:
		return
	var settled: Dictionary = store.enhancement.enhance(character_id, target_id, material_id, booster.button_pressed, converter.button_pressed, int(plan.revision), int(plan.material_revision))
	if settled.is_empty():
		_refresh()
		status.text = store.enhancement.error_message
		return
	busy = true
	result.hide()
	_refresh_plan()
	_draw_lists()
	inventory_changed.emit()
	enhance_audio.play()
	if animation:
		animation.kill()
	animation = create_tween()
	animation.set_parallel(true)
	animation.tween_property(left_door, "position:x", 429.0, 0.35).set_trans(Tween.TRANS_BACK)
	animation.tween_property(right_door, "position:x", 517.0, 0.35).set_trans(Tween.TRANS_BACK)
	animation.chain().tween_interval(0.25)
	animation.chain().tween_property(left_door, "position:x", 378.0, 0.25)
	animation.parallel().tween_property(right_door, "position:x", 570.0, 0.25)
	animation.chain().tween_callback(func() -> void:
		material_id = ""
		_refresh()
		result_caption.text = "+%d → +%d · 获得%d经验" % [int(settled.before.level), int(settled.after.level), int(settled.gain)]
		result.scale = Vector2(0.2, 0.2)
		result.modulate.a = 1
		result.show()
		success_audio.play()
	)
	animation.chain().tween_property(result, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	animation.chain().tween_callback(func() -> void:
		busy = false
		_draw_lists()
		_refresh_plan()
		status.text = "强化成功：+%d → +%d，获得%d经验" % [int(settled.before.level), int(settled.after.level), int(settled.gain)]
	)
	animation.chain().tween_interval(2.8)
	animation.chain().tween_property(result, "modulate:a", 0.0, 0.2)
	animation.chain().tween_callback(result.hide)


func _show_purchase(item_id: String) -> void:
	if busy:
		return
	purchase_item = item_id
	var info: Dictionary = store.enhancement.config.purchases[item_id]
	var gold: int = int(store.account().gold)
	purchase_text.text = "%d金币购买%d份%s\n当前金币：%d%s" % [int(info.gold), int(info.quantity), store.supplies.by_id[item_id].name, gold, "（金币不足）" if gold < int(info.gold) else ""]
	purchase_confirm.disabled = gold < int(info.gold)
	purchase.show()


func _buy_auxiliary() -> void:
	if store.enhancement.buy_auxiliary(character_id, purchase_item):
		purchase.hide()
		_refresh_plan()
		inventory_changed.emit()
		status.text = "购买成功，辅助材料已放入背包"
	else:
		purchase_text.text = store.enhancement.error_message


func handle_key(key: InputEventKey) -> bool:
	if purchase.visible:
		if key.keycode == KEY_ESCAPE:
			purchase.hide()
		return true
	return false
