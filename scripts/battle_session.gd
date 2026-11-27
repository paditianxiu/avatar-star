extends Node3D

signal leave_requested
signal lobby_requested
signal loaded
signal melee_stage_started(stage: int, weapon_id: String)

const Player = preload("res://scripts/battle_player.gd")
const Hud = preload("res://scripts/battle_hud.gd")
const GameAudio = preload("res://scripts/game_audio.gd")
const Loading = preload("res://scripts/battle_loading.gd")
const DAMAGE := {"smg": 24, "shotgun": 65, "bow": 90, "pistol": 40, "sniperrifle": 140, "machinegun": 28, "rpg": 150, "grenadelauncher": 120, "crossbow": 80, "sprayer": 22, "grenade": 130, "knives": 85, "shield": 60, "stick": 70}
const MAGAZINES := {"smg": 35, "shotgun": 8, "bow": 12, "pistol": 12, "sniperrifle": 5, "machinegun": 80, "rpg": 1, "grenadelauncher": 6, "crossbow": 12, "sprayer": 40, "grenade": 5}
const RATES := {"smg": 0.10, "shotgun": 0.7, "bow": 0.75, "pistol": 0.28, "sniperrifle": 1.1, "machinegun": 0.09, "rpg": 0.9, "grenadelauncher": 0.65, "crossbow": 0.8, "sprayer": 0.10, "grenade": 0.8}
const SOUNDS := {"smg": "smg_fire_mono_4.wav", "shotgun": "shotgun_fire_mono.wav", "bow": "bow_fire_b.wav", "pistol": "pistol_2.wav", "sniperrifle": "sniper_fire.wav", "machinegun": "machine_fire_mono.wav", "rpg": "rocket_2.wav", "grenade": "grenade_2.wav", "knives": "knife_2.wav", "shield": "shield_fire_pt1.wav", "crossbow": "sb-at_crossbow-fire.wav", "grenadelauncher": "sb-at_grenlauncher-fire.wav", "sprayer": "sb-at_sprayer-fire_sq1.wav"}

var map_data: Dictionary = {}
var options: Dictionary = {}
var character: Dictionary = {}
var equipment: Array = []
var skill_shortcuts: Array = []
var player: CharacterBody3D
var hud: Control
var world: Node3D
var paused := false
var running := false
var active_slot := 0
var ammo: Array[int] = []
var cooldown := 0.0
var reload_times: Array[float] = []
var reload_durations: Array[float] = []
var reload_players: Array[AudioStreamPlayer] = []
var reload_animation_slot := -1
var reload_time: float:
	get:
		return reload_times[active_slot] if active_slot < reload_times.size() else 0.0
var reload_duration: float:
	get:
		return reload_durations[active_slot] if active_slot < reload_durations.size() else 1.7
var health := 2300
var hits := 0
var elapsed := 0.0
var spawn_point := Vector3.ZERO
var collision_count := 0
var projectiles: Array[Dictionary] = []
var melee_timing: Dictionary = {}
var melee_stage := 0
var melee_next_stage := 1
var melee_hit_pending := false
var melee_hit_time := 0.0
var melee_damage := 0
var shot_audio: AudioStreamPlayer
var reload_audio: AudioStreamPlayer
var ambience_audio: AudioStreamPlayer
var shots_fired := 0
var loading_screen: Control
var geometry_frame_started := 0
var geometry_prepared := 0
var geometry_total := 0
var geometry_progress_start := 0.0
var geometry_progress_span := 0.0


