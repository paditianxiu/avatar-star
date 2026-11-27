from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\tools\export_character_models.py')
t=p.read_text(encoding='utf-8').replace('trinket("halo")', '("trinket/aboveneck/mesh_halo_trinket.mesh", "trinket/aboveneck/tex_halo_trinket_c.dds")')
p.write_text(t,encoding='utf-8')
