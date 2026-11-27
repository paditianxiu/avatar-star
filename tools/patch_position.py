from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\character_creation.gd')
t=p.read_text(encoding='utf-8').replace('avatar_preview.position.x = 0.24', 'avatar_preview.position.x = 0.04')
p.write_text(t,encoding='utf-8')

p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\avatar_preview.gd')
t=p.read_text(encoding='utf-8')
t=t.replace('\t\t\t_add_box(headwear_root, Vector3(0.56, 0.045, 0.28), Vector3(0.0, 0.305, 0.2), outfit, "CapBrim", 0.5)', '\t\t\t_add_box(headwear_root, Vector3(0.54, 0.04, 0.2), Vector3(0.0, 0.335, 0.19), cap_color, "CapBrim", 0.35)')
t=t.replace('\t\t\t_add_sphere(accessory_root, Vector3(-0.45, 1.16, 0.0), Vector3(0.29, 0.22, 0.25), trim, "ShoulderGuard")\n\t\t\t_add_box(accessory_root, Vector3(0.24, 0.055, 0.2), Vector3(-0.47, 1.19, 0.11), accent, "GuardLight", 0.65)', '\t\t\t_add_sphere(accessory_root, Vector3(-0.42, 1.17, 0.0), Vector3(0.21, 0.15, 0.18), trim, "ShoulderGuard")\n\t\t\t_add_box(accessory_root, Vector3(0.18, 0.045, 0.14), Vector3(-0.44, 1.2, 0.1), accent, "GuardLight", 0.65)')
p.write_text(t,encoding='utf-8')
print('patched')
