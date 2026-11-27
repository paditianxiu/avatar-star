import sys, types
from pathlib import Path
root_tools=Path(r'C:\Game\Remake-Game\tools\PDEModelTools\src')
package=types.ModuleType('pdemodels'); package.__path__=[str(root_tools)]; sys.modules['pdemodels']=package
from pdemodels.mesh_any.parser import MeshParser
root=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar')
for rel in ['basemodel/body01.mesh','basemodel/head01.mesh','basemodel/l_eye.mesh','basemodel/mouth.mesh','head/hair/mesh_guardman_hair_lod0.mesh','head/helmet/mesh_germanysoldiers_helmet_lod0.mesh','trinket/mesh_headseta_trinket_lod0.mesh']:
    p=root/rel
    print('\n',rel,p.exists())
    if not p.exists(): continue
    objs=MeshParser().parse_file(str(p))
    for o in objs[:2]:
        pts=o['vertex_data']
        if not pts: print(' empty'); continue
        print(' bounds', [round(min(v[i] for v in pts),3) for i in range(3)], [round(max(v[i] for v in pts),3) for i in range(3)], 'verts',len(pts))
