# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
"""Builds the Glass mod's models and textures as Unity Addressables, without Unity.

    pip install UnityPy numpy
    python tools/art/make_glass_assets.py "<Going Medieval>/Going Medieval_Data/StreamingAssets/aa/StandaloneWindows64"

Writes recipes/Glass/AddressableAssets (catalog, hash, and bundle); MakeMod.ps1 copies them into the mod.
Cold's bundle, built with Foxy Voxel's Unity project, is the container: its contents are replaced with ours. From the
game's bundle only type definitions and one mesh's vertex layout are read; no game art ends up in the output.

Mods cannot add materials, so nothing can be truly translucent: the game's wall and floor shaders only draw a texture
point or skip it (alpha cut-out). Glass is therefore clear with a few solid points:
  wall   1 point in 32, the top lighter than the sides, and a faint dotted line (1 point in 4) up each upright corner
  floor  clear, with a thin solid border on the outer edges (the game joins floor pieces by itself)
The points are redrawn for every mipmap, so they stay one texture point wide and equally dense at any zoom.
"""
import base64
import copy
import hashlib
import json
import os
import shutil
import struct
import sys

import numpy as np
import UnityPy
import UnityPy.config as C

C.FALLBACK_UNITY_VERSION = '2022.3.62f2'
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SRC = os.path.join(ROOT, 'recipes', 'Cold', 'AddressableAssets', '')
OUT = os.path.join(ROOT, 'recipes', 'Glass', 'AddressableAssets', '')
GAME = sys.argv[1] if len(sys.argv) > 1 else sys.exit(__doc__)
LAYOUT_MESH = 'wood_wall_element_02_edge_LOD0'   # a game mesh with the vertex layout the wall and floor shaders expect
RGB = (165, 210, 235)            # colour behind the floor's empty texture (not visible)
LINE = 0.04                      # width of the floor's border in metres


def empty(size):
    out = b''; n = 0; s = size
    while s >= 1:
        a = np.zeros((s, s, 4), np.uint8); a[..., :3] = RGB; out += a.tobytes(); n += 1; s //= 2
    return out, n


WALL_RGB=(117,149,123)          # pale white-green (168,214,176) at 70%: the four sides
TOP_RGB=(143,182,150)           # the same green at 85%: the top, so the block's upper edge reads
def dots(size,cw=4,ch=8):        # 1 solid dot per cw x ch points (1 in 32), scattered, at every zoom level; left half = sides, right half = top
    R=[np.random.default_rng(24),np.random.default_rng(25)]; out=b'';n=0;s=size
    while s>=1:
        half=[]
        for rng,rgb in zip(R,(WALL_RGB,TOP_RGB)):
            a=np.zeros((s,s,4),np.uint8); a[...,:3]=rgb
            if s>=16:
                y,x=np.mgrid[0:s:ch,0:s:cw]; y=y+rng.integers(0,ch,y.shape); x=x+rng.integers(0,cw,x.shape); m=(y<s)&(x<s); a[y[m],x[m],3]=255
            if not half and s>=16: a[::4,0,3]=255      # faint dotted line (1 point in 4) up one edge of each side
            half.append(a)
        out+=np.hstack(half).tobytes(); n+=1; s//=2
    return out+bytes((*WALL_RGB,0)),n+1
TEX={'phrontisteries_glass_floor_clear':(64,empty),'phrontisteries_glass_wall_dots':(1024,dots)}
def quad(V,I,p,n,uv,col):
    t=np.subtract(p[1],p[0]).astype(float); t/=np.linalg.norm(t); b=len(V)
    if np.dot(np.cross(np.subtract(p[1],p[0]),np.subtract(p[2],p[0])),n)<0: o=(0,2,1,0,3,2)
    else: o=(0,1,2,0,2,3)
    for q,u in zip(p,uv): V.append((*q,*n,*t,1.0,col,*u,*u))
    I.extend(b+i for i in o)
BLUE,RED=(0,0,255,255),(255,0,0,255); U=[(0,0),(1,0),(1,1),(0,1)]; h=.5; WTOP=[(.5,0),(1,0),(1,1),(.5,1)]
def block():                     # 1 x 3 x 1 m from ground level up: top and four sides, no outline
    V=[];I=[]; s=[(0,0),(.5,0),(.5,3),(0,3)]
    quad(V,I,[(-h,3,-h),(h,3,-h),(h,3,h),(-h,3,h)],(0,1,0),WTOP,RED)
    quad(V,I,[(h,0,h),(-h,0,h),(-h,3,h),(h,3,h)],(0,0,1),s,RED); quad(V,I,[(-h,0,-h),(h,0,-h),(h,3,-h),(-h,3,-h)],(0,0,-1),s,RED)
    quad(V,I,[(h,0,-h),(h,0,h),(h,3,h),(h,3,-h)],(1,0,0),s,RED); quad(V,I,[(-h,0,h),(-h,0,-h),(-h,3,-h),(-h,3,h)],(-1,0,0),s,RED)
    return V,I
