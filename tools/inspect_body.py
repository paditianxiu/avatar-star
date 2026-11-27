import sys, types
from pathlib import Path
root_tools=Path(r'C:\Game\Remake-Game\tools\PDEModelTools\src')
package=types.ModuleType('pdemodels'); package.__path__=[str(root_tools)]; sys.modules['pdemodels']=package
from pdemodels.mesh_any.parser import MeshParser
p=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar\basemodel\body01.mesh')
objs=MeshParser().parse_file(str(p))
print('objects',len(objs))
for idx,o in enumerate(objs):
 print(idx, sorted(o.keys()))
 for k,v in o.items():
  if isinstance(v,list): print(' ',k,'len',len(v), 'sample', v[:3])
  else: print(' ',k,type(v),v if not isinstance(v,(bytes,bytearray)) else len(v))
