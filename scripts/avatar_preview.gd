extends Node3D

signal weapon_equipped(resource_name: String)

const MODEL_ROOT := "res://assets/models/%s/%s.gltf"
const CATALOG_PATH := "res://assets/models/catalog.json"
const MOTION_SCENE := "res://assets/models/animations/avatar_motion.gltf"
const WEAPON_CATALOG_PATH := "res://assets/models/weapons/catalog.json"
const GESTURE_LIBRARY := "res://assets/models/animations/gesture_motion.res"
const GameAudio = preload("res://scripts/game_audio.gd")

static var motion_library: AnimationLibrary
static var gesture_library: AnimationLibrary
static var face_patches: Dictionary = {}

var character_key := "guardian"
var headwear_variant := 0
var eye_variant := 0
var mouth_variant := 0
var accessory_variant := 0
var body_type := 1
var equipped_weapon := ""
var active_gesture := ""
var active := true

var visual_root: Node3D
var character_root: Node3D
var weapon_root: Node3D
var weapon_attachment: BoneAttachment3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var weapon_animation_player: AnimationPlayer
var face_root: Node3D
var eye_material: StandardMaterial3D
var mouth_material: StandardMaterial3D
var eye_left: MeshInstance3D
var eye_right: MeshInstance3D
var mouth_mesh: MeshInstance3D
var catalog: Dictionary = {}
var weapon_catalog: Dictionary = {}
var profile: Dictionary = {}
var model_tween: Tween
var weapon_audio: AudioStreamPlayer


func _ready() -> void:
	set_process(true)
	_ensure_structure()


func configure(next_key: String, next_body_type: int = 1) -> void:
	character_key = next_key
	body_type = clampi(next_body_type, 1, 2)
	if catalog.is_empty():
		catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	profile = catalog[character_key][body_type - 1]
	_ensure_structure()
	headwear_variant = 0
	eye_variant = 0
	mouth_variant = 0
	accessory_variant = 0
	_rebuild_character()
	_apply_all_variants(false)
	play_entrance()


func set_active(value: bool) -> void:
	active = value
	set_process(value)
	if not value and weapon_audio:
		weapon_audio.stop()
	if is_instance_valid(animation_player):
		animation_player.active = value
	if is_instance_valid(weapon_animation_player):
		weapon_animation_player.active = value


func set_headwear(index: int, animated: bool = true) -> void:
	headwear_variant = posmod(index, maxi(1, get_variant_count("headwear")))
	_apply_headwear()
	if animated:
		_pulse_model()


func set_eyes(index: int, animated: bool = true) -> void:
	eye_variant = posmod(index, maxi(1, get_variant_count("eyes")))
	_apply_eyes()
	if animated:
		_pulse_model()


func set_mouth(index: int, animated: bool = true) -> void:
	mouth_variant = posmod(index, maxi(1, get_variant_count("mouth")))
	_apply_mouth()
	if animated:
		_pulse_model()


func set_accessory(index: int, animated: bool = true) -> void:
	accessory_variant = posmod(index, maxi(1, get_variant_count("accessory")))
	_apply_accessory()
	if animated:
		_pulse_model()


func set_body_type(value: int, animated: bool = true) -> void:
	value = clampi(value, 1, 2)
	if body_type == value:
		return
	configure(character_key, value)
	if not animated:
		visual_root.scale = Vector3.ONE
		visual_root.rotation = Vector3.ZERO


func get_variant_count(key: String) -> int:
	return int(profile.get(key + "_count", 0))


func apply_appearance(values: Dictionary, animated: bool = true) -> void:
	set_headwear(int(values["headwear"]), false)
	set_eyes(int(values["eyes"]), false)
	set_mouth(int(values["mouth"]), false)
	set_accessory(int(values["accessory"]), false)
	if animated:
		_pulse_model()


func equip_weapon(resource_name: String, animated: bool = true) -> void:
	active_gesture = ""
	var changed := equipped_weapon != resource_name
	equipped_weapon = resource_name
	_build_weapon(resource_name, animated)
	if animated:
		if changed:
			play_weapon_switch()
		weapon_equipped.emit(resource_name)