def floor(sides):               # blue = empty glass, red = solid border; sides as in the game's own pieces at angle 0
    V=[];I=[]; y=.012; quad(V,I,[(-h,.01,-h),(h,.01,-h),(h,.01,h),(-h,.01,h)],(0,1,0),U,BLUE); w=LINE
    R={'+z':(-h,h-w,h,h),'-z':(-h,-h,h,-h+w),'-x':(-h,-h,-h+w,h),'+x':(h-w,-h,h,h)}
    for s in sides:
        x0,z0,x1,z1=R[s]; quad(V,I,[(x0,y,z0),(x1,y,z0),(x1,y,z1),(x0,y,z1)],(0,1,0),U,RED)
        n={'+z':(0,0,1),'-z':(0,0,-1),'-x':(-1,0,0),'+x':(1,0,0)}[s]
        e={'+z':[(-h,h),(h,h)],'-z':[(-h,-h),(h,-h)],'-x':[(-h,-h),(-h,h)],'+x':[(h,-h),(h,h)]}[s]
        quad(V,I,[(e[0][0],-.03,e[0][1]),(e[1][0],-.03,e[1][1]),(e[1][0],y,e[1][1]),(e[0][0],y,e[0][1])],n,U,RED)
    return V,I
SIDES={'default':[],'edge':['+z'],'corner':['-x','+z'],'line':['+z','-z'],'end':['-x','+z','-z'],'single':['+x','-x','+z','-z']}
MESH={'phrontisteries_glass_wall':block,**{f'phrontisteries_glass_floor_{k}':(lambda v=v:floor(v)) for k,v in SIDES.items()}}
def mesh_tree(name,V,I):
    t=copy.deepcopy(LAYOUT); P=np.array([v[:3] for v in V]); c=(P.min(0)+P.max(0))/2; e=(P.max(0)-P.min(0))/2
    bb={'m_Center':dict(zip('xyz',map(float,c))),'m_Extent':dict(zip('xyz',map(float,e)))}
    data=b''.join(struct.pack('<10f4B4f',*v[:10],*v[10],*v[11:]) for v in V); assert len(data)==60*len(V)
    t['m_Name']=name; s=t['m_SubMeshes'][0]; s.update(indexCount=len(I),vertexCount=len(V),localAABB=bb); t['m_LocalAABB']=copy.deepcopy(bb)
    t['m_IndexBuffer']=list(struct.pack(f'<{len(I)}H',*I)); t['m_VertexData'].update(m_VertexCount=len(V),m_DataSize=data); return t
