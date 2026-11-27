from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\avatar_preview.gd')
t=p.read_text(encoding='utf-8')
# Insert face data and state after MODEL_ROOT.
marker='const IDLE_BOB := 0.008\n'
face_const='''const IDLE_BOB := 0.008
const FACE_LOOKS := {
	"guardian": {
		"eyes": ["guardman", "guardwoman", "femalecommandos", "heavyman"],
		"mouths": ["guardman", "guardwoman", "femalecommandos", "heavyman"],
	},
	"assassin": {
		"eyes": ["femalecommandos", "nvhaidao", "guardwoman", "guardman"],
		"mouths": ["femalecommandos", "nvhaidao", "guardwoman", "guardman"],
	},
	"gunner": {
		"eyes": ["heavyman", "malecommandos", "heiren", "guardman"],
		"mouths": ["heavyman", "malecommandos", "heiren", "guardman"],
	},
	"biochemist": {
		"eyes": ["heiyansheshou", "nvjing", "jieke", "guardman"],
		"mouths": ["heiyansheshou", "nvjing", "jieke", "guardman"],
	},
}
'''
t=t.replace(marker,face_const,1)
t=t.replace('var weapon_root: Node3D\n', 'var weapon_root: Node3D\nvar face_root: Node3D\nvar eye_material: StandardMaterial3D\nvar mouth_material: StandardMaterial3D\nvar eye_left: MeshInstance3D\nvar eye_right: MeshInstance3D\nvar mouth_mesh: MeshInstance3D\n')
# Build face after imported model.
t=t.replace('\tcharacter_root.add_child(imported)\n\t_add_ground_glow()', '\tcharacter_root.add_child(imported)\n\t_hide_imported_face_parts()\n\t_build_face_overlay()\n\t_add_ground_glow()')
# Replace eye and mouth application.
old_eyes='''func _apply_eyes() -> void:
	for variant in range(4):
		_set_variant_visible("eyes_%d_eye_l" % variant, variant == eye_variant)
		_set_variant_visible("eyes_%d_eye_r" % variant, variant == eye_variant)
'''
new_eyes='''func _apply_eyes() -> void:
	if not eye_material:
		return
	var names: Array = FACE_LOOKS[character_key]["eyes"]
	eye_material.albedo_texture = load("res://assets/face/%s_eye.png" % names[eye_variant])
'''
t=t.replace(old_eyes,new_eyes)
old_mouth='''func _apply_mouth() -> void:
	for variant in range(4):
		_set_variant_visible("mouth_%d" % variant, variant == mouth_variant)
'''
new_mouth='''func _apply_mouth() -> void:
	if not mouth_material:
		return
	var names: Array = FACE_LOOKS[character_key]["mouths"]
	mouth_material.albedo_texture = load("res://assets/face/%s_mouth.png" % names[mouth_variant])
'''
t=t.replace(old_mouth,new_mouth)
# Insert face helpers before _add_ground_glow.
marker2='func _add_ground_glow() -> void:\n'
face_helpers='''func _hide_imported_face_parts() -> void:
	for node in character_root.find_children("eyes_*", "MeshInstance3D", true, false):
		node.visible = false
		node.scale = Vector3.ZERO
	for node in character_root.find_children("mouth_*", "MeshInstance3D", true, false):
		node.visible = false
		node.scale = Vector3.ZERO


func _build_face_overlay() -> void:
	face_root = Node3D.new()
	face_root.name = "FaceOverlay"
	character_root.add_child(face_root)
	var names: Dictionary = FACE_LOOKS[character_key]
	eye_material = _face_material("res://assets/face/%s_eye.png" % names["eyes"][eye_variant], Color.WHITE)
	eye_left = _add_quad(face_root, Vector3(-0.095, 1.075, 0.266), Vector2(0.192, 0.136), eye_material)
	eye_right = _add_quad(face_root, Vector3(0.095, 1.075, 0.266), Vector2(0.192, 0.136), eye_material)
	eye_right.scale.x = -eye_right.scale.x
	mouth_material = _face_material("res://assets/face/%s_mouth.png" % names["mouths"][mouth_variant], Color("#6b4b45"))
	mouth_mesh = _add_quad(face_root, Vector3(0.0, 0.962, 0.27), Vector2(0.15, 0.052), mouth_material)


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


func _add_quad(parent: Node3D, position: Vector3, quad_size: Vector2, material: Material) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = quad_size
	var instance := MeshInstance3D.new()
	instance.mesh = quad
	instance.position = position
	instance.material_override = material
	parent.add_child(instance)
	return instance


'''
t=t.replace(marker2,face_helpers+marker2,1)
p.write_text(t,encoding='utf-8')
print('face overlay added')
