"""Building kit: whole buildings drawn pixel by pixel in the fable palette. Light from the upper left."""
import hashlib
from PIL import Image
def H(s): return tuple(int(s[i:i+2],16) for i in (0,2,4))+(255,)
K=H("19100f")
WOOD=[H(c) for c in ("ae7344","915c3e","734430","582e26","3f221f")]
PLAS=[H(c) for c in ("e3c39b","c7a482","a08973","827164")]
STON=[H(c) for c in ("bba58a","a08973","827164","6c5d58","534445")]
RED=[H(c) for c in ("e99e4d","d7804e","bf5e3d","8a4032","582e26")]
BLUE=[H(c) for c in ("a3b5b5","7f969c","5d7b82","414e5e","322f39")]
HAY=[H(c) for c in ("f6c567","d8a943","b6803a","8c521d","582e26")]
PLUM=[H(c) for c in ("c08a86","a4625c","84474a","5f3239","3f221f")]
GLOW=[H(c) for c in ("fbe179","f6c567","e99e4d","cc8630")]
def rnd(*a): return hashlib.md5(repr(a).encode()).digest()[0]/255
class C:
    def __init__(s,w,h): s.w,s.h=w,h; s.p={}
    def px(s,x,y,c):
        if 0<=x<s.w and 0<=y<s.h: s.p[(int(x),int(y))]=c
    def rect(s,x0,y0,x1,y1,c):
        for y in range(y0,y1+1):
            for x in range(x0,x1+1): s.px(x,y,c)
    def box(s,x0,y0,x1,y1,c,k=K):
        s.rect(x0,y0,x1,y1,k); s.rect(x0+1,y0+1,x1-1,y1-1,c)
    def outline(s,k=K,only=None):
        add=[]
        for (x,y) in s.p:
            for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
                q=(x+dx,y+dy)
                if q not in s.p and 0<=q[0]<s.w and 0<=q[1]<s.h: add.append(q)
        for q in add: s.p[q]=k
    def paste(s,o,dx,dy):
        for (x,y),c in o.p.items(): s.px(x+dx,y+dy,c)
    def img(s):
        im=Image.new("RGBA",(s.w,s.h))
        for q,c in s.p.items(): im.putpixel(q,c)
        return im
def tile(pal,u,v,sd,sh=0,tw=7,th=6):
    """colour of a roof tile: v down the slope, u along the eave"""
    r=v//th; t=v%th; uu=u+(tw//2 if r%2 else 0); i=uu//tw; a=uu%tw
    if t==th-1: c=3 if a not in(0,) else 4
    elif a==0: c=3 if t>0 else 2
    elif t==th-2 and a in(1,tw-1): c=3
    else:
        n=rnd(sd,r,i); c=2 if n<.62 else 1
        if t==0: c=max(c,2)          # the shadow of the row above
        elif t==1 and a in(1,2,3): c=1
        elif n>.9 and t==1: c=0
        if n<.1: c=3 if t in(2,) and a in(3,4) else 2
    return pal[min(4,c+sh)]
