import sys, types
from pathlib import Path
root_tools=Path(r'C:\Game\Remake-Game\tools\PDEModelTools\src')
package=types.ModuleType('pdemodels'); package.__path__=[str(root_tools)]; sys.modules['pdemodels']=package
from pdemodels.mesh_any.parser import MeshParser
root=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar')
for rel in ['basemodel/l_eye.mesh','basemodel/r_eye.mesh','basemodel/mouth.mesh','basemodel/head01.mesh']:
    o=MeshParser().parse_file(str(root/rel))[0]
    uv=o.get('uvs',[])
    print(rel, 'uv', (round(min(v[0] for v in uv),4),round(min(v[1] for v in uv),4),round(max(v[0] for v in uv),4),round(max(v[1] for v in uv),4)), 'faces',len(o.get('faces_data',[])), 'verts',len(o['vertex_data']))
