extends Control

signal settings_requested
signal selection_requested
signal battle_requested(config: Dictionary)
signal audio_page_requested(page: String)

const UI = preload("res://scripts/game_ui.gd")
const Stage = preload("res://scripts/avatar_stage.gd")
const BattleBrowser = preload("res://scripts/battle_browser.gd")
const InventoryMenu = preload("res://scripts/inventory_menu.gd")
const ChestDialog = preload("res://scripts/chest_dialog.gd")
const SplitDialog = preload("res://scripts/stack_split_dialog.gd")
const SkillPanel = preload("res://scripts/skill_panel.gd")
const SkillSlot = preload("res://scripts/skill_slot.gd")
const EnhancementPanel = preload("res://scripts/enhancement_panel.gd")
const CATEGORIES := ["装备", "道具", "表情", "造型卡"]
const PAGE_SIZE := 24
const FAMILIES := ["", "smg", "shotgun", "bow", "pistol", "sniperrifle", "knives", "grenade", "rpg", "machinegun", "grenadelauncher", "sprayer", "crossbow", "shield", "stick"]
const FAMILY_NAMES := ["全部武器", "冲锋枪", "霰弹枪", "复合弓", "手枪", "狙击枪", "短刀", "手雷", "火箭筒", "机枪", "榴弹发射器", "喷雾器", "生化弩", "盾牌", "近战武器"]

var store
var classes: Array = []
var character: Dictionary = {}
var items: Array = []
var selected_item: Dictionary = {}
var page := 0
var page_count := 1
var active_slot := 1
var stage
var portrait_stage
var grid: Control
var quickbar: Control
var paging: Control
var item_description: Label
var inventory_title: Label
var name_label: Label
var level_label: Label
var gold_label: Label
var gems_label: Label
var vouchers_label: Label
var job_badge: TextureRect
var filter: OptionButton
var search: LineEdit
var slot_picker: OptionButton
var equip_button: Button
var slot_buttons: Array[Button] = []
var click_audio: AudioStreamPlayer
var category_audio: AudioStreamPlayer
var backpack_root: Control
var battle_browser: Control
var battle_button: Button
var character_button: Button
var enhancement_button: Button
var enhancement_panel: Control
var section := "backpack"
var category := 0
var category_buttons: Array[Button] = []
var empty_items_label: Label
var item_menu: Control
var chest_dialog: Control
var split_dialog: Control
var skill_panel: Control
var inventory_root: Control
var personal_tabs: Array[Button] = []
var equipment_markers: Array[Control] = []
var personal_page := 0
var skill_quickslots: Dictionary = {}


func _ready() -> void:
	size = Vector2(1200, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Original 1600-wide chrome reserves 200 pixels at either side of the UI.
	var frame := UI.texture(self, "res://assets/lobby/skin_windowtop_background01_02.png", Rect2(0, 0, 1200, 900))
	var atlas := AtlasTexture.new()
	atlas.atlas = frame.texture
	atlas.region = Rect2(200, 0, 1200, 900)
	frame.texture = atlas
	_build_header()
	backpack_root = Control.new()
	backpack_root.name = "Backpack"
	backpack_root.size = size
	backpack_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backpack_root)
	_build_backpack()
	battle_browser = BattleBrowser.new()
	add_child(battle_browser)
	battle_browser.backpack_requested.connect(_show_backpack)
	battle_browser.battle_requested.connect(func(config: Dictionary): battle_requested.emit(config))
	battle_browser.audio_page_requested.connect(func(page: String): audio_page_requested.emit(page))
	enhancement_panel = EnhancementPanel.new()
	enhancement_panel.store = store
	add_child(enhancement_panel)
	enhancement_panel.inventory_changed.connect(_on_enhancement_changed)
	click_audio = AudioStreamPlayer.new()
	click_audio.stream = load("res://assets/audio/button_click.wav")
	click_audio.bus = "Sound Effect"
	click_audio.volume_db = -12
	add_child(click_audio)
	category_audio = AudioStreamPlayer.new()
	category_audio.stream = load("res://assets/audio/ui/menu3rd.wav")
	category_audio.bus = "Sound Effect"
	category_audio.volume_db = -12
	add_child(category_audio)
	visible = false


