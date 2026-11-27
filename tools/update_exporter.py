from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\tools\export_character_models.py')
t=p.read_text(encoding='utf-8')
t=t.replace('def pose_arms(obj: dict, bone_names: list[str]) -> tuple[list, list]:', 'def pose_arms(obj: dict, bone_names: list[str]) -> tuple[list, list]:')
t=t.replace('-0.55 * amount', '-1.12 * amount').replace('0.55 * amount', '1.12 * amount')
# Add per-class garment tint blocks after skin_tint lines.
tints={
'guardian':'''        "garment_tints": {
            "trousers": [0.20, 0.24, 0.25, 1.0],
            "shoes": [0.42, 0.28, 0.18, 1.0],
            "outerwear": [0.47, 0.38, 0.31, 1.0],
            "glove": [0.76, 0.74, 0.70, 1.0],
        },
''',
'assassin':'''        "garment_tints": {
            "trousers": [0.76, 0.73, 0.69, 1.0],
            "shoes": [0.16, 0.16, 0.20, 1.0],
            "outerwear": [0.74, 0.45, 0.70, 1.0],
            "glove": [0.33, 0.25, 0.42, 1.0],
        },
''',
'gunner':'''        "garment_tints": {
            "trousers": [0.62, 0.53, 0.42, 1.0],
            "shoes": [0.78, 0.38, 0.17, 1.0],
            "outerwear": [0.82, 0.51, 0.25, 1.0],
            "glove": [0.11, 0.11, 0.12, 1.0],
        },
''',
'biochemist':'''        "garment_tints": {
            "trousers": [0.17, 0.16, 0.15, 1.0],
            "shoes": [0.13, 0.12, 0.11, 1.0],
            "outerwear": [0.35, 0.30, 0.27, 1.0],
            "glove": [0.12, 0.12, 0.11, 1.0],
        },
'''
}
for key,block in tints.items():
    marker=f'"{key}": {{\n        "outfit":'
    pos=t.index(marker)
    line_end=t.index('\n',t.index('"skin_tint"',pos))+1
    t=t[:line_end]+block+t[line_end:]
# Replace white layer tints with class garment tints.
t=t.replace('''    body_layers = [
        ("body_skin", None, data["skin_tint"], "OPAQUE", 1.0, False),
        ("body_trousers", f"dress/trousers/tex_{outfit}_trousers_c.dds", [1, 1, 1, 1], "MASK", 1.002, False),
        ("body_shoes", f"dress/shoes/tex_{outfit}_shoes_c.dds", [1, 1, 1, 1], "MASK", 1.004, False),
        ("body_outerwear", f"dress/outerwear/tex_{outfit}_outerwear_c.dds", [1, 1, 1, 1], "MASK", 1.007, False),
        ("body_gloves", f"dress/glove/tex_{outfit}_glove_c.dds", [1, 1, 1, 1], "MASK", 1.01, False),
    ]''','''    garment_tints = data["garment_tints"]
    body_layers = [
        ("body_skin", None, data["skin_tint"], "OPAQUE", 1.0, False),
        ("body_trousers", f"dress/trousers/tex_{outfit}_trousers_c.dds", garment_tints["trousers"], "MASK", 1.002, False),
        ("body_shoes", f"dress/shoes/tex_{outfit}_shoes_c.dds", garment_tints["shoes"], "MASK", 1.004, False),
        ("body_outerwear", f"dress/outerwear/tex_{outfit}_outerwear_c.dds", garment_tints["outerwear"], "MASK", 1.007, False),
        ("body_gloves", f"dress/glove/tex_{outfit}_glove_c.dds", garment_tints["glove"], "MASK", 1.01, False),
    ]''')
p.write_text(t,encoding='utf-8')
print('exporter tint+pose updated')