def thatch(pal,u,v,h,sd):
    n=rnd(sd,u//1,(v+int(rnd(sd,u)*7))//5)
    c=1 if n<.42 else 2 if n<.86 else 3
    if v%13 in(11,12) and rnd(sd,u,"b",v//13)<.75: c=3
    if v<3: c=max(0,c-1)
    return pal[c]
def side_roof(c,x0,y0,x1,y1,pal,inset=3,sd="a",kind="tile",ridge=True):
    """ridge across: eave from x0 to x1 at y1, the ridge at y0"""
    h=y1-y0
    for y in range(y0,y1+1):
        k=round(inset*(y1-y)/h)
        for x in range(x0+k,x1-k+1):
            v=y-y0
            col=tile(pal,x-x0,v,sd) if kind=="tile" else thatch(pal,x,v,h,sd)
            if x>=x1-k-1: col=pal[3]
            c.px(x,y,col)
        c.px(x0+k-1,y,K); c.px(x1-k+1,y,K)
    c.rect(x0,y1,x1,y1,pal[4]); c.rect(x0-1,y1+1,x1+1,y1+1,K)
    if kind=="hay": 
        for x in range(x0,x1+1): c.px(x,y1+(1 if rnd(sd,x,"e")<.4 else 0),pal[3])
        for x in range(x0-1,x1+2): c.px(x,y1+2,K)
    if ridge:
        a,b=x0+inset-1,x1-inset+1
        c.rect(a-1,y0-3,b+1,y0+1,K)
        for x in range(a,b+1):
            c.px(x,y0-2,pal[0]); c.px(x,y0-1,pal[1]); c.px(x,y0,pal[2 if (x-a)%9 else 3])
            if (x-a)%9==0: c.px(x,y0-1,pal[3])
def gable_roof(c,cx,y0,half,slope,depth,pal,sd="g",kind="tile"):
    """ridge toward the viewer: peak at (cx,y0); front gable apex at y0+depth; both slopes fall `slope` px over `half`"""
    for dx in range(-half,half+1):
        u=abs(dx); top=y0+round(u*slope/half)
        for v in range(depth+1):
            y=top+v
            col=tile(pal,v+2,u,sd+("l" if dx<0 else "r"),0 if dx<0 else 1,tw=8,th=6) if kind=="tile" else thatch(pal,v,u,half,sd)
            c.px(cx+dx,y,col)
        c.px(cx+dx,top-1,K); 
        if u==half:
            for v in range(-1,depth+2): c.px(cx+dx+(1 if dx>0 else -1),top+v,K)
    for v in range(-1,depth): c.px(cx,y0+v,pal[0]); c.px(cx-1,y0+v+1,pal[1]); c.px(cx+1,y0+v+1,pal[2])
    c.px(cx,y0-2,K); c.px(cx-1,y0-1,K); c.px(cx+1,y0-1,K)
def barge(c,cx,ya,half,slope,lit=True,over=0):
    """the boards along the front of a gable, apex (cx,ya)"""
    for dx in range(-half-over,half+over+1):
        y=ya+round(abs(dx)*slope/half)
        L=dx<=0
        for k,col in enumerate((K,WOOD[0] if L else WOOD[1],WOOD[1] if L else WOOD[2],WOOD[3],K)): c.px(cx+dx,y+k,col)
    c.rect(cx-1,ya+1,cx+1,ya+4,WOOD[2]); c.px(cx,ya,K)
def plaster(c,x0,y0,x1,y1,sd="p"):
    for y in range(y0,y1+1):
        for x in range(x0,x1+1):
            n=rnd(sd,x//4,y//3); m=rnd(sd,x,y)
            col=PLAS[1]
            if n>.8: col=PLAS[0]
            elif n<.1 and m<.6: col=PLAS[2]
            c.px(x,y,col)
def stone(c,x0,y0,x1,y1,sd="s",bw=8,bh=5,sh=0):
    for y in range(y0,y1+1):
        for x in range(x0,x1+1):
            r=(y-y0)//bh; t=(y-y0)%bh; xx=x-x0+(bw//2 if r%2 else 0); i=xx//bw; a=xx%bw
            n=rnd(sd,r,i); k=2 if n<.6 else 1 if n<.85 else 3
            if t==bh-1 or a==bw-1: k=4 if t==bh-1 and a%3 else 3
            elif t==0 and a<bw-2: k=max(0,k-1)
            c.px(x,y,STON[min(4,k+sh)])
def beam(c,x0,y0,x1,y1):
    """a timber: outlined, lit on top/left"""
    c.rect(x0,y0,x1,y1,WOOD[2])
    if x1-x0>=y1-y0:
        c.rect(x0,y0,x1,y0,WOOD[1]); c.rect(x0,y1,x1,y1,WOOD[4])
        for x in range(x0+4,x1,11): c.px(x,y0+1,WOOD[3]); c.px(x+1,y0+1,WOOD[3])
    else:
        c.rect(x0,y0,x0,y1,WOOD[1]); c.rect(x1,y0,x1,y1,WOOD[4])
        for y in range(y0+3,y1,9): c.px(x0+1,y,WOOD[3]); c.px(x0+1,y+1,WOOD[3])
def brace(c,x0,y0,x1,y1):
    n=max(abs(x1-x0),abs(y1-y0))
    for i in range(n+1):
        x=round(x0+(x1-x0)*i/n); y=round(y0+(y1-y0)*i/n)
        c.px(x-1,y,WOOD[1]); c.px(x,y,WOOD[2]); c.px(x+1,y,WOOD[2]); c.px(x+2,y,WOOD[4])
def window(c,x,y,w=11,h=11,lit=True,shut=None,box=False):
    c.box(x,y,x+w-1,y+h-1,WOOD[1]); c.rect(x+2,y+2,x+w-3,y+h-3,K)
    for yy in range(y+3 if h>9 else y+2,y+h-3+(0 if h>9 else 1)):
        for xx in range(x+3,x+w-3):
            c.px(xx,yy,(GLOW[1] if yy<y+h//2 else GLOW[2]) if lit else (BLUE[3] if xx+yy<x+y+w else BLUE[4]))
    m=x+w//2; c.rect(m,y+2,m,y+h-3,WOOD[3]); c.rect(x+2,y+h//2,x+w-3,y+h//2,WOOD[3])
    if lit: c.px(x+3,y+3,GLOW[0]); c.px(x+4,y+3,GLOW[0])
    c.rect(x-1,y+h-1,x+w,y+h-1,WOOD[0]); c.rect(x-1,y+h,x+w,y+h,K)
    if shut:
        for sx in (x-6,x+w):
            c.box(sx,y,sx+5,y+h-1,shut[2]); c.rect(sx+1,y+1,sx+1,y+h-2,shut[1])
            for yy in range(y+3,y+h-2,3): c.rect(sx+2,yy,sx+4,yy,shut[3])
    if box:
        c.box(x-1,y+h,x+w,y+h+3,WOOD[2])
        for i,xx in enumerate(range(x-1,x+w+1)):
            c.px(xx,y+h-1,H("6d5924") if i%2 else H("948134")); 
            if i%3==1: c.px(xx,y+h-2,(H("bf5e3d"),H("f6c567"),H("f0dcc0"))[i//3%3])
def door(c,x,y,w=14,h=25,arch=False,frame=WOOD,col=WOOD):
    """x,y the top-left of the frame; the sill at y+h-1"""
    def inside(xx,yy,m):
        if not arch: return True
        r=(w-1)/2; cx=x+r; cy=y+r
        return yy>=cy or (xx-cx)**2+(yy-cy)**2<=(r-m+.35)**2
    for yy in range(y,y+h):
        for xx in range(x,x+w):
            if inside(xx,yy,0): c.px(xx,yy,K)
            if x<xx<x+w-1 and yy>y and inside(xx,yy,1): c.px(xx,yy,frame[1] if xx<x+w//2 else frame[2])
    for yy in range(y+3,y+h):
        for xx in range(x+3,x+w-3):
            if inside(xx,yy,3):
                a=(xx-x-3)%4; k=col[1] if a==0 else col[3] if a==3 else col[2]
                if yy<y+5: k=col[3]
                c.px(xx,yy,k)
        for xx in (x+2,x+w-3):
            if inside(xx,yy,2): c.px(xx,yy,K)
    if not arch: c.rect(x+2,y+2,x+w-3,y+2,K)
    for yy in (y+9,y+h-6): c.rect(x+3,yy,x+w-6,yy,K if False else H("414e5e"))
    c.px(x+w-5,y+h//2+2,GLOW[1]); c.px(x+w-5,y+h//2+3,GLOW[3])
    c.rect(x-1,y+h,x+w,y+h+1,STON[1]); c.rect(x-1,y+h+2,x+w,y+h+2,K); c.rect(x-1,y+h+1,x+w,y+h+1,STON[2]); c.px(x-2,y+h,K); c.px(x-2,y+h+1,K); c.px(x+w+1,y+h,K); c.px(x+w+1,y+h+1,K)
def chimney(c,x,y,w,h,sd="c",smoke=False):
    stone(c,x,y,x+w-1,y+h-1,sd,6,4); c.rect(x+w-2,y,x+w-1,y+h-1,STON[3])
    for yy in range(y,y+h): c.px(x-1,yy,K); c.px(x+w,yy,K)
    c.box(x-2,y-4,x+w+1,y,STON[1]); c.rect(x-1,y-1,x+w,y-1,STON[3]); c.rect(x+1,y-4,x+w-2,y-4,K); c.box(x+1,y-7,x+w-2,y-4,STON[3]); c.rect(x+2,y-6,x+w-3,y-6,STON[2])
def dormer(c,cx,y,pal,w=17,lit=True):
    half=w//2; s=half
    c.rect(cx-half+2,y+s,cx+half-2,y+s+10,WOOD[2]); 
    for yy in range(y+s,y+s+11): c.px(cx-half+1,yy,K); c.px(cx+half-1,yy,K)
    for dx in range(-half+2,half-1):
        for yy in range(y+abs(dx)+2,y+s): c.px(cx+dx,yy,PLAS[1])
    window(c,cx-4,y+s-1,9,9,lit)
    c.rect(cx-half+1,y+s+10,cx+half-1,y+s+10,K)
    for dx in range(-half,half+1):
        t=y+abs(dx)
        for k,col in enumerate((K,pal[0] if dx<0 else pal[1],pal[1] if dx<0 else pal[2],pal[2] if dx<0 else pal[3],K)): c.px(cx+dx,t+k-2,col)
def barrel(c,x,y):
    for yy in range(12):
        b=1 if yy in(0,11) else 0
        for xx in range(b,10-b):
            k=WOOD[1] if xx<4 else WOOD[2] if xx<8 else WOOD[3]
            if xx in(b,9-b) or yy in(0,11): k=K
            elif yy in(3,8): k=BLUE[3]
            elif yy==1: k=WOOD[0]
            elif xx in(3,6): k=WOOD[3]
            c.px(x+xx,y+yy,k)
def crate(c,x,y,s=11):
    c.box(x,y,x+s,y+s,WOOD[2]); c.rect(x+1,y+1,x+s-1,y+2,WOOD[0]); c.rect(x+1,y+3,x+s-1,y+3,K)
    for i in range(4,s): c.px(x+i-2,y+i,WOOD[1]); c.px(x+i-1,y+i,WOOD[4])
    c.rect(x+1,y+s-1,x+s-1,y+s-1,WOOD[3])
def logs(c,x,y,n=4,rows=3):
    for r in range(rows):
        for i in range(n-r):
            X=x+i*6+r*3; Y=y-r*5
            c.box(X,Y,X+6,Y+5,WOOD[1]); c.rect(X+2,Y+2,X+4,Y+3,WOOD[0]); c.px(X+3,Y+2,WOOD[3])
            for q in ((X,Y),(X+6,Y),(X,Y+5),(X+6,Y+5)): c.p.pop(q,None) if r==rows-1 or False else None
def lantern(c,x,y):
    c.rect(x,y,x+4,y,K); c.box(x,y+1,x+4,y+7,GLOW[1]); c.px(x+2,y+3,GLOW[0]); c.px(x+2,y+4,H("ffffff")); c.rect(x+1,y+6,x+3,y+6,GLOW[2]); c.px(x+2,y-1,K)
def grass(c,x0,x1,y,sd="t",d=.5):
    for x in range(x0,x1+1):
        if rnd(sd,x)<d:
            h=1+int(rnd(sd,x,1)*3)
            for k in range(h): c.px(x,y-k,H("6d5924") if k<h-1 else H("948134"))
