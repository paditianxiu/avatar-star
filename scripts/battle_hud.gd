extends Control

signal resume_requested
signal leave_requested
signal lobby_requested

const UI = preload("res://scripts/game_ui.gd")
const PauseMenu = preload("res://scripts/battle_pause_menu.gd")
const HUD := "res://assets/battle/hud/"
const SLOT_KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
const SLOT_SIZE := 64.0
const SLOT_STEP := 65.0
const SELECTED_LIFT := 20.0
var session: Node3D
var root_ui: Control
var health_panel: Control
var ammo_panel: Control
var scoreboard: Control
var map_panel: Control
var quickbar: Control
var pause_card: Control
var pause_shade: ColorRect
var logical_size := Vector2(1200, 900)
var clock_label: Label
var ammo_label: Label
var ammo_icon: TextureRect
var ammo_icons: Dictionary = {}
var health_label: Label
var feedback: Label
var reload_label: Label
var help_label: Label
var show_crosshair := true
var pause_panel: Control
var slot_frames: Array[TextureRect] = []
var quick_slots: Array[Control] = []
var slot_keys: Array[Label] = []
var crosshair: Control
var minimap: TextureRect
var map_pointer: Control
var hit_time := 0.0
var message_time := 0.0
var reload_visible := false
var reload_fraction := 0.0
var reload_angle := 0.0