func start(data: Dictionary, config: Dictionary, weapons: Array, shortcuts: Array = []) -> void:
	character = data.duplicate(true)
	options = config.duplicate(true)
	equipment = weapons.duplicate(true)
	skill_shortcuts = shortcuts.duplicate(true)
	melee_timing = JSON.parse_string(FileAccess.get_file_as_string("res://assets/battle/melee_timing.json"))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/battle/maps.json"))
	map_data = catalog[options.map.id]
	var loading_layer := CanvasLayer.new()
	loading_layer.layer = 20
	add_child(loading_layer)
	loading_screen = Loading.new()
	loading_layer.add_child(loading_screen)
	await get_tree().process_frame
	await get_tree().process_frame
	world = Node3D.new()
	world.name = "OriginalMap"
	add_child(world)
	# Read map resources on worker threads, then build collision in bounded
	# main-thread batches so the original runner keeps moving during loading.
	for path in map_data.scenes:
		if ResourceLoader.load_threaded_request(path) != OK:
			push_error("Unable to request map scene: " + str(path))
			leave_requested.emit()
			return
	var scene_count: int = map_data.scenes.size()
	for index in range(scene_count):
		var path: String = map_data.scenes[index]
		var packed: PackedScene = await _load_map_scene(path, index, scene_count)
		if packed == null:
			leave_requested.emit()
			return
		var model := packed.instantiate()
		world.add_child(model)
		geometry_total = _count_meshes(model)
		geometry_prepared = 0
		geometry_progress_start = 0.06 + 0.7 * (index + 0.45) / scene_count
		geometry_progress_span = 0.7 * 0.55 / scene_count
		geometry_frame_started = Time.get_ticks_usec()
		await _prepare_geometry(model)
		loading_screen.set_progress(0.06 + 0.7 * (index + 1.0) / scene_count)
		await get_tree().process_frame
	_build_environment()
	player = Player.new()
	player.name = "LocalPlayer"
	add_child(player)
	player.avatar.prepare(character)
	loading_screen.set_progress(0.82)
	await get_tree().process_frame
	for item in equipment:
		ammo.append(int(MAGAZINES.get(item.family, 1)))
		reload_times.append(0.0)
		reload_durations.append(1.7)
	player.fire_requested.connect(attack)
	player.fire_released.connect(_release_melee)
	player.reload_requested.connect(reload_weapon)
	player.slot_requested.connect(select_weapon)
	player.avatar.set_weapon(equipment[0].id)
	loading_screen.set_progress(0.9)
	await get_tree().process_frame
	shot_audio = AudioStreamPlayer.new()
	shot_audio.bus = "Sound Effect"
	shot_audio.volume_db = -12
	add_child(shot_audio)
	for item in equipment:
		var audio := AudioStreamPlayer.new()
		audio.bus = "Sound Effect"
		audio.volume_db = -11
		add_child(audio)
		reload_players.append(audio)
	reload_audio = reload_players[active_slot]
	ambience_audio = AudioStreamPlayer.new()
	ambience_audio.bus = "Ambience"
	ambience_audio.volume_db = -12
	add_child(ambience_audio)
	var ambience: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/map_ambience.json"))
	if ambience.has(options.map.id):
		ambience_audio.stream = GameAudio.looped_stream(ambience[options.map.id])
		ambience_audio.play()
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)
	hud = Hud.new()
	hud.session = self
	canvas.add_child(hud)
	hud.resume_requested.connect(func(): set_paused(false))
	hud.leave_requested.connect(_leave)
	hud.lobby_requested.connect(func(): _leave(true))
	await get_tree().physics_frame
	await get_tree().physics_frame
	spawn_point = _find_spawn()
	player.global_position = spawn_point
	# Look toward the map center from the selected walkable starting point.
	player.yaw = atan2(spawn_point.x, spawn_point.z)
	player._update_look()
	loading_screen.set_progress(1.0)
	await loading_screen.finish()
	loading_layer.queue_free()
	loading_screen = null
	running = true
	player.enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	loaded.emit()


func _load_map_scene(path: String, index: int, count: int) -> PackedScene:
	var resource_progress: Array = []
	while true:
		var status := ResourceLoader.load_threaded_get_status(path, resource_progress)
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("Unable to load map scene: " + path)
			return null
		loading_screen.set_progress(0.06 + 0.7 * (index + 0.45 * float(resource_progress[0])) / count)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			return ResourceLoader.load_threaded_get(path) as PackedScene
		await get_tree().process_frame
	return null


