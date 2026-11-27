from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\tools\export_character_models.py')
t=p.read_text(encoding='utf-8')
t=t.replace('trinket("glasses01")', '("trinket/aboveneck/mesh_glasses01_trinket_lod0.mesh", "trinket/aboveneck/tex_glasses_trinket01_c.dds")')
t=t.replace('trinket("glasses02")', '("trinket/aboveneck/mesh_glasses02_trinket_lod0.mesh", "trinket/aboveneck/tex_glasses_trinket02_c.dds")')
p.write_text(t,encoding='utf-8')
print('fixed accessory textures')
