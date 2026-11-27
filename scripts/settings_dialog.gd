extends Control

signal closed
signal selection_requested

const RESOLUTIONS := [
	Vector2i(1024, 768),
	Vector2i(1280, 800),
	Vector2i(1280, 1024),
	Vector2i(1600, 1000),
	Vector2i(1600, 1200),
	Vector2i(1680, 1050),
	Vector2i(1920, 1080),
	Vector2i(1920, 1200),
	Vector2i(2048, 1536),
	Vector2i(2560, 1600),
]

const DEFAULT_AUDIO := {
	"music_on": true,
	"music_volume": 30.0,
	"sfx_on": true,
	"sfx_volume": 30.0,
	"error_on": false,
	"ambience_on": true,
	"ambience_volume": 30.0,
}

const CONTROL_NAMES := {"forward": "前进", "back": "后退", "left": "向左移动", "right": "向右移动", "jump": "跳跃", "reload": "换弹", "slot1": "武器一", "slot2": "武器二", "slot3": "武器三"}
const DEFAULT_KEYS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "reload": KEY_R, "slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3}
const PAGE_SIZES := {
	"main": Vector2(251, 425),
	"graphic": Vector2(360, 430),
	"audio": Vector2(420, 600),
	"controls": Vector2(420, 610),
}

const PAGE_OFFSETS := {
	"main": Vector2(0, -24),
	"graphic": Vector2.ZERO,
	"audio": Vector2.ZERO,
}

var main_buttons: Dictionary = {}
var binding_buttons: Dictionary = {}
var control_draft: Dictionary = {}
var mouse_draft: Dictionary = {}
var pending_binding := ""
var font: Font
var page_sizes := PAGE_SIZES.duplicate()
var page_offsets := PAGE_OFFSETS.duplicate()
var page_titles := {"main": "设置", "graphic": "影像调整", "audio": "音效设置"}
var scrim_opacity := 0.62
var settings_path := "user://avatarstar_settings.cfg"
var lobby_menu := false
var common_button_style := false
var panel: NinePatchRect
var content: Control
var page_label: Label
var scrim: ColorRect
var page_name := "main"
var panel_tween: Tween
var open_tween: Tween
var dropdown: Control
var resolution_button: Button
var resolution_index := 4
var audio_state: Dictionary
var audio_backup: Dictionary
var check_nodes: Array[TextureButton] = []
var slider_nodes: Array[HSlider] = []
var click_audio: AudioStreamPlayer
var hover_audio: AudioStreamPlayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_ensure_audio_buses()
	_load_settings()
	audio_backup = audio_state.duplicate(true)
	_build_shell()
	_build_audio()
	apply_audio_settings()


func is_open() -> bool:
	return visible and panel != null and panel.visible


