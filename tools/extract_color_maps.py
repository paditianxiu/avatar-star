import importlib.util
from pathlib import Path
root=Path(r'C:\Users\padi\Documents\avatar-star')
spec=importlib.util.spec_from_file_location('asset_tools', root/'tools/extract_ui_assets.py')
t=importlib.util.module_from_spec(spec); spec.loader.exec_module(t)
base=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar\basemodel')
out=root/'artifacts/color_maps'; out.mkdir(parents=True,exist_ok=True)
for name in ['c_dr.dds','c_sr.dds','tex_onecolor_a_c.dds','tex_onecolor_skin_c.dds','grace_cube.dds']:
 p=base/name
 if not p.exists(): continue
 w,h,px=t.read_dds(p)
 (out/(name+'.png')).write_bytes(t.png_bytes(w,h,px))
 print(name,w,h)
