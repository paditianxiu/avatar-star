extends SubViewportContainer

const Preview = preload("res://scripts/avatar_preview.gd")
var viewport: SubViewport
var avatar: Node3D


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.background_color = Color.TRANSPARENT
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.98, 0.94)
	environment.ambient_light_energy = 0.62
	world.environment = environment
	viewport.add_child(world)
	for info in [[Vector3(-24, -28, 0), Color(1.0, 0.96, 0.88), 0.65], [Vector3(12, 36, 0), Color(0.45, 0.8, 1.0), 0.2], [Vector3(-8, 168, 0), Color(0.35, 1.0, 0.95), 0.22]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = info[0]
		light.light_color = info[1]
		light.light_energy = info[2]
		viewport.add_child(light)
	avatar = Preview.new()
	viewport.add_child(avatar)


func setup(rect: Rect2, pixels_per_unit: float = 413.3333, camera_height: float = 0.78) -> void:
	position = rect.position
	size = rect.size
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = rect.size.x / pixels_per_unit
	camera.position = Vector3(0, camera_height, 4)
	camera.current = true
	viewport.add_child(camera)
	camera.look_at(Vector3(0, camera_height, 0), Vector3.UP)


func show_character(character: Dictionary, weapon: String = "") -> void:
	avatar.configure(str(character["class"]), int(character.body_type))
	avatar.apply_appearance(character, false)
	avatar.equip_weapon(weapon, false)
	set_active(true)


func set_active(value: bool) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if value else SubViewport.UPDATE_DISABLED
	avatar.set_active(value)
