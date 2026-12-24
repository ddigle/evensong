"""Village props drawn by code with kit.py's palette and light (upper left). Each function returns a C; the sheet: props.py <png>."""
from kit import *
import math
LEAF=[H(c) for c in ("b6983e","948134","6d5924","483b19","322e1d")]
FALL=[H(c) for c in ("e99e4d","cc8630","8c521d","584d23","322e1d")]
CLOTH=H("f0dcc0"); CLOTH2=H("c7a482"); PINK=H("d48f81"); ROSE=H("a85a42"); IRON=BLUE
MAP={"K":K,".":None,"w":WOOD[0],"x":WOOD[1],"y":WOOD[2],"z":WOOD[3],"v":WOOD[4],"s":STON[0],"t":STON[1],"u":STON[2],"d":STON[3],"e":STON[4],
 "r":RED[2],"R":RED[1],"q":RED[3],"o":GLOW[2],"g":GLOW[1],"G":GLOW[0],"O":GLOW[3],"b":BLUE[1],"B":BLUE[2],"n":BLUE[3],"N":BLUE[4],"a":BLUE[0],
 "l":LEAF[0],"m":LEAF[1],"h":LEAF[2],"H":LEAF[3],"c":CLOTH,"C":CLOTH2,"p":PINK,"P":PLUM[2],"i":PLAS[1],"I":PLAS[2],"j":PLAS[3],"f":HAY[1],"F":HAY[2],"A":HAY[0],"D":HAY[3],"W":H("fff4dc")}
def art(rows):
    c=C(max(map(len,rows)),len(rows))
    for y,r in enumerate(rows):
        for x,ch in enumerate(r):
            if MAP.get(ch): c.px(x,y,MAP[ch])
    return c
