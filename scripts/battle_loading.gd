extends Control

# Original artwork already contains the logo, numbered panels and reflections.
# Only the original running sprite and progress lettering are animated over it.
const DESIGN_SIZE := Vector2(1280, 960)
const MINIMUM_TIME := 1.8

var canvas: Control
var artwork: TextureRect
var runner: TextureRect
var runner_atlas: AtlasTexture
var progress_fill: Control
var progress := 0.0
var displayed_progress := 0.0
var animation_time := 0.0
var animation_frames := 0
var finishing := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	canvas = Control.new()
	canvas.size = DESIGN_SIZE
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	artwork = _picture("team", Vector2.ZERO, DESIGN_SIZE, canvas)
	var sheet := load("res://assets/battle/loading/runner.png") as Texture2D
	runner_atlas = AtlasTexture.new()
	runner_atlas.atlas = sheet
	runner_atlas.region = Rect2(0, 0, 128, 128)
	runner = TextureRect.new()
	runner.texture = runner_atlas
	runner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	runner.position = Vector2(1028, 866)
	runner.size = Vector2(72, 72)
	runner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(runner)
	_picture("loading", Vector2(1102, 901), Vector2(149, 27), canvas)
	progress_fill = Control.new()
	progress_fill.position = Vector2(1102, 901)
	progress_fill.size = Vector2(0, 27)
	progress_fill.clip_contents = true
	progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(progress_fill)
	_picture("loading_fill", Vector2.ZERO, Vector2(149, 27), progress_fill)
	get_viewport().size_changed.connect(_layout)
	_layout()
	canvas.modulate.a = 0.0
	create_tween().tween_property(canvas, "modulate:a", 1.0, 0.18)


func _picture(asset: String, at: Vector2, extent: Vector2, parent: Control) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load("res://assets/battle/loading/" + asset + ".png")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.position = at
	picture.size = extent
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	return picture


func _layout() -> void:
	var available := get_viewport_rect().size
	var ratio := minf(available.x / DESIGN_SIZE.x, available.y / DESIGN_SIZE.y)
	canvas.scale = Vector2.ONE * ratio
	canvas.position = (available - DESIGN_SIZE * ratio) * 0.5


func set_progress(value: float) -> void:
	progress = maxf(progress, clampf(value, 0.0, 1.0))


func _process(delta: float) -> void:
	animation_time += delta
	animation_frames += 1
	var frame := int(animation_time * 12.0) % 12
	runner_atlas.region = Rect2((frame % 6) * 128, (frame / 6) * 128, 128, 128)
	displayed_progress = move_toward(displayed_progress, progress, delta * 1.6)
	progress_fill.size.x = 149.0 * displayed_progress


func finish() -> void:
	set_progress(1.0)
	while animation_time < MINIMUM_TIME or displayed_progress < 1.0:
		await get_tree().process_frame
	finishing = true
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.3)
	await fade.finished
