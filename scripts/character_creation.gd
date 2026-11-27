extends Control

signal back_requested
signal settings_requested
signal completed(character_name: String)

const AvatarPreviewScript = preload("res://scripts/avatar_preview.gd")

const APPEARANCE_KEYS := ["headwear", "eyes", "mouth", "accessory"]
const APPEARANCE_LABELS := ["头饰", "眼睛", "嘴巴", "配饰"]
const PREVIEW_POSITION := Vector2(120, 10)
const PREVIEW_SIZE := Vector2(960, 900)
# Preserve the original pixels per world unit when expanding the render area.
const PREVIEW_PIXELS_PER_UNIT := 620.0 / 1.5

var font: Font
var classes: Array = []
var class_index := 0
var is_page_open := false

var background: TextureRect
var ambient: ColorRect
var viewport_container: SubViewportContainer
var viewport: SubViewport
var avatar_preview: Node3D
var page_tween: Tween
var left_panel: Control
var right_panel: Control
var weapon_panel: Control
var footer: Control
var name_edit: LineEdit
var hint_label: Label
var class_name_label: Label
var class_icon: TextureRect
var description_label: Label
var trait_icons: Array[TextureRect] = []
var body_buttons: Array[TextureButton] = []
var appearance_value_labels: Array[Label] = []
var appearance_buttons: Array[TextureButton] = []
var weapon_nodes: Array[Control] = []
var weapon_buttons: Array[TextureButton] = []
var weapon_selection_glows: Array[Panel] = []
var weapon_paths: Array = []
var selected_weapon_index := 0
var complete_button: Button
var back_button: Button
var settings_button: Button
var hover_audio: AudioStreamPlayer
var click_audio: AudioStreamPlayer
var body_type := 1
var player_store
var created_character_id := 0
var appearance: Dictionary = {
	"headwear": 1,
	"eyes": 1,
	"mouth": 1,
	"accessory": 1,
}


func _ready() -> void:
	size = Vector2(1200, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_audio()
	_build_page()


func is_open() -> bool:
	return is_page_open and visible


func open(index: int) -> void:
	class_index = clampi(index, 0, classes.size() - 1)
	is_page_open = true
	visible = true
	body_type = 1
	appearance = {"headwear": 0, "eyes": 0, "mouth": 0, "accessory": 0}
	name_edit.text = ""
	_update_name_hint()
	_apply_class()
	_apply_body_type(false)
	_apply_appearance(false)
	_play_enter()
	click_audio.play()
	name_edit.call_deferred("grab_focus")


func close() -> void:
	if not is_page_open:
		return
	is_page_open = false
	if page_tween and page_tween.is_valid():
		page_tween.kill()
	if avatar_preview:
		avatar_preview.set_active(false)
	page_tween = create_tween().set_parallel(true)
	page_tween.tween_property(background, "modulate:a", 0.0, 0.2)
	page_tween.tween_property(left_panel, "modulate:a", 0.0, 0.14)
	page_tween.tween_property(right_panel, "modulate:a", 0.0, 0.14)
	page_tween.tween_property(weapon_panel, "modulate:a", 0.0, 0.14)
	page_tween.tween_property(footer, "modulate:a", 0.0, 0.14)
	page_tween.tween_property(viewport_container, "modulate:a", 0.0, 0.14)
	page_tween.chain().tween_callback(
		func() -> void:
			visible = false
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			back_requested.emit()
	)
	click_audio.play()


func dismiss() -> void:
	# Completing creation changes pages without emitting the Back action.
	is_page_open = false
	if page_tween and page_tween.is_valid():
		page_tween.kill()
	visible = false
	avatar_preview.set_active(false)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func handle_key(event: InputEventKey) -> bool:
	if not is_open():
		return false
	if event.keycode == KEY_ESCAPE:
		close()
		return true
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		_complete_creation()
		return true
	return true


func _build_audio() -> void:
	hover_audio = AudioStreamPlayer.new()
	hover_audio.stream = load("res://assets/audio/button_hover.wav")
	hover_audio.bus = "Sound Effect"
	hover_audio.volume_db = -18.0
	add_child(hover_audio)
	click_audio = AudioStreamPlayer.new()
	click_audio.stream = load("res://assets/audio/button_click.wav")
	click_audio.bus = "Sound Effect"
	click_audio.volume_db = -11.0
	add_child(click_audio)


func _build_page() -> void:
	background = _texture_rect(self, classes[0]["bg"], Vector2.ZERO, Vector2(1200, 900))
	background.z_index = 0

	ambient = ColorRect.new()
	ambient.position = Vector2.ZERO
	ambient.size = Vector2(1200, 900)
	ambient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ambient.z_index = 1
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/ambient_backdrop.gdshader")
	material.set_shader_parameter("accent", Color("#61e8f2"))
	material.set_shader_parameter("intensity", 0.24)
	ambient.material = material
	add_child(ambient)

	_build_model_viewport()
	_build_left_panel()
	_build_right_panel()
	_build_weapon_panel()
	_build_footer()


func _build_model_viewport() -> void:
	viewport_container = SubViewportContainer.new()
	viewport_container.position = PREVIEW_POSITION
	viewport_container.size = PREVIEW_SIZE
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport_container.z_index = 2
	add_child(viewport_container)

	viewport = SubViewport.new()
	viewport.size = Vector2i(PREVIEW_SIZE)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport_container.add_child(viewport)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.98, 0.94)
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment_node.environment = environment
	viewport.add_child(environment_node)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = PREVIEW_SIZE.x / PREVIEW_PIXELS_PER_UNIT
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.position = Vector3(0, 0.78, 4.0)
	camera.current = true
	viewport.add_child(camera)
	camera.look_at(Vector3(0, 0.78, 0), Vector3.UP)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-24, -28, 0)
	key_light.light_color = Color(1.0, 0.96, 0.88)
	key_light.light_energy = 0.65
	viewport.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(12, 36, 0)
	fill_light.light_color = Color(0.45, 0.8, 1.0)
	fill_light.light_energy = 0.2
	viewport.add_child(fill_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-8, 168, 0)
	rim_light.light_color = Color(0.35, 1.0, 0.95)
	rim_light.light_energy = 0.22
	viewport.add_child(rim_light)

	avatar_preview = AvatarPreviewScript.new()
	avatar_preview.name = "AvatarPreview"
	avatar_preview.position.x = 0.0
	viewport.add_child(avatar_preview)
	avatar_preview.configure(classes[class_index]["key"])
	avatar_preview.set_active(false)