func _ready() -> void:
	ammo_icons = JSON.parse_string(FileAccess.get_file_as_string("res://assets/battle/ammo_icons.json"))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui = Control.new()
	root_ui.size = logical_size
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ui)
	root_ui.draw.connect(_draw_hud)
	health_panel = _group(root_ui)
	UI.texture(health_panel, HUD + "skin_ingame_bg01_red.png", Rect2(0, 0, 193, 115))
	UI.texture(health_panel, HUD + "skin_ingame_heart_row.png", Rect2(11.5, 11.5, 89, 89))
	UI.texture(health_panel, HUD + "skin_ingame_heart02.png", Rect2(11.5, 11.5, 89, 89))
	health_label = UI.label(health_panel, "2300", Rect2(120, 68, 64, 30), 27, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	ammo_panel = _group(root_ui)
	UI.texture(ammo_panel, HUD + "skin_ingame_bg01_red02.png", Rect2(0, 0, 193, 115))
	UI.texture(ammo_panel, HUD + "skin_ingame_danyao_row.png", Rect2(92.5, 11.5, 89, 89))
	UI.texture(ammo_panel, HUD + "skin_ingame_danyao_02.png", Rect2(92.5, 11.5, 89, 89))
	ammo_icon = TextureRect.new()
	ammo_icon.position = Vector2(99, 18)
	ammo_icon.size = Vector2(76, 76)
	ammo_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ammo_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ammo_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_panel.add_child(ammo_icon)
	ammo_label = UI.label(ammo_panel, "35", Rect2(9, 68, 64, 30), 27, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	scoreboard = _group(root_ui)
	UI.texture(scoreboard, HUD + "skin_ingame_mod_bg01.png", Rect2(443, 2, 314, 94))
	UI.texture(scoreboard, HUD + "skin_ingame_tuanzhan.png", Rect2(575, 2, 50, 39))
	UI.label(scoreboard, "00", Rect2(450, 16, 75, 60), 35, Color("#ffe158"), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(scoreboard, "00", Rect2(675, 16, 75, 60), 35, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	clock_label = UI.label(scoreboard, "00:00", Rect2(539, 51, 122, 22), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(root_ui, str(session.map_data.name) + " · 本地练习", Rect2(20, 17, 370, 28), 17, Color.WHITE)
	help_label = UI.label(root_ui, "", Rect2(20, 52, 640, 42), 13, Color("#eaf2ef"))
	feedback = UI.label(root_ui, "", Rect2(360, 565, 480, 32), 19, Color("#ffe184"), HORIZONTAL_ALIGNMENT_CENTER)
	reload_label = UI.label(root_ui, "", Rect2(520, 482, 160, 24), 15, Color("#ffe184"), HORIZONTAL_ALIGNMENT_CENTER)
	reload_label.hide()
	_build_quickbar()
	map_panel = _group(root_ui)
	minimap = UI.texture(map_panel, session.map_data.minimap, Rect2(994, 12, 194, 194)) if not str(session.map_data.minimap).is_empty() else TextureRect.new()
	if minimap.get_parent():
		var material := ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; void fragment(){vec4 c=texture(TEXTURE,UV);COLOR=vec4(c.rgb,c.a*(1.0-smoothstep(0.487,0.5,length(UV-vec2(0.5)))));}"
		material.shader = shader
		minimap.material = material
		UI.texture(map_panel, HUD + "small_map_mask02.png", Rect2(991, 9, 200, 200))
	pause_panel = PauseMenu.new()
	pause_panel.session = session
	pause_panel.settings_path = str(session.options.get("settings_path", "user://avatarstar_settings.cfg"))
	root_ui.add_child(pause_panel)
	pause_card = pause_panel.panel
	pause_shade = pause_panel.scrim
	pause_panel.closed.connect(func(): resume_requested.emit())
	pause_panel.lobby_requested.connect(func(): lobby_requested.emit())
	_layout()


func _build_quickbar() -> void:
	quickbar = _group(root_ui)
	quickbar.size = Vector2((SLOT_KEYS.size() - 1) * SLOT_STEP + SLOT_SIZE, SLOT_SIZE + SELECTED_LIFT)
	var contents := {}
	for i in range(session.equipment.size()):
		var weapon: Dictionary = session.equipment[i]
		contents[int(weapon.get("slot", i + 1))] = weapon
	for skill in session.skill_shortcuts:
		if int(skill.slot) >= 4 and int(skill.slot) <= SLOT_KEYS.size():
			contents[int(skill.slot)] = skill
	for i in range(SLOT_KEYS.size()):
		var slot := _group(quickbar)
		slot.position = Vector2(i * SLOT_STEP, SELECTED_LIFT)
		slot.size = Vector2.ONE * SLOT_SIZE
		quick_slots.append(slot)
		var background := UI.texture(slot, HUD + "skin_ingame_skill_bg.png", Rect2(Vector2.ZERO, slot.size))
		if contents.has(i + 1):
			var inset := 3.0 if i < 3 else 0.0
			UI.texture(slot, contents[i + 1].icon, Rect2(Vector2.ONE * inset, slot.size - Vector2.ONE * inset * 2))
		else:
			background.modulate.a = 0.28
		var frame := UI.texture(slot, HUD + "skin_ingame_skill_bg_light.png", Rect2(Vector2.ZERO, slot.size))
		slot_frames.append(frame)
		frame.visible = i == session.active_slot
		var key := UI.label(slot, SLOT_KEYS[i], Rect2(2, SLOT_SIZE - 19, SLOT_SIZE - 4, 18), 12, Color.WHITE)
		key.add_theme_color_override("font_outline_color", Color("#17211f"))
		key.add_theme_constant_override("outline_size", 2)
		slot_keys.append(key)


func update_input_hints() -> void:
	var keys: Dictionary = session.player.key_bindings
	for i in range(3):
		slot_keys[i].text = OS.get_keycode_string(keys["slot%d" % (i + 1)])
	help_label.text = "%s/%s/%s/%s 移动   %s 跳跃   左键攻击（刀盾长按）\n右键瞄准   %s 换弹   %s/%s/%s 切武器   Esc 菜单" % [
		OS.get_keycode_string(keys.forward), OS.get_keycode_string(keys.left), OS.get_keycode_string(keys.back), OS.get_keycode_string(keys.right),
		OS.get_keycode_string(keys.jump), OS.get_keycode_string(keys.reload),
		OS.get_keycode_string(keys.slot1), OS.get_keycode_string(keys.slot2), OS.get_keycode_string(keys.slot3)]


func apply_display_settings(state: Dictionary) -> void:
	map_panel.visible = bool(state.get("minimap", true))
	show_crosshair = bool(state.get("crosshair", true))
	help_label.visible = bool(state.get("hints", true))


func set_pause_visible(value: bool) -> void:
	if value:
		pause_panel.open()
	else:
		pause_panel.dismiss()


func _group(parent: Node) -> Control:
	var group := Control.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(group)
	return group


func _layout() -> void:
	var viewport_size := get_viewport_rect().size
	var factor := minf(viewport_size.x / 1200.0, viewport_size.y / 900.0)
	logical_size = viewport_size / maxf(factor, 0.01)
	root_ui.scale = Vector2.ONE * factor
	root_ui.size = logical_size
	health_panel.position = Vector2(10, logical_size.y - 125)
	ammo_panel.position = Vector2(logical_size.x - 203, logical_size.y - 125)
	scoreboard.position.x = (logical_size.x - 1200) * 0.5
	map_panel.position.x = logical_size.x - 1200
	quickbar.position = Vector2((logical_size.x - quickbar.size.x) * 0.5, logical_size.y - 10 - quickbar.size.y)
	feedback.position = Vector2(logical_size.x * 0.5 - 240, logical_size.y * 0.5 + 60)
	reload_label.position = logical_size * 0.5 + Vector2(-80, 34)
	pause_panel.set_canvas_size(logical_size)


func _process(delta: float) -> void:
	_layout()
	if not is_instance_valid(session.player):
		return
	clock_label.text = "%02d:%02d" % [int(session.elapsed) / 60, int(session.elapsed) % 60]
	ammo_label.text = "∞" if session.is_melee() else str(session.ammo[session.active_slot])
	var icon_path := str(ammo_icons.get(session.equipment[session.active_slot].id, "res://assets/battle/ammo_icons/skin_ingame_icon_ammobg_row.png"))
	if ammo_icon.texture == null or ammo_icon.texture.resource_path != icon_path:
		ammo_icon.texture = load(icon_path)
	health_label.text = str(session.health)
	reload_visible = session.reload_time > 0.0
	reload_fraction = session.reload_progress() if reload_visible else 0.0
	reload_label.visible = reload_visible and show_crosshair
	reload_label.text = "换弹中 %d%%" % roundi(reload_fraction * 100)
	if not session.paused:
		reload_angle = fmod(reload_angle + delta * TAU, TAU) if reload_visible else 0.0
		hit_time = maxf(0, hit_time - delta)
		message_time = maxf(0, message_time - delta)
	if message_time <= 0:
		feedback.text = ""
	for i in range(slot_frames.size()):
		var selected := i == int(session.equipment[session.active_slot].get("slot", session.active_slot + 1)) - 1
		slot_frames[i].visible = selected
		quick_slots[i].position.y = 0.0 if selected else SELECTED_LIFT
	root_ui.queue_redraw()


func message(text: String) -> void:
	feedback.text = text
	message_time = 1.3


func _draw_hud() -> void:
	var center := logical_size * 0.5
	var color := Color("#fff2a8") if hit_time > 0 else Color(1,1,1,0.85)
	if show_crosshair and reload_visible:
		root_ui.draw_arc(center, 25, 0, TAU, 64, Color(0, 0, 0, 0.65), 6, true)
		root_ui.draw_arc(center, 25, -PI / 2, -PI / 2 + TAU * maxf(0.002, reload_fraction), 64, Color("#ffdc58"), 3, true)
		for i in range(3):
			var angle := reload_angle + i * TAU / 3
			root_ui.draw_arc(center, 16, angle, angle + 0.85, 18, Color(1, 1, 1, 0.9), 2, true)
	elif show_crosshair:
		for i in range(4):
			var angle := PI * i / 2.0
			root_ui.draw_arc(center, 17, angle + 0.12, angle + PI / 2 - 0.12, 20, Color(0,0,0,0.5), 4, true)
			root_ui.draw_arc(center, 17, angle + 0.12, angle + PI / 2 - 0.12, 20, color, 2, true)
		root_ui.draw_circle(center, 2, color)
	if show_crosshair and hit_time > 0:
		for a in [Vector2(-1,-1), Vector2(1,1), Vector2(-1,1), Vector2(1,-1)]:
			root_ui.draw_line(center + a*7, center + a*12, Color("#ffcf54"), 2, true)
	if map_panel.visible and is_instance_valid(session.player):
		var info: Array = session.map_data.map_info
		var pos: Vector3 = session.player.global_position
		var uv := Vector2((pos.x - float(info[0])) / float(info[2]), (pos.z - float(info[1])) / float(info[3]))
		var point := Vector2(logical_size.x - 109, 109) + uv.limit_length(0.45) * 194
		var forward := Vector2(-sin(session.player.yaw), -cos(session.player.yaw))
		var side := Vector2(-forward.y, forward.x)
		root_ui.draw_colored_polygon(PackedVector2Array([point+forward*9, point-forward*6+side*5, point-forward*6-side*5]), Color("#ffe13c"))
