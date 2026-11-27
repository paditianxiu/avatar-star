extends Control

signal backpack_requested
signal battle_requested(config: Dictionary)
signal audio_page_requested(page: String)

const UI = preload("res://scripts/game_ui.gd")
const RoomDialog = preload("res://scripts/room_dialog.gd")
const PracticeRoom = preload("res://scripts/practice_room.gd")
const MODE_KEYS := ["", "team", "point", "flag", "treasure", "elimination", "bomb"]
const MODE_NAMES := ["全部", "团战", "占点", "夺旗", "夺宝", "歼灭", "爆破"]
const MODE_SKINS := [0, 2, 4, 1, 3, 6, 7]

var view := "map"
var selected_mode := ""
var map_root: Control
var practice_root: Control
var practice_button: Button
var practice_caption: Button
var back_button: Button
var mode_buttons: Array[Button] = []
var room_list: VBoxContainer
var rooms: Array = []
var filtered_rooms: Array = []
var click_audio: AudioStreamPlayer
var create_button: Button
var room_dialog: Control
var room_root: Control
var character: Dictionary = {}
var badge_path := ""


func _ready() -> void:
	size = Vector2(1200, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	click_audio = AudioStreamPlayer.new()
	click_audio.stream = load("res://assets/audio/button_click.wav")
	click_audio.bus = "Sound Effect"
	click_audio.volume_db = -12
	add_child(click_audio)
	map_root = _page("FortressMap")
	practice_root = _page("PracticeRooms")
	_build_map()
	_build_practice()
	room_root = PracticeRoom.new()
	add_child(room_root)
	room_root.leave_requested.connect(_leave_room)
	room_root.settings_requested.connect(_open_room_settings)
	room_root.battle_requested.connect(func(config: Dictionary): battle_requested.emit(config))
	room_dialog = RoomDialog.new()
	add_child(room_dialog)
	room_dialog.confirmed.connect(_confirm_room)
	visible = false


func _page(node_name: String) -> Control:
	var node := Control.new()
	node.name = node_name
	node.size = size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	return node


func _build_map() -> void:
	UI.skin(map_root, "personalInfo_098", Rect2(35, 185, 1128, 664))
	var canvas := Control.new()
	canvas.position = Vector2(45, 216)
	canvas.size = Vector2(1110, 628)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_root.add_child(canvas)
	UI.skin(canvas, "game_background", Rect2(0, 0, 1110, 628))
	# Original Lua draw order keeps the central fortress behind the other islands.
	var fortress := UI.button(canvas, "", Rect2(313, 0, 410, 484), Callable(), "themeMode_btn", 4)
	_unavailable(fortress, "冒险远征暂未开放", "themeMode_btn", 4)
	practice_button = UI.button(canvas, "", Rect2(73, 292, 280, 229), open_practice, "themeMode_btn", 0)
	practice_button.name = "PracticeIsland"
	practice_button.tooltip_text = "练习赛"
	for info in [[Rect2(471, 262, 381, 372), 1, "战场"], [Rect2(780, 165, 282, 317), 2, "创想乐园"], [Rect2(720, 0, 293, 248), 3, "冒险远征"]]:
		var island := UI.button(canvas, "", info[0], Callable(), "themeMode_btn", info[1])
		_unavailable(island, info[2] + "暂未开放", "themeMode_btn", info[1])
	for i in range(4):
		var locations := [Vector2(19, 492), Vector2(646, 561), Vector2(913, 423), Vector2(620, 73)]
		if i == 0:
			practice_caption = UI.button(canvas, "", Rect2(locations[i], Vector2(220, 50)), open_practice, "battle_026")
		else:
			UI.skin(canvas, "battle_026", Rect2(locations[i], Vector2(220, 50)), i)
	UI.skin(map_root, "battle_020", Rect2(40, 188, 1120, 33), 5)
	UI.patch(map_root, "res://assets/lobby/skin_playgame_bg37.png", Rect2(444, 156, 306, 58), [70, 0, 70, 0])
	UI.label(map_root, "凌云要塞", Rect2(474, 164, 246, 30), 18, Color("#674321"), HORIZONTAL_ALIGNMENT_CENTER)
	var quick := UI.button(map_root, "", Rect2(1048, 151, 130, 140), Callable(), "battle_033")
	_unavailable(quick, "快速匹配暂未开放", "battle_033")
	UI.label(quick, "快速匹配", Rect2(12, 74, 106, 35), 18, Color("#ffec17"), HORIZONTAL_ALIGNMENT_CENTER)


func _build_practice() -> void:
	UI.skin(practice_root, "personalInfo_098", Rect2(35, 201, 1128, 645))
	UI.skin(practice_root, "skin_playgame_034", Rect2(41, 206, 1116, 40))
	UI.patch(practice_root, "res://assets/lobby/skin_playgame_bg29.png", Rect2(414, 167, 354, 67), [70, 0, 70, 0])
	UI.label(practice_root, "练习赛", Rect2(444, 179, 294, 28), 18, Color("#674321"), HORIZONTAL_ALIGNMENT_CENTER)
	UI.texture(practice_root, "res://assets/lobby/skin_playgame_bg26.png", Rect2(43, 247, 247, 590))
	var instructions := UI.label(practice_root, "在房间中可以自定义队友和对\n手，自由设置游戏房间，没有\n任何收益。", Rect2(54, 697, 225, 110), 16, Color.WHITE)
	instructions.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UI.skin(practice_root, "personalInfo_206", Rect2(293, 247, 863, 118))
	UI.label(practice_root, "模式选择", Rect2(304, 250, 200, 22), 16)
	UI.skin(practice_root, "battle_005", Rect2(299, 281, 850, 77))
	var group := ButtonGroup.new()
	for i in range(MODE_KEYS.size()):
		var key := "skin_playgame_035" if i == 0 else "battle_004"
		var index: int = 0 if i == 0 else MODE_SKINS[i]
		var button := UI.button(practice_root, "", Rect2(313 + i * 88, 284, 74, 74), _select_mode.bind(i), key, index)
		button.name = "Mode_" + str(i)
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_stylebox_override("pressed", UI.style(key, "HoverImage", index))
		button.tooltip_text = MODE_NAMES[i]
		mode_buttons.append(button)
	UI.skin(practice_root, "personalInfo_124", Rect2(293, 368, 863, 469))
	UI.skin(practice_root, "battle_005", Rect2(298, 375, 853, 395))
	var columns := [["NO", 53], ["状态", 61], ["房间名称", 185], ["房主", 164], ["地图", 154], ["Watch", 70], ["模式", 60], ["人数", 66]]
	var x := 303
	for column in columns:
		UI.patch(practice_root, "res://assets/lobby/skin_playgame_bg20_normal.png", Rect2(x, 383, column[1], 29), [4, 4, 4, 4])
		UI.label(practice_root, column[0], Rect2(x + 4, 383, column[1] - 8, 29), 16, Color("#e6efd9"), HORIZONTAL_ALIGNMENT_CENTER if column[1] <= 70 else HORIZONTAL_ALIGNMENT_LEFT)
		x += column[1]
	UI.texture(practice_root, "res://assets/lobby/skin_playgame_arrow_2.png", Rect2(972, 394, 8, 8))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(303, 414)
	scroll.size = Vector2(841, 342)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	practice_root.add_child(scroll)
	_style_scrollbar(scroll.get_v_scroll_bar())
	room_list = VBoxContainer.new()
	room_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_list.add_theme_constant_override("separation", 2)
	scroll.add_child(room_list)
	back_button = _icon_button("返回", Rect2(303, 773, 128, 56), "skin_button_icon_back", open_map)
	var watch := _icon_button("观战", Rect2(673, 773, 128, 56), "skin_lianxisai_icon01", Callable())
	watch.disabled = true
	watch.tooltip_text = "暂无可观战的房间"
	create_button = _icon_button("创建房间", Rect2(825, 773, 128, 56), "skin_button_icon_newroom", _open_create_room)
	var enter := _icon_button("进入房间", Rect2(965, 773, 184, 60), "skin_button_icon_enter", Callable(), "SkinStartGame")
	_unavailable(enter, "暂无可进入的房间", "SkinStartGame")


func _icon_button(caption: String, rect: Rect2, icon: String, callback: Callable, skin_key: String = "select_character_038") -> Button:
	return UI.icon_button(practice_root, caption, rect, icon, callback, skin_key)


func _unavailable(button: Button, description: String, skin_key: String, index: int = 0) -> void:
	button.disabled = true
	button.tooltip_text = description
	button.add_theme_stylebox_override("disabled", UI.style(skin_key, "BackgroundImage", index))


func _style_scrollbar(bar: VScrollBar) -> void:
	bar.add_theme_stylebox_override("scroll", UI.style("skin_playgame_006", "VBarBackgroundImage"))
	bar.add_theme_stylebox_override("grabber", UI.style("skin_playgame_006", "VSliderNormalImage"))
	bar.add_theme_stylebox_override("grabber_highlight", UI.style("skin_playgame_006", "VSliderHoverImage"))
	bar.add_theme_stylebox_override("grabber_pressed", UI.style("skin_playgame_006", "VSliderDownImage"))
	for direction in ["decrement", "increment"]:
		var source := "UpButton" if direction == "decrement" else "DownButton"
		for state in [["", "NormalImage"], ["_highlight", "HoverImage"], ["_pressed", "DownImage"]]:
			bar.add_theme_icon_override(direction + state[0], load(UI.skins["skin_playgame_006"][0][source + state[1]].path))


func open_map() -> void:
	room_dialog.close()
	room_root.close()
	visible = true
	view = "map"
	map_root.show()
	practice_root.hide()
	click_audio.play()
	audio_page_requested.emit("map")


func open_practice() -> void:
	room_dialog.close()
	room_root.close()
	view = "practice"
	map_root.hide()
	practice_root.show()
	_select_mode(0)
	audio_page_requested.emit("practice")


func _select_mode(index: int) -> void:
	selected_mode = MODE_KEYS[index]
	mode_buttons[index].set_pressed_no_signal(true)
	filtered_rooms = rooms.filter(func(room: Dictionary) -> bool: return selected_mode.is_empty() or room.get("mode") == selected_mode)
	_refresh_rows()
	click_audio.play()


func _refresh_rows() -> void:
	for child in room_list.get_children():
		child.free()
	# Empty rows are part of the original browser; no synthetic online players.
	for i in range(maxi(8, filtered_rooms.size())):
		var row := Control.new()
		row.custom_minimum_size = Vector2(813, 41)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		room_list.add_child(row)
		var background := UI.skin(row, "skin_playgame_007", Rect2(0, 0, 813, 41))
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if i < filtered_rooms.size():
			var room: Dictionary = filtered_rooms[i]
			UI.label(row, str(room.get("name", "")), Rect2(118, 0, 179, 41), 16, Color("#64492a"))


func close() -> void:
	room_dialog.close()
	room_root.close()
	visible = false


func handle_key(key: InputEventKey) -> void:
	if room_dialog.visible:
		return
	if key.keycode == KEY_ESCAPE:
		if view == "room":
			_leave_room()
		elif view == "practice":
			open_map()
		else:
			backpack_requested.emit()


func set_character(data: Dictionary, classes: Array) -> void:
	character = data.duplicate(true)
	for info in classes:
		if info.key == character.get("class"):
			badge_path = info.badge


func _open_create_room() -> void:
	if character.is_empty():
		return
	room_dialog.open(character)
	click_audio.play()


func _confirm_room(options: Dictionary) -> void:
	var creating := view != "room"
	view = "room"
	map_root.hide()
	practice_root.hide()
	room_root.open(character, options, badge_path, creating)
	click_audio.play()
	audio_page_requested.emit("room")


func _open_room_settings() -> void:
	room_dialog.open(character, room_root.options)
	click_audio.play()


func _leave_room() -> void:
	open_practice()
