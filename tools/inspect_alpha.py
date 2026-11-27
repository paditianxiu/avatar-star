import importlib.util
from pathlib import Path
root=Path(r'C:\Users\padi\Documents\avatar-star')
spec=importlib.util.spec_from_file_location('asset_tools', root/'tools/extract_ui_assets.py')
t=importlib.util.module_from_spec(spec); spec.loader.exec_module(t)
base=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar')
paths=[
 base/'skin/tex_avatar_skin_c.dds',
 base/'dress/outerwear/tex_guardman_outerwear_c.dds',
 base/'dress/trousers/tex_guardman_trousers_c.dds',
 base/'dress/glove/tex_guardman_glove_c.dds',
 base/'dress/shoes/tex_guardman_shoes_c.dds',
 base/'dress/outerwear/tex_femalecommandos_outerwear_c.dds',
 base/'dress/outerwear/tex_heavyman_outerwear_c.dds',
 base/'dress/outerwear/tex_shenghuanan00_outerwear_c.dds',
]
for p in paths:
 w,h,px=t.read_dds(p)
 alpha=px[3::4]
 print(p.parent.name,p.name,w,h,'alpha_min',min(alpha),'alpha_max',max(alpha),'transparent',sum(a<10 for a in alpha),'opaque',sum(a>245 for a in alpha))