func _build_left_panel() -> void:
	left_panel = Control.new()
	left_panel.position = Vector2(41, 234)
	left_panel.size = Vector2(248, 501)
	left_panel.z_index = 5
	add_child(left_panel)
	_nine_patch(left_panel, "res://assets/creation/panel.png", Vector2.ZERO, Vector2(248, 501), 25, 25, 25, 25)

	_section_title(left_panel, "输入角色名称", Vector2(16, 14), Vector2(216, 31))
	name_edit = LineEdit.new()
	name_edit.position = Vector2(15, 60)
	name_edit.size = Vector2(218, 32)
	name_edit.max_length = 14
	name_edit.placeholder_text = ""
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.add_theme_font_override("font", font)
	name_edit.add_theme_font_size_override("font_size", 18)
	name_edit.add_theme_color_override("font_color", Color.WHITE)
	name_edit.add_theme_color_override("caret_color", Color("#e8cf8f"))
	var edit_style := StyleBoxFlat.new()
	edit_style.bg_color = Color("#494949")
	edit_style.border_color = Color("#77705b")
	edit_style.border_width_left = 2
	edit_style.border_width_top = 2
	edit_style.border_width_right = 2
	edit_style.border_width_bottom = 2
	edit_style.corner_radius_top_left = 5
	edit_style.corner_radius_top_right = 5
	edit_style.corner_radius_bottom_left = 5
	edit_style.corner_radius_bottom_right = 5
	edit_style.content_margin_left = 8
	edit_style.content_margin_right = 8
	name_edit.add_theme_stylebox_override("normal", edit_style)
	name_edit.add_theme_stylebox_override("focus", edit_style)
	name_edit.text_changed.connect(_on_name_changed)
	name_edit.text_submitted.connect(func(_text: String) -> void: _complete_creation())
	left_panel.add_child(name_edit)

	hint_label = _label(left_panel, "请输入3~14个字符", Vector2(16, 101), Vector2(216, 24), 14, Color("#b45835"))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_section_title(left_panel, "初始形象选择", Vector2(16, 132), Vector2(216, 31))
	for index in range(2):
		var button := TextureButton.new()
		button.texture_normal = load("res://assets/creation/gender_%d_normal.png" % (index + 1))
		button.texture_hover = load("res://assets/creation/gender_%d_hover.png" % (index + 1))
		button.texture_pressed = load("res://assets/creation/gender_%d_down.png" % (index + 1))
		button.toggle_mode = true
		button.tooltip_text = "男性" if index == 0 else "女性"
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_SCALE
		button.position = Vector2(39 if index == 0 else 134, 172)
		button.size = Vector2(76, 76)
		button.pivot_offset = Vector2(38, 38)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select_body_type.bind(index + 1))
		button.mouse_entered.connect(func() -> void: hover_audio.play())
		left_panel.add_child(button)
		body_buttons.append(button)

	_section_title(left_panel, "选择外观", Vector2(16, 263), Vector2(216, 31))
	for index in range(4):
		var row_y := 307 + index * 43
		_label(left_panel, APPEARANCE_LABELS[index], Vector2(26, row_y + 6), Vector2(72, 25), 16, Color("#8e7554"))
		var value_box := _nine_patch(left_panel, "res://assets/creation/value.png", Vector2(140, row_y + 3), Vector2(48, 27), 10, 10, 10, 10)
		var value_label := _label(value_box, "1", Vector2.ZERO, value_box.size, 15, Color("#e8d8bc"))
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		appearance_value_labels.append(value_label)
		_make_arrow_button(left_panel, Vector2(101, row_y), true, index)
		_make_arrow_button(left_panel, Vector2(194, row_y), false, index)


