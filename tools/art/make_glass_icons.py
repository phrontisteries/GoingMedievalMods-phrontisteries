# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
"""Build-menu icons for the Glass Wall and Glass Floor, drawn on the game's own icon tile.

    pip install pillow numpy opencv-python-headless
    python tools/art/make_glass_icons.py <vanilla_icon_dir> recipes/Glass/Sprites

vanilla_icon_dir holds limestone_wall_element.png and limestone_floor.png (export them with extract_game_texture.py).
The stone is removed from each, leaving the tile and its glow, and the glass is drawn in its place.
"""
import cv2,numpy as np,sys
from PIL import Image,ImageDraw,ImageFilter
if len(sys.argv)!=3: sys.exit(__doc__)
S=8; src,out=sys.argv[1:3]
load=lambda n:np.asarray(Image.open(f'{src}/{n}.png').convert('RGBA')).copy()
def clear(a,poly,grow=2):                      # the tile with the object taken out: its area refilled from the surrounding glow
    m=Image.new('L',(128,128)); ImageDraw.Draw(m).polygon(poly,fill=255); m=cv2.dilate(np.asarray(m),np.ones((2*grow+1,)*2,np.uint8))
    rgb=cv2.inpaint(a[...,:3],m,5,cv2.INPAINT_TELEA); b=cv2.GaussianBlur(rgb,(0,0),5); k=cv2.GaussianBlur(m,(0,0),1)[...,None]/255.
    return (rgb*(1-k)+b*k),m
def up(a): return Image.fromarray(np.clip(a,0,255).astype(np.uint8)).convert('RGBA').resize((128*S,)*2,Image.BICUBIC)
P=lambda p:[(x*S,y*S) for x,y in p]
def layer(img,fn,blur=0):
    l=Image.new('RGBA',img.size,(0,0,0,0)); fn(ImageDraw.Draw(l)); return Image.alpha_composite(img,l.filter(ImageFilter.GaussianBlur(blur*S)) if blur else l)
def face(img,p,col,a0,a1):                     # tinted pane, alpha fading top to bottom
    h=img.size[1]; m=Image.new('L',img.size); ImageDraw.Draw(m).polygon(P(p),fill=255); y0,y1=min(q[1] for q in p)*S,max(q[1] for q in p)*S
    g=np.clip((np.arange(h)-y0)/(y1-y0),0,1); g=(a0+(a1-a0)*g)[:,None]*np.asarray(m)/255.; l=np.zeros((h,h,4),np.uint8); l[...,:3]=col; l[...,3]=g*255
    return Image.alpha_composite(img,Image.fromarray(l))
def line(img,p,col,w,closed=False): return layer(img,lambda d:d.line(P(p+p[:1] if closed else p),fill=col,width=int(w*S),joint='curve'))
def streak(img,p,t0,t1,col):                   # diagonal shine across a pane p=(TL,TR,BR,BL), t along TL->BL
    TL,TR,BR,BL=(np.array(q,float) for q in p); L=lambda t:tuple(TL+(BL-TL)*t); R=lambda t:tuple(TR+(BR-TR)*t); d=.2
    return layer(img,lambda dr:dr.polygon(P([L(t0+d),R(t0),R(t1),L(t1+d)]),fill=col))
def glow(img,c,r,col): return layer(img,lambda d:d.ellipse([(c[0]-r[0])*S,(c[1]-r[1])*S,(c[0]+r[0])*S,(c[1]+r[1])*S],fill=col),7)
def save(img,a,name):
    o=np.asarray(img.resize((128,128),Image.LANCZOS)).copy(); o[...,3]=a[...,3]; Image.fromarray(o).save(f'{out}/{name}.png')
# wall: pale white-green (168,214,176), lighter top, faint upright edges
a=load('limestone_wall_element'); B,Lt,Rt,F=(62,6),(34,16),(88,18),(64,27); Lb,Fb,Rb,Bb=(33,111),(64,122),(88,111),(60,101)
bg,_=clear(a,[B,Rt,Rb,Fb,Lb,Lt]); im=glow(up(bg),(61,72),(22,36),(80,215,215,150)); G=(168,214,176); H=(226,246,230)
im=line(im,[Lb,Bb,Rb],(226,232,200,120),1.0); im=line(im,[Lb,Fb,Rb],(226,232,200,190),1.3)
im=face(im,[B,Bb,Rb,Rt],G,.12,.08); im=face(im,[B,Bb,Lb,Lt],G,.12,.08); im=line(im,[B,Bb],(*H,70),.7)
im=face(im,[Lt,F,Fb,Lb],G,.50,.28); im=face(im,[F,Rt,Rb,Fb],(112,160,150),.50,.32); im=face(im,[B,Rt,F,Lt],H,.72,.72)
pl,pr=[Lt,F,Fb,Lb],[F,Rt,Rb,Fb]
for t0,t1,al in((.05,.17,95),(.21,.25,70),(.58,.66,55)): im=streak(im,pl,t0,t1,(245,255,247,al))
im=streak(im,pr,.12,.2,(245,255,247,45))
im=line(im,[Lt,Lb],(*H,200),.9); im=line(im,[Rt,Rb],(*H,170),.9); im=line(im,[F,Fb],(*H,230),1.1); im=line(im,[B,Rt,F,Lt],(250,255,251,235),1.0,True); im=line(im,[Lb,Fb,Rb],(*H,190),.9)
save(im,a,'phrontisteries_glass_wall')
# floor: clear pane with its thin pale blue border
a=load('limestone_floor'); D=[(64,25.5),(119,60.5),(64,97),(9,60.5)]; bg,_=clear(a,D,1)
im=glow(up(bg),(64,61),(34,21),(70,205,225,215)); Bl=(143,199,232); im=line(im,[(64,26.2),(118,60.5),(64,96.3),(10,60.5)],(214,216,192,255),1.5,True); im=face(im,D,Bl,.30,.16)
T,R_,Bo,L=(np.array(q) for q in D); u=lambda s,t:tuple(L+(T-L)*s+(Bo-L)*t)
for t0,t1,al in((.16,.30,90),(.35,.40,70),(.66,.74,55)): im=layer(im,lambda d:d.polygon(P([u(t0,.04),u(t1,.04),u(min(t1+.22,.96),.96),u(min(t0+.22,.96),.96)]),fill=(240,250,255,al)))
I=[(64,28.5),(114.5,60.5),(64,93.8),(13.5,60.5)]; im=line(im,I,(165,210,235,255),2.0,True); im=line(im,[(64,27.6),(116,60.5)],(235,248,255,200),.7); im=line(im,[(12,60.5),(64,27.6)],(235,248,255,200),.7)
save(im,a,'phrontisteries_glass_floor')
