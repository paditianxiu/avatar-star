extends Control

signal confirmed(options: Dictionary)

const UI = preload("res://scripts/game_ui.gd")
const MODES := ["team", "point", "flag", "treasure", "elimination", "bomb"]
const MODE_NAMES := ["团战", "占点", "夺旗", "夺宝", "歼灭", "爆破"]
const MODE_SKINS := [2, 4, 1, 3, 6, 7]
const CAPACITIES := [2, 4, 6, 8, 10, 12, 14, 16]

var catalog: Dictionary = {}
var panel: NinePatchRect
var title: Label
var room_name: LineEdit
var password: LineEdit
var capacity: OptionButton
var balance: TextureButton
var mode_buttons: Array[Button] = []
var map_grid: Control
var map_buttons: Array[Button] = []
var paging: Control
var page_buttons: Array[Button] = []
var previous_button: Button
var next_button: Button
var confirm_button: Button
var cancel_button: Button
var validation: Label
var selected_mode := "team"
var selected_map := "level11"
var map_page := 0
var maps: Array = []


func _ready() -> void:
	size = Vector2(1200, 900)
	z_index = 10
	mouse_filter = Control.MOUSE_FILTER_STOP
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/room_maps.json"))
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.42)
	shade.size = size
	add_child(shade)
	panel = UI.skin(self, "skin_playgame_030", Rect2(235, 167, 730, 566))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	title = UI.label(panel, "创建房间", Rect2(16, 7, 260, 21))
	for field in [["房间名称", Rect2(21, 53, 80, 21)], ["密码", Rect2(536, 53, 36, 21)], ["人数", Rect2(21, 93, 69, 21)], ["人数平衡", Rect2(610, 93, 74, 21)], ["模式选择", Rect2(21, 133, 80, 21)], ["地图选择", Rect2(21, 235, 80, 21)]]:
		UI.label(panel, field[0], field[1], 16, Color("#715336"))
	room_name = _field(Rect2(100, 48, 306, 30), 18)
	password = _field(Rect2(580, 48, 134, 30), 6)
	password.secret = true
	capacity = OptionButton.new()
	capacity.position = Vector2(100, 88)
	capacity.size = Vector2(198, 30)
	capacity.fit_to_longest_item = false
	for number in CAPACITIES:
		capacity.add_item("%d人" % number)
	capacity.add_theme_font_override("font", UI.font)
	capacity.add_theme_font_size_override("font_size", 16)
	for state in ["normal", "hover", "pressed", "focus"]:
		var state_name := "TextHoverImage" if state == "hover" else "TextNormalImage"
		var style := UI.style("room_combo", state_name)
		style.content_margin_left = 14
		style.content_margin_right = 30
		capacity.add_theme_stylebox_override(state, style)
	var arrow_image: Image = load(UI.skins.room_combo[0].ButtonNormalImage.path).get_image()
	arrow_image.resize(24, 24, Image.INTERPOLATE_LANCZOS)
	capacity.add_theme_icon_override("arrow", ImageTexture.create_from_image(arrow_image))
	capacity.add_theme_constant_override("arrow_margin", 2)
	var popup := capacity.get_popup()
	popup.add_theme_font_override("font", UI.font)
	popup.add_theme_font_size_override("font_size", 16)
	popup.add_theme_color_override("font_color", Color("#fff5df"))
	popup.add_theme_stylebox_override("panel", UI.style("room_textbox", "BackgroundImage"))
	panel.add_child(capacity)
	balance = TextureButton.new()
	balance.position = Vector2(690, 91)
	balance.size = Vector2(24, 24)
	balance.toggle_mode = true
	balance.ignore_texture_size = true
	balance.stretch_mode = TextureButton.STRETCH_SCALE
	balance.texture_normal = load(UI.skins.room_checkbox[0].OffImage.path)
	balance.texture_pressed = load(UI.skins.room_checkbox[0].OnImage.path)
	balance.texture_hover = load(UI.skins.room_checkbox[0].OffHoverImage.path)
	panel.add_child(balance)
	UI.skin(panel, "skin_playgame_033", Rect2(100, 128, 614, 92))
	var group := ButtonGroup.new()
	for i in range(MODES.size()):
		var mode := UI.button(panel, "", Rect2(118 + i * 88, 137, 74, 74), _select_mode.bind(i), "battle_004", MODE_SKINS[i])
		mode.toggle_mode = true
		mode.button_group = group
		mode.tooltip_text = MODE_NAMES[i]
		mode.add_theme_stylebox_override("pressed", UI.style("battle_004", "HoverImage", MODE_SKINS[i]))
		mode_buttons.append(mode)
	UI.skin(panel, "skin_playgame_033", Rect2(100, 230, 614, 280))
	map_grid = Control.new()
	map_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(map_grid)
	paging = Control.new()
	paging.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(paging)
	validation = UI.label(panel, "", Rect2(21, 520, 500, 24), 14, Color("#a51f15"))
	confirm_button = UI.button(panel, "确定", Rect2(540, 516, 84, 40), _confirm, "room_button")
	cancel_button = UI.button(panel, "取消", Rect2(630, 516, 84, 40), close, "room_button")
	room_name.text_changed.connect(func(_value: String) -> void: validation.text = "")
	hide()


