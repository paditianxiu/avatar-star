from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\tools\export_character_models.py')
t=p.read_text(encoding='utf-8')
t=t.replace("positions[vertex_index] = rotate_z(positions[vertex_index], 0.14, -1.12 * amount)", "positions[vertex_index] = rotate_z(positions[vertex_index], 0.14, 1.05 * amount)")
t=t.replace("normals[vertex_index] = rotate_z(normals[vertex_index], 0.0, -1.12 * amount)", "normals[vertex_index] = rotate_z(normals[vertex_index], 0.0, 1.05 * amount)")
t=t.replace("positions[vertex_index] = rotate_z(positions[vertex_index], -0.14, 1.12 * amount)", "positions[vertex_index] = rotate_z(positions[vertex_index], -0.14, -1.05 * amount)")
t=t.replace("normals[vertex_index] = rotate_z(normals[vertex_index], 0.0, 1.12 * amount)", "normals[vertex_index] = rotate_z(normals[vertex_index], 0.0, -1.05 * amount)")
p.write_text(t,encoding='utf-8')

p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\avatar_preview.gd')
t=p.read_text(encoding='utf-8')
t=t.replace('\tcharacter_root.add_child(imported)\n\t_hide_imported_face_parts()', '\tcharacter_root.add_child(imported)\n\t_fix_garment_uvs()\n\t_hide_imported_face_parts()')
marker='func _hide_imported_face_parts() -> void:\n'
helper='''func _fix_garment_uvs() -> void:
	for layer_name in ["body_trousers", "body_shoes", "body_outerwear", "body_gloves"]:
		var layer := character_root.find_child(layer_name, true, false) as MeshInstance3D
		if not layer or not layer.mesh:
			continue
		var source := layer.mesh.surface_get_material(0)
		if source is StandardMaterial3D:
			var material := source.duplicate() as StandardMaterial3D
			material.uv1_scale = Vector3(1.0, -1.0, 1.0)
			material.uv1_offset = Vector3(0.0, 1.0, 0.0)
			layer.material_override = material


'''
t=t.replace(marker,helper+marker,1)
p.write_text(t,encoding='utf-8')
print('pose and uv fix updated')
