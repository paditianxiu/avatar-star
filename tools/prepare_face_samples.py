import importlib.util
from pathlib import Path
root=Path(r'C:\Users\padi\Documents\avatar-star')
spec=importlib.util.spec_from_file_location('asset_tools', root/'tools/extract_ui_assets.py')
tools=importlib.util.module_from_spec(spec); spec.loader.exec_module(tools)
base=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar\head')
out=root/'artifacts/face_samples'; out.mkdir(parents=True, exist_ok=True)
for sub,names in [('eye',['tex_guardman_eye_c.dds','tex_femalecommandos_eye_c.dds','tex_heavyman_eye_c.dds','tex_guardwoman_eye_c.dds']),('mouth',['tex_guardman_mouth_c.dds','tex_femalecommandos_mouth_c.dds','tex_heavyman_mouth_c.dds','tex_guardwoman_mouth_c.dds'])]:
    for name in names:
        p=base/sub/name
        if not p.exists(): print('missing',p); continue
        w,h,px=tools.read_dds(p)
        (out/(name+'.png')).write_bytes(tools.png_bytes(w,h,px))
        print(name,w,h)
