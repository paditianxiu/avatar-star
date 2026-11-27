from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\avatar_preview.gd')
t=p.read_text(encoding='utf-8')
t=t.replace('Vector3(0.0, 0.49, -0.04), Vector3(0.9, 0.24, 0.82), cap_color', 'Vector3(0.0, 0.4, -0.04), Vector3(0.9, 0.3, 0.82), cap_color')
t=t.replace('Vector3(0.0, 0.385, -0.03), 0.415, 0.055, trim', 'Vector3(0.0, 0.31, -0.03), 0.415, 0.055, trim')
t=t.replace('Vector3(0.0, 0.365, 0.19), cap_color', 'Vector3(0.0, 0.29, 0.19), cap_color')
t=t.replace('Vector3(0.0, 0.39, 0.39), accent', 'Vector3(0.0, 0.32, 0.39), accent')
p.write_text(t,encoding='utf-8')
print('patched cap fit')