func _build_right_panel() -> void:
	right_panel = Control.new()
	right_panel.position = Vector2(810, 200)
	right_panel.size = Vector2(390, 456)
	right_panel.z_index = 5
	add_child(right_panel)

	_nine_patch(right_panel, "res://assets/controls/class_name_plate.png", Vector2(43, 0), Vector2(303, 67), 80, 0, 40, 0)
	class_icon = _texture_rect(right_panel, classes[class_index]["badge"], Vector2(59, 14), Vector2(31, 31))
	class_icon.pivot_offset = Vector2(15.5, 15.5)
	class_name_label = _label(right_panel, classes[class_index]["cn"], Vector2(103, 8), Vector2(190, 50), 19, Color("#fff0cf"))
	class_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	class_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_nine_patch(right_panel, "res://assets/controls/info_card.png", Vector2(0, 73), Vector2(390, 210), 0, 23, 0, 23)
	description_label = _label(right_panel, classes[class_index]["desc"], Vector2(43, 106), Vector2(303, 166), 16, Color("#f4f8fa"))
	description_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description_label.clip_text = true
	description_label.custom_minimum_size = Vector2.ZERO
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.size = Vector2(303, 166)
	description_label.add_theme_constant_override("line_spacing", 0)
	description_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	description_label.add_theme_constant_override("shadow_offset_x", 1)
	description_label.add_theme_constant_override("shadow_offset_y", 2)

	for row in range(4):
		_nine_patch(right_panel, "res://assets/controls/attribute_row.png", Vector2(87, 300 + row * 36), Vector2(216, 31), 30, 0, 30, 0)
		var label := _label(right_panel, ["上手度", "攻击", "防御", "生存"][row], Vector2(87, 300 + row * 36), Vector2(78, 31), 15, Color("#fff6e5"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for col in range(5):
			var icon := _texture_rect(right_panel, "res://assets/controls/trait_off.png", Vector2(178 + col * 21, 305 + row * 36), Vector2(18, 18))
			icon.pivot_offset = Vector2(9, 9)
			trait_icons.append(icon)


func _build_weapon_panel() -> void:
	weapon_panel = Control.new()
	weapon_panel.position = Vector2(881, 661)
	weapon_panel.size = Vector2(248, 136)
	weapon_panel.z_index = 5
	add_child(weapon_panel)
	_nine_patch(weapon_panel, "res://assets/creation/panel.png", Vector2.ZERO, Vector2(248, 136), 25, 25, 25, 25)
	_section_title(weapon_panel, "武器展示", Vector2(16, 8), Vector2(216, 31))
	for index in range(3):
		var slot := Control.new()
		slot.position = Vector2(9 + index * 79, 49)
		slot.size = Vector2(72, 72)
		weapon_panel.add_child(slot)
		var slot_background := Panel.new()
		slot_background.size = slot.size
		slot_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color("#bca075")
		slot_style.border_color = Color("#755634")
		slot_style.set_border_width_all(2)
		slot_style.set_corner_radius_all(5)
		slot_style.shadow_color = Color(0.2, 0.1, 0.02, 0.4)
		slot_style.shadow_size = 2
		slot_background.add_theme_stylebox_override("panel", slot_style)
		slot.add_child(slot_background)

		var glow := Panel.new()
		glow.position = Vector2(-3, -3)
		glow.size = Vector2(78, 78)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glow_style := StyleBoxFlat.new()
		glow_style.bg_color = Color(0.2, 0.95, 0.88, 0.08)
		glow_style.border_color = Color("#7affef")
		glow_style.border_width_left = 3
		glow_style.border_width_top = 3
		glow_style.border_width_right = 3
		glow_style.border_width_bottom = 3
		glow_style.corner_radius_top_left = 8
		glow_style.corner_radius_top_right = 8
		glow_style.corner_radius_bottom_left = 8
		glow_style.corner_radius_bottom_right = 8
		glow.add_theme_stylebox_override("panel", glow_style)
		glow.visible = false
		slot.add_child(glow)
		weapon_selection_glows.append(glow)

		var button := TextureButton.new()
		button.texture_normal = load("res://assets/weapons/pistol.png")
		button.texture_hover = button.texture_normal
		button.texture_pressed = button.texture_normal
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_SCALE
		button.position = Vector2.ZERO
		button.size = slot.size
		button.pivot_offset = slot.size * 0.5
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select_weapon.bind(index, true))
		button.mouse_entered.connect(func() -> void: hover_audio.play())
		slot.add_child(button)
		weapon_buttons.append(button)
		weapon_nodes.append(slot)


func _build_footer() -> void:
	footer = Control.new()
	footer.size = Vector2(1200, 900)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.z_index = 6
	add_child(footer)
	back_button = _painted_button(footer, "返回", Vector2(24, 817), Vector2(124, 56), 16)
	_texture_rect(back_button, "res://assets/controls/icon_back.png", Vector2(4, 4), Vector2(48, 48))
	back_button.pressed.connect(close)
	complete_button = _painted_button(footer, "完成创建", Vector2(473, 804), Vector2(255, 66), 18)
	complete_button.pressed.connect(_complete_creation)
	settings_button = _painted_button(footer, "设置", Vector2(1052, 817), Vector2(124, 56), 16)
	_texture_rect(settings_button, "res://assets/controls/icon_settings.png", Vector2(4, 4), Vector2(48, 48))
	settings_button.pressed.connect(func() -> void: settings_requested.emit())


func _apply_class() -> void:
	var data: Dictionary = classes[class_index]
	background.texture = load(data["bg"])
	class_name_label.text = data["cn"]
	description_label.text = data["desc"]
	class_icon.texture = load(data["badge"])
	var stats: Array = data["stats"]
	for row in range(4):
		for col in range(5):
			trait_icons[row * 5 + col].texture = load(
				"res://assets/controls/trait_on.png" if col < int(stats[row]) else "res://assets/controls/trait_off.png"
			)
	var ambient_material := ambient.material as ShaderMaterial
	ambient_material.set_shader_parameter("accent", Color.from_string(data["accent"], Color.WHITE))
	if avatar_preview:
		avatar_preview.configure(data["key"], body_type)
	_update_weapons(data["key"])


func _select_weapon(index: int, animated: bool = true) -> void:
	if weapon_paths.is_empty():
		return
	selected_weapon_index = clampi(index, 0, weapon_paths.size() - 1)
	for slot_index in range(weapon_selection_glows.size()):
		weapon_selection_glows[slot_index].visible = slot_index == selected_weapon_index
	if avatar_preview:
		avatar_preview.equip_weapon(weapon_paths[selected_weapon_index], animated)
	if animated:
		click_audio.play()
		var button := weapon_buttons[selected_weapon_index]
		button.scale = Vector2(0.82, 0.82)
		create_tween().tween_property(button, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_weapons(key: String) -> void:
	weapon_paths = {
		"guardian": ["smg", "shotgun", "bow"],
		"assassin": ["pistol", "sniperrifle", "knives"],
		"gunner": ["grenade", "rpg", "machinegun"],
		"biochemist": ["grenadelauncher", "sprayer", "crossbow"],
	}.get(key, ["pistol", "knives", "crossbow"])
	for index in range(weapon_buttons.size()):
		var button := weapon_buttons[index]
		button.texture_normal = load("res://assets/weapons/%s.png" % weapon_paths[index])
		button.texture_hover = button.texture_normal
		button.texture_pressed = button.texture_normal
		button.modulate.a = 0.0
		button.scale = Vector2(0.72, 0.72)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(button, "modulate:a", 1.0, 0.2).set_delay(index * 0.045)
		tween.tween_property(button, "scale", Vector2.ONE, 0.28).set_delay(index * 0.045).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	selected_weapon_index = -1
	for glow in weapon_selection_glows:
		glow.visible = false
	if avatar_preview:
		avatar_preview.equip_weapon("", false)


func _play_enter() -> void:
	if page_tween and page_tween.is_valid():
		page_tween.kill()
	background.modulate.a = 0.0
	left_panel.modulate.a = 0.0
	left_panel.position.x = -35.0
	right_panel.modulate.a = 0.0
	right_panel.position.x = 860.0
	weapon_panel.modulate.a = 0.0
	weapon_panel.position.y = 692.0
	footer.modulate.a = 0.0
	viewport_container.modulate.a = 0.0
	viewport_container.position.y = PREVIEW_POSITION.y + 20.0
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	page_tween = create_tween().set_parallel(true)
	page_tween.tween_property(background, "modulate:a", 1.0, 0.42)
	page_tween.tween_property(left_panel, "modulate:a", 1.0, 0.36).set_delay(0.12)
	page_tween.tween_property(left_panel, "position:x", 41.0, 0.44).set_delay(0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	page_tween.tween_property(right_panel, "modulate:a", 1.0, 0.36).set_delay(0.2)
	page_tween.tween_property(right_panel, "position:x", 810.0, 0.46).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	page_tween.tween_property(weapon_panel, "modulate:a", 1.0, 0.34).set_delay(0.3)
	page_tween.tween_property(weapon_panel, "position:y", 661.0, 0.4).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	page_tween.tween_property(footer, "modulate:a", 1.0, 0.26).set_delay(0.25)
	page_tween.tween_property(viewport_container, "modulate:a", 1.0, 0.5).set_delay(0.08)
	page_tween.tween_property(viewport_container, "position:y", PREVIEW_POSITION.y, 0.58).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if avatar_preview:
		avatar_preview.set_active(true)
		avatar_preview.play_entrance()


func _select_body_type(index: int) -> void:
	if body_type == index:
		_apply_body_type(false)
		return
	body_type = index
	appearance = {"headwear": 0, "eyes": 0, "mouth": 0, "accessory": 0}
	click_audio.play()
	for button_index in range(body_buttons.size()):
		var button := body_buttons[button_index]
		var tween := create_tween()
		tween.tween_property(button, "scale", Vector2(1.06, 1.06), 0.08)
		tween.tween_property(button, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_apply_body_type(true)
	_apply_appearance(false)


func _apply_body_type(animated: bool) -> void:
	for button_index in range(body_buttons.size()):
		body_buttons[button_index].set_pressed_no_signal(button_index + 1 == body_type)
	if avatar_preview:
		avatar_preview.set_body_type(body_type, animated)


func _make_arrow_button(parent: Node, position: Vector2, is_left: bool, row: int) -> void:
	var button := TextureButton.new()
	var side := "left" if is_left else "right"
	button.texture_normal = load("res://assets/creation/arrow_%s_normal.png" % side)
	button.texture_hover = load("res://assets/creation/arrow_%s_hover.png" % side)
	button.texture_pressed = load("res://assets/creation/arrow_%s_down.png" % side)
	button.texture_disabled = load("res://assets/creation/arrow_%s_disabled.png" % side)
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.position = position
	button.size = Vector2(33, 36)
	button.tooltip_text = ("上一个" if is_left else "下一个") + APPEARANCE_LABELS[row]
	button.pivot_offset = Vector2(16, 18)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(_cycle_appearance.bind(row, -1 if is_left else 1))
	button.mouse_entered.connect(func() -> void: hover_audio.play())
	parent.add_child(button)
	appearance_buttons.append(button)


func _cycle_appearance(row: int, direction: int) -> void:
	var key: String = APPEARANCE_KEYS[row]
	var count: int = avatar_preview.get_variant_count(key)
	if count <= 1:
		return
	appearance[key] = posmod(int(appearance[key]) + direction, count)
	appearance_value_labels[row].text = str(appearance[key] + 1)
	click_audio.play()
	var label := appearance_value_labels[row]
	label.scale = Vector2(1.25, 1.25)
	label.pivot_offset = label.size * 0.5
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_apply_appearance(true)


func _apply_appearance(animated: bool) -> void:
	for row in range(appearance_value_labels.size()):
		var key: String = APPEARANCE_KEYS[row]
		var count: int = avatar_preview.get_variant_count(key)
		appearance[key] = posmod(int(appearance[key]), maxi(1, count))
		appearance_value_labels[row].text = str(int(appearance[key]) + 1) if count > 0 else "0"
		for button_index in [row * 2, row * 2 + 1]:
			appearance_buttons[button_index].disabled = count <= 1
			appearance_buttons[button_index].mouse_default_cursor_shape = Control.CURSOR_ARROW if count <= 1 else Control.CURSOR_POINTING_HAND
	if not avatar_preview:
		return
	avatar_preview.apply_appearance(appearance, animated)


func _on_name_changed(_text: String) -> void:
	_update_name_hint()


func _update_name_hint() -> void:
	if name_edit == null:
		return
	var length := name_edit.text.strip_edges().length()
	if length >= 3 and length <= 14:
		hint_label.text = "角色名称可用"
		hint_label.add_theme_color_override("font_color", Color("#668532"))
	else:
		hint_label.text = "请输入3~14个字符"
		hint_label.add_theme_color_override("font_color", Color("#b45835"))


func _complete_creation() -> void:
	var role_name := name_edit.text.strip_edges()
	if role_name.length() < 3 or role_name.length() > 14:
		click_audio.play()
		var tween := create_tween()
		tween.tween_property(hint_label, "position:x", 20.0, 0.04)
		tween.tween_property(hint_label, "position:x", 12.0, 0.05)
		tween.tween_property(hint_label, "position:x", 16.0, 0.05)
		return
	click_audio.play()
	var data := {"name": role_name, "class": classes[class_index]["key"], "body_type": body_type}
	for key in APPEARANCE_KEYS:
		data[key] = appearance[key]
	if player_store == null:
		hint_label.text = "数据库尚未打开"
		hint_label.add_theme_color_override("font_color", Color("#b45835"))
		return
	created_character_id = player_store.create_character(data)
	if created_character_id <= 0:
		hint_label.text = player_store.error_message
		hint_label.add_theme_color_override("font_color", Color("#b45835"))
		return
	hint_label.text = "角色创建成功"
	hint_label.add_theme_color_override("font_color", Color("#668532"))
	completed.emit(role_name)


func _section_title(parent: Node, text: String, position: Vector2, title_size: Vector2) -> void:
	_nine_patch(parent, "res://assets/creation/section.png", position, title_size, 30, 0, 30, 0)
	var label := _label(parent, text, position, title_size, 16, Color("#ffff00"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _label(parent: Node, text: String, position: Vector2, label_size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position
	label.size = label_size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _texture_rect(parent: Node, path: String, position: Vector2, texture_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load(path)
	rect.position = position
	rect.size = texture_size
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _nine_patch(parent: Node, path: String, position: Vector2, patch_size: Vector2, left: int, top: int, right: int, bottom: int) -> NinePatchRect:
	var patch := NinePatchRect.new()
	patch.texture = load(path)
	patch.position = position
	patch.size = patch_size
	patch.patch_margin_left = left
	patch.patch_margin_top = top
	patch.patch_margin_right = right
	patch.patch_margin_bottom = bottom
	patch.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	patch.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(patch)
	return patch


func _painted_button(parent: Node, text: String, position: Vector2, button_size: Vector2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.position = position
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("#fff4dc"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color("#ddc893"))
	button.add_theme_constant_override("outline_size", 2)
	button.add_theme_color_override("font_outline_color", Color(0.18, 0.08, 0.03, 0.9))
	button.add_theme_stylebox_override("normal", _button_style("button_normal.png", 40, 25, 40, 25))
	button.add_theme_stylebox_override("hover", _button_style("button_hover.png", 40, 25, 40, 25))
	button.add_theme_stylebox_override("pressed", _button_style("button_down.png", 40, 25, 40, 25))
	button.add_theme_stylebox_override("disabled", _button_style("button_disabled.png", 40, 25, 40, 25))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(button)
	return button


func _button_style(file_name: String, left: int, top: int, right: int, bottom: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/controls/" + file_name)
	style.texture_margin_left = left
	style.texture_margin_top = top
	style.texture_margin_right = right
	style.texture_margin_bottom = bottom
	style.content_margin_left = 8
	style.content_margin_right = 8
	return style
