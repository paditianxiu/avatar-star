extends Control

const GlowHaloScript = preload("res://scripts/glow_halo.gd")
const SparkBurstScript = preload("res://scripts/spark_burst.gd")
const SettingsDialogScript = preload("res://scripts/settings_dialog.gd")
const CharacterCreationScript = preload("res://scripts/character_creation.gd")
const PlayerStoreScript = preload("res://scripts/player_store.gd")
const CharacterSelectionScript = preload("res://scripts/character_selection.gd")
const LobbyScript = preload("res://scripts/lobby.gd")
const BattleSessionScript = preload("res://scripts/battle_session.gd")
const GameAudio = preload("res://scripts/game_audio.gd")
const DESIGN_SCALE := 4.0 / 3.0
const PAGE_SIZE := Vector2(1600, 1200)

const CLASSES := [
	{
		"key": "guardian",
		"en": "Guardian",
		"cn": "护卫兵",
		"desc": "●“护卫兵”视救助生命、捍卫和平为天职。\n●步枪、散弹枪、复合弓，轻量便捷，适合移动作战。\n●“群体治疗技能”和“辅助攻击技能”将提升团队的整体作战能力。",
		"bg": "res://assets/backgrounds/guardian.png",
		"full": "res://assets/classes/guardian_full.png",
		"thumb": "res://assets/classes/guardian_thumb.png",
		"banner": "res://assets/banners/guardian.png",
		"badge": "res://assets/controls/class_icon_guardian.png",
		"accent": "#54f4e7",
		"stats": [5, 3, 2, 5],
	},
	{
		"key": "gunner",
		"en": "Gunner",
		"cn": "重装兵",
		"desc": "●“重装兵”是强壮、无畏的勇士，掩护同伴、冲锋在前是他们的使命。\n●机关枪、火箭筒，火力强悍极具侵略性。\n●盾牌配合防御性技能，造就了以守为攻的职业打法。",
		"bg": "res://assets/backgrounds/gunner.png",
		"full": "res://assets/classes/gunner_full.png",
		"thumb": "res://assets/classes/gunner_thumb.png",
		"banner": "res://assets/banners/gunner.png",
		"badge": "res://assets/controls/class_icon_gunner.png",
		"accent": "#ffd15a",
		"stats": [3, 2, 5, 3],
	},
	{
		"key": "assassin",
		"en": "Assassin",
		"cn": "突击兵",
		"desc": "●“突击兵”总是如幽灵般潜伏或游走。寻找时机，迅速偷走敌人的生命。\n●近身短刀突袭，远程精准狙击。极端的作战距离让他成为战斗中的孤胆英雄。",
		"bg": "res://assets/backgrounds/assassin.png",
		"full": "res://assets/classes/assassin_full.png",
		"thumb": "res://assets/classes/assassin_thumb.png",
		"banner": "res://assets/banners/assassin.png",
		"badge": "res://assets/controls/class_icon_assassin.png",
		"accent": "#c28cff",
		"stats": [4, 5, 3, 2],
	},
	{
		"key": "biochemist",
		"en": "Biochemist",
		"cn": "生化专家",
		"desc": "●“生化专家”天生诡计多端、嗜血如命，可以说是死亡的化身。\n●喷雾器、榴弹发射器、生化弩，能力全面而极具个性。\n●变化多端的持续作战方式以及生存力使他逐渐成为战斗的主宰者。",
		"bg": "res://assets/backgrounds/biochemist.png",
		"full": "res://assets/classes/biochemist_full.png",
		"thumb": "res://assets/classes/biochemist_thumb.png",
		"banner": "res://assets/banners/biochemist.png",
		"badge": "res://assets/controls/class_icon_biochemist.png",
		"accent": "#ff716b",
		"stats": [2, 4, 2, 4],
	},
]

const NAV_ORDER := [0, 2, 1, 3]
const NAV_POSITIONS := [
	Vector2(963, 82),
	Vector2(963, 262),
	Vector2(963, 442),
	Vector2(963, 622),
]

var font: Font
var ui_root: Control
var background: TextureRect
var background_next: TextureRect
var ambient: ColorRect
var glow: Control
var banner: TextureRect
var banner_tail: TextureRect
var banner_accent_line: ColorRect
var banner_material: ShaderMaterial
var page_title: TextureRect
var portrait_host: Control
var portraits: Array[TextureRect] = []
var info_root: Control
var class_name_label: Label
var class_icon: TextureRect
var description_label: Label
var trait_icons: Array[TextureRect] = []
var sidebar_buttons: Array[TextureButton] = []
var sidebar_rest: Array[Vector2] = []
var start_button: Button
var back_button: Button
var settings_button: Button
var spark_layer: Control
var settings_dialog: Control
var page_root: Control
var character_creation: Control
var character_selection: Control
var lobby: Control
var player_store
var database_path_override := ""
var settings_path_override := ""
var screen := "class"
var shell_frame: TextureRect
var music: AudioStreamPlayer
var page_audio: AudioStreamPlayer
var music_page := ""
var battle_session: Node3D
var battle_hidden_controls: Array[CanvasItem] = []