def build():
    # the game loads every 'Mesh' entry as an object with a MeshFilter, so each model gets that wrapper (layout copied from the game's own)
    global LAYOUT
    T={}; LAYOUT=None
    for fn in sorted(x for x in os.listdir(GAME) if x.endswith('.bundle')):
        for o in UnityPy.load(os.path.join(GAME,fn)).objects:
            k=o.type.name
            if k in('GameObject','Transform','MeshFilter','Mesh') and k not in T: T[k]=(o.serialized_type,o.class_id,o.type)
            if LAYOUT is None and k=='Mesh' and o.peek_name()==LAYOUT_MESH: LAYOUT=o.read_typetree()
        if LAYOUT and len(T)==4: break
    if not LAYOUT or len(T)<4: raise SystemExit(f"'{LAYOUT_MESH}' or a needed type was not found in {GAME}")
    f=[x for x in os.listdir(SRC) if x.endswith('.bundle')][0]; env=UnityPy.load(SRC+f); b=env.file
    cab=[k for k in b.files if not k.endswith('.resS')][0]; sf=b.files[cab]
    new='CAB-'+hashlib.md5(b'phrontisteries.glass.10').hexdigest(); objs=list(sf.objects.values()); tex=[o for o in objs if o.type.name=='Texture2D']; ab=[o for o in objs if o.type.name=='AssetBundle'][0]
    items=[]   # name, label, folder/ext, path id
    for (name,(size,fn)),o in zip(TEX.items(),tex):
        data,n=fn(size); t=o.read_typetree(); t['m_TextureSettings']['m_FilterMode']=0
        t.update(m_Name=name,m_Width=size*(2 if fn is dots else 1),m_Height=size,m_TextureFormat=4,m_MipCount=n,m_CompleteImageSize=len(data),m_StreamData={'offset':0,'size':0,'path':''}); t['image data']=data
        o.save_typetree(t); items.append((name,'Texture',f'Texture/{name}.png',o.path_id))
    for o in tex[len(TEX):]: del sf.objects[o.path_id]
    ti={}
    for k,(st,_,_) in T.items(): sf.types.append(st); ti[k]=len(sf.types)-1
    def add(kind,pid,tree):
        o=copy.copy(tex[0]); o.path_id=pid; o.type_id=ti[kind]; o.serialized_type,o.class_id,o.type=T[kind]; o.assets_file=sf; o.data=b''; sf.objects[pid]=o; o.save_typetree(tree)
    P=lambda p:{'m_FileID':0,'m_PathID':p}; pre=[P(p) for *_,p in items]; cont=[(f'Assets/Mods/Glass/{path}',{'preloadIndex':i,'preloadSize':1,'asset':pre[i]}) for i,(_,_,path,_) in enumerate(items)]
    for i,(name,fn) in enumerate(MESH.items()):
        q=4300000000000000+10*(i+1); mesh,go,tr,mf=q,q+1,q+2,q+3
        add('Mesh',mesh,mesh_tree(name,*fn()))
        add('GameObject',go,{'m_Component':[{'component':P(tr)},{'component':P(mf)}],'m_Layer':0,'m_Name':name,'m_Tag':0,'m_IsActive':True})
        add('Transform',tr,{'m_GameObject':P(go),'m_LocalRotation':{'x':0.0,'y':0.0,'z':0.0,'w':1.0},'m_LocalPosition':{'x':0.0,'y':0.0,'z':0.0},'m_LocalScale':{'x':1.0,'y':1.0,'z':1.0},'m_Children':[],'m_Father':P(0)})
        add('MeshFilter',mf,{'m_GameObject':P(go),'m_Mesh':P(mesh)})
        path=f'Mesh/{name}.prefab'; items.append((name,'Mesh',path,go)); cont.append((f'Assets/Mods/Glass/{path}',{'preloadIndex':len(pre),'preloadSize':4,'asset':P(go)})); pre+=[P(go),P(tr),P(mf),P(mesh)]
    t=ab.read_typetree(); bn=hashlib.md5(b'phrontisteries.glass.bundle').hexdigest(); t.update(m_Name=bn+'.bundle',m_AssetBundleName=bn+'.bundle',m_Container=cont,m_PreloadTable=pre); ab.save_typetree(t)
    for k in [k for k in b.files if k.endswith('.resS')]: del b.files[k]
    b.files={new:sf}; raw=b.save(packer='lz4'); hh=hashlib.md5(raw).hexdigest(); fn='glass_assets_all_eb6bba5eb868b43db1fd73d8600d2905.bundle'  # fixed name: updates replace the old file
    shutil.rmtree(OUT,ignore_errors=True); os.makedirs(OUT); open(OUT+fn,'wb').write(raw)
    c=json.load(open(SRC+'catalog_0.1.json')); x=base64.b64decode(c['m_ExtraDataString']); p=1; p+=1+x[p]; p+=1+x[p]; L=struct.unpack_from('<i',x,p)[0]
    opt=json.loads(x[p+4:p+4+L].decode('utf-16le')); opt.update(m_Hash=hh,m_Crc=0,m_BundleName=bn,m_BundleSize=len(raw)); j=json.dumps(opt,separators=(',',':')).encode('utf-16le'); x=x[:p]+struct.pack('<i',len(j))+j
    dep=struct.unpack_from('<7i',base64.b64decode(c['m_EntryDataString']),4+28)[3]; keys=[(fn,[0])]
    for i,(n,lab,*_) in enumerate(items,1):
        keys+=[(n,[i]),(hashlib.md5(n.encode()).hexdigest(),[i])]
        if lab not in [k for k,_ in keys]: keys.append((lab,[q for q,it in enumerate(items,1) if it[1]==lab]))
    kd=bk=struct.pack('<i',len(keys))
    for k,en in keys: bk+=struct.pack('<ii',len(kd),len(en))+struct.pack(f'<{len(en)}i',*en); kd+=b'\0'+struct.pack('<i',len(k))+k.encode()
    idx={k:i for i,(k,_) in enumerate(keys)}; rt=c['m_resourceTypes']; rt.append({**rt[1],'m_ClassName':'UnityEngine.GameObject'})
    ents=[(0,0,-1,0,0,0,0)]+[(i,1,0,dep,-1,idx[n],1 if lab=='Texture' else 2) for i,(n,lab,*_) in enumerate(items,1)]
    en=struct.pack('<i',len(ents))+b''.join(struct.pack('<7i',*q) for q in ents); B=lambda z:base64.b64encode(z).decode()
    c.update(m_BuildResultHash=hashlib.md5(hh.encode()).hexdigest(),m_InternalIds=['{NSMedieval.Modding.ModdingUtils.LoadPath}\\'+fn]+[k for k,_ in cont],m_KeyDataString=B(kd),m_BucketDataString=B(bk),m_EntryDataString=B(en),m_ExtraDataString=B(x))
    s=json.dumps(c,separators=(',',':')); open(OUT+'catalog_0.1.json','w',newline='').write(s); open(OUT+'catalog_0.1.hash','w',newline='').write(hashlib.md5(s.encode()).hexdigest())
if __name__=='__main__': build()