func play_gesture(gesture_id: String) -> bool:
	if not active or not is_instance_valid(animation_player):
		return false
	if gesture_library == null:
		gesture_library = load(GESTURE_LIBRARY) as AnimationLibrary
	if gesture_library == null or not gesture_library.has_animation(gesture_id):
		return false
	if not animation_player.has_animation_library("gestures"):
		animation_player.add_animation_library("gestures", gesture_library)
	active_gesture = gesture_id
	if is_instance_valid(weapon_root):
		weapon_root.hide()
	if is_instance_valid(weapon_animation_player):
		weapon_animation_player.pause()
	animation_player.stop()
	animation_player.play("gestures/" + gesture_id, 0.12)
	animation_player.advance(0.0)
	return true


func stop_gesture() -> void:
	if active_gesture.is_empty():
		return
	active_gesture = ""
	if is_instance_valid(weapon_root):
		weapon_root.show()
	_play_weapon_motion(false)


func play_weapon_switch() -> void:
	if active and weapon_audio and not equipped_weapon.is_empty():
		GameAudio.play(weapon_audio, GameAudio.weapon_sound(equipped_weapon))


func play_entrance() -> void:
	if not visual_root:
		return
	visual_root.scale = Vector3(0.76, 0.76, 0.76)
	visual_root.rotation_degrees.y = -12.0
	if model_tween and model_tween.is_valid():
		model_tween.kill()
	model_tween = create_tween().set_parallel(true)
	model_tween.tween_property(visual_root, "scale", Vector3.ONE, 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	model_tween.tween_property(visual_root, "rotation_degrees:y", 0.0, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _ensure_structure() -> void:
	if visual_root:
		return
	visual_root = Node3D.new()
	visual_root.name = "AvatarVisual"
	add_child(visual_root)
	weapon_audio = AudioStreamPlayer.new()
	weapon_audio.bus = "Sound Effect"
	weapon_audio.volume_db = -10
	add_child(weapon_audio)


func _rebuild_character() -> void:
	active_gesture = ""
	if not visual_root:
		_ensure_structure()
	if model_tween and model_tween.is_valid():
		model_tween.kill()
	for child in visual_root.get_children():
		child.free()
	weapon_root = null
	weapon_attachment = null
	weapon_animation_player = null
	skeleton = null
	animation_player = null
	character_root = Node3D.new()
	character_root.name = "CharacterRoot"
	visual_root.add_child(character_root)

	var scene_path := MODEL_ROOT % [profile["model"], profile["model"]]
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("Unable to load avatar model: " + scene_path)
		return
	var imported := packed.instantiate() as Node3D
	imported.name = "ImportedAvatar"
	character_root.add_child(imported)
	_setup_animation(imported)
	_hide_imported_face_parts()
	_build_face_overlay()
	_build_weapon(equipped_weapon, false)
	set_active(active)


func _setup_animation(imported: Node3D) -> void:
	skeleton = imported.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		push_error("Avatar has no original skeleton")
		return
	if motion_library == null:
		var motion = (load(MOTION_SCENE) as PackedScene).instantiate()
		var source := motion.find_child("AnimationPlayer", true, false) as AnimationPlayer
		motion_library = source.get_animation_library("").duplicate(true) as AnimationLibrary
		for clip in motion_library.get_animation_list():
			motion_library.get_animation(clip).loop_mode = Animation.LOOP_NONE if clip.ends_with("_equip") else Animation.LOOP_LINEAR
		motion.free()
	animation_player = AnimationPlayer.new()
	animation_player.name = "AvatarAnimationPlayer"
	imported.add_child(animation_player)
	animation_player.add_animation_library("", motion_library)
	animation_player.animation_finished.connect(_on_animation_finished)
	animation_player.play("idle")
	animation_player.advance(0.0)


func _on_animation_finished(clip: StringName) -> void:
	if not active_gesture.is_empty() and clip == "gestures/" + active_gesture:
		stop_gesture()
		return
	if not equipped_weapon.is_empty() and clip == _weapon_motion_key() + "_equip":
		_play_weapon_motion(false)


func _weapon_motion_key() -> String:
	return str(weapon_catalog.get(equipped_weapon, {}).get("motion_key", equipped_weapon))


func _play_weapon_motion(equipping: bool) -> void:
	if not is_instance_valid(animation_player):
		return
	var clip := "idle" if equipped_weapon.is_empty() else _weapon_motion_key() + ("_equip" if equipping else "_hold")
	# Paired shield tracks already contain both absolute hand poses. Start both
	# rigs together, without blending the avatar from a previous weapon's grip.
	var blend := 0.0 if is_instance_valid(weapon_attachment) and weapon_attachment.bone_name == "root" else 0.18
	animation_player.play(clip, blend)
	animation_player.advance(0.0)
	if is_instance_valid(weapon_animation_player):
		weapon_animation_player.play("equip" if equipping and weapon_animation_player.has_animation("equip") else "hold", blend)
		weapon_animation_player.advance(0.0)


func _apply_all_variants(animated: bool) -> void:
	_apply_headwear()
	_apply_eyes()
	_apply_mouth()
	_apply_accessory()
	if animated:
		_pulse_model()


func _apply_headwear() -> void:
	for variant in range(4):
		_set_variant_visible("hair_%d" % variant, variant == headwear_variant and character_key != "biochemist")
		_set_variant_visible("headwear_%d" % variant, variant == headwear_variant and character_key == "biochemist")


func _apply_eyes() -> void:
	if not eye_material:
		return
	face_root.visible = get_variant_count("eyes") > 0
	var names: Array = profile["eyes"]
	eye_material.albedo_texture = load("res://assets/face/%s_eye.png" % names[eye_variant])


func _apply_mouth() -> void:
	if not mouth_material:
		return
	var names: Array = profile["mouths"]
	mouth_material.albedo_texture = load("res://assets/face/%s_mouth.png" % names[mouth_variant])


func _apply_accessory() -> void:
	for node in character_root.find_children("accessory_*", "MeshInstance3D", true, false):
		var variant := int(str(node.name).get_slice("_", 1))
		node.visible = variant == accessory_variant
		node.scale = Vector3.ONE if node.visible else Vector3.ZERO


func _set_variant_visible(node_name: String, visible: bool) -> void:
	var node := character_root.find_child(node_name, true, false) as Node3D
	if node:
		node.visible = visible
		node.scale = Vector3.ONE if visible else Vector3.ZERO


func _pulse_model() -> void:
	if not character_root:
		return
	if model_tween and model_tween.is_valid():
		model_tween.kill()
	visual_root.scale = Vector3.ONE * 1.018
	visual_root.rotation = Vector3.ZERO
	model_tween = create_tween()
	model_tween.tween_property(visual_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hide_imported_face_parts() -> void:
	for node in character_root.find_children("eyes_*", "MeshInstance3D", true, false):
		node.visible = false
		node.scale = Vector3.ZERO
	for node in character_root.find_children("mouth_*", "MeshInstance3D", true, false):
		node.visible = false
		node.scale = Vector3.ZERO


func _build_face_overlay() -> void:
	face_root = Node3D.new()
	face_root.name = "FaceOverlay"
	var attachment := BoneAttachment3D.new()
	attachment.name = "FaceAttachment"
	attachment.bone_name = "head"
	skeleton.add_child(attachment)
	attachment.add_child(face_root)
	# Face quads were authored in the original model coordinates.
	face_root.transform = skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse()
	var names: Dictionary = profile
	eye_material = _face_material("res://assets/face/%s_eye.png" % names["eyes"][eye_variant], Color.WHITE)
	eye_left = _add_face_patch(Vector3(-0.095, 1.005, 0.266), Vector2(0.192, 0.136), eye_material)
	eye_right = _add_face_patch(Vector3(0.095, 1.005, 0.266), Vector2(0.192, 0.136), eye_material, true)
	mouth_material = _face_material("res://assets/face/%s_mouth.png" % names["mouths"][mouth_variant], Color("#6b4b45"))
	mouth_mesh = _add_face_patch(Vector3(0.0, 0.875, 0.23), Vector2(0.15, 0.052), mouth_material)
	_sphere(face_root, Vector3(0, 0.932, 0.253), Vector3(0.006, 0.012, 0.006), _solid(Color("#8a4039"), 0.0))


func _face_material(path: String, tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.albedo_color = tint
	material.albedo_texture = load(path)
	material.render_priority = 2
	return material


func _add_face_patch(center: Vector3, patch_size: Vector2, material: Material, mirrored: bool = false) -> MeshInstance3D:
	var key := str(center)
	if not face_patches.has(key):
		var head := character_root.find_child("head_skin", true, false) as MeshInstance3D
		var source := head.mesh.surface_get_arrays(0)
		var head_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		var head_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
		var vertices := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		const COLUMNS := 16
		const ROWS := 10
		# Project onto the original head surface so large head turns cannot
		# expose a flat eye/mouth card beyond the side of the face.
		for row in range(ROWS + 1):
			for column in range(COLUMNS + 1):
				var uv := Vector2(float(column) / COLUMNS, float(row) / ROWS)
				var point := center + Vector3((uv.x - 0.5) * patch_size.x, (0.5 - uv.y) * patch_size.y, 0)
				var depth := -INF
				for index in range(0, head_indices.size(), 3):
					var a := head_vertices[head_indices[index]]
					var b := head_vertices[head_indices[index + 1]]
					var c := head_vertices[head_indices[index + 2]]
					var denominator := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
					if absf(denominator) < 0.00000001:
						continue
					var weight_a := ((b.y - c.y) * (point.x - c.x) + (c.x - b.x) * (point.y - c.y)) / denominator
					var weight_b := ((c.y - a.y) * (point.x - c.x) + (a.x - c.x) * (point.y - c.y)) / denominator
					var weight_c := 1.0 - weight_a - weight_b
					if minf(weight_a, minf(weight_b, weight_c)) >= -0.00001:
						depth = maxf(depth, a.z * weight_a + b.z * weight_b + c.z * weight_c)
				if is_finite(depth):
					point.z = depth + 0.0015
				vertices.append(point - center)
				uvs.append(Vector2(1.0 - uv.x if mirrored else uv.x, uv.y))
		for row in range(ROWS):
			for column in range(COLUMNS):
				var first := row * (COLUMNS + 1) + column
				indices.append_array(PackedInt32Array([first, first + 1, first + COLUMNS + 1, first + 1, first + COLUMNS + 2, first + COLUMNS + 1]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var patch := ArrayMesh.new()
		patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		face_patches[key] = patch
	var instance := MeshInstance3D.new()
	instance.mesh = face_patches[key]
	instance.position = center
	instance.material_override = material
	face_root.add_child(instance)
	return instance


func _build_weapon(resource_name: String, animated: bool = false) -> void:
	if not is_instance_valid(skeleton):
		return
	if is_instance_valid(weapon_attachment):
		weapon_attachment.free()
	weapon_root = null
	weapon_attachment = null
	weapon_animation_player = null
	if resource_name.is_empty():
		_play_weapon_motion(false)
		return
	if weapon_catalog.is_empty():
		weapon_catalog = JSON.parse_string(FileAccess.get_file_as_string(WEAPON_CATALOG_PATH))
	if not weapon_catalog.has(resource_name):
		push_error("Unknown original weapon: " + resource_name)
		return
	var info: Dictionary = weapon_catalog[resource_name]
	var packed := load(str(info["scene"])) as PackedScene
	if packed == null:
		push_error("Unable to load original weapon: " + resource_name)
		return
	weapon_attachment = BoneAttachment3D.new()
	weapon_attachment.name = "WeaponAttachment"
	weapon_attachment.bone_name = str(info["socket"])
	skeleton.add_child(weapon_attachment)
	weapon_root = packed.instantiate() as Node3D
	weapon_root.name = "EquippedWeapon"
	weapon_root.set_meta("source_scene", info["scene"])
	weapon_root.set_meta("source_meshes", info["source_meshes"])
	weapon_attachment.add_child(weapon_root)
	weapon_animation_player = weapon_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if weapon_animation_player:
		var library := weapon_animation_player.get_animation_library("").duplicate(true) as AnimationLibrary
		weapon_animation_player.remove_animation_library("")
		weapon_animation_player.add_animation_library("", library)
		if library.has_animation("hold"):
			library.get_animation("hold").loop_mode = Animation.LOOP_LINEAR
	_play_weapon_motion(animated)
	set_active(active)


func _solid(color: Color, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.55
	return material


func _mesh(parent: Node3D, mesh_resource: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh_resource
	instance.position = position
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _sphere(parent: Node3D, position: Vector3, scale_value: Vector3, material: Material) -> MeshInstance3D:
	var mesh_resource := SphereMesh.new()
	mesh_resource.radius = 0.5
	mesh_resource.height = 1.0
	mesh_resource.radial_segments = 24
	mesh_resource.rings = 12
	var instance := _mesh(parent, mesh_resource, position, material)
	instance.scale = scale_value
	return instance


