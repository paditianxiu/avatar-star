extends Control

signal leave_requested
signal settings_requested
signal battle_requested(config: Dictionary)

const UI = preload("res://scripts/game_ui.gd")
const Dialog = preload("res://scripts/room_dialog.gd")

var character: Dictionary = {}
var options: Dictionary = {}
var badge_path := ""
var team := 0
var title: Label
var map_preview: TextureRect
var details: Array[Label] = []
var roster: Control
var team_buttons: Array[Button] = []
var player_label: Label
var host_icon: TextureRect
var red_count: TextureRect
var blue_count: TextureRect
var chat: RichTextLabel
var chat_input: LineEdit
var send_button: Button
var back_button: Button
var settings_button: Button
var start_button: Button


func _ready() -> void:
	size = Vector2(1200, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.skin(self, "personalInfo_098", Rect2(35, 201, 1128, 645))
	UI.skin(self, "skin_playgame_034", Rect2(41, 206, 1116, 40))
	UI.patch(self, "res://assets/lobby/skin_playgame_bg29.png", Rect2(414, 167, 354, 67), [70, 0, 70, 0])
	UI.label(self, "练习赛", Rect2(444, 179, 294, 28), 18, Color("#674321"), HORIZONTAL_ALIGNMENT_CENTER)
	UI.skin(self, "skin_playgame_023", Rect2(50, 247, 374, 281))
	map_preview = UI.texture(self, "res://assets/lobby/skinc_smallmap_level11.png", Rect2(84, 256, 306, 172))
	for i in range(4):
		UI.label(self, ["房间名称", "房主", "游戏模式", "游戏人数"][i], Rect2(88, 429 + i * 21, 99, 20), 14, Color.WHITE)
		var value := UI.label(self, "", Rect2(197, 429 + i * 21, 187, 20), 14)
		value.clip_text = true
		details.append(value)
	UI.skin(self, "battle_013", Rect2(45, 533, 379, 267))
	chat = RichTextLabel.new()
	chat.position = Vector2(55, 540)
	chat.size = Vector2(361, 253)
	chat.add_theme_font_override("normal_font", UI.font)
	chat.add_theme_font_size_override("normal_font_size", 16)
	chat.add_theme_color_override("default_color", Color("#91dce7"))
	chat.scroll_following = true
	add_child(chat)
	UI.skin(self, "battle_012", Rect2(45, 800, 384, 38))
	chat_input = LineEdit.new()
	chat_input.position = Vector2(50, 806)
	chat_input.size = Vector2(322, 26)
	chat_input.max_length = 100
	chat_input.add_theme_font_override("font", UI.font)
	chat_input.add_theme_font_size_override("font_size", 16)
	chat_input.add_theme_color_override("font_color", Color.WHITE)
	chat_input.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	chat_input.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	chat_input.text_submitted.connect(func(_message: String) -> void: _send_chat())
	chat_input.gui_input.connect(_chat_key)
	add_child(chat_input)
	send_button = UI.button(self, "发送", Rect2(377, 801, 48, 36), _send_chat, "room_button", 0, 15)
	UI.skin(self, "personalInfo_206", Rect2(430, 247, 726, 591))
	title = UI.label(self, "", Rect2(441, 252, 700, 21))
	title.clip_text = true
	UI.skin(self, "skin_playgame_013", Rect2(447, 281, 693, 100))
	red_count = _team_number("red", Rect2(468, 300, 49, 62))
	blue_count = _team_number("blue", Rect2(1070, 300, 49, 62))
	UI.skin(self, "battle_005", Rect2(436, 382, 714, 389))
	roster = Control.new()
	roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(roster)
	back_button = UI.icon_button(self, "返回", Rect2(437, 773, 128, 56), "skin_button_icon_back", func() -> void: leave_requested.emit())
	var invite := UI.icon_button(self, "邀请", Rect2(690, 773, 128, 56), "skin_button_icon_invite", Callable())
	invite.disabled = true
	invite.tooltip_text = "多人邀请尚未接入"
	settings_button = UI.icon_button(self, "房间设置", Rect2(826, 773, 128, 56), "skin_button_icon_roomsetup", func() -> void: settings_requested.emit())
	start_button = UI.icon_button(self, "开始游戏", Rect2(963, 772, 184, 60), "skin_button_icon_start", _start_battle, "SkinStartGame")
	start_button.add_theme_stylebox_override("disabled", UI.style("SkinStartGame", "BackgroundImage"))
	start_button.tooltip_text = "进入地图进行本地练习"
	hide()


func _team_number(color_name: String, rect: Rect2) -> TextureRect:
	var picture := UI.texture(self, "res://assets/lobby/skin_number_%s.png" % color_name, rect)
	var atlas := AtlasTexture.new()
	atlas.atlas = picture.texture
	atlas.region = Rect2(0, 0, 48, 62)
	picture.texture = atlas
	return picture


func open(data: Dictionary, config: Dictionary, badge: String, reset: bool = true) -> void:
	character = data.duplicate(true)
	options = config.duplicate(true)
	badge_path = badge
	title.text = options.name
	map_preview.texture = load(options.map.preview)
	details[0].text = options.name
	details[0].tooltip_text = options.name
	details[1].text = character.name
	details[2].text = Dialog.MODE_NAMES[Dialog.MODES.find(options.mode)]
	details[3].text = str(options.capacity)
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/battle/maps.json"))
	start_button.disabled = not maps.has(options.map.id)
	start_button.tooltip_text = "解包资源中缺少此地图的场景脚本" if start_button.disabled else "进入地图进行本地练习"
	if reset:
		team = 0
		chat.clear()
		chat_input.clear()
		_message("进入房间：" + str(options.name))
	else:
		_message("房间设置已更新")
	_refresh_roster()
	show()


func _start_battle() -> void:
	chat_input.release_focus()
	var config := options.duplicate(true)
	config["team"] = team
	battle_requested.emit(config)


func _refresh_roster() -> void:
	for child in roster.get_children():
		child.free()
	team_buttons.clear()
	var slots: int = int(options.capacity) / 2
	for side in range(2):
		var skin := "skin_playgame_008" if side == 0 else "skin_playgame_009"
		for i in range(8):
			var row := UI.button(roster, "", Rect2(443 + side * 352, 389 + i * 47, 349, 46), _change_team.bind(side), skin)
			row.name = ("Red" if side == 0 else "Blue") + "Slot" + str(i + 1)
			row.disabled = i >= slots
			row.add_theme_stylebox_override("pressed", UI.style(skin, "BackgroundImage"))
			if i == 0:
				team_buttons.append(row)
			if i >= slots:
				UI.label(row, "未开放", Rect2(0, 0, 349, 46), 14, Color("#958776"), HORIZONTAL_ALIGNMENT_CENTER)
			elif i == 0 and side == team:
				UI.texture(row, badge_path, Rect2(7, 7, 30, 30))
				player_label = UI.label(row, "LV %d  %s" % [int(character.get("level", 1)), character.name], Rect2(82, 0, 205, 46), 16, Color("#69442f"))
				player_label.clip_text = true
				host_icon = UI.texture(row, "res://assets/lobby/skin_room_icon_host.png", Rect2(298, 5, 40, 36))
				host_icon.tooltip_text = "房主"
			else:
				row.tooltip_text = "加入红队" if side == 0 else "加入蓝队"
	red_count.texture.region.position.x = 48 if team == 0 else 0
	blue_count.texture.region.position.x = 48 if team == 1 else 0


func _change_team(side: int) -> void:
	if side == team:
		return
	team = side
	_message(str(character.name) + (" 加入红队" if team == 0 else " 加入蓝队"))
	_refresh_roster.call_deferred()


func _message(message: String) -> void:
	# Local room log only; no synthetic players or external chat service.
	if chat.get_line_count() >= 100:
		chat.clear()
	chat.add_text(message + "\n")


func _send_chat() -> void:
	var message := chat_input.text.strip_edges()
	if message.is_empty():
		return
	_message(str(character.name) + "：" + message)
	chat_input.clear()


func _chat_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		chat_input.accept_event()
		leave_requested.emit()


func close() -> void:
	chat_input.release_focus()
	options.clear()
	character.clear()
	chat.clear()
	hide()


