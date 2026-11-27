extends "res://scripts/settings_dialog.gd"

signal lobby_requested

const DISPLAY_NAMES := {"minimap": "显示小地图", "crosshair": "显示准星", "hints": "显示操作提示"}

var session: Node3D
var display_state := {"minimap": true, "crosshair": true, "hints": true}
var display_draft: Dictionary = {}


func _ready() -> void:
	font = load("res://assets/fonts/simhei.ttf")
	page_sizes.merge({"main": Vector2(251, 392), "controls": Vector2(420, 610), "players": Vector2(420, 320), "display": Vector2(360, 330)}, true)
	page_offsets.main = Vector2.ZERO
	page_titles.merge({"graphic": "视频", "audio": "声音", "controls": "按键设置", "players": "踢人和举报", "display": "显示设置"}, true)
	scrim_opacity = 0.35
	common_button_style = true
	super._ready()
	scrim.color = Color(0, 0, 0, 0)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_battle_preferences()


func open() -> void:
	pending_binding = ""
	super.open()


func close() -> void:
	if not visible:
		return
	dismiss()
	click_audio.play()
	closed.emit()


func _build_main_page() -> void:
	main_buttons.clear()
	_nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(14, 36), Vector2(223, 344), 20, 20, 20, 20)
	var entries := [
		["视频", 48, _show_graphic],
		["声音", 89, _show_audio],
		["按键设置", 130, _show_controls],
		["踢人和举报", 171, func(): _build_page("players")],
		["显示设置", 253, _show_display],
		["返回大厅", 294, func(): lobby_requested.emit()],
		["返回游戏", 335, close],
	]
	for entry in entries:
		main_buttons[entry[0]] = _dialog_button(content, entry[0], Vector2(30, entry[1]), Vector2(190, 31), entry[2])


func _build_page_content(name: String) -> void:
	pending_binding = ""
	binding_buttons.clear()
	match name:
		"controls": _build_controls_page()
		"players": _build_players_page()
		"display": _build_display_page()
		_: super._build_page_content(name)


func _show_controls() -> void:
	control_draft = session.player.key_bindings.duplicate()
	mouse_draft = {"sensitivity": session.player.mouse_sensitivity, "invert_y": session.player.invert_y}
	_build_page("controls")


func _confirm_controls() -> void:
	session.player.key_bindings = control_draft.duplicate()
	session.player.mouse_sensitivity = mouse_draft.sensitivity
	session.player.invert_y = mouse_draft.invert_y
	session.hud.update_input_hints()
	_save_battle_preferences()
	_back()


func _show_display() -> void:
	display_draft = display_state.duplicate()
	_build_page("display")


func _build_display_page() -> void:
	_nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(14, 44), Vector2(332, 216), 20, 20, 20, 20)
	var row := 0
	for key in DISPLAY_NAMES:
		_check_toggle(content, DISPLAY_NAMES[key], Vector2(32, 72 + row * 57), display_draft, key)
		row += 1
	_dialog_button(content, "取消", Vector2(36, 280), Vector2(120, 34), _back)
	_dialog_button(content, "确认", Vector2(204, 280), Vector2(120, 34), func():
		display_state = display_draft.duplicate()
		session.hud.apply_display_settings(display_state)
		_save_battle_preferences()
		_back())


func _build_players_page() -> void:
	_nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(14, 44), Vector2(392, 205), 20, 20, 20, 20)
	_label(content, "当前玩家", Vector2(30, 63), Vector2(340, 26), 16, Color("#5c4233"))
	_label(content, str(session.character.get("name", "玩家")) + "（自己）", Vector2(30, 102), Vector2(350, 28), 16, Color("#5c4233"))
	_label(content, "当前为本地练习，没有可踢出或举报的其他玩家。", Vector2(30, 149), Vector2(355, 48), 14, Color("#755b4a")).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_button(content, "返回", Vector2(150, 268), Vector2(120, 34), _back)


func _load_battle_preferences() -> void:
	var controls := _read_control_preferences()
	session.player.key_bindings = controls["keys"]
	session.player.mouse_sensitivity = controls.sensitivity
	session.player.invert_y = controls.invert_y
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		for key in display_state:
			display_state[key] = bool(config.get_value("battle_display", key, true))
	session.hud.update_input_hints()
	session.hud.apply_display_settings(display_state)


func _save_battle_preferences() -> void:
	var config := ConfigFile.new()
	config.load(settings_path)
	config.set_value("battle_controls", "keys", session.player.key_bindings)
	config.set_value("battle_controls", "sensitivity", session.player.mouse_sensitivity)
	config.set_value("battle_controls", "invert_y", session.player.invert_y)
	for key in display_state:
		config.set_value("battle_display", key, display_state[key])
	config.save(settings_path)
