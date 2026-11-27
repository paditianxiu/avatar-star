import importlib.util, sys, types
from pathlib import Path
root=Path(r'C:\Users\padi\Documents\avatar-star')
spec=importlib.util.spec_from_file_location('asset_tools', root/'tools/extract_ui_assets.py')
tools=importlib.util.module_from_spec(spec); spec.loader.exec_module(tools)
root_tools=Path(r'C:\Game\Remake-Game\tools\PDEModelTools\src')
package=types.ModuleType('pdemodels'); package.__path__=[str(root_tools)]; sys.modules['pdemodels']=package
from pdemodels.mesh_any.parser import MeshParser
avatar=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar')
body=MeshParser().parse_file(str(avatar/'basemodel/body01.mesh'))[0]
uvs=body['uvs']
for rel in ['dress/outerwear/tex_guardman_outerwear_c.dds','dress/trousers/tex_guardman_trousers_c.dds','dress/glove/tex_guardman_glove_c.dds','dress/shoes/tex_guardman_shoes_c.dds']:
 w,h,px=tools.read_dds(avatar/rel)
 def alpha(u,v):
  x=max(0,min(w-1,int(u*w))); y=max(0,min(h-1,int(v*h)))
  return px[(y*w+x)*4+3]
 print('\n',rel)
 for name,fn in [('direct',lambda u,v:(u,v)),('flipv',lambda u,v:(u,1-v)),('flipu',lambda u,v:(1-u,v)),('flipuv',lambda u,v:(1-u,1-v))]:
  vals=[]
  for u,v in uvs:
   uu,vv=fn(u,v); vals.append(alpha(uu,vv))
  print(name,'covered',sum(a>8 for a in vals),'/',len(vals),'mean',round(sum(vals)/len(vals),1))
