import importlib.util, sys, types
from pathlib import Path
root=Path(r'C:\Users\padi\Documents\avatar-star')
spec=importlib.util.spec_from_file_location('asset_tools', root/'tools/extract_ui_assets.py')
tools=importlib.util.module_from_spec(spec); spec.loader.exec_module(tools)
base=Path(r'C:\Game\Remake-Game\game-source\AvatarStar_cache\mesh\character\thirdperson\avatar\head')
for sub,name in [('eye','tex_guardman_eye_c.dds'),('mouth','tex_guardman_mouth_c.dds')]:
    w,h,pixels=tools.read_dds(base/sub/name)
    print('\n',name,w,h,len(pixels),type(pixels))
    # pixels likely flat RGBA
    coords=[(i%w,i//w) for i in range(w*h) if pixels[i*4+3] > 12]
    print('alpha bbox',min(x for x,y in coords),min(y for x,y in coords),max(x for x,y in coords),max(y for x,y in coords),'count',len(coords))
    seen=bytearray(w*h); comps=[]
    for idx in range(w*h):
        if pixels[idx*4+3] <= 12 or seen[idx]: continue
        stack=[idx]; seen[idx]=1; minx=w; maxx=0; miny=h; maxy=0; count=0
        while stack:
            j=stack.pop(); x=j%w; y=j//w; count+=1
            minx=min(minx,x); maxx=max(maxx,x); miny=min(miny,y); maxy=max(maxy,y)
            for k in (j-1,j+1,j-w,j+w):
                if k<0 or k>=w*h: continue
                if abs((k%w)-x)>1: continue
                if not seen[k] and pixels[k*4+3]>12:
                    seen[k]=1; stack.append(k)
        if count>20: comps.append((count,minx,miny,maxx,maxy,(minx+maxx)//2,(miny+maxy)//2))
    comps.sort(reverse=True)
    for c in comps[:30]: print(c)
