# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow","numpy"]
# ///
"""Start-village layout proposals from the pieces the game already has, at the game's own scale (16 px a cell)."""
import json, math, random, sys
from pathlib import Path
import numpy as np
from PIL import Image
R=Path(__file__).resolve().parents[5]; V4=R/'assets/concept/04-env'; FB=V4/'fable-surface'; VP=R/'game/art/village/props'; ST=V4/'fable-stations'
op=lambda p:Image.open(p).convert('RGBA')
LU={"dg":("d","g"),"cg":("c","g"),"cd":("c","d"),"wg":("w","g")}; TAB={}; SH={}
for k,(lo,up) in LU.items():
    m=json.loads((V4/'fable-draft/village_front/src/rb'/f'ts_{k}.json').read_text()); SH[k]=op(R/f'game/art/village/tiles/{k}.png')
    for t in m['tileset_data']['tiles']:
        c,b=t['corners'],t['bounding_box']; TAB.setdefault(tuple(lo if c[q]=='lower' else up for q in('NW','NE','SW','SE')),(k,b['x'],b['y']))
OK={frozenset(x) for x in('d','g','c','w','dg','cg','cd','gw')}
grass=[op(FB/f'tiles_grass_var_{i}_f01.png') for i in(1,2,3,4)]; decor=[op(FB/f'decor_f01_{i}.png') for i in range(1,14)]
soil=op(FB/'tiles_soil_var_1_f01.png'); crops=op(V4/'fable-structures/crops_f01_sheet.png')
P={p.stem:op(p) for p in VP.glob('*.png')}
hb=P['house_back_r'].copy(); hb.paste((0,0,0,0),(100,84,hb.width,hb.height)); hb.paste((0,0,0,0),(70,100,hb.width,hb.height)); P['house_long']=hb
P['tree']=op(FB/'tree_f01.png'); P['stump']=op(FB/'stump_f01.png')
for n in('lantern_post','workbench','anvil','storage_chest','sack','magic_circle'): P[n]=op(ST/f'{n}_f01.png')
P['altar']=op(V4/'fable-structures/altar_f01.png'); P['altar2']=op(V4/'fable-structures/altar_up2_f01.png')
idle=op(FB/'body_f01_idle.png'); walk=op(FB/'body_f01_walk.png'); mer=op(R/'game/art/fable/merchant_f01_idle.png')
P['merchant']=mer.crop((0,0,mer.width//4,mer.height//3))
PRE=[((0x5d,0x7b,0x82),(0x41,0x4e,0x5e)),((0xa8,0x5a,0x42),(0x74,0x38,0x30)),((0x8a,0x86,0x4a),(0x5c,0x58,0x34)),((0xb0,0x8c,0x5c),(0x7a,0x5a,0x3c)),((0x8b,0x6a,0x80),(0x5c,0x44,0x58))]
def person(row,frame,pre,anim=walk):
    im=anim.crop((frame*32,row*32,frame*32+32,row*32+32)).copy(); a=np.array(im)
    for s,d in zip(PRE[0],PRE[pre]): a[(a[...,:3]==s).all(-1),:3]=d
    return Image.fromarray(a)
TW=P['tree'].crop(P['tree'].getbbox()).size
class Map:
    def __init__(s,w,h,seed=1):
        s.w,s.h=w,h; s.v=[['g']*(w+1) for _ in range(h+1)]; s.items=[]; s.flat=[]; s.lights=[]; s.r=random.Random(seed); s.keep=set()
    def rect(s,t,x0,y0,x1,y1):
        for j in range(max(0,y0),min(s.h,y1)+1):
            for i in range(max(0,x0),min(s.w,x1)+1): s.v[j][i]=t
    def oval(s,t,cx,cy,rx,ry):
        for j in range(s.h+1):
            for i in range(s.w+1):
                if ((i-cx)/rx)**2+((j-cy)/ry)**2<=1: s.v[j][i]=t
    def path(s,t,pts,w=1):
        for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
            n=max(abs(x1-x0),abs(y1-y0),1)*2
            for k in range(int(n)+1):
                x=x0+(x1-x0)*k/n; y=y0+(y1-y0)*k/n
                for a in range(w+1):
                    for b in range(w+1):
                        i,j=round(x-w/2+a),round(y-w/2+b)
                        if 0<=i<=s.w and 0<=j<=s.h: s.v[j][i]=t
    def put(s,n,x,y,flip=False): # x: centre in cells, y: feet in cells
        im=P[n] if isinstance(n,str) else n
        im=im.crop(im.getbbox()); im=im.transpose(0) if flip else im
        s.items.append((y*16,im,round(x*16-im.width/2),round(y*16-im.height)))
        if n=='lamp': s.lights.append((x*16+(8 if flip else -8),y*16-34,46))
        if n=='lantern_post': s.lights.append((x*16,y*16-20,46))
        if n in('altar','altar2'): s.lights.append((x*16,y*16-24,120))
        s.keep|={(i,j) for i in range(int(x-im.width/32),int(x+im.width/32)+1) for j in range(int(y-2),int(y)+1)}
    def win(s,x,y,r=26): s.lights.append((x*16,y*16,r))
    def field(s,x,y,w,h,row=0):
        for j in range(h):
            for i in range(w):
                s.flat.append((soil,(x+i)*16,(y+j)*16)); c=16
                s.flat.append((crops.crop(((2+(i+j)%3)*c,((row+j)%3)*c,(2+(i+j)%3)*c+c,((row+j)%3)*c+c)),(x+i)*16,(y+j)*16)); s.keep.add((x+i,y+j))
    def bridge(s,x,y): 
        im=P['bridge']; s.flat.append((im,round(x*16-im.width/2),round(y*16-im.height/2)))
    def forest(s,test,step=3):
        for j in range(2,s.h+3,step):
            for i in range(0,s.w+1,step):
                x=i+s.r.uniform(-.9,.9); y=j+s.r.uniform(-.8,.8)
                if test(x,y):
                    b=(x*16-40,y*16-76,x*16+40,y*16)
                    if any(b[0]<q[2]+q[1].width-6 and b[2]>q[2]+6 and b[1]<q[0]-4 and b[3]>q[3]+10 and q[1].size!=TW for q in s.items) or any(b[0]<fx+16 and b[2]>fx and b[1]<fy+16 and b[3]>fy for _,fx,fy in s.flat): continue
                    s.put('tree',x,y,s.r.random()<.5)
    def render(s,dusk=.0):
        for _ in range(12):
            bad=False
            for j in range(s.h):
                for i in range(s.w):
                    q=[(j,i),(j,i+1),(j+1,i),(j+1,i+1)]; k=frozenset(s.v[a][b] for a,b in q)
                    if k in OK: continue
                    bad=True
                    for a,b in q:
                        if 'w' in k:
                            if s.v[a][b] in 'dc' or _>8: s.v[a][b]='g'
                        elif s.v[a][b]=='g': s.v[a][b]='d'
            if not bad: break
        o=Image.new('RGBA',(s.w*16,s.h*16))
        for j in range(s.h):
            for i in range(s.w):
                o.paste(grass[0 if s.r.random()<.7 else s.r.randrange(4)],(i*16,j*16))
                k=tuple(s.v[a][b] for a,b in((j,i),(j,i+1),(j+1,i),(j+1,i+1)))
                if k!=('g',)*4:
                    t,x,y=TAB[k]; o.alpha_composite(SH[t].crop((x,y,x+16,y+16)),(i*16,j*16))
                elif (i,j) not in s.keep and s.r.random()<.17: o.alpha_composite(s.r.choice(decor),(i*16,j*16))
        def comp(im,x,y):
            l=max(0,-x); t=max(0,-y); im=im.crop((l,t,min(im.width,o.width-x),min(im.height,o.height-y)))
            if im.width>0 and im.height>0 and x+l<o.width and y+t<o.height: o.alpha_composite(im,(x+l,y+t))
        for f in s.flat: comp(*f)
        sh=Image.new('RGBA',o.size)
        for foot,im,x,y in sorted(s.items,key=lambda q:q[0]):
            w=im.width; e=np.zeros((o.height,o.width),bool); cy=foot-2; cx=x+w/2+2
            yy,xx=np.ogrid[max(0,int(cy-w/6)-2):min(o.height,int(cy+w/6)+3),0:o.width]
            if w<150 and yy.size:
                m=((xx-cx)/(w*.46))**2+((yy-cy)/max(3,w*.12))**2<=1; a=np.array(o); y0=yy[0,0]; sub=a[y0:y0+m.shape[0]]; sub[m,:3]=(sub[m,:3]*.68).astype('uint8'); o=Image.fromarray(a)
            comp(im,x,y)
        a=np.array(o)[...,:3].astype(float)
        if dusk:
            L=np.zeros(a.shape[:2]); yy,xx=np.mgrid[0:a.shape[0],0:a.shape[1]]
            for x,y,r in s.lights: L=np.maximum(L,np.clip(1-np.hypot(xx-x,(yy-y)*1.15)/r,0,1)**.8)
            L=np.floor(L*6)/6; amb=np.array([.80,.66,.62])*(1-dusk)+np.array([.50,.42,.52])*dusk
            t=amb+(np.array([1.18,1.04,.80])-amb)*L[...,None]; a=a*t
        return Image.fromarray(np.clip(a,0,255).astype('uint8'))
def lampplaza(full=True):
    m=Map(56,36,3); cx,cy=27,20
    m.path('d',[(27,36),(27,24)],2); m.path('d',[(0,21),(56,21)],2); m.path('d',[(27,14),(27,20)],2)
    m.rect('w',46,0,48,36); m.path('d',[(12,13),(12,21)],1); m.path('d',[(37.5,15),(37.5,21)],1); m.path('d',[(14,28),(27,28)],1); m.path('d',[(27,29),(38,29)],1)
    m.oval('c',cx,cy,8.5,5.5)
    m.put('chapel',27,13.2); m.win(26,10,30); m.bridge(47,21.5)
    if full:
        m.put('house_long',12,12.6); m.put('cottage',38.5,14.4); m.put('house_br',13,27.6); m.put('house_back_c',7,27.4); m.put('cottage',40,30.6,True); m.put('house_br',19,10.5)
        m.win(13,11,24); m.win(37,12.5,24); m.win(14,26,20)
        m.put('well',16.2,18.4); m.put('wood_chapel',32.5,12.8); m.put('crate_l',33.8,14); m.put('bench_l',21,25.2); m.put('bench_l',33,25.2)
        m.field(17,30,8,4); m.put('house_br',53,15); m.put('storage_chest',35.6,24)
        for i in range(9):
            t=math.radians(-90+i*40+20); m.put('lantern_post',cx+9.6*math.cos(t),cy+1+6.4*math.sin(t))
        for a in((20,22.6,1,0,1),(34,23,2,1,2),(16,21.5,1,4,3),(41,21.8,1,2,4),(27,30,0,1,2)): m.put(person(a[2] if a[2]<3 else 1,a[3],a[4]),a[0],a[1])
    else:
        m.put('house_br',13,27.6); m.put('stump',36,13); m.put('stump',11,12); m.put('wood_chapel',32.5,12.8); m.put('well',16.2,18.4)
        for i in(3,5): 
            t=math.radians(-90+i*40+20); m.put('lantern_post',cx+9.6*math.cos(t),cy+1+6.4*math.sin(t))
    m.put('altar2' if full else 'altar',cx,cy+1.5); m.put('merchant',32,21)
    m.forest(lambda x,y:(y<4.5 or y>33.5 and abs(x-27)>3 or x<3 and abs(y-21)>3 or x>53 and abs(y-21)>3 and y>17) and not 43<x<51); return m
def water():
    m=Map(56,36,5)
    m.path('w',[(0,8),(12,9),(20,13),(28,14)],3); m.path('w',[(28,14),(40,13),(48,20),(56,25)],3); m.oval('w',28,19,13.5,8)
    m.oval('g',28,19.5,9.5,5.6); m.oval('c',28,19.5,6,3.4)
    m.path('d',[(28,24),(28,36)],1); m.path('g',[(28,23),(28,29)],4); m.path('d',[(28,21),(28,36)],2)
    m.path('d',[(4,30),(52,30)],1); m.path('d',[(4,17),(13,17)],1); m.path('d',[(8,17),(8,30)],1); m.path('d',[(45,10),(45,6),(30,6),(18,6)],1); m.path('d',[(45,30),(47,28)],1)
    m.put('chapel',28,9.6); m.win(27,6.4,30); m.put('house_long',42,8.4); m.win(43,7,24); m.put('house_br',17,6.4); m.put('cottage',9,16); m.win(8,14.4,24); m.put('house_back_c',4,25.6); m.put('house_br',14,28.8); m.put('cottage',42,28.6,True); m.win(43,27,24)
    m.put('oak',51,17.6); m.put('altar2',28,20.8); m.put('well',20,29.4); m.put('lamp',24.5,23.6); m.put('lamp',31.5,23.6,True); m.put('merchant',33,20)
    for x,y in((24,31.6),(32,31.6),(12,18),(36,6.4),(22,6.6)): m.put('lantern_post',x,y)
    m.field(32,32,9,3,1); m.field(12,32,8,3); m.put('bench_l',35,29); m.put('wood_chapel',35,28); m.put('bench_l',22.6,20)
    for a in((26,27,0,1,1),(10,22,2,4,3),(38,30.6,1,1,4),(24,18.4,1,0,2)): m.put(person(a[2],a[3],a[4]),a[0],a[1])
    m.forest(lambda x,y:(y<3 and x<14 or y<3.5 and x>47 or x<1.5 or x>55 and y>28 or y>35.6 and abs(x-28)>3)); return m
def oak():
    m=Map(56,36,8); m.oval('d',28,20,16,9.5); m.oval('g',28,20,12.6,6.6); m.oval('c',28,21.5,6.4,3.6)
    m.path('d',[(28,29),(28,36)],2); m.path('d',[(0,22),(13,21)],1); m.path('d',[(43,20),(56,18)],1); m.path('d',[(28,24),(28,30)],1)
    m.put('oak',28,18.2); m.put('altar2',28,23)
    m.put('chapel',28,9.8) if False else None
    m.put('chapel',42.5,12.4); m.win(41.6,9.3,30); m.put('house_long',13,12.6); m.win(14,11,24); m.put('house_br',28,6.6); m.win(29,5.6,18); m.put('cottage',9.5,29.4); m.win(10.5,27.8,24); m.put('house_back_c',49,28.4); m.put('house_br',41,32.4); m.win(42,31.4,18); m.put('house_br',20,33); 
    m.put('well',38,22); m.put('merchant',34,22.6); m.put('stump',18.4,21.5); m.put('bench_t',19,18.6); m.put('bench_l',36.5,18.4); m.put('wood_chapel',19.6,11.6); m.put('crate_l',31.4,6.8)
    for i in range(9):
        t=math.radians(-90+i*40); m.put('lantern_post',28+14.4*math.cos(t),20.6+8.6*math.sin(t))
    m.field(33,27,5,3,1); m.field(18,26,5,3)
    for a in((24,24,1,1,1),(14,21,2,1,3),(42,16,0,4,4),(30,32,2,2,2)): m.put(person(a[2],a[3],a[4]),a[0],a[1])
    m.forest(lambda x,y:((x-28)/25)**2+((y-20)/16.5)**2>1.02 and abs(x-28)>3 and not(x<6 and abs(y-22)<2.6) and not (x>50 and abs(y-18)<2.6)); return m
if __name__=='__main__':
    o=Path(__file__).parent
    jobs={'lamp':(lampplaza,()),'water':(water,()),'oak':(oak,()),'grow':(lampplaza,(False,))}
    for k in (sys.argv[1:] or jobs):
        f,a=jobs[k]; im=f(*a).render(.12); im.save(o/f'{k}.png'); print(k,im.size)
