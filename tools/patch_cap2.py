from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\avatar_preview.gd')
t=p.read_text(encoding='utf-8')
t=t.replace('\t\t\t_add_cylinder(headwear_root, Vector3(0.0, 0.535, -0.02), 0.405, 0.18, cap_color, "CapCrown")\n\t\t\t_add_cylinder(headwear_root, Vector3(0.0, 0.445, -0.02), 0.415, 0.055, trim, "CapBand")\n\t\t\t_add_box(headwear_root, Vector3(0.55, 0.04, 0.21), Vector3(0.0, 0.435, 0.19), cap_color, "CapBrim", 0.35)\n\t\t\t_add_box(headwear_root, Vector3(0.09, 0.09, 0.035), Vector3(0.0, 0.455, 0.39), accent, "CapBadge", 0.7)', '\t\t\t_add_sphere(headwear_root, Vector3(0.0, 0.43, -0.04), Vector3(0.94, 0.46, 0.84), cap_color, "CapCrown")\n\t\t\t_add_cylinder(headwear_root, Vector3(0.0, 0.34, -0.03), 0.415, 0.06, trim, "CapBand")\n\t\t\t_add_box(headwear_root, Vector3(0.56, 0.045, 0.2), Vector3(0.0, 0.32, 0.19), cap_color, "CapBrim", 0.35)\n\t\t\t_add_box(headwear_root, Vector3(0.09, 0.09, 0.035), Vector3(0.0, 0.35, 0.39), accent, "CapBadge", 0.7)')
p.write_text(t,encoding='utf-8')
print('patched cap sphere')