func open() -> void:
	pending_binding = ""
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_load_settings()
	apply_audio_settings()
	audio_backup = audio_state.duplicate(true)
	visible = true
	_build_page("main")
	panel.pivot_offset = panel.size * 0.5
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.88, 0.88)
	scrim.color.a = 0.0
	if open_tween and open_tween.is_valid():
		open_tween.kill()
	open_tween = create_tween().set_parallel(true)
	open_tween.tween_property(scrim, "color:a", scrim_opacity, 0.18)
	open_tween.tween_property(panel, "modulate:a", 1.0, 0.2)
	open_tween.tween_property(panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	click_audio.play()


func close() -> void:
	if not visible:
		return
	pending_binding = ""
	audio_state = audio_backup.duplicate(true)
	apply_audio_settings()
	if open_tween and open_tween.is_valid():
		open_tween.kill()
	open_tween = create_tween().set_parallel(true)
	open_tween.tween_property(scrim, "color:a", 0.0, 0.16)
	open_tween.tween_property(panel, "modulate:a", 0.0, 0.16)
	open_tween.tween_property(panel, "scale", Vector2(0.93, 0.93), 0.16)
	open_tween.chain().tween_callback(
		func() -> void:
			visible = false
			closed.emit()
	)
	click_audio.play()


func _build_shell() -> void:
	size = Vector2(1200, 900)
	scrim = ColorRect.new()
	scrim.position = Vector2.ZERO
	scrim.size = size
	scrim.color = Color(0.0, 0.035, 0.055, 0.0)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	panel = NinePatchRect.new()
	panel.texture = load("res://assets/settings/panel_outer.png")
	panel.patch_margin_left = 35
	panel.patch_margin_top = 35
	panel.patch_margin_right = 35
	panel.patch_margin_bottom = 35
	panel.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	panel.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	panel.position = (size - page_sizes["main"]) * 0.5 + page_offsets["main"]
	panel.size = page_sizes["main"]
	panel.z_index = 2
	add_child(panel)

	page_label = _label(panel, "设置", Vector2(16, 4), Vector2(190, 30), 16, Color("#fff5e4"))
	page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var close_button := TextureButton.new()
	close_button.texture_normal = load("res://assets/settings/close_normal.png")
	close_button.texture_hover = load("res://assets/settings/close_hover.png")
	close_button.texture_pressed = load("res://assets/settings/close_down.png")
	close_button.position = Vector2(panel.size.x - 33, 4)
	close_button.size = Vector2(24, 24)
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.pressed.connect(close)
	panel.add_child(close_button)

	content = Control.new()
	content.size = panel.size
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.z_index = 3
	panel.add_child(content)


func _build_page(name: String) -> void:
	pending_binding = ""
	binding_buttons.clear()
	page_name = name
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	dropdown = null
	resolution_button = null
	check_nodes.clear()
	slider_nodes.clear()
	page_label.text = page_titles.get(name, "设置")

	var target_size: Vector2 = page_sizes[name]
	var target_offset: Vector2 = page_offsets.get(name, Vector2.ZERO)
	if panel_tween and panel_tween.is_valid():
		panel_tween.kill()
	panel_tween = create_tween().set_parallel(true)
	panel_tween.tween_property(panel, "size", target_size, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	panel_tween.tween_property(panel, "position", (size - target_size) * 0.5 + target_offset, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	panel_tween.tween_callback(func() -> void: panel.pivot_offset = target_size * 0.5)
	content.size = target_size
	var close_button := panel.get_child(1) as TextureButton
	if close_button:
		close_button.position = Vector2(target_size.x - 33, 4)

	_build_page_content(name)


func _build_page_content(name: String) -> void:
	match name:
		"graphic":
			_build_graphic_page()
		"audio":
			_build_audio_page()
		"controls":
			_build_controls_page()
		_:
			_build_main_page()


func _build_main_page() -> void:
	main_buttons.clear()
	var inner := _nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(14, 45), Vector2(223, 350), 20, 20, 20, 20)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if lobby_menu:
		var lobby_entries := [
			["视频", 60, _show_graphic],
			["声音", 101, _show_audio],
			["按键设置", 142, _show_controls],
			["返回角色选择", 183, _return_character_selection],
			["退出游戏", 265, _exit_game],
			["返回游戏", 342, close],
		]
		for entry in lobby_entries:
			main_buttons[entry[0]] = _dialog_button(content, entry[0], Vector2(30, entry[1]), Vector2(190, 31), entry[2])
		return
	var entries := [
		["影像调整", 15, _show_graphic],
		["音效调整", 56, _show_audio],
		["退出游戏", 220, _exit_game],
		["返回游戏", 297, close],
	]
	for entry in entries:
		var button := _dialog_button(content, entry[0], Vector2(30, 45 + int(entry[1])), Vector2(190, 37), entry[2])
		button.z_index = 4
		main_buttons[entry[0]] = button


func set_canvas_size(value: Vector2) -> void:
	if size.is_equal_approx(value):
		return
	size = value
	scrim.size = value
	if panel_tween and panel_tween.is_valid():
		panel_tween.kill()
	panel.size = page_sizes[page_name]
	panel.position = (size - panel.size) * 0.5 + page_offsets.get(page_name, Vector2.ZERO)
	panel.pivot_offset = panel.size * 0.5


func set_lobby_context(value: bool) -> void:
	lobby_menu = value
	common_button_style = value
	page_offsets.main = Vector2.ZERO if value else PAGE_OFFSETS.main
	page_titles.graphic = "视频" if value else "影像调整"
	page_titles.audio = "声音" if value else "音效设置"
	page_titles.controls = "按键设置"
	scrim_opacity = 0.35 if value else 0.62
	page_label.position.x = 30 if value else 16
	scrim.color = Color(0, 0, 0, scrim.color.a) if value else Color(0.0, 0.035, 0.055, scrim.color.a)


func _return_character_selection() -> void:
	dismiss()
	selection_requested.emit()


func _read_control_preferences() -> Dictionary:
	var state := {"keys": DEFAULT_KEYS.duplicate(), "sensitivity": 0.0025, "invert_y": false}
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		var used_codes := [KEY_ESCAPE]
		var saved_keys: Dictionary = config.get_value("battle_controls", "keys", DEFAULT_KEYS)
		var loaded_keys: Dictionary = {}
		for action in DEFAULT_KEYS:
			var code := int(saved_keys.get(action, DEFAULT_KEYS[action]))
			if code <= 0 or code in used_codes:
				loaded_keys = DEFAULT_KEYS.duplicate()
				break
			used_codes.append(code)
			loaded_keys[action] = code
		state["keys"] = loaded_keys
		state.sensitivity = clampf(float(config.get_value("battle_controls", "sensitivity", 0.0025)), 0.0005, 0.006)
		state.invert_y = bool(config.get_value("battle_controls", "invert_y", false))
	return state


func _show_controls() -> void:
	var state := _read_control_preferences()
	control_draft = state["keys"].duplicate()
	mouse_draft = {"sensitivity": state.sensitivity, "invert_y": state.invert_y}
	_build_page("controls")


func _confirm_controls() -> void:
	var config := ConfigFile.new()
	config.load(settings_path)
	config.set_value("battle_controls", "keys", control_draft)
	config.set_value("battle_controls", "sensitivity", mouse_draft.sensitivity)
	config.set_value("battle_controls", "invert_y", mouse_draft.invert_y)
	config.save(settings_path)
	_back()


func dismiss() -> void:
	if open_tween and open_tween.is_valid():
		open_tween.kill()
	if panel_tween and panel_tween.is_valid():
		panel_tween.kill()
	audio_state = audio_backup.duplicate(true)
	apply_audio_settings()
	pending_binding = ""
	hide()


func handle_escape() -> void:
	if not pending_binding.is_empty():
		pending_binding = ""
		_refresh_bindings()
	elif page_name != "main":
		_back()
	else:
		close()


func _build_controls_page() -> void:
	_nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(14, 44), Vector2(392, 504), 20, 20, 20, 20)
	_label(content, "操作", Vector2(30, 56), Vector2(180, 24), 16, Color("#5c4233"))
	_label(content, "点击按键后重新绑定", Vector2(220, 56), Vector2(180, 24), 14, Color("#755b4a"))
	var row := 0
	for action in CONTROL_NAMES:
		_label(content, CONTROL_NAMES[action], Vector2(30, 88 + row * 30), Vector2(180, 28), 15, Color("#5c4233"))
		binding_buttons[action] = _dialog_button(content, "", Vector2(235, 88 + row * 30), Vector2(150, 27), _begin_binding.bind(action))
		row += 1
	_refresh_bindings()
	_label(content, "左键攻击（刀盾长按连击） · 右键瞄准\n滚轮切换武器 · Esc 打开菜单", Vector2(30, 368), Vector2(360, 48), 14, Color("#755b4a"))
	_label(content, "鼠标灵敏度", Vector2(30, 426), Vector2(135, 24), 15, Color("#5c4233"))
	var slider := HSlider.new()
	slider.position = Vector2(175, 426)
	slider.size = Vector2(205, 26)
	slider.min_value = 0.0005
	slider.max_value = 0.006
	slider.step = 0.0001
	slider.value = mouse_draft.sensitivity
	slider.add_theme_icon_override("grabber", load("res://assets/settings/slider_thumb.png"))
	slider.add_theme_icon_override("grabber_highlight", load("res://assets/settings/slider_thumb.png"))
	var track := _texture_style("slider_bg.png", 10, 0, 10, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider", track)
	slider.value_changed.connect(func(value: float): mouse_draft.sensitivity = value)
	content.add_child(slider)
	_check_toggle(content, "反转鼠标纵向", Vector2(30, 476), mouse_draft, "invert_y")
	_dialog_button(content, "恢复默认", Vector2(22, 562), Vector2(120, 34), func():
		control_draft = DEFAULT_KEYS.duplicate()
		mouse_draft = {"sensitivity": 0.0025, "invert_y": false}
		_build_page("controls"))
	_dialog_button(content, "确认", Vector2(151, 562), Vector2(110, 34), _confirm_controls)
	_dialog_button(content, "取消", Vector2(270, 562), Vector2(110, 34), _back)


func _begin_binding(action: String) -> void:
	pending_binding = action
	_refresh_bindings()


func _refresh_bindings() -> void:
	for action in binding_buttons:
		binding_buttons[action].text = "请按键…" if pending_binding == action else OS.get_keycode_string(control_draft[action])


func _input(event: InputEvent) -> void:
	if not visible or pending_binding.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode != KEY_ESCAPE:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		var old_code: int = control_draft[pending_binding]
		for action in control_draft:
			if control_draft[action] == code:
				control_draft[action] = old_code
		control_draft[pending_binding] = code
	pending_binding = ""
	_refresh_bindings()
	get_viewport().set_input_as_handled()


func _check_toggle(parent: Node, caption: String, position: Vector2, state: Dictionary, key: String) -> void:
	var toggle := TextureButton.new()
	toggle.position = position
	toggle.size = Vector2(25, 25)
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_update_check(toggle, bool(state[key]))
	toggle.pressed.connect(func():
		state[key] = not bool(state[key])
		_update_check(toggle, bool(state[key]))
		click_audio.play())
	parent.add_child(toggle)
	var label := _label(parent, caption, position + Vector2(36, -1), Vector2(240, 28), 16, Color("#5c4233"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _update_check(toggle: TextureButton, checked: bool) -> void:
	var suffix := "on" if checked else "off"
	toggle.texture_normal = load("res://assets/settings/check_%s.png" % suffix)
	toggle.texture_hover = load("res://assets/settings/check_%s_hover.png" % suffix)
	toggle.texture_pressed = toggle.texture_hover


func _back() -> void:
	audio_state = audio_backup.duplicate(true)
	apply_audio_settings()
	_build_page("main")
	click_audio.play()


func _build_graphic_page() -> void:
	_nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(12, 45), Vector2(336, 315), 20, 20, 20, 20)
	_label(content, "解析度", Vector2(25, 66), Vector2(200, 24), 16, Color("#5c4233"))
	resolution_button = _dialog_button(
		content,
		_resolution_text(RESOLUTIONS[resolution_index]),
		Vector2(25, 93),
		Vector2(310, 34),
		_toggle_resolution_list,
		true
	)
	resolution_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	resolution_button.add_theme_constant_override("outline_size", 0)
	var arrow := _texture_rect(resolution_button, "res://assets/settings/combo_arrow_normal.png", Vector2(276, 0), Vector2(34, 34))
	arrow.z_index = 2

	_label(content, "点击下拉框选择窗口分辨率，确认后立即应用。", Vector2(25, 143), Vector2(310, 46), 14, Color("#755b4a"))
	_dialog_button(content, "取消", Vector2(36, 374), Vector2(120, 38), func() -> void: _build_page("main"))
	_dialog_button(content, "确认", Vector2(204, 374), Vector2(120, 38), _confirm_graphic)


func _build_audio_page() -> void:
	# Music.
	_nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(14, 45), Vector2(392, 121), 20, 20, 20, 20)
	_label(content, "游戏音乐", Vector2(27, 54), Vector2(160, 25), 16, Color("#5c4233"))
	_make_toggle(content, "music_on", "开启音乐", Vector2(28, 92))
	_label(content, "主音量", Vector2(190, 61), Vector2(190, 22), 15, Color("#5c4233")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_slider(content, "music_volume", Vector2(198, 87), 178)
	_label(content, "低", Vector2(202, 132), Vector2(42, 20), 13, Color("#755b4a"))
	_label(content, "高", Vector2(334, 132), Vector2(42, 20), 13, Color("#755b4a")).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Sound effects.
	_nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(14, 172), Vector2(392, 169), 20, 20, 20, 20)
	_label(content, "游戏音效", Vector2(27, 181), Vector2(160, 25), 16, Color("#5c4233"))
	_make_toggle(content, "sfx_on", "开启音效", Vector2(28, 219))
	_label(content, "音效音量", Vector2(190, 188), Vector2(190, 22), 15, Color("#5c4233")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_slider(content, "sfx_volume", Vector2(198, 214), 178)
	_label(content, "低", Vector2(202, 258), Vector2(42, 20), 13, Color("#755b4a"))
	_label(content, "高", Vector2(334, 258), Vector2(42, 20), 13, Color("#755b4a")).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_make_toggle(content, "error_on", "开启错误提示音", Vector2(28, 294))

	# Ambience.
	_nine_patch(content, "res://assets/settings/panel_inner.png", Vector2(14, 347), Vector2(392, 127), 20, 20, 20, 20)
	_label(content, "环境音效", Vector2(27, 356), Vector2(160, 25), 16, Color("#5c4233"))
	_make_toggle(content, "ambience_on", "开启环境音效", Vector2(28, 394))
	_label(content, "环境音量", Vector2(190, 363), Vector2(190, 22), 15, Color("#5c4233")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_slider(content, "ambience_volume", Vector2(198, 389), 178)
	_label(content, "低", Vector2(202, 432), Vector2(42, 20), 13, Color("#755b4a"))
	_label(content, "高", Vector2(334, 432), Vector2(42, 20), 13, Color("#755b4a")).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_dialog_button(content, "回复预设值", Vector2(22, 548), Vector2(120, 38), _reset_audio)
	_dialog_button(content, "确认", Vector2(151, 548), Vector2(110, 38), _confirm_audio)
	_dialog_button(content, "取消", Vector2(270, 548), Vector2(110, 38), _cancel_audio)


func _show_graphic() -> void:
	_build_page("graphic")


func _show_audio() -> void:
	_build_page("audio")


func _toggle_resolution_list() -> void:
	if dropdown:
		dropdown.queue_free()
		dropdown = null
		return
	dropdown = Control.new()
	dropdown.position = Vector2(25, 128)
	dropdown.size = Vector2(310, 250)
	dropdown.z_index = 20
	content.add_child(dropdown)
	var list_bg := ColorRect.new()
	list_bg.color = Color(0.20, 0.13, 0.10, 0.98)
	list_bg.size = dropdown.size
	list_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dropdown.add_child(list_bg)
	for index in range(RESOLUTIONS.size()):
		var item := Button.new()
		item.text = _resolution_text(RESOLUTIONS[index])
		item.position = Vector2(3, 3 + index * 24)
		item.size = Vector2(304, 24)
		item.focus_mode = Control.FOCUS_NONE
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.add_theme_font_override("font", font)
		item.add_theme_font_size_override("font_size", 15)
		item.add_theme_color_override("font_color", Color("#ffe9b8") if index == resolution_index else Color("#f1e7dc"))
		item.add_theme_color_override("font_hover_color", Color.WHITE)
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0, 0, 0, 0)
		var hover := StyleBoxFlat.new()
		hover.bg_color = Color(0.42, 0.28, 0.20, 0.9)
		item.add_theme_stylebox_override("normal", normal)
		item.add_theme_stylebox_override("hover", hover)
		item.add_theme_stylebox_override("pressed", hover)
		item.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		item.pressed.connect(_select_resolution.bind(index))
		dropdown.add_child(item)


func _select_resolution(index: int) -> void:
	resolution_index = index
	resolution_button.text = _resolution_text(RESOLUTIONS[index])
	if dropdown:
		dropdown.queue_free()
		dropdown = null
	click_audio.play()


func _confirm_graphic() -> void:
	apply_resolution()
	_save_settings()
	_build_page("main")
	click_audio.play()


func apply_resolution() -> void:
	var game_window := get_tree().root
	game_window.mode = Window.MODE_WINDOWED
	game_window.size = RESOLUTIONS[resolution_index]


func _make_toggle(parent: Node, key: String, text: String, position: Vector2) -> void:
	var toggle := TextureButton.new()
	toggle.position = position
	toggle.size = Vector2(25, 25)
	toggle.texture_normal = load("res://assets/settings/check_on.png" if bool(audio_state[key]) else "res://assets/settings/check_off.png")
	toggle.texture_hover = load("res://assets/settings/check_on_hover.png" if bool(audio_state[key]) else "res://assets/settings/check_off_hover.png")
	toggle.texture_pressed = toggle.texture_hover
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle.set_meta("setting_key", key)
	toggle.pressed.connect(_toggle_audio.bind(key, toggle))
	parent.add_child(toggle)
	check_nodes.append(toggle)
	_label(parent, text, position + Vector2(38, -2), Vector2(180, 28), 16, Color("#5c4233")).vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _toggle_audio(key: String, toggle: TextureButton) -> void:
	audio_state[key] = not bool(audio_state[key])
	toggle.texture_normal = load("res://assets/settings/check_on.png" if bool(audio_state[key]) else "res://assets/settings/check_off.png")
	toggle.texture_hover = load("res://assets/settings/check_on_hover.png" if bool(audio_state[key]) else "res://assets/settings/check_off_hover.png")
	toggle.texture_pressed = toggle.texture_hover
	click_audio.play()


func _make_slider(parent: Node, key: String, position: Vector2, width: float) -> void:
	var slider := HSlider.new()
	slider.position = position
	slider.size = Vector2(width, 30)
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = float(audio_state[key])
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.add_theme_icon_override("grabber", load("res://assets/settings/slider_thumb.png"))
	slider.add_theme_icon_override("grabber_highlight", load("res://assets/settings/slider_thumb.png"))
	slider.add_theme_icon_override("grabber_disabled", load("res://assets/settings/slider_thumb_down.png"))
	slider.add_theme_stylebox_override("slider", _texture_style("slider_bg.png", 10, 0, 10, 0))
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.86, 0.60, 0.24, 0.95)
	fill.corner_radius_top_left = 5
	fill.corner_radius_bottom_left = 5
	fill.corner_radius_top_right = 5
	fill.corner_radius_bottom_right = 5
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.value_changed.connect(func(value: float) -> void: audio_state[key] = value)
	parent.add_child(slider)
	slider_nodes.append(slider)


func _confirm_audio() -> void:
	apply_audio_settings()
	_save_settings()
	audio_backup = audio_state.duplicate(true)
	_build_page("main")
	click_audio.play()


func _reset_audio() -> void:
	audio_state = DEFAULT_AUDIO.duplicate(true)
	_build_page("audio")


func _cancel_audio() -> void:
	audio_state = audio_backup.duplicate(true)
	apply_audio_settings()
	_build_page("main")


func apply_audio_settings() -> void:
	_apply_bus("Music", bool(audio_state["music_on"]), float(audio_state["music_volume"]))
	_apply_bus("Sound Effect", bool(audio_state["sfx_on"]), float(audio_state["sfx_volume"]))
	_apply_bus("Ambience", bool(audio_state["ambience_on"]), float(audio_state["ambience_volume"]))


func _apply_bus(bus_name: String, enabled: bool, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, not enabled)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume / 100.0, 0.0001)))