def blob(c,cx,cy,rx,ry,pal,sd,flowers=()):
    """a leafy clump: tufts lit from the upper left"""
    for y in range(int(cy-ry)-1,int(cy+ry)+2):
        for x in range(int(cx-rx)-1,int(cx+rx)+2):
            e=((x+.5-cx)/rx)**2+((y+.5-cy)/ry)**2+(rnd(sd,x//2,y//2)-.5)*.28
            if e<=1:
                s=(x-cx)/rx*.5+(y-cy)/ry*.8+(rnd(sd,x//2,y//2,1)-.5)*.9
                c.px(x,y,pal[0] if s<-.62 else pal[1] if s<.05 else pal[2] if s<.6 else pal[3])
    for f,n in flowers:
        for i in range(n):
            a=rnd(sd,f,i)*6.28; r=rnd(sd,f,i,2)**.5*.8; x=int(cx+math.cos(a)*r*rx); y=int(cy+math.sin(a)*r*ry*.8)
            c.px(x,y,f); c.px(x+1,y,f); c.px(x,y+1,f) 
def bush(sd="b1",pal=LEAF,w=22,h=15,flowers=()):
    c=C(w,h); blob(c,w/2,h/2,w/2-1.4,h/2-1.2,pal,sd,flowers); c.outline(LEAF[4]); return c
def fence(n=3,ends=True):
    """n spans of 16 px"""
    c=C(16*n+4,17)
    for k in range(n):
        x=2+16*k
        for y in (5,10): c.rect(x,y-1,x+16,y+2,K); c.rect(x,y,x+16,y,WOOD[1]); c.rect(x,y+1,x+16,y+1,WOOD[3])
    for k in range(n+1):
        x=16*k; c.box(x,1,x+3,16,WOOD[2]); c.rect(x+1,2,x+1,15,WOOD[1]); c.rect(x+1,1,x+2,1,WOOD[0]); c.rect(x+1,0,x+2,0,K); 
    return c
def fence_v(n=2):
    """a fence going away: posts one over another"""
    c=C(4,16*n+16)
    c.rect(0,3,3,16*n+12,K); c.rect(1,3,1,16*n+12,WOOD[1]); c.rect(2,3,2,16*n+12,WOOD[3])
    for k in range(n+1):
        y=16*k; c.box(0,y,3,y+15,WOOD[2]); c.rect(1,y+1,1,y+14,WOOD[1]); c.rect(1,y+1,2,y+1,WOOD[0])
    return c
def wall(n=3):
    """low field-stone wall"""
    c=C(16*n,15); 
    for y in range(3,14):
        for x in range(1,16*n-1):
            r=(y-3)//4; bw=9; xx=x+(4 if r%2 else 0); i=xx//bw; a=xx%bw; t=(y-3)%4; m=rnd("wl",r,i); k=2 if m<.6 else 1
            if t==3 or a==0: k=4
            elif t==0: k-=1
            c.px(x,y,STON[k])
    for i in range(0,16*n-2,8):
        h=int(rnd("wc",i)*2); c.box(i,1-0+h,min(i+8,16*n-1),5+h,STON[1]); c.rect(i+1,2+h,min(i+7,16*n-2),2+h,STON[0]); c.rect(i+1,4+h,min(i+7,16*n-2),4+h,STON[2])
    for x in range(3,16*n-3):
        if rnd("wm",x//3)<.22: c.px(x,6+int(rnd("wm",x//3,1)*6),LEAF[1]); c.px(x,7+int(rnd("wm",x//3,1)*6),LEAF[2])
    c.outline(); return c
def stall(pal=(RED[2],RED[3])):
    c=C(48,44)
    for x in (4,41): beam(c,x,14,x+2,42); [c.px(x-1,y,K) or c.px(x+3,y,K) for y in range(14,43)]; c.rect(x-1,43,x+3,43,K)
    c.rect(7,18,40,28,WOOD[4])
    c.box(2,28,45,39,WOOD[2]); c.rect(3,29,44,30,WOOD[0]); c.rect(3,31,44,31,K)
    for x in range(8,45,6): c.rect(x,32,x,38,WOOD[3])
    goods=[("r","q"),("o","O"),("m","h"),("f","D"),("p","P")]
    for i,(a,b) in enumerate(goods):
        x=5+i*8; c.box(x-1,24,x+6,29,WOOD[1])
        for k in range(3): c.px(x+k*2,23,MAP[a]); c.px(x+1+k*2,23,MAP[b]); c.px(x+k*2,24,MAP[a]); c.px(x+1+k*2,24,MAP[a]); c.px(x+k*2,22,K)
    for y in range(3,17):
        k=(17-y)//5
        for x in range(1+k,47-k):
            i=(x-1)//6; a=i%2==0
            col=(pal[0] if y>5 else RED[1]) if a else (CLOTH if y>5 else H("fff4dc"))
            if y>13: col=pal[1] if a else CLOTH2
            if y==16 and (x-1)%6 in(0,5): continue
            c.px(x,y,col)
    c.outline(); return c
def wheel(c,cx,cy,r):
    for y in range(-r-1,r+2):
        for x in range(-r-1,r+2):
            d=(x*x+y*y)**.5
            if d<=r+.4: 
                if d>r-.7: c.px(cx+x,cy+y,K)
                elif d>r-1.9: c.px(cx+x,cy+y,WOOD[1] if x+y<0 else WOOD[3])
                elif x==0 or y==0 or abs(x)==abs(y): c.px(cx+x,cy+y,WOOD[1])
                else: c.px(cx+x,cy+y,WOOD[4])
    c.px(cx,cy,K)
def cart():
    c=C(50,32)
    c.rect(38,17,48,18,WOOD[2]); c.rect(38,16,48,16,WOOD[1])
    for x in range(5,38):
        t=4+int(3*rnd("hc",x//2)+abs(x-21)/5)
        for y in range(t,16): c.px(x,y,HAY[0] if rnd("hx",x,y//2)<.2 else HAY[1] if rnd("hx",x,y//2)<.7 else HAY[2])
    c.rect(4,13,38,21,WOOD[2]); c.rect(4,13,38,13,WOOD[0]); c.rect(4,17,38,17,WOOD[4]); c.rect(4,21,38,21,WOOD[3])
    for x in (9,20,31): c.rect(x,12,x+1,21,WOOD[1])
    c.outline(); wheel(c,13,23,7); wheel(c,31,23,7); return c
def hay():
    c=C(28,24)
    for y in range(24):
        for x in range(28):
            if ((x-13.5)/12.5)**2+((y-22)/20)**2<=1 and y<23:
                n=rnd("hs",x+y//3,y//4); c.px(x,y,HAY[0] if n<.16 and x<17 else HAY[1] if n<.62 else HAY[2] if n<.9 else HAY[3])
    for x in range(3,25):
        for y0 in (12,17): 
            if ((x-13.5)/12.5)**2+((y0-22)/20)**2<=1: c.px(x,y0+(1 if 8<x<19 else 0),HAY[3])
    c.outline(); return c
def laundry():
    c=C(54,32)
    for x in (2,49): beam(c,x,3,x+2,30); [c.px(x-1,y,K) or c.px(x+3,y,K) for y in range(3,31)]; c.rect(x-1,31,x+3,31,K); c.rect(x-1,2,x+3,2,K)
    for x in range(5,49): c.px(x,5+round(2*math.sin((x-5)/44*3.14)),K)
    for x,w,h,a,b in ((7,10,13,CLOTH,CLOTH2),(19,8,10,BLUE[1],BLUE[2]),(29,9,14,PINK,ROSE),(40,7,9,CLOTH,CLOTH2)):
        y=6+round(2*math.sin((x+w/2-5)/44*3.14)); c.box(x,y,x+w-1,y+h,a)
        for k in range(2,w-1,3): c.rect(x+k,y+3,x+k,y+h-1,b)
        c.rect(x+1,y+h-1,x+w-2,y+h-1,b); c.px(x+1,y-1,WOOD[0]); c.px(x+w-2,y-1,WOOD[0])
    return c
def flowers(sd="f1",cols=("r","g","c"),w=26,h=12):
    c=C(w,h)
    for x in range(1,w-1):
        for y in range(4,h-1):
            if (x-w/2)**2/(w/2-1)**2+(y-h*.62)**2/(h*.4)**2<=1: c.px(x,y,LEAF[2] if rnd(sd,x//2,y//2)<.6 else LEAF[1])
    for i in range(9):
        x=2+int(rnd(sd,i)*(w-6)); y=1+int(rnd(sd,i,1)*(h-5)); f=MAP[cols[i%len(cols)]]
        c.px(x+1,y+3,LEAF[1]); c.px(x+1,y,f); c.px(x,y+1,f); c.px(x+2,y+1,f); c.px(x+1,y+2,f); c.px(x+1,y+1,GLOW[1] if f!=GLOW[1] else H("fff4dc"))
    c.outline(LEAF[3]); return c
def well():
    c=C(34,42)
    stone(c,5,26,28,39,"we",8,5); 
    for x in range(5,29):
        for y in range(23,28):
            d=((x-16.5)/12.5)**2+((y-26)/3.4)**2
            if d<=1: c.px(x,y,STON[0] if d>.55 and y<26 else STON[1] if d>.55 else BLUE[4] if y<26 else BLUE[3])
    for x in (4,27): beam(c,x,11,x+2,30)
    c.rect(7,16,26,16,WOOD[1]); c.rect(7,17,26,17,WOOD[3]); c.rect(15,18,15,22,CLOTH2)
    c.rect(13,20,18,24,WOOD[1]); c.rect(13,21,18,21,IRON[3]); c.rect(18,20,18,24,WOOD[3])
    for y in range(2,13):
        k=round((y-2)*.55)
        for x in range(9-k,26+k): c.px(x,y,tile(RED,x,y-2,"wr",tw=6,th=4))
    c.outline(); return c
def bench():
    c=C(28,15); c.box(1,1,26,5,WOOD[1]); c.rect(2,2,25,2,WOOD[0]); c.box(0,7,27,10,WOOD[1]); c.rect(1,8,26,8,WOOD[0]); c.rect(1,9,26,9,WOOD[2])
    for x in (3,22): c.box(x,10,x+3,14,WOOD[3]); c.rect(x,5,x+3,7,K); c.rect(x+1,5,x+2,7,WOOD[2])
    return c
def table():
    c=C(38,20)
    for x in (1,29): c.box(x,10,x+7,13,WOOD[1]); c.rect(x+1,11,x+6,11,WOOD[0]); c.box(x+1,13,x+2,18,WOOD[3]); c.box(x+5,13,x+6,18,WOOD[3])
    c.box(6,5,31,11,WOOD[1]); c.rect(7,6,30,7,WOOD[0]); c.rect(7,10,30,10,WOOD[3]); c.box(9,11,12,19,WOOD[2]); c.box(25,11,28,19,WOOD[2])
    for x in (11,22): c.box(x,1,x+4,6,GLOW[2]); c.rect(x+1,2,x+3,2,CLOTH); c.px(x+5,3,K); c.px(x+5,4,K)
    return c
def signpost():
    return art(["......KKK.........","......KwK.........","KKKKKKKxKKKKKK....","KwwwwwwxwwwwwwK...","KxxzzxxxzzzxxxxK..","KxxxxxxxxxxxxxK...","KKKKKKKxKKKKKK....","......KxK.........","...KKKKxKKKKKKKK..","..KwwwwxwwwwwwwK..",".KxxzzzxxzzxxxxK..","..KxxxxxxxxxxxxK..","...KKKKxKKKKKKKK..","......KxK.........","......KxzK........","......KxzK........","......KxzK........","......KxzK........","......KxzK........","....KKKxzKKK......","...KuuuuuuudK.....","...KKKKKKKKKK....."])
def board():
    c=C(32,31)
    for x in (4,25): c.box(x,8,x+3,30,WOOD[2]); c.rect(x+1,9,x+1,29,WOOD[1])
    c.box(1,7,30,23,WOOD[3]); c.rect(2,8,29,9,WOOD[1])
    for x,y,w,h,k in ((4,11,7,9,CLOTH),(13,12,6,7,H("fff4dc")),(21,11,7,8,CLOTH2)):
        c.rect(x,y,x+w-1,y+h-1,k); [c.rect(x+1,yy,x+w-2,yy,WOOD[2]) for yy in range(y+2,y+h-1,2)]; c.px(x+w//2,y,RED[2])
    for y in range(1,7): c.rect(4-(y+1)//2,y,27+(y+1)//2,y,RED[1] if y==1 else RED[2] if y%3 else RED[3])
    c.outline(); return c
def barrels():
    c=C(24,22); barrel(c,0,3); barrel(c,12,4); barrel(c,6,9); return c
def crates():
    c=C(26,26); crate(c,2,2,11); crate(c,0,13,12); crate(c,13,14,11); return c
def sacks():
    return art([".......KKK..........",".....KKcCKK.........","....KcccCCjK........","....KccccCCjK.......","..KKKccccCCjKKK.....",".KccKcccCCjKcCKK....","KcccCKKCCjKcccCjK...","KccccCKKKKccccCCjK..","KccccCCjKccccCCCjK..","KcccCCCjKcccCCCCjK..","KcccCCjjKccCCCCjjK..",".KCCCjjK.KCCCCjjK...","..KKKKK...KKKKKK...."])
def woodpile():
    c=C(34,26); logs(c,1,19,5,4); c.outline(); return c
def chop():
    return art(["..............KK..","............KKanK.","...........KzKannK","..........KxK.KnK.",".........KxK...K..","........KxK.......","..KKKKKKxKKKK.....",".KwwwwwKKwwwwK....","KwwxwwwwwwxwwwK...","KKwwwwwwwwwwwKK...","KxKKKKKKKKKKKzK...","KxxzxxxzxxyzyzK...","KxxzxxxzxxyzyzK...","KxxzxxxzxxyzyzK...",".KKKKKKKKKKKKK...."])
def trough():
    c=C(32,15); c.box(1,3,30,11,WOOD[2]); c.rect(2,4,29,6,BLUE[2]); c.rect(4,4,14,4,BLUE[0]); c.rect(18,5,25,5,BLUE[1]); c.rect(2,7,29,7,K); c.rect(2,8,29,8,WOOD[1]); [c.box(x,9,x+3,14,WOOD[3]) for x in (3,25)]; return c
def scarecrow():
    return art(["......KKKKK.......",".....KfffFFK......","...KKfffffFFKK....","..KFFFFFFFFFFDK...","...KKKiiiiIKKK....",".....KiKiKIK......",".....KiiiiIK......","KKK...KIIIK...KKK.","KfKKKKKrrrKKKKKfK.","KfFrrrrrrrrrqqFfK.","KKKqrrrrrrrqqqKKK.","...KKKrrgrqKKK....",".....KrrrrqK......",".....KrrgrqK......",".....KrrrrqK......",".....KKffFKK......","......KFxFK.......",".......KxK........",".......KxK........",".......KxK........",".......KxK........",".......KKK........"])
def pumpkins():
    return art([".......KK.............","......KhK....KK.......","...KKKKhKKKKKhK.......","..KRKRRmRKrKKhKKK.....",".KRRKRRRRKrrKRKRrKK...","KRRKRRRRRRKrrKRRKrqK..","KRRKRRRRRrKrrKRRKrqK..","KrRKRRRRrrKrqKRrKqqK..","KrrKrRRrrrKqqKrrKqqK..",".KqrKrrrrKqqKqqKqqK...","..KKKKKKKKKKKKKKKK...."])
def hive():
    return art(["....KKKK......","..KKAAffKK....",".KAAfffFFFK...",".KKKKKKKKKK...","KAAffffFFFFK..","KKKKKKKKKKKK..","KAAfKKKFFFFK..","KAffKNKFFFDK..","KKKKKKKKKKKK..",".KAffffFFDK...",".KKKKKKKKKK...","KwwwwwwxxxxK..","KKKKKKKKKKKK..",".KxK....KzK...",".KxK....KzK...",".KKK....KKK..."])
def graves():
    return art(["....KKKK..............","...KttttK.............","..KtttttuK............","..KtKKKuuK.....KKKK...","..KttttuuK....KttttK..","..KtKKuuuK...KttttuuK.","..KttttuuK...KtKKKuuK.","..KttttuuK...KttttuuK.","..KttttudK...KttttudK.",".KKttmtudKK.KKtmttudKK",".KhmKmhKmhK.KmhKhmKmhK","..KKKKKKKK...KKKKKKKK."])
def wheelbarrow():
    c=C(32,18); c.rect(20,7,30,8,WOOD[2]); c.rect(20,6,30,6,WOOD[1])
    for y in range(4,12): c.rect(5+(y-4)//2,y,23-(y-4)//3,y,WOOD[0] if y==4 else WOOD[2] if y<10 else WOOD[3])
    blob(c,14,4,8,3.6,[H("8a4032"),H("734430"),H("582e26"),H("3f221f")],"wb"); c.rect(20,12,21,16,WOOD[3]); c.outline(); wheel(c,6,13,4); return c
def shrine():
    """a small stone lantern with a flame"""
    return art([".....KKKK......","...KKssttKK....","..KsssttttuK...",".KKKKKKKKKKKK..","...KtKGgoKuK...","...KtKGgoKuK...","...KtKggOKuK...","..KKKKKKKKKK...",".KssttttttuuK..",".KKKKKKKKKKKK..","....KttuuK.....","....KttuuK.....","....KttuuK.....","....KttuuK.....","..KKKKKKKKKK...",".KstttttuuudK..",".KKKKKKKKKKKK.."])
def rocks(sd=1):
    return art([".....KKKK...........","...KKsttuKK.........","..KsstttuudK...KKK..",".KssttttuuudK.KstuK.",".KstttmmuuudKKsttudK","KstttmmhuuuddKttuudK","KtttuuuuuuddeKtuudeK","KKuuuudddddeeKKKKKK.","..KKKKKKKKKKK......."]) if sd==1 else art(["...KKKK....","..KsttuKK..",".KstttuudK.","KsttmmuuddK","KttmhuuudeK",".KKKKKKKKK."])
def reeds():
    c=C(28,26)
    for i in range(12):
        x=3+int(rnd("rd",i)*21); h=9+int(rnd("rd",i,1)*11); b=i%3==0; lean=1 if i%2 else 0
        for k in range(h): c.px(x+(lean if k>h*.6 else 0),24-k,LEAF[0] if k>h*.45 else LEAF[1])
        if b: X=x+lean; [c.px(X,24-h-k+1,WOOD[1]) or c.px(X+1,24-h-k+1,WOOD[2]) for k in range(4)]
    c.outline(LEAF[3]); return c
def lily():
    return art([".KKKKKK..............","KllllllK......KKKK...","KllmmKKmK....KlllmK..","KlmmmppmK...KllmKmK..","KmmmmgpmK....KmmmK...",".KKKKKKK......KKK....","......KKKKK..........",".....KlllmmK.........","......KKKKK.........."])
def dock():
    c=C(22,34)
    for y in range(0,30):
        t=y%5; c.rect(1,y,20,y,K if t==4 else WOOD[0] if t==0 else WOOD[1] if t<3 else WOOD[2])
        c.px(0,y,K); c.px(21,y,K)
    for x in (0,18): c.box(x,24,x+3,33,WOOD[2]); c.rect(x+1,24,x+2,24,WOOD[0]); 
    c.rect(1,29,20,29,K); return c
def steps(n=4,sd="st"):
    """flat stepping stones, going down"""
    c=C(18,12*n)
    for i in range(n):
        cx=6+int(rnd(sd,i)*6); cy=12*i+6
        for y in range(-4,5):
            for x in range(-6,7):
                e=(x/5.4)**2+(y/3.4)**2+(rnd(sd,i,x//2,y//2)-.5)*.2
                if e<=1: c.px(cx+x,cy+y,STON[4] if e>.75 and x+y>0 else STON[1] if x+y<-3 else STON[2])
    return c
def pots():
    return art(["..r.....p...","r.rg..p.pc..",".rmr...pmp..",".mhm..m.hm..","KKKKKKKKKKK.","KRRrqKRRrqK.","KRrrqKRrrqK.",".KrqK.KrqK..",".KKKK.KKKK.."])
def rack():
    c=C(30,24); beam(c,1,8,28,10); c.rect(0,7,29,7,K); c.rect(0,11,29,11,K)
    for x in (2,25): c.box(x,6,x+3,23,WOOD[2]); c.rect(x+1,7,x+1,22,WOOD[1])
    for x,k in ((8,0),(13,1),(18,0)):
        if k: c.rect(x,1,x+2,20,K); c.rect(x+1,2,x+1,19,WOOD[1]); c.rect(x-2,2,x+4,5,K); c.rect(x-1,3,x+3,4,BLUE[1])
        else: c.rect(x,3,x+2,14,K); c.rect(x+1,4,x+1,13,BLUE[0]); c.rect(x-1,14,x+3,15,K); c.rect(x,14,x+2,14,GLOW[2]); c.rect(x,16,x+2,19,K); c.rect(x+1,16,x+1,18,WOOD[1])
    return c
def coal():
    return art(["......KKKK........","....KKnNNKKK......","..KKnNNKnNNNKK....",".KnNNKNNNKNnNNK...","KNNKnNNKnNNNKNNK..","KNNNNKNNNNKNNNNK..",".KKKKKKKKKKKKKK..."])
def grind():
    return art(["....KKKKK......","..KKsttuuKK....",".KsstttuuudK...",".KstttuuuddK...","KstttKKuuuddK..","KstttKKuuuddK..",".KttuuuuuddK...",".KKtuuudddKK...","KxKKKKKKKKKxK..","KxxxxxxxxxxzK..","KKKKKKKKKKKKK..",".KxK.....KzK...",".KxK.....KzK...",".KKK.....KKK..."])
def cat(f=0):
    r=["K.K.........","KRK.........","KRRRK.......","RKRKR....KK.","KRcRKKK..KRK",".KRRRRRKKRK.",".KRcRRRrRrK.",".KccRrRrrK..",".KRKKKRKrK..",".KK...KKK..."]
    if f: r[3]="RRRRR....K..";r[4]="KRcRKKK.KRK."
    return art(r)
def hen(f=0):
    r=["...rr........","..KccK.......",".KcKcK...KK..","goccccK.KcK..",".KqccccKccK..","..KccccccCK..","..KccCCccCK..","...KcccCCK...","....KooKK....","....o..o....."]
    if f: r=[".............","...rr...KK...","..KccK.KcK...","..KcKcKccK...",".goccccccCK..","..KqcCCccCK..","..KccccCCK...","...KKKKKK....","....o..o.....","............."]
    return art(r)
def stakes():
    """a plot waiting for its house: pegs with a string and a pile of stone"""
    c=C(48,26)
    for x,y in ((1,4),(43,4),(1,17),(43,17)): c.box(x,y-3,x+3,y+7,WOOD[1]); c.rect(x+1,y-2,x+2,y-2,WOOD[0])
    for x in range(5,43): 
        if x%3: c.px(x,4,CLOTH2); c.px(x,17,CLOTH)
    for y in range(8,17,2): c.px(2,y+2,CLOTH2); c.px(45,y+2,CLOTH2)
    o=rocks(1); c.paste(o,14,10); return c
def sprout_tree():
    c=C(26,40); beam(c,11,24,14,37); c.rect(10,24,10,38,K); c.rect(15,24,15,38,K); c.rect(11,38,14,38,K); blob(c,13,14,11.5,12,FALL,"tr",((RED[2],5),)); c.outline(LEAF[4]); return c
def smoke(f):
    c=C(16,26)
    for i in range(3):
        t=((f+i*2)%6)/6; y=24-t*22; r=1.6+t*3; x=6+math.sin(t*5+i)*1.6+t*3
        for yy in range(26):
            for xx in range(16):
                if (xx-x)**2+(yy-y)**2<=r*r and (t<.55 or (xx+yy)%2==0): c.px(xx,yy,STON[0] if xx-x+yy-y<0 else STON[1])
    return c
ALL={"fence3":lambda:fence(3),"fence2":lambda:fence(2),"fence_v":lambda:fence_v(2),"wall3":lambda:wall(3),"stall":stall,"stall_blue":lambda:stall((BLUE[2],BLUE[3])),"cart":cart,"hay":hay,"laundry":laundry,
"flowers_a":lambda:flowers("f1",("r","g","c")),"flowers_b":lambda:flowers("f2",("p","c","b")),"bush_a":lambda:bush("b1"),"bush_b":lambda:bush("b2",FALL,18,13),"bush_rose":lambda:bush("b3",LEAF,24,16,((PINK,5),(CLOTH,3))),"hedge":lambda:bush("b4",LEAF,34,14),
"well":well,"bench":bench,"table":table,"signpost":signpost,"board":board,"barrels":barrels,"crates":crates,"sacks":sacks,"woodpile":woodpile,"chop":chop,"trough":trough,"scarecrow":scarecrow,"pumpkins":pumpkins,"hive":hive,"graves":graves,
"wheelbarrow":wheelbarrow,"shrine":shrine,"rocks_a":rocks,"rocks_b":lambda:rocks(2),"reeds":reeds,"lily":lily,"dock":dock,"steps":steps,"pots":pots,"rack":rack,"coal":coal,"grind":grind,"cat":cat,"hen":hen,"stakes":stakes,"sapling":sprout_tree,"smoke":lambda:smoke(2)}
if __name__=="__main__":
    import sys
    W=430; o=Image.new("RGBA",(W,250),H("948134")); x=y=4;h=0
    for n,f in ALL.items():
        i=f().img()
        if x+i.width>W-4: x=4;y+=h+5;h=0
        o.alpha_composite(i,(x,y)); x+=i.width+7; h=max(h,i.height)
    o.crop((0,0,W,y+h+4)).resize((W*4,(y+h+4)*4),0).convert("RGB").save(sys.argv[1]); print(len(ALL),y+h)
