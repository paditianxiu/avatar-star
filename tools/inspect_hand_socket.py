import sys, types
from pathlib import Path
root_tools=Path(r'C:\Game\Remake-Game\tools\PDEModelTools\src')
package=types.ModuleType('pdemodels'); package.__path__=[str(root_tools)]; sys.modules['pdemodels']=package
from pdemodels.mesh_any.parser import MeshParser
p=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar\basemodel\body01.mesh')
parser=MeshParser(); objs=parser.parse_file(str(p)); o=objs[0]
names=parser.obj_names
for target in ['hand_r','wrist_r','forearm_r','arm_r','hand_l']:
 ids={i for i,n in enumerate(names) if n==target}
 pts=[]
 for verts,inds,weights in zip(o['vertex_data'],o['bone_indices'],o['bone_weights']):
  w=sum(weights[j] for j,b in enumerate(inds) if b in ids)
  if w>.2: pts.append(verts)
 if pts:
  print(target,len(pts),tuple(round(sum(v[i] for v in pts)/len(pts),3) for i in range(3)), tuple(round(min(v[i] for v in pts),3) for i in range(3)), tuple(round(max(v[i] for v in pts),3) for i in range(3)))
print('bones', [n for n in names if 'hand' in n or 'wrist' in n])