func _ensure_audio_buses() -> void:
	for bus_name in ["Music", "Sound Effect", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func _build_audio() -> void:
	click_audio = AudioStreamPlayer.new()
	click_audio.stream = load("res://assets/audio/button_click.wav")
	click_audio.bus = "Sound Effect"
	click_audio.volume_db = -12.0
	add_child(click_audio)
	hover_audio = AudioStreamPlayer.new()
	hover_audio.stream = load("res://assets/audio/button_hover.wav")
	hover_audio.bus = "Sound Effect"
	hover_audio.volume_db = -18.0
	add_child(hover_audio)


func _load_settings() -> void:
	audio_state = DEFAULT_AUDIO.duplicate(true)
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		for key in audio_state.keys():
			audio_state[key] = config.get_value("audio", key, audio_state[key])
		resolution_index = int(config.get_value("video", "resolution_index", 4))
	resolution_index = clampi(resolution_index, 0, RESOLUTIONS.size() - 1)


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.load(settings_path)
	config.set_value("video", "resolution_index", resolution_index)
	for key in audio_state.keys():
		config.set_value("audio", key, audio_state[key])
	config.save(settings_path)


func _exit_game() -> void:
	get_tree().quit()


func _resolution_text(value: Vector2i) -> String:
	return "%dx%d" % [value.x, value.y]


func _dialog_button(parent: Node, text: String, position: Vector2, size: Vector2, callback: Callable, combo: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.position = position
	button.size = size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color("#fff6e5") if not combo else Color("#f8eee1"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color("#f0d6a0"))
	button.add_theme_constant_override("outline_size", 2 if combo else 0)
	button.add_theme_color_override("font_outline_color", Color(0.17, 0.10, 0.07, 0.9))
	if combo:
		button.add_theme_stylebox_override("normal", _texture_style("combo_normal.png", 6, 6, 0, 6))
		button.add_theme_stylebox_override("hover", _texture_style("combo_hover.png", 6, 6, 0, 6))
		button.add_theme_stylebox_override("pressed", _texture_style("combo_down.png", 6, 6, 0, 6))
	else:
		button.add_theme_stylebox_override("normal", _texture_style("dialog_button_normal.png", 20, 18, 20, 18))
		button.add_theme_stylebox_override("hover", _texture_style("dialog_button_hover.png", 20, 18, 20, 18))
		button.add_theme_stylebox_override("pressed", _texture_style("dialog_button_down.png", 20, 18, 20, 18))
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if common_button_style:
		for state in ["normal", "hover", "pressed"]:
			var style := button.get_theme_stylebox(state).duplicate() as StyleBoxTexture
			style.content_margin_top = 0
			style.content_margin_bottom = 0
			if not combo:
				style.texture = load("res://assets/lobby/skin_common_button_%s.png" % ("down" if state == "pressed" else state))
				style.texture_margin_left = 12
				style.texture_margin_right = 12
				style.texture_margin_top = 12
				style.texture_margin_bottom = 12
			button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(callback)
	button.mouse_entered.connect(func() -> void: hover_audio.play())
	parent.add_child(button)
	return button


func _label(parent: Node, text: String, position: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position
	label.size = size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _texture_rect(parent: Node, path: String, position: Vector2, size: Vector2) -> TextureRect:
	var texture_rect := TextureRect.new()
	texture_rect.texture = load(path)
	texture_rect.position = position
	texture_rect.size = size
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
	texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(texture_rect)
	return texture_rect


func _nine_patch(parent: Node, path: String, position: Vector2, size: Vector2, left: int, top: int, right: int, bottom: int) -> NinePatchRect:
	var patch := NinePatchRect.new()
	patch.texture = load(path)
	patch.position = position
	patch.size = size
	patch.patch_margin_left = left
	patch.patch_margin_top = top
	patch.patch_margin_right = right
	patch.patch_margin_bottom = bottom
	patch.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	patch.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(patch)
	return patch


func _texture_style(file_name: String, left: int, top: int, right: int, bottom: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/settings/" + file_name)
	style.texture_margin_left = left
	style.texture_margin_top = top
	style.texture_margin_right = right
	style.texture_margin_bottom = bottom
	style.content_margin_left = 8
	style.content_margin_right = 8
	return style