func _count_meshes(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child in node.get_children():
		count += _count_meshes(child)
	return count


func _prepare_geometry(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		var hidden := str(node.name).begins_with("Collision_")
		var decoration := str(node.name).begins_with("Sky_") or str(node.name).begins_with("Foliage_")
		node.visible = not hidden
		if not decoration:
			var shape: ConcavePolygonShape3D = node.mesh.create_trimesh_shape()
			var has_triangle := false
			if shape:
				var faces := shape.get_faces()
				for i in range(0, faces.size(), 3):
					if (faces[i+1] - faces[i]).cross(faces[i+2] - faces[i]).length_squared() > 0.00000001:
						has_triangle = true
						break
			if shape and has_triangle:
				shape.backface_collision = true
				var body := StaticBody3D.new()
				body.collision_layer = 1
				body.collision_mask = 0
				var collider := CollisionShape3D.new()
				collider.shape = shape
				body.add_child(collider)
				node.add_child(body)
				collision_count += 1
		geometry_prepared += 1
		loading_screen.set_progress(geometry_progress_start + geometry_progress_span * geometry_prepared / maxi(1, geometry_total))
		if Time.get_ticks_usec() - geometry_frame_started > 6000:
			await get_tree().process_frame
			geometry_frame_started = Time.get_ticks_usec()
		return
	for child in node.get_children():
		await _prepare_geometry(child)


func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#387faa")
	sky_material.sky_horizon_color = Color("#c2d9d8")
	sky_material.ground_horizon_color = Color("#c2d9d8")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e5edf3")
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var env := WorldEnvironment.new()
	env.environment = environment
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0cf")
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90
	add_child(sun)
	var direction := Vector3(map_data.sun[0], map_data.sun[1], map_data.sun[2])
	sun.look_at(-direction)


func ray(from: Vector3, to: Vector3, mask: int = 5) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	query.hit_back_faces = true
	if player:
		query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func _find_spawn() -> Vector3:
	var camera := Vector3(map_data.camera[0], map_data.camera[1], map_data.camera[2])
	# Search source camera vicinity for a walkable surface and capsule clearance.
	for radius in [0.0, 2.0, 4.0, 8.0, 12.0, 20.0, 32.0]:
		for step in range(16):
			var point: Vector3 = camera + Vector3(cos(step * TAU / 16), 0, sin(step * TAU / 16)) * radius
			var hit := ray(Vector3(point.x, camera.y + 1, point.z), Vector3(point.x, -50, point.z), 1)
			if hit.is_empty() or hit.normal.y < 0.7:
				continue
			var candidate: Vector3 = hit.position + Vector3.UP * 0.06
			if _in_dead_zone(candidate):
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = player.get_child(0).shape
			query.transform = Transform3D(Basis.IDENTITY, candidate + Vector3.UP * 0.575)
			query.collision_mask = 1
			if get_world_3d().direct_space_state.intersect_shape(query).is_empty():
				return candidate
	push_error("No walkable spawn in " + str(map_data.name))
	return camera + Vector3.UP * 2


func _in_dead_zone(point: Vector3) -> bool:
	for bounds in map_data.dead_zones:
		var low := Vector3(bounds[0], bounds[1], bounds[2])
		var high := Vector3(bounds[3], bounds[4], bounds[5])
		if AABB(low, high - low).has_point(point):
			return true
	return false


func _input(event: InputEvent) -> void:
	if running and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if paused:
			hud.pause_panel.handle_escape()
		else:
			set_paused(true)
		get_viewport().set_input_as_handled()


func set_paused(value: bool) -> void:
	paused = value
	player.enabled = not value
	if value:
		player.release_attack()
	player.avatar.set_active(not value)
	shot_audio.stream_paused = value
	for audio in reload_players:
		audio.stream_paused = value
	ambience_audio.stream_paused = value
	hud.set_pause_visible(value)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and not paused:
		set_paused(true)


func _physics_process(delta: float) -> void:
	if not running or paused:
		return
	elapsed += delta
	cooldown = maxf(0, cooldown - delta)
	if melee_hit_pending:
		melee_hit_time -= delta
		if melee_hit_time <= 0.0:
			melee_hit_pending = false
			_melee_hit()
	if cooldown <= 0.0 and not player.attack_held:
		melee_stage = 0
		melee_next_stage = 1
	for slot in range(reload_times.size()):
		if reload_times[slot] <= 0.0:
			continue
		reload_times[slot] = maxf(0.0, reload_times[slot] - delta)
		if reload_times[slot] <= 0.0:
			ammo[slot] = int(MAGAZINES.get(equipment[slot].family, 1))
			reload_players[slot].stop()
			if slot == active_slot:
				reload_animation_slot = -1
	if reload_time > 0.0:
		_sync_reload_animation()
	elif not is_melee() and ammo[active_slot] <= 0 and cooldown <= 0.0:
		reload_weapon()
	if player.global_position.y < -35 or _in_dead_zone(player.global_position + Vector3.UP * 0.4):
		player.global_position = spawn_point
		player.velocity = Vector3.ZERO
		_cancel_reload()
		_cancel_melee()
		player.release_attack()
		ammo[active_slot] = int(MAGAZINES.get(equipment[active_slot].family, 1))
		hud.message("已返回出生位置")
	_update_projectiles(delta)


func is_melee() -> bool:
	return not equipment.is_empty() and equipment[active_slot].family in ["knives", "shield", "stick"]


func select_weapon(slot: int) -> void:
	if not running or paused:
		return
	if slot < 0:
		slot = posmod(active_slot + (-1 if slot == -1 else 1), equipment.size())
	if slot >= equipment.size() or slot == active_slot:
		return
	active_slot = slot
	reload_audio = reload_players[slot]
	reload_animation_slot = -1
	_cancel_melee()
	player.avatar.set_weapon(equipment[slot].id, true)
	cooldown = maxf(0.25, player.avatar.combat_action_time)
	player.avatar.play_weapon_switch()


func reload_weapon() -> void:
	if not running or paused or is_melee() or reload_time > 0 or player.avatar.is_switching():
		return
	if ammo[active_slot] >= int(MAGAZINES.get(equipment[active_slot].family, 1)):
		return
	reload_durations[active_slot] = maxf(0.25, player.avatar.clip_duration("reload", 1.7))
	reload_times[active_slot] = reload_duration
	reload_animation_slot = active_slot
	player.avatar.action("reload", reload_time)
	GameAudio.play(reload_audio, GameAudio.weapon_sound(equipment[active_slot].id, "reload"))


func reload_progress() -> float:
	return clampf(1.0 - reload_time / maxf(0.01, reload_duration), 0.0, 1.0)


func _sync_reload_animation() -> void:
	if reload_animation_slot == active_slot or player.avatar.is_switching():
		return
	reload_animation_slot = active_slot
	player.avatar.resume_action("reload", reload_duration - reload_time, reload_time)


func _cancel_reload() -> void:
	reload_animation_slot = -1
	for slot in range(reload_times.size()):
		reload_times[slot] = 0.0
		reload_players[slot].stop()


func attack() -> void:
	if not running or paused or cooldown > 0 or reload_time > 0 or player.avatar.is_switching():
		return
	var family := str(equipment[active_slot].family)
	if is_melee():
		_begin_melee()
		return
	if not is_melee() and ammo[active_slot] <= 0:
		reload_weapon()
		return
	cooldown = float(RATES.get(family, 0.6))
	shots_fired += 1
	player.avatar.action("shoot", minf(cooldown, 0.42))
	if not is_melee():
		ammo[active_slot] -= 1
	var sound := "res://assets/battle/" + str(SOUNDS.get(family, "knife_2.wav"))
	if ResourceLoader.exists(sound):
		shot_audio.stream = load(sound)
		shot_audio.play()
	var aim_point := _aim_point()
	var muzzle := _muzzle_position()
	var direction: Vector3 = (aim_point - muzzle).normalized()
	if family in ["rpg", "grenadelauncher", "grenade"]:
		var projectile := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.09
		sphere.height = 0.18
		projectile.mesh = sphere
		projectile.material_override = _effect_material(Color("#ffb338"))
		add_child(projectile)
		projectile.global_position = muzzle
		projectiles.append({"node": projectile, "velocity": direction * (35 if family == "rpg" else 16) + Vector3.UP * (3 if family == "grenade" else 0), "gravity": 0 if family == "rpg" else 9.8, "life": 3.0, "damage": weapon_damage(120)})
	else:
		var bullet_hit := ray(muzzle, aim_point)
		var endpoint: Vector3 = aim_point if bullet_hit.is_empty() else bullet_hit.position
		_tracer(muzzle, endpoint)
		if not bullet_hit.is_empty():
			_hit(bullet_hit, weapon_damage())


func weapon_damage(fallback: int = 30) -> int:
	var weapon: Dictionary = equipment[active_slot]
	var level := clampi(int(weapon.get("enhance_level", 0)), 0, 20)
	return roundi(float(DAMAGE.get(weapon.family, fallback)) * (1.0 + level * 0.05))


func _aim_point() -> Vector3:
	var origin: Vector3 = player.camera.global_position
	var aim_point: Vector3 = origin - player.camera.global_basis.z * 150
	var camera_hit := ray(origin, aim_point)
	return aim_point if camera_hit.is_empty() else camera_hit.position


func _begin_melee() -> void:
	melee_stage = melee_next_stage
	melee_next_stage = melee_stage % 3 + 1
	var clip := "melee_%d" % melee_stage
	var duration: float = player.avatar.clip_duration(clip)
	cooldown = duration
	player.avatar.action(clip, duration)
	var weapon: Dictionary = equipment[active_slot]
	var timing: Array = melee_timing.get(weapon.id, [duration * 0.6, duration * 0.6, duration * 0.6])
	melee_hit_time = clampf(float(timing[melee_stage - 1]), 0.04, duration * 0.85)
	melee_hit_pending = true
	melee_damage = roundi(weapon_damage(70) * [1.0, 1.15, 1.45][melee_stage - 1])
	shots_fired += 1
	var sound := "knife_2.wav"
	if weapon.family == "shield":
		sound = ["shield_fire_pt1.wav", "shield_fire_pt2.wav", "shield_fire_pt3_2.wav"][melee_stage - 1]
	GameAudio.play(shot_audio, "res://assets/battle/" + sound)
	melee_stage_started.emit(melee_stage, str(weapon.id))


func _melee_hit() -> void:
	var origin: Vector3 = player.global_position + Vector3.UP * 0.9
	var direction := (_aim_point() - origin).normalized()
	var hit := ray(origin, origin + direction * 2.2)
	if not hit.is_empty():
		_hit(hit, melee_damage)


func _release_melee() -> void:
	# Releasing completes the current strike, but does not queue another stage.
	melee_next_stage = 1


func _cancel_melee() -> void:
	melee_stage = 0
	melee_next_stage = 1
	melee_hit_pending = false
	melee_hit_time = 0.0


func _muzzle_position() -> Vector3:
	var weapon: Node3D = player.avatar.weapon_root
	if is_instance_valid(weapon):
		var rig := weapon.find_child("Skeleton3D", true, false) as Skeleton3D
		if rig:
			var bone := rig.find_bone("Gun_Fire")
			if bone >= 0:
				return rig.global_transform * rig.get_bone_global_pose(bone).origin
	return player.global_position + Vector3.UP * 0.85 - player.pivot.global_basis.z * 0.55


func _hit(result: Dictionary, damage: int) -> void:
	_spark(result.position, 0.065, Color("#ffe1a2"))
	var target: Object = result.collider
	if target == null or not target.has_meta("health"):
		return
	hits += 1
	hud.hit_time = 0.16
	var remaining := maxi(0, int(target.get_meta("health")) - damage)
	hud.message("击倒" if remaining <= 0 else "命中 -%d" % damage)
	target.set_meta("health", remaining)


func _effect_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


func _tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.01:
		return
	var line := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.012
	mesh.bottom_radius = 0.006
	mesh.height = length
	mesh.radial_segments = 6
	line.mesh = mesh
	line.material_override = _effect_material(Color("#ffe899"))
	add_child(line)
	line.global_position = (from + to) * 0.5
	line.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	get_tree().create_timer(0.055).timeout.connect(line.queue_free)
	_spark(from, 0.09, Color("#ffcf66"))


func _spark(point: Vector3, radius: float, color: Color) -> void:
	var effect := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2
	effect.mesh = sphere
	effect.material_override = _effect_material(color)
	add_child(effect)
	effect.global_position = point
	var tween := create_tween()
	tween.tween_property(effect, "scale", Vector3.ONE * 0.05, 0.18)
	tween.tween_callback(effect.queue_free)


func _update_projectiles(delta: float) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var data := projectiles[index]
		var projectile: MeshInstance3D = data.node
		data.velocity.y -= float(data.gravity) * delta
		var next: Vector3 = projectile.global_position + data.velocity * delta
		var result := ray(projectile.global_position, next)
		data.life -= delta
		if not result.is_empty() or data.life <= 0:
			var point: Vector3 = result.position if not result.is_empty() else next
			_spark(point, 1.2, Color("#ff9f47"))
			for target in get_tree().get_nodes_in_group("battle_damageable"):
				if not target is Node3D or not is_ancestor_of(target):
					continue
				var target_point: Vector3 = target.global_position + Vector3.UP
				if point.distance_to(target_point) < 3.5:
					var hit := ray(point + (target_point - point).normalized() * 0.08, target_point)
					if not hit.is_empty() and hit.collider == target:
						_hit(hit, data.damage)
			projectile.queue_free()
			projectiles.remove_at(index)
		else:
			projectile.global_position = next


func _leave(to_lobby: bool = false) -> void:
	running = false
	player.enabled = false
	player.release_attack()
	_cancel_reload()
	_cancel_melee()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if to_lobby:
		lobby_requested.emit()
	else:
		leave_requested.emit()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