func _field(rect: Rect2, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.position = rect.position
	field.size = rect.size
	field.max_length = limit
	field.add_theme_font_override("font", UI.font)
	field.add_theme_font_size_override("font_size", 16)
	field.add_theme_color_override("font_color", Color.WHITE)
	for state in ["normal", "focus"]:
		var box := UI.style("room_textbox", "ActiveImage" if state == "focus" else "BackgroundImage")
		box.content_margin_left = 6
		box.content_margin_right = 6
		field.add_theme_stylebox_override(state, box)
	panel.add_child(field)
	return field


func open(character: Dictionary, options: Dictionary = {}) -> void:
	title.text = "创建房间" if options.is_empty() else "房间设置"
	room_name.text = options.get("name", str(character.get("name", "玩家")) + "的房间")
	password.text = options.get("password", "")
	capacity.select(maxi(0, CAPACITIES.find(int(options.get("capacity", 16)))))
	balance.button_pressed = options.get("balance", false)
	selected_mode = options.get("mode", "team")
	selected_map = options.get("map", {}).get("id", "level11")
	validation.text = ""
	_select_mode(maxi(0, MODES.find(selected_mode)), false)
	show()
	confirm_button.grab_focus()


func _select_mode(index: int, reset_map: bool = true) -> void:
	selected_mode = MODES[index]
	mode_buttons[index].set_pressed_no_signal(true)
	maps = [catalog.random] + catalog.modes[selected_mode]
	if reset_map or not maps.any(func(info: Dictionary) -> bool: return info.id == selected_map):
		selected_map = "random"
	map_page = 0
	for i in range(maps.size()):
		if maps[i].id == selected_map:
			map_page = i / 6
	_draw_maps()


func _draw_maps() -> void:
	for child in map_grid.get_children():
		child.free()
	map_buttons.clear()
	for i in range(6):
		var index := map_page * 6 + i
		if index >= maps.size():
			continue
		var info: Dictionary = maps[index]
		var button := UI.button(map_grid, "", Rect2(136 + (i % 3) * 182, 240 + (i / 3) * 112, 178, 110), _select_map.bind(str(info.id)), "room_map_card")
		button.name = "Map_" + str(info.id)
		button.tooltip_text = info.name
		button.add_theme_stylebox_override("hover", UI.style("room_map_card", "BackgroundImage"))
		UI.texture(button, info.preview, Rect2(6, 6, 166, 98))
		if info.id == selected_map:
			var highlight: Dictionary = UI.skins.room_map_card[0].HighlightFrame
			var frame := UI.patch(button, highlight.path, Rect2(0, 0, 178, 110), highlight.margins)
			frame.draw_center = false
		map_buttons.append(button)
	_draw_pages()


func _draw_pages() -> void:
	for child in paging.get_children():
		child.free()
	page_buttons.clear()
	var count := ceili(maps.size() / 6.0)
	var start := 407 - (count * 38 + 74) / 2.0
	previous_button = UI.button(paging, "", Rect2(start, 468, 32, 36), _page.bind(-1), "page_001")
	previous_button.disabled = map_page == 0
	for i in range(count):
		var button := UI.button(paging, str(i + 1), Rect2(start + 38 + i * 38, 468, 32, 36), _go_to_page.bind(i), "room_page_index")
		if i == map_page:
			button.add_theme_stylebox_override("normal", UI.style("room_page_index", "DownImage"))
		page_buttons.append(button)
	next_button = UI.button(paging, "", Rect2(start + 38 + count * 38, 468, 32, 36), _page.bind(1), "page_002")
	next_button.disabled = map_page == count - 1


func _select_map(key: String) -> void:
	selected_map = key
	# Defer rebuilding until the clicked button's input dispatch has finished.
	_draw_maps.call_deferred()


func _page(direction: int) -> void:
	_go_to_page(map_page + direction)


func _go_to_page(index: int) -> void:
	map_page = clampi(index, 0, ceili(maps.size() / 6.0) - 1)
	_draw_maps.call_deferred()


func _confirm() -> void:
	var name_value := room_name.text.strip_edges()
	if name_value.is_empty():
		validation.text = "请输入房间名称"
		room_name.grab_focus()
		return
	var chosen: Dictionary = {}
	for info in maps:
		if info.id == selected_map:
			chosen = info
	if chosen.is_empty():
		validation.text = "请选择地图"
		return
	if selected_map == "random":
		chosen = catalog.modes[selected_mode].pick_random()
	var options := {"name": name_value, "password": password.text, "capacity": CAPACITIES[capacity.selected], "balance": balance.button_pressed, "mode": selected_mode, "map": chosen.duplicate(true)}
	close()
	confirmed.emit(options)


func close() -> void:
	capacity.get_popup().hide()
	room_name.release_focus()
	password.release_focus()
	hide()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if capacity.get_popup().visible:
			capacity.get_popup().hide()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not capacity.get_popup().visible:
		_confirm()
		get_viewport().set_input_as_handled()