var selected_index := 0
var previous_index := -1
var banner_tween: Tween
var background_tween: Tween
var portrait_tween: Tween
var portrait_idle_tween: Tween
var shimmer_tween: Tween

var hover_audio: AudioStreamPlayer
var click_audio: AudioStreamPlayer
var select_audio: AudioStreamPlayer

var banner_reveal := 1.0
var banner_shimmer := 1.0


func _ready() -> void:
	seed(20261110)
	font = load("res://assets/fonts/simhei.ttf") as Font
	var page_theme := Theme.new()
	page_theme.default_font = font
	page_theme.default_font_size = 16
	theme = page_theme
	_build_audio()
	_build_page()
	_build_settings_dialog()
	_build_player_store()
	_build_character_creation()
	_build_player_pages()
	_fit_window_layout()
	_update_class_content(selected_index)
	_refresh_sidebar()
	call_deferred("_play_entry")
	call_deferred("_handle_preview_args")
	call_deferred("_restore_window_size")
	if player_store.ready and not player_store.characters().is_empty():
		_show_character_selection()
	else:
		_show_classes()


func _build_audio() -> void:
	hover_audio = _audio_player("res://assets/audio/button_hover.wav", -17.0)
	click_audio = _audio_player("res://assets/audio/button_click.wav", -10.0)
	select_audio = _audio_player("res://assets/audio/class_select.wav", -9.0)
	page_audio = AudioStreamPlayer.new()
	page_audio.volume_db = -10.0
	add_child(page_audio)


func _build_settings_dialog() -> void:
	settings_dialog = SettingsDialogScript.new()
	settings_dialog.font = font
	settings_dialog.size = Vector2(1200, 900)
	settings_dialog.z_index = 90
	if not settings_path_override.is_empty():
		settings_dialog.settings_path = settings_path_override
	add_child(settings_dialog)
	settings_dialog.selection_requested.connect(_on_settings_selection_requested)
	get_viewport().size_changed.connect(_fit_window_layout)
	hover_audio.bus = "Sound Effect"
	click_audio.bus = "Sound Effect"
	select_audio.bus = "Sound Effect"
	page_audio.bus = "Sound Effect"


func _build_character_creation() -> void:
	character_creation = CharacterCreationScript.new()
	character_creation.font = font
	character_creation.classes = CLASSES
	character_creation.player_store = player_store
	character_creation.size = Vector2(1200, 900)
	character_creation.z_index = 40
	ui_root.add_child(character_creation)
	character_creation.back_requested.connect(_on_creation_back)
	character_creation.settings_requested.connect(_on_settings_pressed)
	character_creation.completed.connect(_on_character_created)


func _build_player_store() -> void:
	player_store = PlayerStoreScript.new()
	var database_path: String = database_path_override if not database_path_override.is_empty() else PlayerStoreScript.DEFAULT_PATH
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--database="):
			database_path = argument.trim_prefix("--database=")
	if not player_store.open(database_path, database_path == PlayerStoreScript.DEFAULT_PATH):
		push_error("无法打开玩家数据库：" + player_store.error_message)


func _build_player_pages() -> void:
	character_selection = CharacterSelectionScript.new()
	character_selection.store = player_store
	character_selection.classes = CLASSES
	character_selection.z_index = 30
	ui_root.add_child(character_selection)
	character_selection.create_requested.connect(_show_classes)
	character_selection.enter_requested.connect(_enter_lobby)
	character_selection.settings_requested.connect(_on_settings_pressed)
	character_selection.empty.connect(_show_classes)
	lobby = LobbyScript.new()
	lobby.store = player_store
	lobby.classes = CLASSES
	lobby.z_index = 35
	ui_root.add_child(lobby)
	lobby.settings_requested.connect(_on_settings_pressed)
	lobby.selection_requested.connect(_show_character_selection)
	lobby.battle_requested.connect(_enter_battle)
	lobby.audio_page_requested.connect(_play_music)
	# GUI input follows sibling order, independently of the drawing z_index.
	move_child(settings_dialog, -1)