func _build_header() -> void:
	UI.skin(self, "lobbyMain_068", Rect2(18, 13, 123, 123))
	portrait_stage = Stage.new()
	add_child(portrait_stage)
	portrait_stage.setup(Rect2(24, 17, 116, 116), 168, 1.05)
	portrait_stage.clip_contents = true
	var portrait_material := ShaderMaterial.new()
	portrait_material.shader = load("res://shaders/portrait_mask.gdshader")
	portrait_stage.material = portrait_material
	level_label = UI.label(self, "1", Rect2(108, 16, 40, 27), 23, Color("#ffeb2f"), HORIZONTAL_ALIGNMENT_CENTER)
	job_badge = UI.texture(self, classes[0].badge, Rect2(155, 18, 31, 31))
	name_label = UI.label(self, "", Rect2(198, 20, 130, 25), 17)
	UI.label(self, "0/100                 EXP", Rect2(175, 57, 182, 22), 13)
	gold_label = UI.label(self, "0", Rect2(173, 88, 75, 19), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	gems_label = UI.label(self, "0", Rect2(173, 117, 75, 19), 14, Color("#fff342"), HORIZONTAL_ALIGNMENT_RIGHT)
	vouchers_label = UI.label(self, "0", Rect2(275, 88, 75, 19), 14, Color("#fff342"), HORIZONTAL_ALIGNMENT_RIGHT)
	var announcements := UI.label(self, "欢迎回到 AvatarStar", Rect2(388, 17, 620, 51), 17, Color("#e2c7a3"))
	announcements.name = "Announcement"
	var menus := ["info", "guild", "mission", "enhance", "shop", "avatar", "auction", "rank"]
	var names := ["角色", "公会", "任务", "强化", "商城", "造型屋", "拍卖行", "排行榜"]
	for i in range(menus.size()):
		var rect := Rect2(371 + i * 75, 78, 72, 73)
		var tab := UI.button(self, "", rect, _show_enhancement if i == 3 else _show_backpack, "lobbyMain_057")
		if i == 0:
			character_button = tab
		elif i == 3:
			enhancement_button = tab
		tab.disabled = i not in [0, 3]
		tab.add_theme_stylebox_override("disabled", UI.style("lobbyMain_057", "BackgroundImage"))
		UI.texture(tab, "res://assets/lobby/skin_menu_%s.png" % menus[i], Rect2(0, 0, 72, 73))
		var caption := UI.label(tab, names[i], Rect2(0, 48, 72, 25), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		caption.add_theme_color_override("font_outline_color", Color("#392518"))
		caption.add_theme_constant_override("outline_size", 4)
		if i not in [0, 3]:
			tab.tooltip_text = names[i] + "尚未开放"
	UI.skin(self, "lobbyMain_062", Rect2(975, 81, 70, 63))
	battle_button = UI.button(self, "", Rect2(1074, 29, 90, 90), _show_map, "lobbyMain_013")
	battle_button.name = "StartGame"
	battle_button.tooltip_text = "开始游戏"
	UI.button(self, "角色选择", Rect2(732, 861, 94, 36), _request_selection, "select_character_038", 0, 14)
	var bottom_icons := ["huodong", "junxian", "sign", "friend", "mail", "setup"]
	for i in range(bottom_icons.size()):
		var path := "res://assets/lobby/skin_menu_2_%s.png" % bottom_icons[i]
		if not ResourceLoader.exists(path):
			continue
		if i == 5:
			var settings := UI.button(self, "", Rect2(1113, 861, 44, 38), func() -> void: settings_requested.emit(), "select_character_038")
			UI.texture(settings, path, Rect2(0, 0, 44, 38))
		else:
			UI.texture(self, path, Rect2(878 + i * 47, 861, 44, 38))


func _build_backpack() -> void:
	for i in range(3):
		var tab := UI.button(backpack_root, ["背包", "技能", "宠物"][i], Rect2(57 + i * 210, 163, 206, 42), _select_personal_tab.bind(i), "personalInfo_097")
		tab.name = ["BackpackTab", "SkillsTab", "PetsTab"][i]
		tab.disabled = i == 2
		tab.toggle_mode = true
		tab.add_theme_stylebox_override("pressed", UI.style("personalInfo_097", "DownImage"))
		tab.add_theme_color_override("font_pressed_color", Color("#694b30"))
		tab.add_theme_color_override("font_hover_pressed_color", Color("#694b30"))
		personal_tabs.append(tab)
		if i == 2:
			tab.tooltip_text = "尚未开放"
	personal_tabs[0].set_pressed_no_signal(true)
	UI.skin(backpack_root, "personalInfo_098", Rect2(36, 205, 1128, 645))
	UI.texture(backpack_root, "res://assets/lobby/skin_common_background20_2.png", Rect2(49, 221, 508, 490))
	stage = Stage.new()
	backpack_root.add_child(stage)
	stage.setup(Rect2(51, 240, 504, 382), 245)
	stage.clip_contents = true
	UI.skin(backpack_root, "personalInfo_225", Rect2(57, 233, 180, 93))
	UI.label(backpack_root, "战斗力", Rect2(67, 242, 70, 25), 16, Color("#fff100"))
	UI.label(backpack_root, "0", Rect2(129, 239, 90, 36), 33, Color("#ffe145"))
	UI.label(backpack_root, "冒险实力", Rect2(67, 281, 130, 25), 16, Color("#7bdfdf"))
	for info in [[Vector2(64, 392), "personalInfo_138"], [Vector2(64, 487), "personalInfo_089"], [Vector2(462, 392), "personalInfo_090"], [Vector2(462, 487), "personalInfo_089"]]:
		equipment_markers.append(UI.skin(backpack_root, info[1], Rect2(info[0], Vector2(80, 80))))
	UI.button(backpack_root, "重置", Rect2(394, 593, 70, 40), _reset_preview, "select_character_038", 0, 15)
	UI.button(backpack_root, "", Rect2(467, 594, 32, 36), _rotate.bind(-30.0), "personalInfo_101")
	UI.button(backpack_root, "", Rect2(505, 594, 32, 36), _rotate.bind(30.0), "personalInfo_102")
	UI.skin(backpack_root, "personalInfo_259", Rect2(58, 612, 130, 31))
	UI.label(backpack_root, "角色属性", Rect2(87, 612, 110, 30), 16)
	UI.skin(backpack_root, "personalInfo_225", Rect2(56, 637, 494, 70))
	UI.skin(backpack_root, "personalInfo_228", Rect2(66, 640, 480, 60))
	UI.label(backpack_root, "战场       冒险远征", Rect2(76, 640, 320, 20), 14, Color("#e3c24b"))
	var stat_names := ["生命值", "耐力值", "活力值", "恢复力", "护甲值", "破甲值"]
	var icons := [0, 5, 1, 2, 3, 4]
	for i in range(6):
		var x := 76 + (i % 3) * 157
		var y := 661 + (i / 3) * 21
		UI.skin(backpack_root, "personalInfo_229", Rect2(x, y, 18, 16), icons[i])
		UI.label(backpack_root, stat_names[i], Rect2(x + 21, y - 3, 60, 20), 13)
		UI.label(backpack_root, "2300" if i == 0 else "0", Rect2(x + 82, y - 3, 48, 20), 13, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	inventory_root = Control.new()
	inventory_root.name = "InventoryPanel"
	inventory_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backpack_root.add_child(inventory_root)
	UI.patch(inventory_root, "res://assets/lobby/skin_common_background31.png", Rect2(561, 221, 592, 508), [20, 36, 20, 20])
	inventory_title = UI.label(inventory_root, "背包", Rect2(575, 224, 390, 30), 18)
	UI.button(inventory_root, "全部续费", Rect2(993, 227, 146, 38), _renew_all, "renew_button", 0, 16)
	UI.skin(inventory_root, "personalInfo_131", Rect2(571, 308, 573, 339))
	var category_group := ButtonGroup.new()
	for i in range(CATEGORIES.size()):
		var tab := UI.button(inventory_root, "", Rect2(583 + i * 138, 273, 136, 38), _select_category.bind(i), "personalInfo_121")
		tab.name = "InventoryCategory" + str(i)
		tab.toggle_mode = true
		tab.button_group = category_group
		tab.z_index = 1
		tab.add_theme_stylebox_override("pressed", UI.style("personalInfo_121", "DownImage"))
		UI.label(tab, CATEGORIES[i], Rect2(38, 0, 84, 38), 16, Color("#52362c"), HORIZONTAL_ALIGNMENT_CENTER)
		UI.skin(tab, "personalInfo_203", Rect2(-2, -12, 38, 47), i)
		category_buttons.append(tab)
	category_buttons[0].set_pressed_no_signal(true)
	filter = OptionButton.new()
	filter.position = Vector2(585, 650)
	filter.size = Vector2(167, 32)
	for text in FAMILY_NAMES:
		filter.add_item(text)
	_style_field(filter)
	filter.item_selected.connect(func(_index: int) -> void: _refresh_items())
	inventory_root.add_child(filter)
	search = LineEdit.new()
	search.position = Vector2(765, 650)
	search.size = Vector2(369, 32)
	search.placeholder_text = "搜索武器名称 / 编号"
	_style_field(search)
	search.add_theme_color_override("font_placeholder_color", Color("#9d805c"))
	search.text_changed.connect(func(_value: String) -> void: _refresh_items())
	inventory_root.add_child(search)
	grid = Control.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_root.add_child(grid)
	empty_items_label = UI.label(inventory_root, "", Rect2(602, 455, 515, 42), 18, Color("#795d3d"), HORIZONTAL_ALIGNMENT_CENTER)
	item_description = UI.label(backpack_root, "点击武器预览 · 双击装备", Rect2(64, 709, 490, 25), 14, Color("#704a2d"))
	paging = Control.new()
	paging.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_root.add_child(paging)
	slot_picker = OptionButton.new()
	slot_picker.position = Vector2(970, 684)
	slot_picker.size = Vector2(88, 32)
	for i in range(3):
		slot_picker.add_item("槽位 %d" % (i + 1))
	_style_field(slot_picker)
	slot_picker.item_selected.connect(func(i: int) -> void: active_slot = i + 1)
	inventory_root.add_child(slot_picker)
	equip_button = UI.button(inventory_root, "装备", Rect2(1066, 679, 76, 43), _equip_selected, "select_character_038", 0, 15)
	UI.skin(backpack_root, "personalInfo_099", Rect2(49, 737, 1104, 104))
	UI.label(backpack_root, "快捷栏", Rect2(64, 738, 160, 24), 17)
	quickbar = Control.new()
	quickbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backpack_root.add_child(quickbar)
	skill_panel = SkillPanel.new()
	skill_panel.skills = store.skills
	backpack_root.add_child(skill_panel)
	skill_panel.saved.connect(_refresh_quickbar)
	skill_panel.feedback.connect(func(message: String) -> void: item_description.text = message)
	item_menu = InventoryMenu.new()
	backpack_root.add_child(item_menu)
	item_menu.action_requested.connect(_on_item_action)
	chest_dialog = ChestDialog.new()
	chest_dialog.supplies = store.supplies
	add_child(chest_dialog)
	chest_dialog.inventory_changed.connect(_on_supplies_changed)
	split_dialog = SplitDialog.new()
	add_child(split_dialog)
	split_dialog.split_requested.connect(func(item: Dictionary, quantity: int) -> void:
		if store.supplies.split_stack(int(character.id), int(item.stack_id), quantity):
			_on_supplies_changed()
			item_description.text = "已拆分%d个%s" % [quantity, item.name]
		else:
			item_description.text = store.supplies.error_message
	)


func _style_field(node: Control) -> void:
	node.add_theme_font_override("font", UI.font)
	node.add_theme_font_size_override("font_size", 14)
	node.add_theme_color_override("font_color", Color("#5e4027"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#f4dfb8")
	style.border_color = Color("#a9814d")
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	node.add_theme_stylebox_override("normal", style)
	node.add_theme_stylebox_override("focus", style)
	node.add_theme_stylebox_override("hover", style)
	node.add_theme_stylebox_override("pressed", style)


func open(data: Dictionary) -> void:
	character = data
	battle_browser.set_character(character, classes)
	visible = true
	name_label.text = character.name
	level_label.text = str(character.level)
	for info in classes:
		if info.key == character["class"]:
			job_badge.texture = load(info.badge)
	_refresh_currencies()
	stage.show_character(character, str(character.get("preview_weapon", "")))
	portrait_stage.show_character(character)
	portrait_stage.avatar.visual_root.scale = Vector3.ONE
	filter.select(0)
	search.text = ""
	selected_item = {}
	skill_panel.draft.clear()
	skill_panel.baseline.clear()
	_apply_personal_tab(0)
	_select_category(0)
	_refresh_quickbar()
	_show_backpack()


func close() -> void:
	item_menu.hide()
	chest_dialog.close()
	split_dialog.hide()
	skill_panel.dialog.hide()
	enhancement_panel.close()
	visible = false
	stage.set_active(false)
	portrait_stage.set_active(false)
	battle_browser.close()


func _show_map() -> void:
	if personal_page == 1:
		skill_panel.request_leave(_open_map)
	else:
		_open_map()


func _open_map() -> void:
	item_menu.hide()
	enhancement_panel.close()
	section = "battle"
	search.release_focus()
	backpack_root.hide()
	stage.set_active(false)
	battle_browser.open_map()


func _show_backpack() -> void:
	if personal_page == 1 and skill_panel.is_dirty():
		skill_panel.request_leave(_return_backpack)
	else:
		_return_backpack()


func _return_backpack() -> void:
	section = "backpack"
	enhancement_panel.close()
	battle_browser.close()
	backpack_root.show()
	_apply_personal_tab(0)
	if visible and not character.is_empty():
		stage.set_active(true)
		audio_page_requested.emit("backpack")


func _request_selection() -> void:
	if personal_page == 1:
		skill_panel.request_leave(func() -> void: selection_requested.emit())
	else:
		selection_requested.emit()


func _select_personal_tab(index: int) -> void:
	if index > 1:
		return
	if index == personal_page:
		personal_tabs[index].set_pressed_no_signal(true)
		return
	if personal_page == 1:
		# Keep the selected tab highlighted until unsaved changes are resolved.
		personal_tabs[index].set_pressed_no_signal(false)
		skill_panel.request_leave(_apply_personal_tab.bind(index))
	else:
		_apply_personal_tab(index)


func _apply_personal_tab(index: int) -> void:
	personal_page = index
	for i in range(personal_tabs.size()):
		personal_tabs[i].set_pressed_no_signal(i == index)
	inventory_root.visible = index == 0
	for marker in equipment_markers:
		marker.visible = index == 0
	if item_menu:
		item_menu.hide()
	search.release_focus()
	if index == 1 and not character.is_empty():
		skill_panel.open(character)
		stage.avatar.equip_weapon("", false)
		item_description.text = "拖动主动技能到快捷栏 · 右键快捷栏移除 · 完成后保存加点"
	else:
		skill_panel.hide()
		item_description.text = "点击预览 · 双击装备 · 右键操作" if category == 0 else "右键操作道具 · 双击宝箱开启"
	if category_audio:
		category_audio.play()


func _refresh_items() -> void:
	if character.is_empty():
		return
	item_menu.hide()
	items = store.inventory(int(character.id), FAMILIES[filter.selected], search.text.strip_edges()) if category == 0 else store.supplies.inventory(int(character.id), category, search.text.strip_edges())
	page_count = maxi(1, ceili(items.size() / float(PAGE_SIZE)))
	page = 0
	selected_item = {}
	inventory_title.text = "背包    %d 件%s" % [items.size(), CATEGORIES[category]]
	equip_button.disabled = true
	item_description.text = "点击预览 · 双击装备 · 右键操作" if category == 0 else "右键操作道具 · 双击宝箱开启"
	_draw_page()
	empty_items_label.text = "没有找到符合条件的" + CATEGORIES[category]
	empty_items_label.visible = items.is_empty()


func _select_category(index: int) -> void:
	stage.avatar.stop_gesture()
	category = clampi(index, 0, CATEGORIES.size() - 1)
	category_buttons[category].set_pressed_no_signal(true)
	search.text = ""
	search.placeholder_text = "搜索武器名称 / 编号" if category == 0 else "搜索" + CATEGORIES[category] + "名称"
	filter.visible = category == 0
	slot_picker.visible = category == 0
	equip_button.visible = category == 0
	_refresh_items()
	if category_audio:
		category_audio.play()


func _renew_all() -> void:
	item_menu.hide()
	item_description.text = "当前背包没有需要续费的物品"
	click_audio.play()


func _draw_page() -> void:
	for child in grid.get_children():
		child.hide()
		child.queue_free()
	slot_buttons.clear()
	var equipped: Array = store.equipment(int(character.id))
	var equipped_ids: Array = equipped.map(func(row: Dictionary): return row.id)
	for i in range(PAGE_SIZE):
		var rect := Rect2(602 + (i % 6) * 87, 318 + (i / 6) * 83, 80, 80)
		UI.skin(grid, "personalInfo_083", rect)
		var index := page * PAGE_SIZE + i
		if index >= items.size():
			UI.skin(grid, "personalInfo_092", rect)
			continue
		var item: Dictionary = items[index]
		var button := UI.button(grid, "", rect, _select_item.bind(item), "personalInfo_083")
		UI.skin(button, "personalInfo_quality", Rect2(0, 0, 80, 80), 4)
		UI.texture(button, item.icon, Rect2(3, 3, 74, 74))
		UI.enhancement_badge(button, int(item.get("enhance_level", 0)), Vector2(80, 80))
		button.tooltip_text = "%s\n%s\n点击预览，双击装备到槽位%d\n右键：分解 / 强化 / 预览 / %s" % [item.name, item.id, active_slot, "解锁" if int(item.get("locked", 0)) else "加锁"]
		if int(item.get("enhance_level", 0)) > 0:
			button.tooltip_text += "\n强化 +%d · 伤害提升%d%%" % [int(item.enhance_level), int(item.enhance_level) * 5]
		if item.has("stack_id"):
			button.tooltip_text = "%s ×%d\n%s\n右键操作%s" % [item.name, int(item.quantity), item.id, " · 双击开宝箱" if item.kind == "chest" else ""]
			if item.kind == "gesture":
				button.tooltip_text = "%s\n单击播放动画 · 右键查看表情" % item.name
		var quantity := int(item.get("quantity", 1))
		if quantity > 1:
			var count := UI.label(button, str(quantity), Rect2(3, 55, 73, 22), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
			count.add_theme_color_override("font_outline_color", Color("#241808"))
			count.add_theme_constant_override("outline_size", 4)
		button.gui_input.connect(_slot_input.bind(item))
		if equipped_ids.has(item.id):
			UI.skin(button, "personalInfo_140", Rect2(0, 0, 80, 80))
		if int(item.get("locked", 0)) != 0:
			UI.skin(button, "personalInfo_231", Rect2(0, 0, 80, 80))
		if str(selected_item.get("stack_id", selected_item.get("id", ""))) == str(item.get("stack_id", item.id)):
			UI.texture(button, "res://assets/lobby/skin_common_background05.png", Rect2(0, 0, 80, 80))
		slot_buttons.append(button)
	for child in paging.get_children():
		child.hide()
		child.queue_free()
	var previous := UI.button(paging, "", Rect2(604, 683, 32, 36), _change_page.bind(-1), "personalInfo_101")
	previous.disabled = page <= 0
	var start := clampi(page - 2, 0, maxi(0, page_count - 5))
	for i in range(mini(page_count, 5)):
		var number := start + i
		var button := UI.button(paging, str(number + 1), Rect2(642 + i * 39, 683, 35, 36), _go_to_page.bind(number), "personalInfo_088", 0, 15)
		if page == number:
			button.modulate = Color(1.25, 1.2, 0.55)
	var next := UI.button(paging, "", Rect2(846, 683, 32, 36), _change_page.bind(1), "personalInfo_102")
	next.disabled = page >= page_count - 1
	UI.label(paging, "%d / %d" % [page + 1, page_count], Rect2(886, 683, 75, 36), 14, Color("#67482d"), HORIZONTAL_ALIGNMENT_CENTER)


func _change_page(direction: int) -> void:
	_go_to_page(clampi(page + direction, 0, page_count - 1))


func _go_to_page(number: int) -> void:
	item_menu.hide()
	page = number
	_draw_page()
	click_audio.play()


func _select_item(item: Dictionary) -> void:
	item_menu.hide()
	selected_item = item
	if not item.has("stack_id"):
		stage.avatar.equip_weapon(item.id, true)
	elif item.get("kind", "") == "gesture":
		stage.avatar.play_gesture(str(item.id))
	item_description.text = "%s  ·  %s" % [item.name, item.id] + ("  ×%d" % int(item.quantity) if item.has("stack_id") else "")
	equip_button.disabled = item.has("stack_id")
	_draw_page()
	click_audio.play()


func _slot_input(event: InputEvent, item: Dictionary) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		selected_item = item.duplicate(true)
		equip_button.disabled = item.has("stack_id")
		_draw_page()
		var point: Vector2 = item_menu.get_global_transform_with_canvas().affine_inverse() * event.global_position
		item_menu.open(item, point)
		get_viewport().set_input_as_handled()
		click_audio.play()
	elif event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		selected_item = item
		if item.get("kind", "") == "chest":
			_open_chest(item)
		elif not item.has("stack_id"):
			_equip_selected()


func _on_item_action(action: String, item: Dictionary) -> void:
	selected_item = item
	match action:
		"preview":
			_select_item(item)
		"preview_item":
			_select_item(item)
		"open_chest":
			_open_chest(item)
		"split":
			if int(item.get("locked", 0)) != 0:
				item_description.text = "该物品已加锁"
			elif int(item.quantity) < 2:
				item_description.text = "数量不足，无法拆分"
			else:
				split_dialog.open(item)
		"lock":
			var locked := int(item.get("locked", 0)) == 0
			var saved: bool = store.supplies.set_locked(int(character.id), int(item.stack_id), locked) if item.has("stack_id") else store.set_item_locked(int(character.id), str(item.id), locked)
			if not saved:
				item_description.text = "保存失败，请重试"
				return
			selected_item.locked = int(locked)
			for owned_item in items:
				if owned_item.get("stack_id", owned_item.id) == item.get("stack_id", item.id):
					owned_item.locked = int(locked)
			item_description.text = "%s  已%s" % [item.name, "加锁" if locked else "解锁"]
			_draw_page()
			_refresh_quickbar()
		"disassemble":
			item_description.text = "该物品已加锁" if int(item.get("locked", 0)) else "分解功能尚未开放"
		"enhance":
			_show_enhancement(str(item.id))
	click_audio.play()


func _equip_selected() -> void:
	if selected_item.is_empty() or selected_item.has("stack_id"):
		return
	if not store.equip(int(character.id), str(selected_item.id), active_slot):
		item_description.text = "装备失败，请重试"
		return
	character.preview_weapon = selected_item.id
	stage.avatar.equip_weapon(selected_item.id, true)
	item_description.text = "%s  已装备到快捷栏 %d" % [selected_item.name, active_slot]
	_refresh_quickbar()
	_draw_page()
	click_audio.play()


func _refresh_quickbar() -> void:
	for child in quickbar.get_children():
		child.hide()
		child.queue_free()
	var equipped: Array = store.equipment(int(character.id))
	var by_slot := {}
	for item in equipped:
		by_slot[int(item.slot)] = item
	for skill in store.skills.shortcuts(int(character.id)):
		by_slot[int(skill.slot)] = skill
	skill_quickslots.clear()
	for i in range(12):
		var rect := Rect2(75 + i * 88, 767, 80, 70)
		UI.skin(quickbar, "personalInfo_064", rect)
		if i >= 3:
			var button := SkillSlot.new()
			button.position = rect.position
			button.size = rect.size
			button.flat = true
			button.character_id = int(character.id)
			button.slot = i + 1
			button.accept_skill = func(skill_id: String, target_slot: int) -> bool: return store.skills.can_assign(int(character.id), skill_id, target_slot)
			button.skill_dropped.connect(_assign_skill_shortcut)
			button.skill_removed.connect(_remove_skill_shortcut)
			button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			quickbar.add_child(button)
			if by_slot.has(i + 1):
				var skill: Dictionary = by_slot[i + 1]
				button.skill = skill
				UI.texture(button, skill.icon, Rect2(4, 0, 70, 65))
				button.tooltip_text = "%s（主动）\n%s\n\n点击查看技能 · 拖动调整位置 · 右键移除" % [skill.name, skill.description]
				button.pressed.connect(_select_quick_skill.bind(skill.id))
			else:
				UI.skin(button, "personalInfo_094", Rect2(10, 2, 60, 60))
				button.tooltip_text = "将主动技能拖动到此处"
			skill_quickslots[i + 1] = button
		elif by_slot.has(i + 1):
			var item: Dictionary = by_slot[i + 1]
			var button := UI.button(quickbar, "", rect, _use_quickslot.bind(i + 1), "personalInfo_083")
			UI.skin(button, "personalInfo_quality", Rect2(0, 0, 80, 70), 4)
			UI.texture(button, item.icon, Rect2(4, 0, 70, 65))
			UI.enhancement_badge(button, int(item.get("enhance_level", 0)), Vector2(80, 70))
			if int(item.get("locked", 0)) != 0:
				UI.skin(button, "personalInfo_231", Rect2(0, 0, 80, 70))
			button.tooltip_text = "%s · 强化 +%d" % [item.name, int(item.get("enhance_level", 0))]
		else:
			UI.skin(quickbar, "personalInfo_094", Rect2(rect.position + Vector2(10, 2), Vector2(60, 60)))
		UI.skin(quickbar, "personalInfo_065", Rect2(rect.position + Vector2(0, 51), Vector2(80, 19)))
		UI.label(quickbar, ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="][i], Rect2(rect.position + Vector2(0, 50), Vector2(80, 20)), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)


func _assign_skill_shortcut(skill_id: String, slot: int) -> void:
	if store.skills.assign_shortcut(int(character.id), skill_id, slot):
		_refresh_quickbar()
		item_description.text = "已保存技能快捷栏"
		click_audio.play()
	else:
		item_description.text = store.skills.error_message


func _remove_skill_shortcut(slot: int) -> void:
	if store.skills.remove_shortcut(int(character.id), slot):
		_refresh_quickbar()
		item_description.text = "已移除技能快捷栏，可从技能页重新拖入"
		click_audio.play()


func _select_quick_skill(skill_id: String) -> void:
	if personal_page != 1:
		_apply_personal_tab(1)
	skill_panel._select_subpage(0)
	for i in range(skill_panel.entries.size()):
		if skill_panel.entries[i].id == skill_id:
			var row: Control = skill_panel.rows[i].root
			row.modulate = Color(1.45, 1.25, 0.6)
			create_tween().tween_property(row, "modulate", Color.WHITE, 0.5)
			item_description.text = skill_panel.entries[i].name + " · 拖动图标调整快捷栏"


func _use_quickslot(slot: int) -> void:
	active_slot = slot
	slot_picker.select(slot - 1)
	for item in store.equipment(int(character.id)):
		if int(item.slot) == slot:
			_select_item(item)
			return


func _reset_preview() -> void:
	stage.avatar.visual_root.rotation_degrees.y = 0
	stage.avatar.equip_weapon("", false)


func _rotate(degrees: float) -> void:
	stage.avatar.visual_root.rotation_degrees.y += degrees


func handle_key(key: InputEventKey) -> void:
	if section == "enhancement":
		if not enhancement_panel.handle_key(key) and key.keycode == KEY_ESCAPE:
			settings_requested.emit()
		return
	if personal_page == 1 and skill_panel.handle_key(key):
		return
	if chest_dialog.visible:
		chest_dialog.handle_key(key)
		return
	if split_dialog.visible:
		if key.keycode == KEY_ESCAPE:
			split_dialog.hide()
		return
	if item_menu.visible:
		if key.keycode == KEY_ESCAPE:
			item_menu.hide()
		return
	if battle_browser.visible:
		battle_browser.handle_key(key)
		return
	if search.has_focus():
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_3:
		_use_quickslot(key.keycode - KEY_1 + 1)
	elif key.keycode == KEY_ESCAPE:
		settings_requested.emit()


func _open_chest(item: Dictionary) -> void:
	item_menu.hide()
	if int(item.get("locked", 0)) != 0:
		item_description.text = "该宝箱已加锁，请先解锁"
		return
	search.release_focus()
	chest_dialog.open(int(character.id), item)


func _refresh_currencies() -> void:
	var account: Dictionary = store.account()
	gold_label.text = str(account.gold)
	gems_label.text = str(account.gems)
	vouchers_label.text = str(account.vouchers)


func _on_supplies_changed() -> void:
	if character.is_empty():
		return
	var previous_page := page
	_refresh_items()
	page = clampi(previous_page, 0, page_count - 1)
	_draw_page()
	_refresh_currencies()


func _show_enhancement(weapon_id: String = "") -> void:
	if personal_page == 1 and skill_panel.is_dirty():
		skill_panel.request_leave(_open_enhancement.bind(weapon_id))
	else:
		_open_enhancement(weapon_id)


func _open_enhancement(weapon_id: String = "") -> void:
	item_menu.hide()
	chest_dialog.close()
	split_dialog.hide()
	search.release_focus()
	backpack_root.hide()
	battle_browser.close()
	stage.set_active(false)
	section = "enhancement"
	enhancement_panel.open(int(character.id), weapon_id)
	audio_page_requested.emit("enhancement")


func _on_enhancement_changed() -> void:
	_on_supplies_changed()
	_refresh_quickbar()
