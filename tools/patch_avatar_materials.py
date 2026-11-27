from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\avatar_preview.gd')
t=p.read_text(encoding='utf-8')
replacements=[
('func _add_box(parent: Node3D, size: Vector3, position: Vector3, color: Color, node_name: String, metallic: float = 0.1) -> MeshInstance3D:', 'func _add_box(parent: Node3D, size: Vector3, position: Vector3, color_or_material: Variant, node_name: String, metallic: float = 0.1) -> MeshInstance3D:'),
('return _add_mesh(parent, mesh, position, _solid_material(color, metallic), node_name)', 'return _add_mesh(parent, mesh, position, _resolve_material(color_or_material, metallic), node_name)'),
('func _add_sphere(parent: Node3D, position: Vector3, scale_value: Vector3, color: Color, node_name: String, metallic: float = 0.05) -> MeshInstance3D:', 'func _add_sphere(parent: Node3D, position: Vector3, scale_value: Vector3, color_or_material: Variant, node_name: String, metallic: float = 0.05) -> MeshInstance3D:'),
('var instance := _add_mesh(parent, mesh, position, _solid_material(color, metallic), node_name)\n\tinstance.scale = scale_value', 'var instance := _add_mesh(parent, mesh, position, _resolve_material(color_or_material, metallic), node_name)\n\tinstance.scale = scale_value'),
('func _add_capsule(parent: Node3D, position: Vector3, radius: float, height: float, color: Color, node_name: String, metallic: float = 0.05) -> MeshInstance3D:', 'func _add_capsule(parent: Node3D, position: Vector3, radius: float, height: float, color_or_material: Variant, node_name: String, metallic: float = 0.05) -> MeshInstance3D:'),
('return _add_mesh(parent, mesh, position, _solid_material(color, metallic), node_name)', 'return _add_mesh(parent, mesh, position, _resolve_material(color_or_material, metallic), node_name)'),
('func _add_cylinder(parent: Node3D, position: Vector3, radius: float, height: float, color: Color, node_name: String, rotation_degrees_value: Vector3 = Vector3.ZERO, metallic: float = 0.15) -> MeshInstance3D:', 'func _add_cylinder(parent: Node3D, position: Vector3, radius: float, height: float, color_or_material: Variant, node_name: String, rotation_degrees_value: Vector3 = Vector3.ZERO, metallic: float = 0.15) -> MeshInstance3D:'),
('var instance := _add_mesh(parent, mesh, position, _solid_material(color, metallic), node_name)\n\tinstance.rotation_degrees = rotation_degrees_value\n\treturn instance\n\n\nfunc _add_cone', 'var instance := _add_mesh(parent, mesh, position, _resolve_material(color_or_material, metallic), node_name)\n\tinstance.rotation_degrees = rotation_degrees_value\n\treturn instance\n\n\nfunc _add_cone'),
('func _add_cone(parent: Node3D, position: Vector3, radius: float, height: float, color: Color, node_name: String, metallic: float = 0.2) -> MeshInstance3D:', 'func _add_cone(parent: Node3D, position: Vector3, radius: float, height: float, color_or_material: Variant, node_name: String, metallic: float = 0.2) -> MeshInstance3D:'),
('return _add_mesh(parent, mesh, position, _solid_material(color, metallic), node_name)', 'return _add_mesh(parent, mesh, position, _resolve_material(color_or_material, metallic), node_name)'),
('func _add_torus(parent: Node3D, position: Vector3, inner_radius: float, outer_radius: float, color: Color, node_name: String, rotation_degrees_value: Vector3 = Vector3.ZERO, metallic: float = 0.2) -> MeshInstance3D:', 'func _add_torus(parent: Node3D, position: Vector3, inner_radius: float, outer_radius: float, color_or_material: Variant, node_name: String, rotation_degrees_value: Vector3 = Vector3.ZERO, metallic: float = 0.2) -> MeshInstance3D:'),
('var instance := _add_mesh(parent, mesh, position, _solid_material(color, metallic), node_name)\n\tinstance.rotation_degrees = rotation_degrees_value\n\treturn instance\n\n\nfunc _add_quad', 'var instance := _add_mesh(parent, mesh, position, _resolve_material(color_or_material, metallic), node_name)\n\tinstance.rotation_degrees = rotation_degrees_value\n\treturn instance\n\n\nfunc _add_quad'),
]
for old,new in replacements:
    if old not in t:
        print('missing:',old[:110])
    else:
        t=t.replace(old,new,1)
marker='func _solid_material(color: Color, metallic: float) -> StandardMaterial3D:\n'
resolver='''func _resolve_material(value: Variant, metallic: float) -> Material:
\tif value is Material:
\t\treturn value as Material
\tvar color := Color(value)
\treturn _solid_material(color, metallic)


'''
t=t.replace(marker,resolver+marker,1)
p.write_text(t,encoding='utf-8')
print('patched')