func _enter_battle(config: Dictionary) -> void:
	if screen == "battle":
		return
	screen = "battle"
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		focus.release_focus()
	lobby.stage.set_active(false)
	lobby.portrait_stage.set_active(false)
	battle_hidden_controls.clear()
	for child in get_children():
		if child is CanvasItem and child.visible:
			battle_hidden_controls.append(child)
			child.hide()
	# The room remains alive while the full-screen 3D viewport is active.
	battle_session = BattleSessionScript.new()
	add_child(battle_session)
	battle_session.leave_requested.connect(_return_to_room)
	battle_session.lobby_requested.connect(_return_to_lobby)
	battle_session.start(lobby.character, config, player_store.equipment(int(lobby.character.id)), player_store.skills.shortcuts(int(lobby.character.id)))
	_play_music("battle")


func _return_to_room() -> void:
	if is_instance_valid(battle_session):
		battle_session.queue_free()
	battle_session = null
	screen = "lobby"
	for control in battle_hidden_controls:
		if is_instance_valid(control):
			control.show()
	battle_hidden_controls.clear()
	lobby.portrait_stage.set_active(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_music("room")


func _return_to_lobby() -> void:
	_return_to_room()
	lobby._return_backpack()


func _show_classes() -> void:
	screen = "class"
	character_selection.close()
	lobby.close()
	_set_class_controls_visible(true)
	page_title.visible = true
	page_title.texture = load("res://assets/chrome/page_title.png")
	shell_frame.visible = true
	_play_music("class")


func _set_class_controls_visible(value: bool) -> void:
	for control in [glow, portrait_host, banner, banner_tail, banner_accent_line, info_root, start_button, settings_button]:
		control.visible = value
	for button in sidebar_buttons:
		button.visible = value
	# The class page is the first page when no characters exist.
	back_button.visible = false


func _show_character_selection(preferred_id: int = 0) -> void:
	character_creation.dismiss()
	lobby.close()
	_set_class_controls_visible(false)
	screen = "selection"
	page_title.visible = true
	page_title.texture = load("res://assets/lobby/skin_chara_title1_1.png")
	shell_frame.visible = true
	character_selection.open(preferred_id)
	if screen == "selection":
		_play_music("selection")


func _on_character_created(_character_name: String) -> void:
	_show_character_selection(character_creation.created_character_id)


func _enter_lobby(character: Dictionary) -> void:
	character_selection.close()
	_set_class_controls_visible(false)
	page_title.visible = false
	shell_frame.visible = false
	screen = "lobby"
	lobby.open(character)


func _play_music(page: String) -> void:
	if page == music_page or not GameAudio.MUSIC.has(page):
		return
	var path := "res://assets/audio/music/%s.wav" % GameAudio.MUSIC[page]
	if music == null:
		music = AudioStreamPlayer.new()
		music.bus = "Music"
		music.volume_db = -6.0
		add_child(music)
	music_page = page
	music.stream = GameAudio.looped_stream(path)
	music.play()
	GameAudio.play(page_audio, "res://assets/audio/ui/%s.wav" % GameAudio.PAGE_CUES[page])


func _exit_tree() -> void:
	if player_store != null:
		player_store.close()


func _handle_preview_args() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--preview-settings="):
			_preview_settings(argument.get_slice("=", 1))
		elif argument.begins_with("--preview-class="):
			_preview_class(int(argument.get_slice("=", 1)))
		elif argument.begins_with("--preview-create="):
			_preview_creation(int(argument.get_slice("=", 1)))


func _preview_settings(page: String) -> void:
	await get_tree().create_timer(1.8).timeout
	settings_dialog.open()
	await get_tree().create_timer(0.35).timeout
	if page == "graphic" or page == "resolution":
		settings_dialog._build_page("graphic")
		if page == "resolution":
			await get_tree().create_timer(0.3).timeout
			settings_dialog._toggle_resolution_list()
	elif page == "audio":
		settings_dialog._build_page("audio")


func _preview_class(index: int) -> void:
	await get_tree().create_timer(1.8).timeout
	_on_class_clicked(clampi(index, 0, CLASSES.size() - 1))


func _preview_creation(index: int) -> void:
	selected_index = clampi(index, 0, CLASSES.size() - 1)
	await get_tree().create_timer(1.8).timeout
	_open_character_creation()


func _audio_player(path: String, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.volume_db = volume_db
	add_child(player)
	return player


func _build_page() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#18120e")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	page_root = Control.new()
	page_root.name = "FittedPage"
	page_root.size = PAGE_SIZE
	page_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page_root)
	background = _texture_rect(
		page_root,
		CLASSES[selected_index]["bg"],
		Vector2.ZERO,
		Vector2(1600, 1200)
	)
	background.z_index = 0

	background_next = _texture_rect(
		page_root,
		CLASSES[selected_index]["bg"],
		Vector2.ZERO,
		Vector2(1600, 1200)
	)
	background_next.modulate.a = 0.0
	background_next.z_index = 1

	ambient = ColorRect.new()
	ambient.position = Vector2.ZERO
	ambient.size = Vector2(1600, 1200)
	ambient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ambient.z_index = 2
	var ambient_material := ShaderMaterial.new()
	ambient_material.shader = load("res://shaders/ambient_backdrop.gdshader")
	ambient_material.set_shader_parameter("accent", _accent_color(selected_index))
	ambient.material = ambient_material
	page_root.add_child(ambient)

	ui_root = Control.new()
	ui_root.size = Vector2(1200, 900)
	ui_root.scale = Vector2(DESIGN_SCALE, DESIGN_SCALE)
	ui_root.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_root.z_index = 10
	page_root.add_child(ui_root)

	glow = GlowHaloScript.new()
	glow.position = Vector2(324, 112)
	glow.size = Vector2(600, 640)
	glow.z_index = 0
	ui_root.add_child(glow)

	portrait_host = Control.new()
	portrait_host.size = Vector2(1200, 900)
	portrait_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_host.z_index = 2
	ui_root.add_child(portrait_host)
	_build_portraits()

	_build_banner()
	_build_info_panel()
	_build_sidebar()
	_build_footer()

	spark_layer = SparkBurstScript.new()
	spark_layer.position = Vector2.ZERO
	spark_layer.size = Vector2(1200, 900)
	spark_layer.z_index = 40
	ui_root.add_child(spark_layer)

	shell_frame = _texture_rect(
		page_root,
		"res://assets/chrome/window_frame.png",
		Vector2.ZERO,
		Vector2(1600, 1200)
	)
	shell_frame.z_index = 50

	page_title = _texture_rect(
		page_root,
		"res://assets/chrome/page_title.png",
		Vector2(663, 13),
		Vector2(275, 65)
	)
	page_title.z_index = 60



func _build_portraits() -> void:
	for index in range(CLASSES.size()):
		var portrait := _texture_rect(
			portrait_host,
			CLASSES[index]["full"],
			Vector2(334, 169),
			Vector2(581, 574)
		)
		portrait.pivot_offset = Vector2(290.5, 287.0)
		portrait.z_index = 1
		portrait.visible = index == selected_index
		portraits.append(portrait)


func _build_banner() -> void:
	banner = _texture_rect(
		ui_root,
		CLASSES[selected_index]["banner"],
		Vector2(-200, 144),
		Vector2(1170, 62)
	)
	banner.z_index = 4
	banner_material = ShaderMaterial.new()
	banner_material.shader = load("res://shaders/class_banner.gdshader")
	banner_material.set_shader_parameter("accent", _accent_color(selected_index))
	banner_material.set_shader_parameter("reveal_amount", 0.0)
	banner_material.set_shader_parameter("shimmer_position", -0.25)
	banner.material = banner_material
	banner_tail = _texture_rect(
		ui_root,
		CLASSES[selected_index]["banner"],
		Vector2(970, 144),
		Vector2(200, 62)
	)
	banner_tail.texture = _tail_atlas(CLASSES[selected_index]["banner"])
	banner_tail.z_index = 4

	banner_accent_line = ColorRect.new()
	banner_accent_line.position = Vector2(0, 205)
	banner_accent_line.size = Vector2(1170, 3)
	banner_accent_line.color = Color(_accent_color(selected_index), 0.34)
	banner_accent_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_accent_line.z_index = 3
	ui_root.add_child(banner_accent_line)


func _build_info_panel() -> void:
	info_root = Control.new()
	info_root.position = Vector2(0, 260)
	info_root.size = Vector2(500, 456)
	info_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_root.z_index = 5
	ui_root.add_child(info_root)

	var name_plate := _nine_patch(
		info_root,
		"res://assets/controls/class_name_plate.png",
		Vector2(43, 0),
		Vector2(303, 67),
		80,
		0,
		40,
		0
	)
	name_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE

	class_icon = _texture_rect(
		info_root,
		CLASSES[selected_index]["badge"],
		Vector2(59, 14),
		Vector2(31, 31)
	)
	class_icon.pivot_offset = Vector2(15.5, 15.5)

	class_name_label = _label(
		info_root,
		CLASSES[selected_index]["cn"],
		Vector2(103, 8),
		Vector2(190, 50),
		19,
		Color("#fff0cf")
	)
	class_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	class_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var info_card := _nine_patch(
		info_root,
		"res://assets/controls/info_card.png",
		Vector2(0, 73),
		Vector2(390, 210),
		0,
		23,
		0,
		23
	)
	info_card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	description_label = _label(
		info_root,
		CLASSES[selected_index]["desc"],
		Vector2(40, 96),
		Vector2(310, 176),
		16,
		Color("#f2f7f9")
	)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	description_label.add_theme_constant_override("line_spacing", 7)
	description_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	description_label.add_theme_constant_override("shadow_offset_x", 1)
	description_label.add_theme_constant_override("shadow_offset_y", 2)

	var labels := ["上手度", "攻击", "防御", "生存"]
	for row in range(4):
		var bar := _nine_patch(
			info_root,
			"res://assets/controls/attribute_row.png",
			Vector2(87, 264 + row * 36),
			Vector2(216, 31),
			30,
			0,
			30,
			0
		)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stat_label := _label(
			info_root,
			labels[row],
			Vector2(87, 264 + row * 36),
			Vector2(87, 31),
			15,
			Color("#fff6e5")
		)
		stat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for col in range(5):
			var icon := _texture_rect(
				info_root,
				"res://assets/controls/trait_off.png",
				Vector2(178 + col * 21, 264 + row * 36 + 6),
				Vector2(18, 18)
			)
			icon.pivot_offset = Vector2(9, 9)
			trait_icons.append(icon)


func _build_sidebar() -> void:
	for nav_slot in range(NAV_ORDER.size()):
		var class_index: int = NAV_ORDER[nav_slot]
		var button := TextureButton.new()
		button.texture_normal = load(CLASSES[class_index]["thumb"])
		button.texture_hover = button.texture_normal
		button.texture_pressed = button.texture_normal
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_SCALE
		button.position = NAV_POSITIONS[nav_slot]
		button.size = Vector2(180, 175)
		button.pivot_offset = button.size * 0.5
		button.tooltip_text = "%s / %s" % [CLASSES[class_index]["en"], CLASSES[class_index]["cn"]]
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.z_index = 8
		ui_root.add_child(button)
		button.pressed.connect(_on_class_clicked.bind(class_index))
		button.mouse_entered.connect(_on_class_hover.bind(class_index, true))
		button.mouse_exited.connect(_on_class_hover.bind(class_index, false))
		button.button_down.connect(_on_class_down.bind(class_index))
		button.button_up.connect(_on_class_up.bind(class_index))
		sidebar_buttons.append(button)
		sidebar_rest.append(button.position)


func _build_footer() -> void:
	back_button = _painted_button(
		ui_root,
		"返回",
		Vector2(24, 817),
		Vector2(124, 56),
		16
	)
	_texture_rect(back_button, "res://assets/controls/icon_back.png", Vector2(4, 4), Vector2(48, 48))
	back_button.pressed.connect(_on_back_pressed)

	start_button = _painted_button(
		ui_root,
		"开始创建",
		Vector2(473, 804),
		Vector2(255, 66),
		18
	)
	start_button.pressed.connect(_on_start_pressed)

	settings_button = _painted_button(
		ui_root,
		"设置",
		Vector2(1052, 817),
		Vector2(124, 56),
		16
	)
	_texture_rect(settings_button, "res://assets/controls/icon_settings.png", Vector2(4, 4), Vector2(48, 48))
	settings_button.pressed.connect(_on_settings_pressed)


func _play_entry() -> void:
	var accent := _accent_color(selected_index)
	page_title.modulate.a = 0.0
	page_title.position.y -= 28.0
	info_root.modulate.a = 0.0
	info_root.position.x -= 26.0
	start_button.modulate.a = 0.0
	back_button.modulate.a = 0.0
	settings_button.modulate.a = 0.0
	for index in range(sidebar_buttons.size()):
		var button := sidebar_buttons[index]
		button.modulate.a = 0.0
		button.position.x += 70.0
		button.scale = Vector2(0.9, 0.9)

	var portrait := portraits[selected_index]
	portrait.modulate.a = 0.0
	portrait.position = Vector2(255, 184)
	portrait.scale = Vector2(0.92, 0.92)
	_set_banner_reveal(0.0)

	var intro := create_tween()
	intro.set_parallel(true)
	intro.tween_property(page_title, "modulate:a", 1.0, 0.28).set_delay(0.08)
	intro.tween_property(page_title, "position:y", 13.0, 0.5).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_method(_set_banner_reveal, 0.0, 1.0, 0.55).set_delay(0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	intro.tween_property(portrait, "modulate:a", 1.0, 0.48).set_delay(0.32)
	intro.tween_property(portrait, "position", Vector2(334, 169), 0.62).set_delay(0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(portrait, "scale", Vector2.ONE, 0.5).set_delay(0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	intro.tween_property(info_root, "modulate:a", 1.0, 0.45).set_delay(0.48)
	intro.tween_property(info_root, "position:x", 0.0, 0.5).set_delay(0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(start_button, "modulate:a", 1.0, 0.35).set_delay(0.62)
	intro.tween_property(back_button, "modulate:a", 1.0, 0.35).set_delay(0.55)
	intro.tween_property(settings_button, "modulate:a", 1.0, 0.35).set_delay(0.55)

	for index in range(sidebar_buttons.size()):
		intro.tween_property(sidebar_buttons[index], "modulate:a", _sidebar_alpha(index), 0.32).set_delay(0.22 + index * 0.075)
		intro.tween_property(sidebar_buttons[index], "position:x", sidebar_rest[index].x, 0.42).set_delay(0.22 + index * 0.075).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		intro.tween_property(sidebar_buttons[index], "scale", Vector2.ONE, 0.42).set_delay(0.22 + index * 0.075).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	intro.chain().tween_callback(func() -> void: _start_portrait_idle(portrait))
	intro.chain().tween_callback(_start_shimmer)
	intro.chain().tween_callback(func() -> void: spark_layer.emit_burst(Vector2(585, 174), accent, 28))

	for icon in trait_icons:
		icon.modulate.a = 1.0
		icon.scale = Vector2.ONE


func _start_shimmer() -> void:
	if shimmer_tween and shimmer_tween.is_valid():
		shimmer_tween.kill()
	shimmer_tween = create_tween().set_loops()
	shimmer_tween.tween_interval(1.4)
	shimmer_tween.tween_method(_set_banner_shimmer, -0.25, 1.25, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shimmer_tween.tween_interval(1.8)


func _start_portrait_idle(target: TextureRect) -> void:
	if portrait_idle_tween and portrait_idle_tween.is_valid():
		portrait_idle_tween.kill()
	target.position = Vector2(334, 169)
	target.scale = Vector2.ONE
	portrait_idle_tween = create_tween().set_loops()
	portrait_idle_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	portrait_idle_tween.tween_property(target, "position:y", 162.0, 2.6)
	portrait_idle_tween.tween_property(target, "position:y", 169.0, 2.6)


func _on_class_clicked(index: int) -> void:
	if index == selected_index:
		var current := _nav_button_for_class(index)
		var pop := create_tween()
		pop.tween_property(current, "scale", Vector2(1.045, 1.045), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pop.tween_property(current, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return

	select_audio.play()
	previous_index = selected_index
	selected_index = index
	var data: Dictionary = CLASSES[index]
	var accent := _accent_color(index)

	_transition_background(data["bg"])
	_transition_banner(data["banner"], accent)
	_update_class_content(index)
	_transition_info()
	_transition_portrait(previous_index, index)
	_refresh_sidebar()

	glow.set_accent(accent)
	var ambient_material := ambient.material as ShaderMaterial
	ambient_material.set_shader_parameter("accent", accent)
	spark_layer.emit_burst(Vector2(585, 174), accent, 34)
	spark_layer.emit_burst(Vector2(624, 455), accent, 20)


func _transition_background(path: String) -> void:
	if background_tween and background_tween.is_valid():
		background_tween.kill()
	background_next.texture = load(path)
	background_next.modulate.a = 0.0
	background_tween = create_tween()
	background_tween.tween_property(background_next, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	background_tween.tween_callback(
		func() -> void:
			background.texture = background_next.texture
			background_next.modulate.a = 0.0
	)


func _transition_banner(path: String, accent: Color) -> void:
	if banner_tween and banner_tween.is_valid():
		banner_tween.kill()
	banner_material.set_shader_parameter("accent", accent)
	banner_accent_line.color = Color(accent, 0.34)
	banner_tween = create_tween()
	banner_tween.tween_method(_set_banner_reveal, banner_reveal, 0.0, 0.11)
	banner_tween.tween_callback(
		func() -> void:
			banner.texture = load(path)
			banner_tail.texture = _tail_atlas(path)
	)
	banner_tween.tween_method(_set_banner_reveal, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _transition_portrait(old_index: int, new_index: int) -> void:
	if portrait_tween and portrait_tween.is_valid():
		portrait_tween.kill()
	if portrait_idle_tween and portrait_idle_tween.is_valid():
		portrait_idle_tween.kill()

	var old_portrait: TextureRect = portraits[old_index] if old_index >= 0 else null
	var new_portrait := portraits[new_index]
	for index in range(portraits.size()):
		if index != old_index and index != new_index:
			portraits[index].visible = false
	if old_portrait:
		old_portrait.visible = true
		old_portrait.modulate.a = 1.0
		old_portrait.z_index = 1
	new_portrait.visible = true
	new_portrait.modulate.a = 0.0
	new_portrait.position = Vector2(394, 169)
	new_portrait.scale = Vector2(0.94, 0.94)
	new_portrait.z_index = 2

	portrait_tween = create_tween()
	portrait_tween.set_parallel(true)
	if old_portrait:
		portrait_tween.tween_property(old_portrait, "modulate:a", 0.0, 0.2)
	portrait_tween.tween_property(new_portrait, "modulate:a", 1.0, 0.42)
	portrait_tween.tween_property(new_portrait, "position", Vector2(334, 169), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	portrait_tween.tween_property(new_portrait, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	portrait_tween.chain().tween_callback(
		func() -> void:
			if old_portrait:
				old_portrait.visible = false
				old_portrait.modulate.a = 1.0
				old_portrait.z_index = 1
			_start_portrait_idle(new_portrait)
	)


func _transition_info() -> void:
	info_root.modulate.a = 0.36
	var info_tween := create_tween()
	info_tween.set_parallel(true)
	info_tween.tween_property(info_root, "modulate:a", 1.0, 0.32)
	info_tween.tween_property(description_label, "position:x", 40.0, 0.3).from(30.0)
	class_icon.scale = Vector2(0.55, 0.55)
	info_tween.tween_property(class_icon, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for index in range(trait_icons.size()):
		var icon := trait_icons[index]
		icon.scale = Vector2(0.2, 0.2)
		icon.modulate.a = 0.0
		info_tween.tween_property(icon, "scale", Vector2.ONE, 0.28).set_delay(0.12 + index * 0.018).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		info_tween.tween_property(icon, "modulate:a", 1.0, 0.18).set_delay(0.12 + index * 0.018)


func _update_class_content(index: int) -> void:
	var data: Dictionary = CLASSES[index]
	class_name_label.text = data["cn"]
	description_label.text = data["desc"]
	class_icon.texture = load(data["badge"])
	var stats: Array = data["stats"]
	for row in range(4):
		for col in range(5):
			var icon_index := row * 5 + col
			var enabled: bool = col < int(stats[row])
			trait_icons[icon_index].texture = load(
				"res://assets/controls/trait_on.png" if enabled else "res://assets/controls/trait_off.png"
			)


func _refresh_sidebar() -> void:
	for slot in range(sidebar_buttons.size()):
		var class_index: int = NAV_ORDER[slot]
		var button := sidebar_buttons[slot]
		var active := class_index == selected_index
		button.modulate = Color(1, 1, 1, 1) if active else Color(0.64, 0.72, 0.77, 0.78)
		button.scale = Vector2.ONE


func _on_class_hover(index: int, entered: bool) -> void:
	var button := _nav_button_for_class(index)
	if entered:
		hover_audio.play()
		if index != selected_index:
			var hover_tween := create_tween()
			hover_tween.tween_property(button, "modulate", Color(1, 1, 1, 1), 0.16)
			hover_tween.parallel().tween_property(button, "scale", Vector2(1.035, 1.035), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		var exit_tween := create_tween()
		if index != selected_index:
			exit_tween.tween_property(button, "modulate", Color(0.64, 0.72, 0.77, 0.78), 0.18)
		exit_tween.parallel().tween_property(button, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_class_down(index: int) -> void:
	var button := _nav_button_for_class(index)
	button.scale = Vector2(0.975, 0.975)


func _on_class_up(index: int) -> void:
	var button := _nav_button_for_class(index)
	var up_tween := create_tween()
	up_tween.tween_property(button, "scale", Vector2(1.035, 1.035), 0.1)


func _on_start_pressed() -> void:
	click_audio.play()
	var flash := create_tween()
	flash.set_parallel(true)
	flash.tween_property(start_button, "scale", Vector2(1.035, 1.035), 0.08)
	flash.tween_property(start_button, "modulate", Color(1.15, 1.15, 1.15, 1.0), 0.08)
	flash.chain().tween_property(start_button, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	flash.parallel().tween_property(start_button, "modulate", Color.WHITE, 0.18)
	spark_layer.emit_burst(Vector2(600, 825), _accent_color(selected_index), 42)
	_open_character_creation()


func _open_character_creation() -> void:
	character_selection.close()
	lobby.close()
	screen = "creation"
	page_title.visible = true
	shell_frame.visible = true
	page_title.texture = load("res://assets/chrome/page_title_create.png")
	character_creation.open(selected_index)
	_play_music("creation")


func _on_creation_back() -> void:
	_show_classes()


func _on_back_pressed() -> void:
	click_audio.play()
	if not player_store.characters().is_empty():
		_show_character_selection()

func _on_settings_pressed() -> void:
	if is_instance_valid(settings_dialog):
		settings_dialog.set_lobby_context(screen == "lobby")
		_fit_settings_dialog()
		settings_dialog.open()


func _fit_settings_dialog() -> void:
	if not is_instance_valid(settings_dialog):
		return
	var viewport_size := get_viewport_rect().size
	var menu_scale := maxf(0.01, minf(viewport_size.x / 1200.0, viewport_size.y / 900.0))
	settings_dialog.scale = Vector2.ONE * menu_scale
	settings_dialog.set_canvas_size(viewport_size / menu_scale)


func _fit_window_layout() -> void:
	if is_instance_valid(page_root):
		var available := get_viewport_rect().size
		var factor := maxf(0.01, minf(available.x / PAGE_SIZE.x, available.y / PAGE_SIZE.y))
		page_root.scale = Vector2.ONE * factor
		page_root.position = (available - PAGE_SIZE * factor) * 0.5
	_fit_settings_dialog()


func _restore_window_size() -> void:
	if get_tree().current_scene != self:
		return
	var config := ConfigFile.new()
	if config.load(settings_dialog.settings_path) == OK and config.has_section_key("video", "resolution_index"):
		settings_dialog.apply_resolution()


func _on_settings_selection_requested() -> void:
	if screen == "lobby":
		lobby._request_selection()


func _set_banner_reveal(value: float) -> void:
	banner_reveal = value
	if banner_material:
		banner_material.set_shader_parameter("reveal_amount", value)


func _set_banner_shimmer(value: float) -> void:
	banner_shimmer = value
	if banner_material:
		banner_material.set_shader_parameter("shimmer_position", value)


func _accent_color(index: int) -> Color:
	return Color.from_string(CLASSES[index]["accent"], Color.WHITE)


func _tail_atlas(path: String) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path)
	atlas.region = Rect2(860, 0, 310, 62)
	return atlas


func _nav_button_for_class(index: int) -> TextureButton:
	return sidebar_buttons[NAV_ORDER.find(index)]


func _sidebar_alpha(slot: int) -> float:
	return 1.0 if NAV_ORDER[slot] == selected_index else 0.78


func _label(
	parent: Node,
	text: String,
	position: Vector2,
	size: Vector2,
	font_size: int,
	color: Color
) -> Label:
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


func _nine_patch(
	parent: Node,
	path: String,
	position: Vector2,
	size: Vector2,
	left: int,
	top: int,
	right: int,
	bottom: int
) -> NinePatchRect:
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


func _painted_button(
	parent: Node,
	text: String,
	position: Vector2,
	size: Vector2,
	font_size: int
) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.position = position
	button.size = size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("#fff4dc"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("#ddc893"))
	button.add_theme_color_override("font_shadow_color", Color(0.16, 0.05, 0.01, 0.9))
	button.add_theme_constant_override("shadow_offset_x", 1)
	button.add_theme_constant_override("shadow_offset_y", 2)
	button.add_theme_stylebox_override("normal", _button_style("button_normal.png", 40, 25, 40, 25))
	button.add_theme_stylebox_override("hover", _button_style("button_hover.png", 40, 25, 40, 25))
	button.add_theme_stylebox_override("pressed", _button_style("button_down.png", 40, 25, 40, 25))
	button.add_theme_stylebox_override("disabled", _button_style("button_disabled.png", 40, 25, 40, 25))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(button)
	return button


func _button_style(
	file_name: String,
	left: int,
	top: int,
	right: int,
	bottom: int
) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/controls/" + file_name)
	style.texture_margin_left = left
	style.texture_margin_top = top
	style.texture_margin_right = right
	style.texture_margin_bottom = bottom
	style.content_margin_left = 8
	style.content_margin_right = 8
	return style


func _unhandled_key_input(event: InputEvent) -> void:
	if screen == "battle":
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if is_instance_valid(settings_dialog) and settings_dialog.is_open():
		if key.keycode == KEY_ESCAPE:
			settings_dialog.handle_escape()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(character_creation) and character_creation.is_open():
		character_creation.handle_key(key)
		return
	if screen == "selection":
		character_selection.handle_key(key)
		return
	if screen == "lobby":
		lobby.handle_key(key)
		return
	match key.keycode:
		KEY_1:
			_on_class_clicked(0)
		KEY_2:
			_on_class_clicked(1)
		KEY_3:
			_on_class_clicked(2)
		KEY_4:
			_on_class_clicked(3)
		KEY_ENTER, KEY_KP_ENTER:
			_on_start_pressed()
		KEY_ESCAPE:
			_on_back_pressed()
