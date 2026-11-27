extends RefCounted

const DIALOG_TITLE_COLOR := Color("#4c301c")
const DIALOG_TEXT_COLOR := Color("#5b3d27")

static var skins: Dictionary = {}
static var font: Font


static func _ensure() -> void:
	if skins.is_empty():
		skins = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/skins.json"))
	if font == null:
		font = load("res://assets/fonts/simhei.ttf")


static func label(parent: Node, text: String, rect: Rect2, font_size: int = 16, color: Color = Color("#fff5df"), align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	_ensure()
	var node := Label.new()
	node.text = text
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.horizontal_alignment = align
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font", font)
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	parent.add_child(node)
	return node


static func texture(parent: Node, path: String, rect: Rect2) -> TextureRect:
	var node := TextureRect.new()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.texture = load(path)
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func skin(parent: Node, key: String, rect: Rect2, index: int = 0) -> NinePatchRect:
	_ensure()
	var info: Dictionary = skins[key][index]["BackgroundImage"]
	return patch(parent, info.path, rect, info.margins)


static func patch(parent: Node, path: String, rect: Rect2, margins: Array) -> NinePatchRect:
	var node := NinePatchRect.new()
	node.texture = load(path)
	node.position = rect.position
	node.size = rect.size
	node.patch_margin_left = margins[0]
	node.patch_margin_top = margins[1]
	node.patch_margin_right = margins[2]
	node.patch_margin_bottom = margins[3]
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func style(key: String, state: String, index: int = 0) -> StyleBoxTexture:
	_ensure()
	var entry: Dictionary = skins[key][index]
	var info: Dictionary = entry.get(state, entry.get("BackgroundImage", entry.values()[0]))
	var box := StyleBoxTexture.new()
	box.texture = load(info.path)
	box.texture_margin_left = info.margins[0]
	box.texture_margin_top = info.margins[1]
	box.texture_margin_right = info.margins[2]
	box.texture_margin_bottom = info.margins[3]
	box.content_margin_left = 0
	box.content_margin_right = 0
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	return box


static func button(parent: Node, text: String, rect: Rect2, callback: Callable, key: String = "select_character_029", index: int = 0, font_size: int = 16) -> Button:
	_ensure()
	var node := Button.new()
	node.text = text
	node.position = rect.position
	node.size = rect.size
	node.alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font", font)
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", Color("#fff5df"))
	node.add_theme_color_override("font_hover_color", Color("#fffbd0"))
	node.add_theme_color_override("font_disabled_color", Color("#e3ded5"))
	node.add_theme_stylebox_override("normal", style(key, "BackgroundImage", index))
	node.add_theme_stylebox_override("hover", style(key, "HoverImage", index))
	node.add_theme_stylebox_override("pressed", style(key, "DownImage", index))
	node.add_theme_stylebox_override("disabled", style(key, "DisabledImage", index))
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if callback.is_valid():
		node.pressed.connect(callback)
	parent.add_child(node)
	return node


static func icon_button(parent: Node, caption: String, rect: Rect2, icon: String, callback: Callable, key: String = "select_character_038") -> Button:
	var node := button(parent, "", rect, callback, key)
	var content := HBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	node.add_child(content)
	var picture := TextureRect.new()
	picture.texture = load("res://assets/lobby/%s.png" % icon)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(38, 42)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(picture)
	var caption_node := label(content, caption, Rect2(), 16)
	caption_node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return node


static func enhancement_badge(parent: Node, level: int, slot_size: Vector2) -> void:
	if level <= 0:
		return
	var badge := skin(parent, "personalInfo_245", Rect2(slot_size.x - 28, 1, 27, 29), mini(3, (level - 1) / 5))
	var caption := label(badge, str(level), Rect2(0, 4, 27, 19), 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	caption.add_theme_color_override("font_outline_color", Color("#18232c"))
	caption.add_theme_constant_override("outline_size", 2)
